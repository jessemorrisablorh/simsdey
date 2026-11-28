import 'package:intl/intl.dart';
import '../services/currency_service.dart';

class Formatters {
  static final NumberFormat _currencyFormat = NumberFormat.currency(
    symbol: '\$',
    decimalDigits: 2,
  );

  static final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('MMM dd, yyyy HH:mm');
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  /// Formats amount into currency string.
  /// When [currencyCode] is provided, it converts from USD base to user currency e.g. "GH₵ 77.50", "₦7,400.00"
  static String formatCurrency(
    num amount, {
    String? currencyCode,
    String symbol = '\$',
    bool isUsd = true,
  }) {
    if (currencyCode != null && currencyCode.isNotEmpty) {
      final currency = CurrencyService.getCurrency(currencyCode);
      return currency.format(amount, isUsd: isUsd);
    }
    if (symbol == '\$') {
      return _currencyFormat.format(amount);
    }
    return NumberFormat.currency(symbol: symbol, decimalDigits: 2).format(amount);
  }

  /// Formats USD amount into converted display currency e.g. "GH₵ 77.50"
  static String formatConverted(num amountUsd, String currencyCode) {
    return CurrencyService.formatUsd(amountUsd, currencyCode);
  }

  /// Formats amount into Ghanaian Cedis (GH₵) currency string e.g. "GH₵ 77.50"
  static String formatGhs(num amount) {
    return NumberFormat.currency(symbol: 'GH₵ ', decimalDigits: 2).format(amount);
  }

  /// Formats MB or GB data sizes e.g. "1 GB" or "500 MB"
  static String formatDataAllowance(int megabytes) {
    if (megabytes >= 1024) {
      final gb = megabytes / 1024;
      return '${gb.toStringAsFixed(gb.truncateToDouble() == gb ? 0 : 1)} GB';
    }
    return '$megabytes MB';
  }

  /// Formats phone number into international readable representation
  static String formatPhoneNumber(String phone) {
    if (phone.isEmpty) return phone;
    // Basic clean formatting
    return phone;
  }

  /// Formats date
  static String formatDate(DateTime date) => _dateFormat.format(date);

  /// Formats date with time
  static String formatDateTime(DateTime date) => _dateTimeFormat.format(date);

  /// Formats time
  static String formatTime(DateTime date) => _timeFormat.format(date);

  /// Formats call duration seconds to "mm:ss" or "hh:mm:ss"
  static String formatDuration(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

