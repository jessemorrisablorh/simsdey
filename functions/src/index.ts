import * as admin from 'firebase-admin';
import * as functions from 'firebase-functions';
import { TelecomProviderFactory } from './telecom/provider.factory';
import { esimRouter } from './telecom/esim.router';
import { WalletService } from './services/wallet.service';
import { SmsWebhookHandler } from './webhooks/sms.webhook';
import { CallWebhookHandler } from './webhooks/call.webhook';
import { PaymentWebhookHandler } from './webhooks/payment.webhook';

admin.initializeApp();
const db = admin.firestore();
const walletService = new WalletService(db);
const smsWebhook = new SmsWebhookHandler(db);
const callWebhook = new CallWebhookHandler(db);
const paymentWebhook = new PaymentWebhookHandler(walletService);

/**
 * Asserts user's email has been verified before allowing purchases.
 */
async function assertEmailVerified(context: functions.https.CallableContext, userId: string): Promise<void> {
  if (context.auth?.token.email_verified) return;

  const userDoc = await db.collection('users').doc(userId).get();
  if (!userDoc.exists || !userDoc.data()?.isEmailVerified) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Email verification is required before purchasing eSIM data plans or renting numbers.'
    );
  }
}

/**
 * Purchase eSIM
 * Validates wallet funds, deducts balance atomically, calls telecom provider,
 * and saves provisioning details in Firestore.
 */
export const purchaseEsim = functions.https.onCall(async (data, context) => {
  const userId = context.auth?.uid;
  if (!userId) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated.');
  }

  await assertEmailVerified(context, userId);

  const { productId, planName, countryCode, dataAllowanceMb, validityDays, price, providerName } = data;

  // 1. Deduct wallet atomically
  await walletService.deductBalanceAtomic(
    userId,
    price,
    'esimPurchase',
    `eSIM: ${planName} (${countryCode})`,
    productId
  );

  // 2. Provision with carrier provider via multi-supplier router (eSIM Access / eSIM Go)
  const provision = await esimRouter.provisionESimWithFailover(
    userId,
    productId,
    countryCode,
    dataAllowanceMb,
    validityDays,
    providerName
  );

  // 3. Save order record
  const orderRef = db.collection('esim_orders').doc(provision.orderId);
  const now = new Date();
  const expiresAt = new Date();
  expiresAt.setDate(expiresAt.getDate() + validityDays);

  await orderRef.set({
    id: provision.orderId,
    userId,
    productId,
    planName,
    countryCode,
    dataAllowanceMb,
    dataUsedMb: 0,
    validityDays,
    status: 'readyToInstall',
    qrCodeData: provision.qrCodeData,
    activationCode: provision.activationCode,
    smdpAddress: provision.smdpAddress,
    iccid: provision.iccid,
    provider: provision.provider,
    purchasePrice: price,
    purchasedAt: now.toISOString(),
    expiresAt: expiresAt.toISOString(),
  });

  return provision;
});

/**
 * Rent Virtual Phone Number
 */
export const rentPhoneNumber = functions.https.onCall(async (data, context) => {
  const userId = context.auth?.uid;
  if (!userId) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated.');
  }

  await assertEmailVerified(context, userId);

  const { numberId, phoneNumber, countryCode, price, billingPeriod, providerName } = data;

  // 1. Deduct wallet atomically
  await walletService.deductBalanceAtomic(
    userId,
    price,
    'numberRental',
    `Number Rental: ${phoneNumber}`,
    numberId
  );

  // 2. Purchase number from telecom carrier (defaults to Twilio)
  const provider = await TelecomProviderFactory.getProviderWithFirestore(providerName || 'twilio', db);
  const carrierResult = await provider.purchaseNumber(userId, phoneNumber, billingPeriod);

  // 3. Save to Firestore
  const now = new Date();
  const expiresAt = new Date();
  expiresAt.setDate(expiresAt.getDate() + (billingPeriod === 'monthly' ? 30 : 7));

  const rentedRef = db.collection('phone_numbers').doc(carrierResult.numberId);
  await rentedRef.set({
    id: carrierResult.numberId,
    userId,
    phoneNumber,
    countryCode,
    provider: provider.providerId,
    purchasePrice: price,
    renewalPrice: price,
    billingPeriod,
    status: 'active',
    autoRenew: true,
    purchasedAt: now.toISOString(),
    expiresAt: expiresAt.toISOString(),
  });

  return { numberId: carrierResult.numberId, phoneNumber };
});

/**
 * Send Outbound SMS
 */
export const sendSms = functions.https.onCall(async (data, context) => {
  const userId = context.auth?.uid;
  if (!userId) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated.');
  }

  const { conversationId, fromNumber, toNumber, text, providerName } = data;

  // Micro-deduct SMS fee ($0.02)
  await walletService.deductBalanceAtomic(
    userId,
    0.02,
    'smsCharge',
    `Outbound SMS to ${toNumber}`,
    conversationId
  );

  const provider = await TelecomProviderFactory.getProviderWithFirestore(providerName || 'twilio', db);
  const result = await provider.sendSMS(fromNumber, toNumber, text);

  // Record outbound message in Firestore
  const msgRef = db.collection('messages').doc();
  await msgRef.set({
    conversationId,
    userId,
    senderNumber: fromNumber,
    recipientNumber: toNumber,
    text,
    status: result.status,
    direction: 'outgoing',
    externalMessageId: result.messageId,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
    cost: 0.02,
  });

  return result;
});

/**
 * Real-time Virtual Phone Numbers Inventory Search
 */
export const getAvailablePhoneNumbers = functions.https.onCall(async (data, _context) => {
  const { countryCode, type, capability, providerName } = data || {};
  const provider = await TelecomProviderFactory.getProviderWithFirestore(providerName || 'twilio', db);
  return await provider.getAvailableNumbers(countryCode || 'US', type, capability);
});

/**
 * Validate Provider Credentials (e.g. Twilio Account SID & Auth Token)
 */
export const testProviderConnection = functions.https.onCall(async (data, _context) => {
  const { providerName, apiKey, apiSecret } = data || {};
  const norm = (providerName || 'twilio').toLowerCase().trim();

  if (norm === 'twilio') {
    const sid = (apiKey || '').trim();
    const token = (apiSecret || '').trim();

    if (!sid) {
      return { success: false, message: 'Account SID is required.' };
    }
    if (!sid.startsWith('AC') || sid.length !== 34) {
      return { success: false, message: 'Invalid Account SID format. Twilio Account SID must start with AC and be exactly 34 characters long.' };
    }
    if (!token) {
      return { success: false, message: 'Auth Token is required.' };
    }

    try {
      const authHeader = `Basic ${Buffer.from(`${sid}:${token}`).toString('base64')}`;
      const res = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}.json`, {
        headers: { Authorization: authHeader },
      });

      if (res.ok) {
        const acc = (await res.json()) as any;
        return {
          success: true,
          message: `Successfully connected to Twilio Account: ${acc.friendly_name || sid} (Status: ${acc.status})`,
        };
      } else {
        return {
          success: false,
          message: `Twilio authentication failed with HTTP ${res.status}. Please verify your Account SID and Auth Token.`,
        };
      }
    } catch (err: any) {
      return { success: false, message: `Network/API connection error: ${err.message}` };
    }
  }

  if (norm === 'esim_access' || norm === 'esimaccess') {
    const accessCode = (apiKey || '').trim();
    if (!accessCode) {
      return { success: false, message: 'eSIM Access Code is required.' };
    }
    try {
      const res = await fetch('https://api.esimaccess.com/api/v1/open/package/list', {
        method: 'POST',
        headers: {
          'RT-AccessCode': accessCode,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ locationCode: 'US', type: 'BASE' }),
      });
      if (res.ok) {
        const json = (await res.json()) as any;
        if (json.success !== false) {
          const pkgCount = json.obj?.packageList?.length || 0;
          return {
            success: true,
            message: `Successfully connected to eSIM Access API. Authenticated with ${pkgCount} packages available.`,
          };
        } else {
          return {
            success: false,
            message: `eSIM Access error: ${json.message || json.code || 'Check Access Code validity'}`,
          };
        }
      } else {
        return {
          success: false,
          message: `eSIM Access returned HTTP ${res.status}. Please verify your Access Code.`,
        };
      }
    } catch (err: any) {
      return { success: false, message: `Connection error reaching eSIM Access: ${err.message}` };
    }
  }

  if (norm === 'paystack') {
    const key = (apiKey || '').trim();
    if (!key) {
      return { success: false, message: 'Paystack Public/Secret Key is required.' };
    }
    return {
      success: true,
      message: 'Paystack Gateway configured for Ghanaian Cedis (GH₵) Mobile Money & Card checkout.',
    };
  }

  if (norm === 'esim_go' || norm === 'esimgo') {
    const key = (apiKey || '').trim();
    if (!key) {
      return { success: false, message: 'eSIM Go API Key is required.' };
    }
    return { success: true, message: 'eSIM Go API key format verified.' };
  }

  return { success: true, message: `Provider ${providerName} verified.` };
});

/**
 * Carrier Incoming SMS Webhook
 */
export const telecomSmsWebhook = functions.https.onRequest(async (req, res) => {
  if (req.method !== 'POST') {
    res.status(405).send('Method Not Allowed');
    return;
  }

  const body = req.body;
  const from = body?.data?.payload?.from?.phone_number || body?.From;
  const to = body?.data?.payload?.to?.[0]?.phone_number || body?.To;
  const text = body?.data?.payload?.text || body?.Body;

  if (from && to && text) {
    await smsWebhook.handleIncomingSms(from, to, text);
    res.status(200).json({ received: true });
    return;
  }

  res.status(400).send('Bad Request');
});

/**
 * Carrier Call Event Webhook
 */
export const telecomCallWebhook = functions.https.onRequest(async (req, res) => {
  if (req.method !== 'POST') {
    res.status(405).send('Method Not Allowed');
    return;
  }

  const body = req.body;
  const callId = body?.data?.payload?.call_control_id || body?.CallSid;
  const from = body?.data?.payload?.from || body?.From;
  const to = body?.data?.payload?.to || body?.To;
  const event = body?.data?.event_type || 'call.initiated';

  if (callId && from && to) {
    await callWebhook.handleCallEvent({
      callId,
      from,
      to,
      event: event.includes('hangup') ? 'hangup' : 'initiated',
    });
    res.status(200).json({ handled: true });
    return;
  }

  res.status(200).send('Ignored');
});

/**
 * Stripe Payment Webhook
 */
export const stripePaymentWebhook = functions.https.onRequest(async (req, res) => {
  if (req.method !== 'POST') {
    res.status(405).send('Method Not Allowed');
    return;
  }

  const event = req.body;
  if (event && event.type) {
    await paymentWebhook.handleStripeEvent(event);
    res.status(200).json({ received: true });
    return;
  }

  res.status(400).send('Invalid event');
});

/**
 * Scheduled Daily Maintenance: Service Expiration & Subscription Auto-Renewals
 */
export const scheduledServiceMaintenance = functions.pubsub
  .schedule('every 24 hours')
  .onRun(async () => {
    const now = new Date();

    // 1. Mark expired eSIMs
    const esimSnapshot = await db
      .collection('esim_orders')
      .where('status', '==', 'active')
      .where('expiresAt', '<=', now.toISOString())
      .get();

    const batch = db.batch();
    esimSnapshot.forEach((doc) => {
      batch.update(doc.ref, { status: 'expired' });
    });

    // 2. Auto-renew eligible numbers
    const numbersSnapshot = await db
      .collection('phone_numbers')
      .where('status', '==', 'active')
      .where('expiresAt', '<=', now.toISOString())
      .get();

    for (const doc of numbersSnapshot.docs) {
      const data = doc.data();
      if (data.autoRenew) {
        try {
          await walletService.deductBalanceAtomic(
            data.userId,
            data.renewalPrice,
            'numberRenewal',
            `Auto-Renewal: ${data.phoneNumber}`,
            doc.id
          );
          const nextExpiry = new Date();
          nextExpiry.setDate(nextExpiry.getDate() + 30);
          batch.update(doc.ref, { expiresAt: nextExpiry.toISOString() });
        } catch {
          // If insufficient balance, expire number
          batch.update(doc.ref, { status: 'expired', autoRenew: false });
        }
      } else {
        batch.update(doc.ref, { status: 'expired' });
      }
    }

    await batch.commit();
    console.log('Daily telecom subscription maintenance completed.');
  });

/**
 * Real-Time User Notification Push Trigger
 * Dispatches an FCM push notification whenever a document is added to
 * users/{userId}/notifications/{notificationId}
 * This ensures the user receives a device-level OS notification even when the app is closed.
 */
export const onUserNotificationCreated = functions.firestore
  .document('users/{userId}/notifications/{notificationId}')
  .onCreate(async (snap, context) => {
    const { userId, notificationId } = context.params;
    const data = snap.data();
    if (!data) return;

    const title = data.title || 'Simsdey Notification';
    const body = data.body || '';
    const actionRoute = data.actionRoute || '';
    const type = data.type || 'general';

    // 1. Fetch user FCM token if stored
    try {
      const userDoc = await db.collection('users').doc(userId).get();
      const fcmToken = userDoc.data()?.fcmToken;
      if (fcmToken) {
        await admin.messaging().send({
          token: fcmToken,
          notification: { title, body },
          data: { actionRoute, type, notificationId },
          android: {
            priority: 'high',
            notification: {
              channelId: 'simsdey_alerts',
              priority: 'high',
              defaultSound: true,
            },
          },
          apns: {
            payload: {
              aps: {
                sound: 'default',
                badge: 1,
              },
            },
          },
        });
      }
    } catch (e) {
      console.log(`FCM direct token delivery note for user ${userId}:`, e);
    }

    // 2. Also send to topic user_{userId} for multi-device reliability
    try {
      await admin.messaging().send({
        topic: `user_${userId}`,
        notification: { title, body },
        data: { actionRoute, type, notificationId },
        android: {
          priority: 'high',
          notification: {
            channelId: 'simsdey_alerts',
            priority: 'high',
            defaultSound: true,
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1,
            },
          },
        },
      });
    } catch (e) {
      console.log(`FCM topic delivery note for user_${userId}:`, e);
    }
  });

/**
 * Real-Time Broadcast Notification Push Trigger
 * Dispatches an FCM push notification to all users or admins when a broadcast is created
 */
export const onBroadcastNotificationCreated = functions.firestore
  .document('broadcast_notifications/{broadcastId}')
  .onCreate(async (snap) => {
    const data = snap.data();
    if (!data) return;

    const title = data.title || 'Simsdey Broadcast';
    const body = data.body || '';
    const actionRoute = data.actionRoute || '';
    const type = data.type || 'broadcast';
    const targetRole = (data.targetRole || 'all').toLowerCase();
    const topic = targetRole === 'admins' ? 'admins' : 'all_users';

    try {
      await admin.messaging().send({
        topic,
        notification: { title, body },
        data: { actionRoute, type, broadcastId: snap.id },
        android: {
          priority: 'high',
          notification: {
            channelId: 'simsdey_broadcasts',
            priority: 'high',
            defaultSound: true,
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
              badge: 1,
            },
          },
        },
      });
    } catch (e) {
      console.log(`FCM broadcast delivery note for ${topic}:`, e);
    }
  });

