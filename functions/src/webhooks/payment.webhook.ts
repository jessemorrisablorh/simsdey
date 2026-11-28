import { WalletService } from '../services/wallet.service';

export class PaymentWebhookHandler {
  private walletService: WalletService;

  constructor(walletService: WalletService) {
    this.walletService = walletService;
  }

  async handleStripeEvent(event: {
    type: string;
    data: { object: { id: string; amount: number; metadata?: { userId?: string } } };
  }): Promise<boolean> {
    if (event.type === 'payment_intent.succeeded') {
      const intent = event.data.object;
      const userId = intent.metadata?.userId;
      const amountUsd = intent.amount / 100.0;

      if (userId) {
        await this.walletService.creditBalanceAtomic(
          userId,
          amountUsd,
          'Card Deposit (Stripe)',
          intent.id
        );
        return true;
      }
    }
    return false;
  }
}
