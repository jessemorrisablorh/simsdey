class PricingRule {
  final String id;
  final String serviceType; // 'esim', 'number', 'sms', 'call'
  final String countryCode;
  final String description;
  final double providerCost;
  final double markupPercentage;
  final double fixedMarkup;
  final double finalPrice;
  final DateTime updatedAt;

  const PricingRule({
    required this.id,
    required this.serviceType,
    required this.countryCode,
    required this.description,
    required this.providerCost,
    required this.markupPercentage,
    required this.fixedMarkup,
    required this.finalPrice,
    required this.updatedAt,
  });

  /// Computes final selling price from provider cost, markup %, and fixed markup
  static double computePrice(double cost, double markupPct, double fixed) {
    final markedUp = cost * (1.0 + (markupPct / 100.0)) + fixed;
    return (markedUp * 100).roundToDouble() / 100.0;
  }

  factory PricingRule.fromMap(Map<String, dynamic> map, String docId) {
    return PricingRule(
      id: docId,
      serviceType: map['serviceType'] as String? ?? 'esim',
      countryCode: map['countryCode'] as String? ?? 'GLOBAL',
      description: map['description'] as String? ?? '',
      providerCost: (map['providerCost'] as num?)?.toDouble() ?? 1.0,
      markupPercentage: (map['markupPercentage'] as num?)?.toDouble() ?? 20.0,
      fixedMarkup: (map['fixedMarkup'] as num?)?.toDouble() ?? 1.0,
      finalPrice: (map['finalPrice'] as num?)?.toDouble() ?? 2.2,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'serviceType': serviceType,
      'countryCode': countryCode,
      'description': description,
      'providerCost': providerCost,
      'markupPercentage': markupPercentage,
      'fixedMarkup': fixedMarkup,
      'finalPrice': finalPrice,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  PricingRule copyWith({
    double? providerCost,
    double? markupPercentage,
    double? fixedMarkup,
  }) {
    final cost = providerCost ?? this.providerCost;
    final pct = markupPercentage ?? this.markupPercentage;
    final fixed = fixedMarkup ?? this.fixedMarkup;
    return PricingRule(
      id: id,
      serviceType: serviceType,
      countryCode: countryCode,
      description: description,
      providerCost: cost,
      markupPercentage: pct,
      fixedMarkup: fixed,
      finalPrice: computePrice(cost, pct, fixed),
      updatedAt: DateTime.now(),
    );
  }
}

