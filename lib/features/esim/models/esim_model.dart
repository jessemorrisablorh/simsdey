import '../../../core/constants/telecom_constants.dart';

class ESimProduct {
  final String id;
  final String name;
  final String countryCode;
  final String countryName;
  final String region;
  final ESimCategory category;
  final int dataAllowanceMb;
  final int validityDays;
  final String networkCoverage;
  final List<String> supportedNetworks;
  final double price;
  final double providerCost;
  final String currency;
  final String provider; // 'esim_access', 'esim_go', 'telnyx'
  final bool isUnlimited;
  final String instructions;
  final bool isActive;

  const ESimProduct({
    required this.id,
    required this.name,
    required this.countryCode,
    required this.countryName,
    required this.region,
    required this.category,
    required this.dataAllowanceMb,
    required this.validityDays,
    required this.networkCoverage,
    required this.supportedNetworks,
    required this.price,
    required this.providerCost,
    this.currency = 'USD',
    this.provider = 'esim_go',
    this.isUnlimited = false,
    required this.instructions,
    this.isActive = true,
  });

  factory ESimProduct.fromMap(Map<String, dynamic> map, String docId) {
    return ESimProduct(
      id: docId,
      name: map['name'] as String? ?? 'Data Plan',
      countryCode: map['countryCode'] as String? ?? 'US',
      countryName: map['countryName'] as String? ?? 'United States',
      region: map['region'] as String? ?? 'North America',
      category: ESimCategory.values.firstWhere(
        (e) => e.name == map['category'],
        orElse: () => ESimCategory.local,
      ),
      dataAllowanceMb: (map['dataAllowanceMb'] as num?)?.toInt() ?? 1024,
      validityDays: (map['validityDays'] as num?)?.toInt() ?? 7,
      networkCoverage: map['networkCoverage'] as String? ?? '4G / 5G',
      supportedNetworks: (map['supportedNetworks'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          ['AT&T', 'T-Mobile'],
      price: (map['price'] as num?)?.toDouble() ?? 5.0,
      providerCost: (map['providerCost'] as num?)?.toDouble() ?? 2.5,
      currency: map['currency'] as String? ?? 'USD',
      provider: map['provider'] as String? ?? 'esim_go',
      isUnlimited: map['isUnlimited'] as bool? ?? false,
      instructions: map['instructions'] as String? ??
          'Scan the QR code or enter the SM-DP+ Address and Activation Code in your device eSIM settings.',
      isActive: map['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'countryCode': countryCode,
      'countryName': countryName,
      'region': region,
      'category': category.name,
      'dataAllowanceMb': dataAllowanceMb,
      'validityDays': validityDays,
      'networkCoverage': networkCoverage,
      'supportedNetworks': supportedNetworks,
      'price': price,
      'providerCost': providerCost,
      'currency': currency,
      'provider': provider,
      'isUnlimited': isUnlimited,
      'instructions': instructions,
      'isActive': isActive,
    };
  }

  ESimProduct copyWith({
    String? id,
    String? name,
    String? countryCode,
    String? countryName,
    String? region,
    ESimCategory? category,
    int? dataAllowanceMb,
    int? validityDays,
    String? networkCoverage,
    List<String>? supportedNetworks,
    double? price,
    double? providerCost,
    String? currency,
    String? provider,
    bool? isUnlimited,
    String? instructions,
    bool? isActive,
  }) {
    return ESimProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      countryCode: countryCode ?? this.countryCode,
      countryName: countryName ?? this.countryName,
      region: region ?? this.region,
      category: category ?? this.category,
      dataAllowanceMb: dataAllowanceMb ?? this.dataAllowanceMb,
      validityDays: validityDays ?? this.validityDays,
      networkCoverage: networkCoverage ?? this.networkCoverage,
      supportedNetworks: supportedNetworks ?? this.supportedNetworks,
      price: price ?? this.price,
      providerCost: providerCost ?? this.providerCost,
      currency: currency ?? this.currency,
      provider: provider ?? this.provider,
      isUnlimited: isUnlimited ?? this.isUnlimited,
      instructions: instructions ?? this.instructions,
      isActive: isActive ?? this.isActive,
    );
  }
}

class ESimOrder {
  final String id;
  final String userId;
  final String productId;
  final String planName;
  final String countryCode;
  final String countryName;
  final int dataAllowanceMb;
  final int dataUsedMb;
  final int validityDays;
  final ESimStatus status;
  final String qrCodeData;
  final String activationCode;
  final String smdpAddress;
  final String iccid;
  final String provider;
  final double purchasePrice;
  final DateTime purchasedAt;
  final DateTime expiresAt;
  final bool topUpAvailable;

  const ESimOrder({
    required this.id,
    required this.userId,
    required this.productId,
    required this.planName,
    required this.countryCode,
    required this.countryName,
    required this.dataAllowanceMb,
    this.dataUsedMb = 0,
    required this.validityDays,
    required this.status,
    required this.qrCodeData,
    required this.activationCode,
    required this.smdpAddress,
    required this.iccid,
    required this.provider,
    required this.purchasePrice,
    required this.purchasedAt,
    required this.expiresAt,
    this.topUpAvailable = true,
  });

  int get dataRemainingMb => (dataAllowanceMb - dataUsedMb).clamp(0, dataAllowanceMb);
  double get usagePercent =>
      dataAllowanceMb > 0 ? (dataUsedMb / dataAllowanceMb).clamp(0.0, 1.0) : 0.0;
  bool get isExpired => DateTime.now().isAfter(expiresAt) || status == ESimStatus.expired;

  factory ESimOrder.fromMap(Map<String, dynamic> map, String docId) {
    return ESimOrder(
      id: docId,
      userId: map['userId'] as String? ?? '',
      productId: map['productId'] as String? ?? '',
      planName: map['planName'] as String? ?? 'Data Plan',
      countryCode: map['countryCode'] as String? ?? 'US',
      countryName: map['countryName'] as String? ?? 'United States',
      dataAllowanceMb: (map['dataAllowanceMb'] as num?)?.toInt() ?? 1024,
      dataUsedMb: (map['dataUsedMb'] as num?)?.toInt() ?? 0,
      validityDays: (map['validityDays'] as num?)?.toInt() ?? 7,
      status: ESimStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => ESimStatus.readyToInstall,
      ),
      qrCodeData: map['qrCodeData'] as String? ?? '',
      activationCode: map['activationCode'] as String? ?? '',
      smdpAddress: map['smdpAddress'] as String? ?? 'LPA:1.1.apple.com',
      iccid: map['iccid'] as String? ?? '',
      provider: map['provider'] as String? ?? 'esim_go',
      purchasePrice: (map['purchasePrice'] as num?)?.toDouble() ?? 0.0,
      purchasedAt: _parseFlexibleDate(map['purchasedAt']) ?? DateTime.now(),
      expiresAt: _parseFlexibleDate(map['expiresAt']) ??
          DateTime.now().add(const Duration(days: 7)),
      topUpAvailable: map['topUpAvailable'] as bool? ?? true,
    );
  }

  static DateTime? _parseFlexibleDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    try {
      final dynamic dyn = value;
      final dt = dyn.toDate();
      if (dt is DateTime) return dt;
    } catch (_) {}
    return DateTime.tryParse(value.toString());
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'productId': productId,
      'planName': planName,
      'countryCode': countryCode,
      'countryName': countryName,
      'dataAllowanceMb': dataAllowanceMb,
      'dataUsedMb': dataUsedMb,
      'validityDays': validityDays,
      'status': status.name,
      'qrCodeData': qrCodeData,
      'activationCode': activationCode,
      'smdpAddress': smdpAddress,
      'iccid': iccid,
      'provider': provider,
      'purchasePrice': purchasePrice,
      'purchasedAt': purchasedAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'topUpAvailable': topUpAvailable,
    };
  }

  ESimOrder copyWith({
    int? dataUsedMb,
    ESimStatus? status,
    DateTime? expiresAt,
  }) {
    return ESimOrder(
      id: id,
      userId: userId,
      productId: productId,
      planName: planName,
      countryCode: countryCode,
      countryName: countryName,
      dataAllowanceMb: dataAllowanceMb,
      dataUsedMb: dataUsedMb ?? this.dataUsedMb,
      validityDays: validityDays,
      status: status ?? this.status,
      qrCodeData: qrCodeData,
      activationCode: activationCode,
      smdpAddress: smdpAddress,
      iccid: iccid,
      provider: provider,
      purchasePrice: purchasePrice,
      purchasedAt: purchasedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      topUpAvailable: topUpAvailable,
    );
  }
}

