import '../../../core/constants/telecom_constants.dart';

class AvailablePhoneNumber {
  final String id;
  final String phoneNumber;
  final String countryCode;
  final String countryName;
  final NumberType numberType;
  final NumberCapability capability;
  final String provider;
  final double monthlyPrice;
  final double weeklyPrice;
  final double dailyPrice;
  final double providerMonthlyCost;
  final String currency;
  final bool requiresIdentityVerification;

  const AvailablePhoneNumber({
    required this.id,
    required this.phoneNumber,
    required this.countryCode,
    required this.countryName,
    required this.numberType,
    required this.capability,
    required this.provider,
    required this.monthlyPrice,
    required this.weeklyPrice,
    required this.dailyPrice,
    required this.providerMonthlyCost,
    this.currency = 'USD',
    this.requiresIdentityVerification = false,
  });

  bool get supportsSms => capability.supportsSms;
  bool get supportsVoice => capability.supportsVoice;

  factory AvailablePhoneNumber.fromMap(Map<String, dynamic> map, String docId) {
    return AvailablePhoneNumber(
      id: docId,
      phoneNumber: map['phoneNumber'] as String? ?? '',
      countryCode: map['countryCode'] as String? ?? 'US',
      countryName: map['countryName'] as String? ?? 'United States',
      numberType: NumberType.values.firstWhere(
        (e) => e.name == map['numberType'],
        orElse: () => NumberType.mobile,
      ),
      capability: NumberCapability.values.firstWhere(
        (e) => e.name == map['capability'],
        orElse: () => NumberCapability.smsAndVoice,
      ),
      provider: map['provider'] as String? ?? 'telnyx',
      monthlyPrice: (map['monthlyPrice'] as num?)?.toDouble() ?? 5.0,
      weeklyPrice: (map['weeklyPrice'] as num?)?.toDouble() ?? 2.0,
      dailyPrice: (map['dailyPrice'] as num?)?.toDouble() ?? 0.50,
      providerMonthlyCost: (map['providerMonthlyCost'] as num?)?.toDouble() ?? 2.0,
      currency: map['currency'] as String? ?? 'USD',
      requiresIdentityVerification: map['requiresIdentityVerification'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'phoneNumber': phoneNumber,
      'countryCode': countryCode,
      'countryName': countryName,
      'numberType': numberType.name,
      'capability': capability.name,
      'provider': provider,
      'monthlyPrice': monthlyPrice,
      'weeklyPrice': weeklyPrice,
      'dailyPrice': dailyPrice,
      'providerMonthlyCost': providerMonthlyCost,
      'currency': currency,
      'requiresIdentityVerification': requiresIdentityVerification,
    };
  }
}

class RentedNumber {
  final String id;
  final String userId;
  final String phoneNumber;
  final String countryCode;
  final String countryName;
  final NumberType numberType;
  final NumberCapability capability;
  final String provider;
  final double purchasePrice;
  final double renewalPrice;
  final RentalBillingPeriod billingPeriod;
  final NumberStatus status;
  final bool autoRenew;
  final DateTime purchasedAt;
  final DateTime expiresAt;
  final bool callerIdVerified;

  const RentedNumber({
    required this.id,
    required this.userId,
    required this.phoneNumber,
    required this.countryCode,
    required this.countryName,
    required this.numberType,
    required this.capability,
    required this.provider,
    required this.purchasePrice,
    required this.renewalPrice,
    required this.billingPeriod,
    required this.status,
    this.autoRenew = true,
    required this.purchasedAt,
    required this.expiresAt,
    this.callerIdVerified = true,
  });

  bool get supportsSms => capability.supportsSms;
  bool get supportsVoice => capability.supportsVoice;
  bool get isExpired => DateTime.now().isAfter(expiresAt) || status == NumberStatus.expired;
  bool get isActive => status == NumberStatus.active && !isExpired;

  factory RentedNumber.fromMap(Map<String, dynamic> map, String docId) {
    return RentedNumber(
      id: docId,
      userId: map['userId'] as String? ?? '',
      phoneNumber: map['phoneNumber'] as String? ?? '',
      countryCode: map['countryCode'] as String? ?? 'US',
      countryName: map['countryName'] as String? ?? 'United States',
      numberType: NumberType.values.firstWhere(
        (e) => e.name == map['numberType'],
        orElse: () => NumberType.mobile,
      ),
      capability: NumberCapability.values.firstWhere(
        (e) => e.name == map['capability'],
        orElse: () => NumberCapability.smsAndVoice,
      ),
      provider: map['provider'] as String? ?? 'telnyx',
      purchasePrice: (map['purchasePrice'] as num?)?.toDouble() ?? 5.0,
      renewalPrice: (map['renewalPrice'] as num?)?.toDouble() ?? 5.0,
      billingPeriod: RentalBillingPeriod.values.firstWhere(
        (e) => e.name == map['billingPeriod'],
        orElse: () => RentalBillingPeriod.monthly,
      ),
      status: NumberStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => NumberStatus.active,
      ),
      autoRenew: map['autoRenew'] as bool? ?? true,
      purchasedAt: map['purchasedAt'] != null
          ? DateTime.tryParse(map['purchasedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      expiresAt: map['expiresAt'] != null
          ? DateTime.tryParse(map['expiresAt'].toString()) ??
              DateTime.now().add(const Duration(days: 30))
          : DateTime.now().add(const Duration(days: 30)),
      callerIdVerified: map['callerIdVerified'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'phoneNumber': phoneNumber,
      'countryCode': countryCode,
      'countryName': countryName,
      'numberType': numberType.name,
      'capability': capability.name,
      'provider': provider,
      'purchasePrice': purchasePrice,
      'renewalPrice': renewalPrice,
      'billingPeriod': billingPeriod.name,
      'status': status.name,
      'autoRenew': autoRenew,
      'purchasedAt': purchasedAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'callerIdVerified': callerIdVerified,
    };
  }

  RentedNumber copyWith({
    NumberStatus? status,
    bool? autoRenew,
    DateTime? expiresAt,
  }) {
    return RentedNumber(
      id: id,
      userId: userId,
      phoneNumber: phoneNumber,
      countryCode: countryCode,
      countryName: countryName,
      numberType: numberType,
      capability: capability,
      provider: provider,
      purchasePrice: purchasePrice,
      renewalPrice: renewalPrice,
      billingPeriod: billingPeriod,
      status: status ?? this.status,
      autoRenew: autoRenew ?? this.autoRenew,
      purchasedAt: purchasedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      callerIdVerified: callerIdVerified,
    );
  }
}

