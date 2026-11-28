class FraudService {
  // Velocity limits
  static const int maxSmsPerMinute = 15;
  static const int maxNumberPurchasesPerHour = 3;
  static const int maxFailedPaymentsDaily = 3;

  static final Map<String, List<DateTime>> _smsTimestamps = {};
  static final Map<String, List<DateTime>> _numberPurchaseTimestamps = {};
  static final Map<String, int> _failedPaymentCounts = {};

  /// Checks if sending an SMS exceeds user velocity limits
  static bool checkSmsVelocityAllowed(String userId) {
    final now = DateTime.now();
    final oneMinuteAgo = now.subtract(const Duration(minutes: 1));

    final timestamps = _smsTimestamps.putIfAbsent(userId, () => []);
    timestamps.removeWhere((t) => t.isBefore(oneMinuteAgo));

    if (timestamps.length >= maxSmsPerMinute) {
      return false; // Exceeded velocity limit
    }

    timestamps.add(now);
    return true;
  }

  /// Checks if user is permitted to purchase a number
  static bool checkNumberPurchaseAllowed(String userId) {
    final now = DateTime.now();
    final oneHourAgo = now.subtract(const Duration(hours: 1));

    final timestamps = _numberPurchaseTimestamps.putIfAbsent(userId, () => []);
    timestamps.removeWhere((t) => t.isBefore(oneHourAgo));

    if (timestamps.length >= maxNumberPurchasesPerHour) {
      return false;
    }

    timestamps.add(now);
    return true;
  }

  /// Records failed payment
  static void recordFailedPayment(String userId) {
    _failedPaymentCounts[userId] = (_failedPaymentCounts[userId] ?? 0) + 1;
  }

  /// Checks if account should be locked from payments
  static bool isPaymentBlocked(String userId) {
    return (_failedPaymentCounts[userId] ?? 0) >= maxFailedPaymentsDaily;
  }

  /// Clears failed payments counter on successful transaction
  static void recordSuccessfulPayment(String userId) {
    _failedPaymentCounts[userId] = 0;
  }
}

