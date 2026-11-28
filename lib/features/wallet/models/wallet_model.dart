class WalletModel {
  final String id;
  final String userId;
  final double balance;
  final String currency;
  final bool isFrozen;
  final DateTime lastUpdatedAt;

  const WalletModel({
    required this.id,
    required this.userId,
    required this.balance,
    this.currency = 'USD',
    this.isFrozen = false,
    required this.lastUpdatedAt,
  });

  factory WalletModel.fromMap(Map<String, dynamic> map, String docId) {
    return WalletModel(
      id: docId,
      userId: map['userId'] as String? ?? '',
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'USD',
      isFrozen: map['isFrozen'] as bool? ?? false,
      lastUpdatedAt: map['lastUpdatedAt'] != null
          ? DateTime.tryParse(map['lastUpdatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'balance': balance,
      'currency': currency,
      'isFrozen': isFrozen,
      'lastUpdatedAt': lastUpdatedAt.toIso8601String(),
    };
  }

  WalletModel copyWith({
    double? balance,
    String? currency,
    bool? isFrozen,
    DateTime? lastUpdatedAt,
  }) {
    return WalletModel(
      id: id,
      userId: userId,
      balance: balance ?? this.balance,
      currency: currency ?? this.currency,
      isFrozen: isFrozen ?? this.isFrozen,
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }
}

