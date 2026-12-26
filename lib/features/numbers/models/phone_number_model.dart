import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/telecom_constants.dart';

DateTime _parseNumberDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value != null) {
    final parsed = DateTime.tryParse(value.toString());
    if (parsed != null) return parsed;
  }
  return fallback ?? DateTime.now();
}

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

class TalkTextPack {
  final String id;
  final String name;
  final String subtitle;
  final double priceUsd;
  final int voiceMinutes;
  final int smsCount;
  final bool isRecommended;

  const TalkTextPack({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.priceUsd,
    required this.voiceMinutes,
    required this.smsCount,
    this.isRecommended = false,
  });

  static const starterBoost = TalkTextPack(
    id: 'pack_starter_boost',
    name: 'Starter Talk & Text Boost',
    subtitle: 'Save 19% vs PAYG • Great for US/CA/UK calls & texts',
    priceUsd: 1.99,
    voiceMinutes: 35,
    smsCount: 35,
  );

  static const powerPack = TalkTextPack(
    id: 'pack_power_boost',
    name: 'Power Talk & Text Pack',
    subtitle: 'Save 17% • Best value for frequent US/CA/UK calls & SMS',
    priceUsd: 4.99,
    voiceMinutes: 80,
    smsCount: 100,
    isRecommended: true,
  );

  static const List<TalkTextPack> catalog = [starterBoost, powerPack];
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
  final String? telnyxNumberId;
  final String? telnyxOrderId;
  final String? externalRef;
  final String? sipUsername;
  final String? forwardingNumber;
  final double purchasePrice;
  final double renewalPrice;
  final RentalBillingPeriod billingPeriod;
  final NumberStatus status;
  final bool autoRenew;
  final DateTime purchasedAt;
  final DateTime expiresAt;
  final bool callerIdVerified;
  final int includedVoiceMinutes;
  final int voiceMinutesUsed;
  final int includedSmsCount;
  final int smsUsedCount;

  const RentedNumber({
    required this.id,
    required this.userId,
    required this.phoneNumber,
    required this.countryCode,
    required this.countryName,
    required this.numberType,
    required this.capability,
    required this.provider,
    this.telnyxNumberId,
    this.telnyxOrderId,
    this.externalRef,
    this.sipUsername,
    this.forwardingNumber,
    required this.purchasePrice,
    required this.renewalPrice,
    required this.billingPeriod,
    required this.status,
    this.autoRenew = true,
    required this.purchasedAt,
    required this.expiresAt,
    this.callerIdVerified = true,
    this.includedVoiceMinutes = 0,
    this.voiceMinutesUsed = 0,
    this.includedSmsCount = 0,
    this.smsUsedCount = 0,
  });

  static ({int voiceMinutes, int smsCount}) starterQuotaForPeriod(RentalBillingPeriod period) {
    switch (period) {
      case RentalBillingPeriod.daily:
        return (voiceMinutes: 5, smsCount: 5);
      case RentalBillingPeriod.weekly:
        return (voiceMinutes: 10, smsCount: 10);
      case RentalBillingPeriod.monthly:
      case RentalBillingPeriod.quarterly:
      case RentalBillingPeriod.annual:
        return (voiceMinutes: 20, smsCount: 25);
    }
  }

  bool get supportsSms => capability.supportsSms;
  bool get supportsVoice => capability.supportsVoice;
  bool get isExpired => DateTime.now().isAfter(expiresAt) || status == NumberStatus.expired;
  bool get isActive => status == NumberStatus.active && !isExpired;
  bool get usesCallForwarding => (forwardingNumber ?? '').trim().isNotEmpty && (sipUsername ?? '').trim().isEmpty;
  int get remainingVoiceMinutes {
    final rem = includedVoiceMinutes - voiceMinutesUsed;
    return rem > 0 ? rem : 0;
  }
  int get remainingSmsCount {
    final rem = includedSmsCount - smsUsedCount;
    return rem > 0 ? rem : 0;
  }

  factory RentedNumber.fromMap(Map<String, dynamic> map, String docId) {
    final capRaw = map['capability'];
    final supportsSmsFlag = map['supportsSms'] as bool?;
    final supportsVoiceFlag = map['supportsVoice'] as bool?;
    final resolvedCap = NumberCapability.values.firstWhere(
      (e) => e.name == capRaw,
      orElse: () {
        if (supportsSmsFlag == true && supportsVoiceFlag == false) {
          return NumberCapability.smsOnly;
        }
        if (supportsSmsFlag == false && supportsVoiceFlag == true) {
          return NumberCapability.voiceOnly;
        }
        return NumberCapability.smsAndVoice;
      },
    );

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
      capability: resolvedCap,
      provider: map['provider'] as String? ?? 'telnyx',
      telnyxNumberId: map['telnyxNumberId'] as String?,
      telnyxOrderId: map['telnyxOrderId'] as String?,
      externalRef: map['externalRef'] as String?,
      sipUsername: map['sipUsername'] as String?,
      forwardingNumber: map['forwardingNumber'] as String?,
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
      purchasedAt: _parseNumberDateTime(map['purchasedAt'] ?? map['rentedAt']),
      expiresAt: _parseNumberDateTime(
        map['expiresAt'],
        fallback: DateTime.now().add(const Duration(days: 30)),
      ),
      callerIdVerified: map['callerIdVerified'] as bool? ?? true,
      includedVoiceMinutes: (map['includedVoiceMinutes'] as num?)?.toInt() ?? 0,
      voiceMinutesUsed: (map['voiceMinutesUsed'] as num?)?.toInt() ?? 0,
      includedSmsCount: (map['includedSmsCount'] as num?)?.toInt() ?? 0,
      smsUsedCount: (map['smsUsedCount'] as num?)?.toInt() ?? 0,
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
      'supportsSms': supportsSms,
      'supportsVoice': supportsVoice,
      'provider': provider,
      if (telnyxNumberId != null && telnyxNumberId!.isNotEmpty) 'telnyxNumberId': telnyxNumberId,
      if (telnyxOrderId != null && telnyxOrderId!.isNotEmpty) 'telnyxOrderId': telnyxOrderId,
      if (externalRef != null && externalRef!.isNotEmpty) 'externalRef': externalRef,
      if (sipUsername != null && sipUsername!.isNotEmpty) 'sipUsername': sipUsername,
      if (forwardingNumber != null && forwardingNumber!.isNotEmpty) 'forwardingNumber': forwardingNumber,
      'purchasePrice': purchasePrice,
      'renewalPrice': renewalPrice,
      'billingPeriod': billingPeriod.name,
      'status': status.name,
      'autoRenew': autoRenew,
      'purchasedAt': purchasedAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'callerIdVerified': callerIdVerified,
      'includedVoiceMinutes': includedVoiceMinutes,
      'voiceMinutesUsed': voiceMinutesUsed,
      'includedSmsCount': includedSmsCount,
      'smsUsedCount': smsUsedCount,
    };
  }

  RentedNumber copyWith({
    NumberStatus? status,
    bool? autoRenew,
    DateTime? expiresAt,
    String? sipUsername,
    String? forwardingNumber,
    String? telnyxNumberId,
    int? includedVoiceMinutes,
    int? voiceMinutesUsed,
    int? includedSmsCount,
    int? smsUsedCount,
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
      telnyxNumberId: telnyxNumberId ?? this.telnyxNumberId,
      telnyxOrderId: telnyxOrderId,
      externalRef: externalRef,
      sipUsername: sipUsername ?? this.sipUsername,
      forwardingNumber: forwardingNumber ?? this.forwardingNumber,
      purchasePrice: purchasePrice,
      renewalPrice: renewalPrice,
      billingPeriod: billingPeriod,
      status: status ?? this.status,
      autoRenew: autoRenew ?? this.autoRenew,
      purchasedAt: purchasedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      callerIdVerified: callerIdVerified,
      includedVoiceMinutes: includedVoiceMinutes ?? this.includedVoiceMinutes,
      voiceMinutesUsed: voiceMinutesUsed ?? this.voiceMinutesUsed,
      includedSmsCount: includedSmsCount ?? this.includedSmsCount,
      smsUsedCount: smsUsedCount ?? this.smsUsedCount,
    );
  }
}

