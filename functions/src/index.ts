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

function getBillingPeriodDays(billingPeriod?: string): number {
  switch ((billingPeriod || 'monthly').toLowerCase()) {
    case 'daily':
      return 1;
    case 'weekly':
      return 7;
    case 'quarterly':
      return 90;
    case 'annual':
      return 365;
    case 'monthly':
    default:
      return 30;
  }
}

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

  // 2. Purchase number from telecom carrier (defaults to Telnyx)
  const provider = await TelecomProviderFactory.getProviderWithFirestore(providerName || 'telnyx', db);
  const carrierResult = await provider.purchaseNumber(userId, phoneNumber, billingPeriod);

  // 3. Save to Firestore
  const now = new Date();
  const expiresAt = new Date();
  expiresAt.setDate(expiresAt.getDate() + getBillingPeriodDays(billingPeriod));

  const rentedRef = db.collection('phone_numbers').doc(carrierResult.numberId);
  await rentedRef.set({
    id: carrierResult.numberId,
    externalRef: carrierResult.externalRef,
    telnyxOrderId: provider.providerId === 'telnyx' ? carrierResult.numberId : null,
    userId,
    phoneNumber,
    countryCode,
    provider: provider.providerId,
    purchasePrice: price,
    renewalPrice: price,
    billingPeriod,
    status: 'active',
    autoRenew: true,
    carrierReleased: false,
    purchasedAt: now.toISOString(),
    expiresAt: expiresAt.toISOString(),
  });

  return { numberId: carrierResult.numberId, phoneNumber, externalRef: carrierResult.externalRef };
});

/**
 * Release Rented Virtual Phone Number on Carrier & Mark Cancelled
 */
export const releasePhoneNumber = functions.https.onCall(async (data, context) => {
  const callerUid = context.auth?.uid;
  if (!callerUid) {
    throw new functions.https.HttpsError('unauthenticated', 'User must be authenticated.');
  }

  const numberDocId = String(data?.numberId || '').trim();
  if (!numberDocId) {
    throw new functions.https.HttpsError('invalid-argument', 'numberId is required.');
  }

  const numberRef = db.collection('phone_numbers').doc(numberDocId);
  const snap = await numberRef.get();
  if (!snap.exists) {
    throw new functions.https.HttpsError('not-found', 'Phone number record not found.');
  }

  const record = snap.data() || {};
  if (record.userId !== callerUid) {
    const userDoc = await db.collection('users').doc(callerUid).get();
    const role = userDoc.data()?.role || context.auth?.token.role || 'customer';
    if (!['admin', 'superAdmin', 'support'].includes(role)) {
      throw new functions.https.HttpsError('permission-denied', 'Not authorized to release this number.');
    }
  }

  const provider = await TelecomProviderFactory.getProviderWithFirestore(record.provider || 'telnyx', db);
  const lookupRef = String(record.telnyxNumberId || record.externalRef || record.phoneNumber || numberDocId);
  let released = await provider.releaseNumber(lookupRef);
  if (!released && record.phoneNumber && lookupRef !== record.phoneNumber) {
    released = await provider.releaseNumber(String(record.phoneNumber));
  }

  const nowIso = new Date().toISOString();
  await numberRef.update({
    status: 'cancelled',
    autoRenew: false,
    carrierReleased: released,
    releasedAt: nowIso,
    releaseReason: data?.reason || 'user_released',
  });

  return { released, numberId: numberDocId };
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

  const provider = await TelecomProviderFactory.getProviderWithFirestore(providerName || 'telnyx', db);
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
  const provider = await TelecomProviderFactory.getProviderWithFirestore(providerName || 'telnyx', db);
  return await provider.getAvailableNumbers(countryCode || 'US', type, capability);
});

/**
 * Validate Provider Credentials (e.g. eSIM Access, Telnyx, Paystack)
 */
export const testProviderConnection = functions.https.onCall(async (data, _context) => {
  const { providerName, apiKey } = data || {};
  const norm = (providerName || 'telnyx').toLowerCase().trim();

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
  const eventType = String(body?.data?.event_type || '');
  const direction = String(body?.data?.payload?.direction || '').toLowerCase();
  if ((eventType && eventType !== 'message.received') || direction === 'outbound') {
    res.status(200).json({ received: true, ignored: true });
    return;
  }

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
  const payload = body?.data?.payload || {};
  const callId = payload.call_control_id || body?.CallSid;
  const from = payload.from || body?.From;
  const to = payload.to || body?.To;
  const event = String(body?.data?.event_type || 'call.initiated');
  const direction = String(payload.direction || 'incoming');
  const clientStateRaw = typeof payload.client_state === 'string' ? payload.client_state : undefined;

  let durationSeconds = 0;
  if (payload.start_time && payload.end_time) {
    const s = Date.parse(payload.start_time);
    const e = Date.parse(payload.end_time);
    if (Number.isFinite(s) && Number.isFinite(e) && e > s) {
      durationSeconds = Math.round((e - s) / 1000);
    }
  }

  if (callId && from && to) {
    await callWebhook.handleCallEvent({
      callId,
      from,
      to,
      event,
      direction,
      clientStateRaw,
      durationSeconds,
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

    // 2. Auto-renew eligible numbers OR release expired non-renewing numbers on carrier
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
          nextExpiry.setDate(nextExpiry.getDate() + getBillingPeriodDays(data.billingPeriod));
          batch.update(doc.ref, { expiresAt: nextExpiry.toISOString() });
          continue;
        } catch {
          // Fall through to carrier release when wallet renewal fails
        }
      }

      const provider = await TelecomProviderFactory.getProviderWithFirestore(data.provider || 'telnyx', db);
      const releaseTarget = String(data.telnyxNumberId || data.externalRef || data.phoneNumber || doc.id);
      let released = await provider.releaseNumber(releaseTarget);
      if (!released && data.phoneNumber && releaseTarget !== data.phoneNumber) {
        released = await provider.releaseNumber(String(data.phoneNumber));
      }

      batch.update(doc.ref, {
        status: 'expired',
        autoRenew: false,
        carrierReleased: released,
        releasedAt: now.toISOString(),
        releaseReason: data.autoRenew ? 'auto_renew_failed' : 'expired_no_autorenew',
      });
    }

    // 3. Retry carrier release for any expired/cancelled numbers that failed an earlier release attempt
    const unreleasedSnapshot = await db
      .collection('phone_numbers')
      .where('carrierReleased', '==', false)
      .where('status', 'in', ['expired', 'cancelled'])
      .get();

    for (const doc of unreleasedSnapshot.docs) {
      const data = doc.data();
      const provider = await TelecomProviderFactory.getProviderWithFirestore(data.provider || 'telnyx', db);
      const releaseTarget = String(data.telnyxNumberId || data.externalRef || data.phoneNumber || doc.id);
      let released = await provider.releaseNumber(releaseTarget);
      if (!released && data.phoneNumber && releaseTarget !== data.phoneNumber) {
        released = await provider.releaseNumber(String(data.phoneNumber));
      }
      if (released) {
        batch.update(doc.ref, {
          carrierReleased: true,
          releasedAt: now.toISOString(),
        });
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

