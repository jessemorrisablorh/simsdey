class ReferralEntry {
  final String refereeUserId;
  final String refereeName;
  final String refereeEmail;
  final DateTime joinedAt;
  final bool hasPurchased;
  final double rewardEarnedUsd;

  const ReferralEntry({
    required this.refereeUserId,
    required this.refereeName,
    required this.refereeEmail,
    required this.joinedAt,
    required this.hasPurchased,
    required this.rewardEarnedUsd,
  });

  factory ReferralEntry.fromMap(Map<String, dynamic> map) {
    return ReferralEntry(
      refereeUserId: map['refereeUserId'] as String? ?? '',
      refereeName: map['refereeName'] as String? ?? 'Invited Friend',
      refereeEmail: map['refereeEmail'] as String? ?? '',
      joinedAt: map['joinedAt'] != null
          ? DateTime.tryParse(map['joinedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      hasPurchased: map['hasPurchased'] as bool? ?? false,
      rewardEarnedUsd: (map['rewardEarnedUsd'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'refereeUserId': refereeUserId,
      'refereeName': refereeName,
      'refereeEmail': refereeEmail,
      'joinedAt': joinedAt.toIso8601String(),
      'hasPurchased': hasPurchased,
      'rewardEarnedUsd': rewardEarnedUsd,
    };
  }
}

class ReferralModel {
  final String userId;
  final String referralCode;
  final int totalInvited;
  final int totalConverted;
  final double totalEarnedUsd;
  final double pendingRewardsUsd;
  final double rewardPerReferralUsd; // $3.00
  final bool isAffiliate;
  final double affiliateCommissionRate; // 10% = 0.10
  final List<ReferralEntry> referrals;

  const ReferralModel({
    required this.userId,
    required this.referralCode,
    this.totalInvited = 0,
    this.totalConverted = 0,
    this.totalEarnedUsd = 0.0,
    this.pendingRewardsUsd = 0.0,
    this.rewardPerReferralUsd = 3.0,
    this.isAffiliate = false,
    this.affiliateCommissionRate = 0.10,
    this.referrals = const [],
  });

  factory ReferralModel.fromMap(Map<String, dynamic> map, String docId) {
    final rawList = map['referrals'] as List<dynamic>? ?? [];
    return ReferralModel(
      userId: docId,
      referralCode: map['referralCode'] as String? ?? 'SIMSDEY',
      totalInvited: (map['totalInvited'] as num?)?.toInt() ?? 0,
      totalConverted: (map['totalConverted'] as num?)?.toInt() ?? 0,
      totalEarnedUsd: (map['totalEarnedUsd'] as num?)?.toDouble() ?? 0.0,
      pendingRewardsUsd: (map['pendingRewardsUsd'] as num?)?.toDouble() ?? 0.0,
      rewardPerReferralUsd: (map['rewardPerReferralUsd'] as num?)?.toDouble() ?? 3.0,
      isAffiliate: map['isAffiliate'] as bool? ?? false,
      affiliateCommissionRate: (map['affiliateCommissionRate'] as num?)?.toDouble() ?? 0.10,
      referrals: rawList
          .map((item) => ReferralEntry.fromMap(item as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'referralCode': referralCode,
      'totalInvited': totalInvited,
      'totalConverted': totalConverted,
      'totalEarnedUsd': totalEarnedUsd,
      'pendingRewardsUsd': pendingRewardsUsd,
      'rewardPerReferralUsd': rewardPerReferralUsd,
      'isAffiliate': isAffiliate,
      'affiliateCommissionRate': affiliateCommissionRate,
      'referrals': referrals.map((r) => r.toMap()).toList(),
    };
  }
}
