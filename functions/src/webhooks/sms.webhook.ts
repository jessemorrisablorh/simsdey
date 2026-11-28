import * as admin from 'firebase-admin';
import * as crypto from 'crypto';

export class SmsWebhookHandler {
  private db: admin.firestore.Firestore;

  constructor(db: admin.firestore.Firestore) {
    this.db = db;
  }

  verifyTelnyxSignature(payload: string, signature: string, timestamp: string, secretKey: string): boolean {
    if (!secretKey) return true; // dev mode bypass
    try {
      const hmac = crypto.createHmac('sha256', secretKey);
      hmac.update(`${timestamp}|${payload}`);
      const digest = hmac.digest('base64');
      return digest === signature;
    } catch {
      return false;
    }
  }

  async handleIncomingSms(fromNumber: string, toNumber: string, text: string): Promise<boolean> {
    // 1. Locate registered number owner in Firestore
    const numberQuery = await this.db
      .collection('phone_numbers')
      .where('phoneNumber', '==', toNumber)
      .where('status', '==', 'active')
      .limit(1)
      .get();

    if (numberQuery.empty) {
      console.warn(`Incoming SMS to unregistered/inactive number: ${toNumber}`);
      return false;
    }

    const numberDoc = numberQuery.docs[0];
    const userId = numberDoc.data().userId;

    // 2. Identify or create conversation
    const convId = `conv_${userId}_${fromNumber.replace(/\D/g, '')}`;
    const convRef = this.db.collection('conversations').doc(convId);
    const msgRef = this.db.collection('messages').doc();

    const batch = this.db.batch();

    batch.set(
      convRef,
      {
        userId,
        userNumber: toNumber,
        contactNumber: fromNumber,
        contactName: fromNumber,
        lastMessageText: text,
        lastMessageTimestamp: admin.firestore.FieldValue.serverTimestamp(),
        unreadCount: admin.firestore.FieldValue.increment(1),
        isMuted: false,
      },
      { merge: true }
    );

    batch.set(msgRef, {
      conversationId: convId,
      userId,
      senderNumber: fromNumber,
      recipientNumber: toNumber,
      text,
      status: 'received',
      direction: 'incoming',
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
      cost: 0.0,
    });

    await batch.commit();

    // 3. Send Push Notification via FCM
    try {
      await admin.messaging().send({
        topic: `user_${userId}`,
        notification: {
          title: `SMS from ${fromNumber}`,
          body: text,
        },
        data: {
          type: 'INCOMING_SMS',
          conversationId: convId,
          fromNumber,
        },
      });
    } catch (fcmErr) {
      console.log('FCM delivery note:', fcmErr);
    }

    return true;
  }
}

