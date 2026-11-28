class PaymentMethodOption {
  final String id;
  final String name;
  final String description;
  final String iconCode;
  final bool isAvailable;
  final List<String> supportedCurrencies;

  const PaymentMethodOption({
    required this.id,
    required this.name,
    required this.description,
    required this.iconCode,
    this.isAvailable = true,
    required this.supportedCurrencies,
  });
}

class PaymentService {
  static const List<PaymentMethodOption> availableMethods = [
    PaymentMethodOption(
      id: 'stripe_card',
      name: 'Credit or Debit Card',
      description: 'Instant deposit via Visa, Mastercard, Amex (Stripe)',
      iconCode: 'credit_card',
      supportedCurrencies: ['USD', 'EUR', 'GBP', 'CAD', 'AUD'],
    ),
    PaymentMethodOption(
      id: 'paystack',
      name: 'Paystack',
      description: 'Cards, Bank Transfers, and USSD',
      iconCode: 'account_balance',
      supportedCurrencies: ['USD', 'NGN', 'GHS', 'ZAR', 'KES'],
    ),
    PaymentMethodOption(
      id: 'flutterwave',
      name: 'Flutterwave',
      description: 'Cards, Mobile Money, and Barter',
      iconCode: 'payments',
      supportedCurrencies: ['USD', 'EUR', 'GBP', 'NGN', 'KES', 'UGX', 'TZS'],
    ),
    PaymentMethodOption(
      id: 'mobile_money',
      name: 'Mobile Money (Africa)',
      description: 'M-Pesa, MTN MoMo, Airtel Money',
      iconCode: 'phone_android',
      supportedCurrencies: ['KES', 'UGX', 'GHS', 'RWF', 'TZS', 'USD'],
    ),
    PaymentMethodOption(
      id: 'apple_pay',
      name: 'Apple Pay / Google Pay',
      description: 'One-tap secure biometrics checkout',
      iconCode: 'smartphone',
      supportedCurrencies: ['USD', 'EUR', 'GBP', 'CAD'],
    ),
  ];

  static Future<Map<String, dynamic>> initiateDeposit({
    required String userId,
    required double amount,
    required String currency,
    required String paymentMethodId,
  }) async {
    // Simulated server payment intent response
    await Future.delayed(const Duration(milliseconds: 600));
    return {
      'paymentIntentId': 'pi_${DateTime.now().millisecondsSinceEpoch}',
      'clientSecret': 'seti_secret_${DateTime.now().millisecondsSinceEpoch}',
      'status': 'requires_confirmation',
      'amount': amount,
      'currency': currency,
    };
  }

  static Future<bool> verifyPaymentServerSide({
    required String paymentIntentId,
  }) async {
    // In production, backend webhook verifies transaction signature before wallet credit
    await Future.delayed(const Duration(milliseconds: 500));
    return true;
  }
}

