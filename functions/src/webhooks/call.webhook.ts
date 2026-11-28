import * as admin from 'firebase-admin';

export class CallWebhookHandler {
  private db: admin.firestore.Firestore;

  constructor(db: admin.firestore.Firestore) {
    this.db = db;
  }

  async handleCallEvent(callData: {
    callId: string;
    from: string;
    to: string;
    event: string; // 'initiated' | 'ringing' | 'answered' | 'hangup'
    durationSeconds?: number;
  }): Promise<void> {
    const { callId, from, to, event, durationSeconds = 0 } = callData;

    // Find destination number
    const numberQuery = await this.db
      .collection('phone_numbers')
      .where('phoneNumber', '==', to)
      .limit(1)
      .get();

    const userId = !numberQuery.empty ? numberQuery.docs[0].data().userId : 'unknown';

    const callRef = this.db.collection('calls').doc(callId);

    if (event === 'initiated') {
      await callRef.set({
        id: callId,
        userId,
        fromNumber: from,
        toNumber: to,
        direction: 'incoming',
        status: 'ringing',
        startedAt: admin.firestore.FieldValue.serverTimestamp(),
        durationSeconds: 0,
      });

      // Send incoming call push notification
      if (userId !== 'unknown') {
        try {
          await admin.messaging().send({
            topic: `user_${userId}`,
            data: {
              type: 'INCOMING_CALL',
              callId,
              fromNumber: from,
            },
          });
        } catch (_) {}
      }
    } else if (event === 'hangup') {
      await callRef.set(
        {
          status: durationSeconds > 0 ? 'ended' : 'missed',
          endedAt: admin.firestore.FieldValue.serverTimestamp(),
          durationSeconds,
        },
        { merge: true }
      );
    }
  }
}

