class CurrencyModel {
  final String code;
  final String name;
  final String symbol;
  final double usdRate; // 1 USD = usdRate * local currency
  final String flag;
  final int decimalPlaces;
  final bool symbolOnLeft;

  const CurrencyModel({
    required this.code,
    required this.name,
    required this.symbol,
    required this.usdRate,
    required this.flag,
    this.decimalPlaces = 2,
    this.symbolOnLeft = true,
  });

  bool get isUsd => code.toUpperCase() == 'USD';

  /// Convert amount from USD to this local currency
  double fromUsd(num amountUsd) {
    return (amountUsd.toDouble() * usdRate);
  }

  /// Convert amount from this local currency back to USD
  double toUsd(num localAmount) {
    if (usdRate == 0) return 0.0;
    return (localAmount.toDouble() / usdRate);
  }

  /// Format an amount into this currency string e.g. "GH₵ 77.50" or "$25.00"
  String format(num amount, {bool isUsd = false}) {
    final value = isUsd ? fromUsd(amount) : amount.toDouble();
    final formattedValue = value.toStringAsFixed(decimalPlaces).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]},',
        );

    if (symbolOnLeft) {
      // Add a trailing space if symbol has letters (e.g. "GH₵ ", "KSh ")
      final separator = (symbol.contains(RegExp(r'[A-Za-z]')) && !symbol.endsWith(' '))
          ? ' '
          : '';
      return '$symbol$separator$formattedValue';
    } else {
      return '$formattedValue $symbol';
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CurrencyModel && runtimeType == other.runtimeType && code == other.code;

  @override
  int get hashCode => code.hashCode;
}

