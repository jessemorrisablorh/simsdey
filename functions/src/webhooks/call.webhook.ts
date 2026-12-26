import * as admin from 'firebase-admin';

export class CallWebhookHandler {
  private db: admin.firestore.Firestore;

  constructor(db: admin.firestore.Firestore) {
    this.db = db;
  }

  private decodeClientState(raw?: string): Record<string, any> | null {
    if (!raw || typeof raw !== 'string') return null;
    try {
      return JSON.parse(Buffer.from(raw, 'base64').toString('utf8'));
    } catch {
      return null;
    }
  }

  private async getTelnyxKey(): Promise<string> {
    if (process.env.TELNYX_API_KEY?.trim()) return process.env.TELNYX_API_KEY.trim();
    try {
      const snap = await this.db.collection('provider_configs').doc('telnyx').get();
      const k = snap.data()?.apiKey;
      if (typeof k === 'string' && k.trim()) return k.trim();
    } catch (_) {}
    return '';
  }

  async handleCallEvent(callData: {
    callId: string;
    from: string;
    to: string;
    event: string; // 'call.initiated' | 'call.answered' | 'call.hangup'
    direction?: string;
    clientStateRaw?: string;
    durationSeconds?: number;
  }): Promise<void> {
    const {
      callId,
      from,
      to,
      event,
      direction = 'incoming',
      clientStateRaw,
      durationSeconds = 0,
    } = callData;
    const clientState = this.decodeClientState(clientStateRaw);
    const callDocId = String(clientState?.callDocId || callId);

    // Find active destination owner & routing (WebRTC SIP / forwarding)
    let userId = String(clientState?.userId || 'unknown');
    let sipUsername = '';
    let forwardingNumber = '';

    if (userId === 'unknown') {
      const numberQuery = await this.db
        .collection('phone_numbers')
        .where('phoneNumber', '==', to)
        .where('status', '==', 'active')
        .limit(1)
        .get();

      if (!numberQuery.empty) {
        const numData = numberQuery.docs[0].data();
        userId = numData.userId || 'unknown';
        sipUsername = String(numData.sipUsername || '');
        forwardingNumber = String(numData.forwardingNumber || '');
      }
      if (userId !== 'unknown' && (!sipUsername || !forwardingNumber)) {
        const userDoc = await this.db.collection('users').doc(userId).get();
        if (!sipUsername) sipUsername = String(userDoc.data()?.telnyxSipUsername || '');
        if (!forwardingNumber) forwardingNumber = String(userDoc.data()?.forwardingNumber || '');
      }
    }

    const callRef = this.db.collection('calls').doc(callDocId);

    if (event.includes('hangup')) {
      await callRef.set(
        {
          status: durationSeconds > 0 ? 'ended' : 'missed',
          endedAt: admin.firestore.FieldValue.serverTimestamp(),
          durationSeconds,
          carrierDurationSeconds: durationSeconds,
        },
        { merge: true }
      );

      // Flag suspicious unbilled outbound calls (e.g. modified client bypassing per-minute timer)
      if (direction === 'outgoing' && durationSeconds > 90 && userId !== 'unknown') {
        try {
          const snap = await callRef.get();
          const data = snap.data() || {};
          const recordedCost = Number(data.totalCost || 0);
          const expectedMins = Math.ceil(durationSeconds / 60);
          if (recordedCost <= 0 && expectedMins >= 2) {
            const userSnap = await this.db.collection('users').doc(userId).get();
            const packMins = Number(userSnap.data()?.talkVoiceMinutes || 0);
            if (packMins === 0) {
              await this.db.collection('fraud_alerts').add({
                userId,
                type: 'unbilled_outbound_call',
                severity: 'high',
                callId: callDocId,
                fromNumber: from,
                toNumber: to,
                durationSeconds,
                expectedMinutes: expectedMins,
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
                resolved: false,
              });
            }
          }
        } catch (_) {}
      }
      return;
    }

    if (event === 'call.answered') {
      await callRef.set({ status: 'connected' }, { merge: true });
      if (clientState?.action === 'bridge_outbound' && clientState?.toNumber) {
        const telnyxKey = await this.getTelnyxKey();
        if (telnyxKey) {
          await fetch(`https://api.telnyx.com/v2/calls/${encodeURIComponent(callId)}/actions/transfer`, {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${telnyxKey}`,
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              to: clientState.toNumber,
              from: clientState.callerNumber || from,
            }),
          }).catch(() => {});
        }
      }
      return;
    }

    // Initiated
    const isBridgeLeg = clientState?.action === 'bridge_outbound';
    if (!isBridgeLeg) {
      await callRef.set({
        id: callDocId,
        userId,
        fromNumber: from,
        toNumber: to,
        direction: direction === 'outgoing' ? 'outgoing' : 'incoming',
        status: 'ringing',
        startedAt: admin.firestore.FieldValue.serverTimestamp(),
        durationSeconds: 0,
      });

      const targetUri = sipUsername
        ? `sip:${sipUsername}@sip.telnyx.com`
        : forwardingNumber;
      if (direction !== 'outgoing' && targetUri) {
        const telnyxKey = await this.getTelnyxKey();
        if (telnyxKey) {
          await fetch(`https://api.telnyx.com/v2/calls/${encodeURIComponent(callId)}/actions/transfer`, {
            method: 'POST',
            headers: {
              Authorization: `Bearer ${telnyxKey}`,
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({
              to: targetUri,
              from,
              from_display_name: from,
            }),
          }).catch(() => {});
        }
      }

      if (userId !== 'unknown' && direction !== 'outgoing') {
        try {
          await admin.messaging().send({
            topic: `user_${userId}`,
            notification: {
              title: `Incoming call from ${from}`,
              body: `Ringing your Simsdey line ${to}`,
            },
            data: {
              type: 'INCOMING_CALL',
              callId: callDocId,
              fromNumber: from,
            },
          });
        } catch (_) {}
      }
    }
  }
}

