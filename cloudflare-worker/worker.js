/**
 * Simsdey Telecom Hub - Cloudflare Worker
 * Handles real-time Telnyx Inbound Webhooks for SMS and Voice Calls.
 * Routes directly to Google Cloud Firestore and Firebase Cloud Messaging (FCM).
 *
 * Runs on Cloudflare's Global Edge (< 5ms latency, 100k free requests/day).
 */

let cachedAccessToken = null;
let tokenExpiresAt = 0;

// Base64URL encoder
function base64UrlEncode(data) {
  let str = typeof data === 'string' ? data : String.fromCharCode(...new Uint8Array(data));
  return btoa(str).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// Convert PEM PKCS#8 private key string to ArrayBuffer for Web Crypto
function pemToBinary(pem) {
  const b64 = pem
    .replace(/-----BEGIN[ A-Z0-9_-]+-----/g, '')
    .replace(/-----END[ A-Z0-9_-]+-----/g, '')
    .replace(/[\r\n\s]/g, '');
  const binaryString = atob(b64);
  const bytes = new Uint8Array(binaryString.length);
  for (let i = 0; i < binaryString.length; i++) {
    bytes[i] = binaryString.charCodeAt(i);
  }
  return bytes.buffer;
}

// Generate Google OAuth2 Access Token from Service Account JSON
async function getGoogleAccessToken(serviceAccount) {
  const now = Math.floor(Date.now() / 1000);
  if (cachedAccessToken && tokenExpiresAt > now + 300) {
    return cachedAccessToken;
  }

  const header = { alg: 'RS256', typ: 'JWT' };
  const payload = {
    iss: serviceAccount.client_email,
    scope: 'https://www.googleapis.com/auth/datastore https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    exp: now + 3600,
    iat: now,
  };

  const encodedHeader = base64UrlEncode(JSON.stringify(header));
  const encodedPayload = base64UrlEncode(JSON.stringify(payload));
  const signatureInput = `${encodedHeader}.${encodedPayload}`;

  const keyBuffer = pemToBinary(serviceAccount.private_key);
  const cryptoKey = await crypto.subtle.importKey(
    'pkcs8',
    keyBuffer,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign']
  );

  const encoder = new TextEncoder();
  const signatureBytes = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    cryptoKey,
    encoder.encode(signatureInput)
  );

  const jwt = `${signatureInput}.${base64UrlEncode(signatureBytes)}`;

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });

  if (!tokenRes.ok) {
    const errText = await tokenRes.text();
    throw new Error(`Failed to fetch Google OAuth token: ${errText}`);
  }

  const tokenData = await tokenRes.json();
  cachedAccessToken = tokenData.access_token;
  tokenExpiresAt = now + (tokenData.expires_in || 3600);
  return cachedAccessToken;
}

// Look up Telnyx API key from worker env OR Firestore provider_configs
async function getTelnyxApiKey(projectId, token, env) {
  const fromEnv = String(env?.TELNYX_API_KEY || '').trim();
  if (fromEnv) return fromEnv;
  try {
    const docUrl = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/provider_configs/telnyx`;
    const res = await fetch(docUrl, { headers: { Authorization: `Bearer ${token}` } });
    if (res.ok) {
      const json = await res.json();
      const k = json?.fields?.apiKey?.stringValue?.trim();
      if (k) return k;
    }
  } catch (_) {}
  return '';
}

// Find active number owner + voice routing details from phone_numbers & users collections
async function findActiveNumberRouting(projectId, token, phoneNumber) {
  const cleanNumber = String(phoneNumber || '').trim();
  if (!cleanNumber) return null;
  const firestoreUrl = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents:runQuery`;

  const queryBody = {
    structuredQuery: {
      from: [{ collectionId: 'phone_numbers' }],
      where: {
        compositeFilter: {
          op: 'AND',
          filters: [
            {
              fieldFilter: {
                field: { fieldPath: 'phoneNumber' },
                op: 'EQUAL',
                value: { stringValue: cleanNumber },
              },
            },
            {
              fieldFilter: {
                field: { fieldPath: 'status' },
                op: 'EQUAL',
                value: { stringValue: 'active' },
              },
            },
          ],
        },
      },
      limit: 1,
    },
  };

  const res = await fetch(firestoreUrl, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(queryBody),
  });

  if (!res.ok) {
    console.error('Firestore query failed:', await res.text());
    return null;
  }

  const data = await res.json();
  if (Array.isArray(data) && data[0] && data[0].document) {
    const fields = data[0].document.fields || {};
    const userId = fields.userId?.stringValue || null;
    let sipUsername = fields.sipUsername?.stringValue || '';
    let forwardingNumber = fields.forwardingNumber?.stringValue || '';

    if (userId && (!sipUsername || !forwardingNumber)) {
      try {
        const uUrl = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/users/${encodeURIComponent(userId)}`;
        const uRes = await fetch(uUrl, { headers: { Authorization: `Bearer ${token}` } });
        if (uRes.ok) {
          const uJson = await uRes.json();
          const uFields = uJson?.fields || {};
          if (!sipUsername) sipUsername = uFields.telnyxSipUsername?.stringValue || '';
          if (!forwardingNumber) forwardingNumber = uFields.forwardingNumber?.stringValue || '';
        }
      } catch (_) {}
    }

    return { userId, sipUsername, forwardingNumber };
  }
  return null;
}

// Find user ID from phone_numbers collection
async function findUserIdForNumber(projectId, token, phoneNumber) {
  const info = await findActiveNumberRouting(projectId, token, phoneNumber);
  return info?.userId || null;
}

// Handle Telnyx Inbound SMS
async function handleInboundSms(serviceAccount, payload) {
  const eventType = String(payload?.data?.event_type || '');
  const data = payload?.data?.payload || payload;
  const direction = String(data?.direction || '').toLowerCase();
  if ((eventType && eventType !== 'message.received') || direction === 'outbound') {
    return { success: true, ignored: true, reason: 'non_inbound_event' };
  }

  const projectId = serviceAccount.project_id;
  const token = await getGoogleAccessToken(serviceAccount);

  // Extract Telnyx SMS payload fields
  const fromNumber = data.from?.phone_number || data.from || '';
  const toNumber = data.to?.[0]?.phone_number || data.to || '';
  const text = data.text || data.body || '';

  if (!toNumber || !text) {
    return { success: false, error: 'Missing toNumber or text in payload' };
  }

  // 1. Locate user who owns this number
  const userId = await findUserIdForNumber(projectId, token, toNumber);
  if (!userId) {
    console.warn(`Incoming SMS to unregistered number: ${toNumber}`);
    return { success: false, reason: 'unregistered_number' };
  }

  const nowIso = new Date().toISOString();
  const convId = `conv_${userId}_${fromNumber.replace(/\D/g, '')}`;

  // 2. Write conversation and message documents via Firestore commit
  const commitUrl = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents:commit`;
  const basePath = `projects/${projectId}/databases/(default)/documents`;

  const commitBody = {
    writes: [
      {
        update: {
          name: `${basePath}/conversations/${convId}`,
          fields: {
            userId: { stringValue: userId },
            userNumber: { stringValue: toNumber },
            contactNumber: { stringValue: fromNumber },
            contactName: { stringValue: fromNumber },
            lastMessageText: { stringValue: text },
            lastMessageTimestamp: { timestampValue: nowIso },
            unreadCount: { integerValue: '1' },
            isMuted: { booleanValue: false },
          },
        },
      },
      {
        update: {
          name: `${basePath}/messages/${crypto.randomUUID()}`,
          fields: {
            conversationId: { stringValue: convId },
            userId: { stringValue: userId },
            senderNumber: { stringValue: fromNumber },
            recipientNumber: { stringValue: toNumber },
            text: { stringValue: text },
            status: { stringValue: 'received' },
            direction: { stringValue: 'incoming' },
            timestamp: { timestampValue: nowIso },
            cost: { doubleValue: 0.0 },
          },
        },
      },
    ],
  };

  await fetch(commitUrl, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(commitBody),
  });

  // 3. Send Push Notification via Firebase Cloud Messaging
  try {
    const fcmUrl = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;
    await fetch(fcmUrl, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: {
          topic: `user_${userId}`,
          notification: {
            title: `SMS from ${fromNumber}`,
            body: text,
          },
          data: {
            type: 'INCOMING_SMS',
            conversationId: convId,
            fromNumber: fromNumber,
          },
        },
      }),
    });
  } catch (err) {
    console.error('FCM notification error:', err);
  }

  return { success: true, userId, convId };
}

function decodeClientState(rawState) {
  if (!rawState || typeof rawState !== 'string') return null;
  try {
    return JSON.parse(atob(rawState));
  } catch {
    return null;
  }
}

// Handle Telnyx Voice Call Webhooks (Inbound WebRTC/Forwarding + Outbound Call-Through Bridge)
async function handleInboundCall(serviceAccount, payload, env) {
  const projectId = serviceAccount.project_id;
  const token = await getGoogleAccessToken(serviceAccount);

  const body = payload?.data?.payload || payload || {};
  const callId = body.call_control_id || body.CallSid || crypto.randomUUID();
  const fromNumber = body.from || '';
  const toNumber = body.to || '';
  const eventType = payload?.data?.event_type || 'call.initiated';
  const direction = String(body.direction || 'incoming').toLowerCase();
  const clientState = decodeClientState(body.client_state);

  const routing = clientState?.userId
    ? { userId: clientState.userId, sipUsername: '', forwardingNumber: '' }
    : await findActiveNumberRouting(projectId, token, toNumber);
  const userId = routing?.userId || 'unknown';
  const callDocId = clientState?.callDocId || callId;
  const nowIso = new Date().toISOString();
  const basePath = `projects/${projectId}/databases/(default)/documents`;
  const callDocUrl = `https://firestore.googleapis.com/v1/${basePath}/calls/${encodeURIComponent(callDocId)}`;

  if (eventType === 'call.hangup' || eventType.includes('hangup')) {
    let durationSeconds = 0;
    if (body.start_time && body.end_time) {
      const sMs = Date.parse(body.start_time);
      const eMs = Date.parse(body.end_time);
      if (Number.isFinite(sMs) && Number.isFinite(eMs) && eMs > sMs) {
        durationSeconds = Math.round((eMs - sMs) / 1000);
      }
    }
    await fetch(
      `${callDocUrl}?updateMask.fieldPaths=status&updateMask.fieldPaths=endedAt&updateMask.fieldPaths=durationSeconds`,
      {
        method: 'PATCH',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          fields: {
            status: { stringValue: durationSeconds > 0 ? 'ended' : 'missed' },
            endedAt: { timestampValue: nowIso },
            durationSeconds: { integerValue: String(durationSeconds) },
          },
        }),
      }
    );
  } else if (eventType === 'call.answered') {
    await fetch(`${callDocUrl}?updateMask.fieldPaths=status`, {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        fields: { status: { stringValue: 'connected' } },
      }),
    });

    // Complete 2-leg outbound Call-Through bridge once Leg A answers
    if (clientState?.action === 'bridge_outbound' && clientState?.toNumber) {
      const telnyxKey = await getTelnyxApiKey(projectId, token, env);
      if (telnyxKey) {
        await fetch(`https://api.telnyx.com/v2/calls/${encodeURIComponent(callId)}/actions/transfer`, {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${telnyxKey}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            to: clientState.toNumber,
            from: clientState.callerNumber || fromNumber,
          }),
        }).catch((e) => console.error('Telnyx bridge transfer error:', e));
      }
    }
  } else if (eventType === 'call.initiated') {
    const isBridgeLeg = clientState?.action === 'bridge_outbound';
    if (!isBridgeLeg) {
      await fetch(callDocUrl, {
        method: 'PATCH',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          fields: {
            id: { stringValue: callDocId },
            userId: { stringValue: userId },
            fromNumber: { stringValue: fromNumber },
            toNumber: { stringValue: toNumber },
            direction: { stringValue: direction === 'outgoing' ? 'outgoing' : 'incoming' },
            status: { stringValue: 'ringing' },
            startedAt: { timestampValue: nowIso },
            durationSeconds: { integerValue: '0' },
          },
        }),
      });

      // Transfer inbound PSTN call to owner's WebRTC SIP client or fallback forwarding number
      const targetUri = routing?.sipUsername
        ? `sip:${routing.sipUsername}@sip.telnyx.com`
        : (routing?.forwardingNumber || '');
      if (direction !== 'outgoing' && targetUri) {
        const telnyxKey = await getTelnyxApiKey(projectId, token, env);
        if (telnyxKey) {
          await fetch(`https://api.telnyx.com/v2/calls/${encodeURIComponent(callId)}/actions/transfer`, {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${telnyxKey}`,
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              to: targetUri,
              from: fromNumber,
              from_display_name: fromNumber,
            }),
          }).catch((e) => console.error('Telnyx inbound transfer error:', e));
        }
      }

      if (userId !== 'unknown' && direction !== 'outgoing') {
        try {
          const fcmUrl = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;
          await fetch(fcmUrl, {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${token}`,
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              message: {
                topic: `user_${userId}`,
                notification: {
                  title: `Incoming call from ${fromNumber}`,
                  body: `Ringing your Simsdey line ${toNumber}`,
                },
                data: {
                  type: 'INCOMING_CALL',
                  callId: callDocId,
                  fromNumber: fromNumber,
                },
              },
            }),
          });
        } catch (fcmErr) {
          console.error('FCM call alert error:', fcmErr);
        }
      }
    }
  }

  return { success: true, callId: callDocId, status: eventType };
}

// Send Broadcast Push Notification to FCM topics and individual user channels
async function handleBroadcastPush(serviceAccount, payload) {
  const { title, body, targetRole, type, actionRoute, userIds } = payload || {};
  const projectId = serviceAccount.project_id;
  const token = await getGoogleAccessToken(serviceAccount);
  const fcmUrl = `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`;

  let dispatched = 0;
  let failed = 0;

  // 1. Topic-based broadcast
  const topicsToSend = [];
  if (targetRole === 'all') {
    topicsToSend.push('all_users');
    topicsToSend.push('global_announcements');
  } else if (targetRole === 'admins') {
    topicsToSend.push('role_admin');
    topicsToSend.push('admin_alerts');
  } else if (targetRole === 'users') {
    topicsToSend.push('role_user');
  }

  for (const topic of topicsToSend) {
    try {
      const res = await fetch(fcmUrl, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            topic: topic,
            notification: {
              title: title || 'Simsdey Announcement',
              body: body || '',
            },
            data: {
              type: type || 'general',
              actionRoute: actionRoute || '',
              targetRole: targetRole || 'all',
            },
          },
        }),
      });
      if (res.ok) dispatched++;
      else failed++;
    } catch (e) {
      console.error(`FCM topic broadcast error for ${topic}:`, e);
      failed++;
    }
  }

  // 2. Also dispatch to user personal topics: user_{userId} (capped to avoid timeouts)
  if (Array.isArray(userIds) && userIds.length > 0) {
    const batch = userIds.slice(0, 200);
    const promises = batch.map(async (uid) => {
      try {
        const res = await fetch(fcmUrl, {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${token}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            message: {
              topic: `user_${uid}`,
              notification: {
                title: title || 'Simsdey Announcement',
                body: body || '',
              },
              data: {
                type: type || 'general',
                actionRoute: actionRoute || '',
                targetRole: targetRole || 'all',
              },
            },
          }),
        });
        if (res.ok) dispatched++;
        else failed++;
      } catch (e) {
        failed++;
      }
    });

    await Promise.allSettled(promises);
  }

  return { success: true, dispatched, failed, targetRole };
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);

    // Health check
    if (request.method === 'GET' && (url.pathname === '/' || url.pathname === '/health')) {
      return new Response(JSON.stringify({ status: 'ok', service: 'simsdey-telecom' }), {
        headers: { 'Content-Type': 'application/json' },
      });
    }

    if (request.method !== 'POST') {
      return new Response('Method Not Allowed', { status: 405 });
    }

    let serviceAccount;
    try {
      if (typeof env.FIREBASE_SERVICE_ACCOUNT === 'string') {
        serviceAccount = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
      } else {
        serviceAccount = env.FIREBASE_SERVICE_ACCOUNT;
      }
    } catch {
      return new Response('FIREBASE_SERVICE_ACCOUNT secret is missing or invalid JSON', {
        status: 500,
      });
    }

    let payload;
    try {
      payload = await request.json();
    } catch {
      return new Response('Invalid JSON body', { status: 400 });
    }

    const path = url.pathname.toLowerCase();

    // 1. Inbound SMS Webhook
    if (path === '/webhooks/sms' || path === '/telecomsmswebhook') {
      const result = await handleInboundSms(serviceAccount, payload);
      return new Response(JSON.stringify(result), {
        headers: { 'Content-Type': 'application/json' },
      });
    }

    // 2. Inbound Voice Call Webhook
    if (path === '/webhooks/call' || path === '/telecomcallwebhook') {
      const result = await handleInboundCall(serviceAccount, payload, env);
      return new Response(JSON.stringify(result), {
        headers: { 'Content-Type': 'application/json' },
      });
    }

    // 3. Admin Broadcast Push Notifications
    if (path === '/notifications/broadcast') {
      const result = await handleBroadcastPush(serviceAccount, payload);
      return new Response(JSON.stringify(result), {
        headers: { 'Content-Type': 'application/json' },
      });
    }

    // 3. Fallback Auto-router for generic Telnyx webhook endpoint
    const eventType = payload?.data?.event_type || '';
    if (eventType.startsWith('message.')) {
      const result = await handleInboundSms(serviceAccount, payload);
      return new Response(JSON.stringify(result), {
        headers: { 'Content-Type': 'application/json' },
      });
    } else if (eventType.startsWith('call.')) {
      const result = await handleInboundCall(serviceAccount, payload, env);
      return new Response(JSON.stringify(result), {
        headers: { 'Content-Type': 'application/json' },
      });
    }

    return new Response(JSON.stringify({ received: true, ignored: true }), {
      headers: { 'Content-Type': 'application/json' },
    });
  },
};
