import * as admin from 'firebase-admin';

export class WalletService {
  private db: admin.firestore.Firestore;

  constructor(db: admin.firestore.Firestore) {
    this.db = db;
  }

  async deductBalanceAtomic(
    userId: string,
    amount: number,
    transactionType: string,
    description: string,
    referenceId?: string
  ): Promise<boolean> {
    if (amount <= 0) return false;

    const walletRef = this.db.collection('user_wallets').doc(userId);
    const txRef = this.db.collection('transactions').doc();

    return this.db.runTransaction(async (transaction) => {
      const walletDoc = await transaction.get(walletRef);
      if (!walletDoc.exists) {
        throw new Error('User wallet not initialized');
      }

      const currentBalance = walletDoc.data()?.balance ?? 0.0;
      const isFrozen = walletDoc.data()?.isFrozen ?? false;

      if (isFrozen) {
        throw new Error('Wallet activity is currently frozen for security review.');
      }

      if (currentBalance < amount) {
        throw new Error('Insufficient wallet balance.');
      }

      const newBalance = Math.round((currentBalance - amount) * 100) / 100;

      transaction.update(walletRef, {
        balance: newBalance,
        lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      transaction.set(txRef, {
        userId,
        type: transactionType,
        amount,
        currency: 'USD',
        status: 'completed',
        description,
        referenceId: referenceId || null,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return true;
    });
  }

  async creditBalanceAtomic(
    userId: string,
    amount: number,
    description: string,
    referenceId?: string
  ): Promise<boolean> {
    if (amount <= 0) return false;

    const walletRef = this.db.collection('user_wallets').doc(userId);
    const txRef = this.db.collection('transactions').doc();

    return this.db.runTransaction(async (transaction) => {
      const walletDoc = await transaction.get(walletRef);
      const currentBalance = walletDoc.exists ? (walletDoc.data()?.balance ?? 0.0) : 0.0;
      const newBalance = Math.round((currentBalance + amount) * 100) / 100;

      transaction.set(
        walletRef,
        {
          userId,
          balance: newBalance,
          currency: 'USD',
          isFrozen: false,
          lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );

      transaction.set(txRef, {
        userId,
        type: 'deposit',
        amount,
        currency: 'USD',
        status: 'completed',
        description,
        referenceId: referenceId || null,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return true;
    });
  }
}

