import 'package:flutter/material.dart';
import '../../../shared/widgets/service_app_icon.dart';

enum SmsActivationStatus {
  waitingForSms,
  completed,
  cancelled,
  refunded,
  expired;

  String get displayName {
    switch (this) {
      case SmsActivationStatus.waitingForSms:
        return 'Waiting for SMS';
      case SmsActivationStatus.completed:
        return 'Code Received';
      case SmsActivationStatus.cancelled:
        return 'Cancelled';
      case SmsActivationStatus.refunded:
        return 'Refunded';
      case SmsActivationStatus.expired:
        return 'Expired';
    }
  }

  bool get isWaiting => this == SmsActivationStatus.waitingForSms;
  bool get isCompleted => this == SmsActivationStatus.completed;
  bool get isFinal => this != SmsActivationStatus.waitingForSms;
}

class SmsServiceOption {
  final String id;
  final String name;
  final String category;
  final IconData icon;
  final double successRate;
  final double basePriceUsd;
  final int popularityRank;

  final String? iconAsset;

  const SmsServiceOption({
    required this.id,
    required this.name,
    required this.category,
    required this.icon,
    this.successRate = 0.98,
    required this.basePriceUsd,
    required this.popularityRank,
    this.iconAsset,
  });

  String get assetPath => iconAsset ?? ServiceAppIcon.getAssetPath(id);

  static const List<SmsServiceOption> defaultServices = [
    SmsServiceOption(
      id: 'whatsapp',
      name: 'WhatsApp',
      category: 'Messaging',
      icon: Icons.chat_rounded,
      successRate: 0.99,
      basePriceUsd: 0.45,
      popularityRank: 1,
    ),
    SmsServiceOption(
      id: 'telegram',
      name: 'Telegram',
      category: 'Messaging',
      icon: Icons.send_rounded,
      successRate: 0.98,
      basePriceUsd: 0.40,
      popularityRank: 2,
    ),
    SmsServiceOption(
      id: 'openai',
      name: 'OpenAI / ChatGPT',
      category: 'AI & Tools',
      icon: Icons.smart_toy_rounded,
      successRate: 0.98,
      basePriceUsd: 0.50,
      popularityRank: 3,
    ),
    SmsServiceOption(
      id: 'google',
      name: 'Google / Gmail / YouTube',
      category: 'Tech & Services',
      icon: Icons.mail_outline_rounded,
      successRate: 0.97,
      basePriceUsd: 0.55,
      popularityRank: 4,
    ),
    SmsServiceOption(
      id: 'instagram',
      name: 'Instagram',
      category: 'Social',
      icon: Icons.camera_alt_outlined,
      successRate: 0.98,
      basePriceUsd: 0.35,
      popularityRank: 5,
    ),
    SmsServiceOption(
      id: 'twitter',
      name: 'X (Twitter)',
      category: 'Social',
      icon: Icons.tag_rounded,
      successRate: 0.96,
      basePriceUsd: 0.40,
      popularityRank: 6,
    ),
    SmsServiceOption(
      id: 'tiktok',
      name: 'TikTok',
      category: 'Social',
      icon: Icons.video_collection_outlined,
      successRate: 0.97,
      basePriceUsd: 0.38,
      popularityRank: 7,
    ),
    SmsServiceOption(
      id: 'discord',
      name: 'Discord',
      category: 'Social & Gaming',
      icon: Icons.headset_mic_outlined,
      successRate: 0.99,
      basePriceUsd: 0.35,
      popularityRank: 8,
    ),
    SmsServiceOption(
      id: 'apple',
      name: 'Apple ID / iCloud',
      category: 'Tech & Services',
      icon: Icons.apple_rounded,
      successRate: 0.95,
      basePriceUsd: 0.65,
      popularityRank: 9,
    ),
    SmsServiceOption(
      id: 'netflix',
      name: 'Netflix',
      category: 'Entertainment',
      icon: Icons.movie_outlined,
      successRate: 0.96,
      basePriceUsd: 0.50,
      popularityRank: 10,
    ),
    SmsServiceOption(
      id: 'uber',
      name: 'Uber / Uber Eats',
      category: 'Travel & Food',
      icon: Icons.directions_car_outlined,
      successRate: 0.98,
      basePriceUsd: 0.45,
      popularityRank: 11,
    ),
    SmsServiceOption(
      id: 'tinder',
      name: 'Tinder',
      category: 'Social',
      icon: Icons.favorite_border_rounded,
      successRate: 0.97,
      basePriceUsd: 0.55,
      popularityRank: 12,
    ),
    SmsServiceOption(
      id: 'steam',
      name: 'Steam Gaming',
      category: 'Social & Gaming',
      icon: Icons.sports_esports_outlined,
      successRate: 0.99,
      basePriceUsd: 0.35,
      popularityRank: 13,
    ),
    SmsServiceOption(
      id: 'microsoft',
      name: 'Microsoft / Outlook',
      category: 'Tech & Services',
      icon: Icons.computer_rounded,
      successRate: 0.98,
      basePriceUsd: 0.45,
      popularityRank: 14,
    ),
    SmsServiceOption(
      id: 'paypal',
      name: 'PayPal',
      category: 'Finance',
      icon: Icons.account_balance_wallet_outlined,
      successRate: 0.94,
      basePriceUsd: 0.85,
      popularityRank: 15,
    ),
    SmsServiceOption(
      id: 'amazon',
      name: 'Amazon',
      category: 'Shopping',
      icon: Icons.shopping_bag_outlined,
      successRate: 0.96,
      basePriceUsd: 0.45,
      popularityRank: 16,
    ),
    SmsServiceOption(
      id: 'facebook',
      name: 'Facebook / Meta',
      category: 'Social',
      icon: Icons.public_rounded,
      successRate: 0.98,
      basePriceUsd: 0.40,
      popularityRank: 17,
    ),
    SmsServiceOption(
      id: 'snapchat',
      name: 'Snapchat',
      category: 'Social',
      icon: Icons.camera_rounded,
      successRate: 0.97,
      basePriceUsd: 0.45,
      popularityRank: 18,
    ),
    SmsServiceOption(
      id: 'linkedin',
      name: 'LinkedIn',
      category: 'Tech & Services',
      icon: Icons.work_outline_rounded,
      successRate: 0.96,
      basePriceUsd: 0.50,
      popularityRank: 19,
    ),
    SmsServiceOption(
      id: 'spotify',
      name: 'Spotify',
      category: 'Entertainment',
      icon: Icons.music_note_rounded,
      successRate: 0.98,
      basePriceUsd: 0.40,
      popularityRank: 20,
    ),
    SmsServiceOption(
      id: 'reddit',
      name: 'Reddit',
      category: 'Social',
      icon: Icons.forum_outlined,
      successRate: 0.97,
      basePriceUsd: 0.35,
      popularityRank: 21,
    ),
    SmsServiceOption(
      id: 'any_other',
      name: 'Any Other Online Service',
      category: 'General',
      icon: Icons.phonelink_setup_rounded,
      successRate: 0.97,
      basePriceUsd: 0.40,
      popularityRank: 22,
    ),
  ];
}

class SmsActivationPrice {
  final String serviceId;
  final String serviceName;
  final String countryCode;
  final String countryName;
  final String supplierId;
  final double supplierCost; // wholesale price from supplier
  final double retailPriceUsd; // platform admin selling price
  final double retailPriceGhs; // converted to Ghanaian Cedis
  final int stockCount;
  final double successRate;
  final bool purchasable;

  const SmsActivationPrice({
    required this.serviceId,
    required this.serviceName,
    required this.countryCode,
    required this.countryName,
    required this.supplierId,
    required this.supplierCost,
    required this.retailPriceUsd,
    required this.retailPriceGhs,
    required this.stockCount,
    this.successRate = 0.98,
    this.purchasable = true,
  });
}

class SmsActivationOrder {
  final String id;
  final String userId;
  final String serviceId;
  final String serviceName;
  final String countryCode;
  final String countryName;
  final String phoneNumber;
  final String supplierId;
  final String supplierOrderId;
  final String? smsCode;
  final String? fullSmsText;
  final SmsActivationStatus status;
  final double priceUsd;
  final double priceGhs;
  final double supplierCost;
  final DateTime createdAt;
  final DateTime expiresAt;
  final DateTime? completedAt;
  final DateTime? refundedAt;
  final String paymentMethod;
  final String? paystackReference;

  const SmsActivationOrder({
    required this.id,
    required this.userId,
    required this.serviceId,
    required this.serviceName,
    required this.countryCode,
    required this.countryName,
    required this.phoneNumber,
    required this.supplierId,
    required this.supplierOrderId,
    this.smsCode,
    this.fullSmsText,
    required this.status,
    required this.priceUsd,
    required this.priceGhs,
    required this.supplierCost,
    required this.createdAt,
    required this.expiresAt,
    this.completedAt,
    this.refundedAt,
    this.paymentMethod = 'wallet',
    this.paystackReference,
  });

  bool get hasCode => smsCode != null && smsCode!.isNotEmpty;
  bool get isWaiting => status == SmsActivationStatus.waitingForSms;
  bool get isCompleted => status == SmsActivationStatus.completed;
  bool get isCancelled => status == SmsActivationStatus.cancelled;
  bool get isRefunded => status == SmsActivationStatus.refunded || refundedAt != null;
  bool get isExpired => status == SmsActivationStatus.expired || (isWaiting && DateTime.now().isAfter(expiresAt));

  int get remainingSeconds {
    if (!isWaiting) return 0;
    final diff = expiresAt.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff : 0;
  }

  String get remainingFormatted {
    final s = remainingSeconds;
    final m = s ~/ 60;
    final rem = s % 60;
    return '${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  SmsActivationOrder copyWith({
    String? smsCode,
    String? fullSmsText,
    SmsActivationStatus? status,
    DateTime? completedAt,
    DateTime? refundedAt,
  }) {
    return SmsActivationOrder(
      id: id,
      userId: userId,
      serviceId: serviceId,
      serviceName: serviceName,
      countryCode: countryCode,
      countryName: countryName,
      phoneNumber: phoneNumber,
      supplierId: supplierId,
      supplierOrderId: supplierOrderId,
      smsCode: smsCode ?? this.smsCode,
      fullSmsText: fullSmsText ?? this.fullSmsText,
      status: status ?? this.status,
      priceUsd: priceUsd,
      priceGhs: priceGhs,
      supplierCost: supplierCost,
      createdAt: createdAt,
      expiresAt: expiresAt,
      completedAt: completedAt ?? this.completedAt,
      refundedAt: refundedAt ?? this.refundedAt,
      paymentMethod: paymentMethod,
      paystackReference: paystackReference,
    );
  }

  factory SmsActivationOrder.fromMap(Map<String, dynamic> map, String docId) {
    return SmsActivationOrder(
      id: docId,
      userId: map['userId'] as String? ?? '',
      serviceId: map['serviceId'] as String? ?? 'whatsapp',
      serviceName: map['serviceName'] as String? ?? 'WhatsApp',
      countryCode: map['countryCode'] as String? ?? 'US',
      countryName: map['countryName'] as String? ?? 'United States',
      phoneNumber: map['phoneNumber'] as String? ?? '',
      supplierId: map['supplierId'] as String? ?? 'herosms',
      supplierOrderId: map['supplierOrderId'] as String? ?? '',
      smsCode: map['smsCode'] as String?,
      fullSmsText: map['fullSmsText'] as String?,
      status: SmsActivationStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => SmsActivationStatus.waitingForSms,
      ),
      priceUsd: (map['priceUsd'] as num?)?.toDouble() ?? 0.50,
      priceGhs: (map['priceGhs'] as num?)?.toDouble() ?? 7.75,
      supplierCost: (map['supplierCost'] as num?)?.toDouble() ?? 0.20,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      expiresAt: map['expiresAt'] != null
          ? DateTime.tryParse(map['expiresAt'].toString()) ?? DateTime.now().add(const Duration(minutes: 15))
          : DateTime.now().add(const Duration(minutes: 15)),
      completedAt: map['completedAt'] != null ? DateTime.tryParse(map['completedAt'].toString()) : null,
      refundedAt: map['refundedAt'] != null ? DateTime.tryParse(map['refundedAt'].toString()) : null,
      paymentMethod: map['paymentMethod'] as String? ?? 'wallet',
      paystackReference: map['paystackReference'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'serviceId': serviceId,
      'serviceName': serviceName,
      'countryCode': countryCode,
      'countryName': countryName,
      'phoneNumber': phoneNumber,
      'supplierId': supplierId,
      'supplierOrderId': supplierOrderId,
      'smsCode': smsCode,
      'fullSmsText': fullSmsText,
      'status': status.name,
      'priceUsd': priceUsd,
      'priceGhs': priceGhs,
      'supplierCost': supplierCost,
      'createdAt': createdAt.toIso8601String(),
      'expiresAt': expiresAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'refundedAt': refundedAt?.toIso8601String(),
      'paymentMethod': paymentMethod,
      'paystackReference': paystackReference,
    };
  }
}
