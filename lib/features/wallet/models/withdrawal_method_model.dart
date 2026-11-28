import 'dart:convert';

enum WithdrawalMethodType {
  mobileMoney,
  bankAccount;

  String get displayName {
    switch (this) {
      case WithdrawalMethodType.mobileMoney:
        return 'Mobile Money';
      case WithdrawalMethodType.bankAccount:
        return 'Bank Account';
    }
  }
}

class WithdrawalMethodModel {
  final String id;
  final String userId;
  final WithdrawalMethodType type;
  final String accountName;
  final String accountNumber; // Phone number for MoMo, bank account number for Bank
  final String? networkName; // MTN, Telecel, AT Money, M-Pesa
  final String? bankName; // GCB Bank, Ecobank, Stanbic Bank, etc.
  final bool isDefault;
  final DateTime createdAt;

  const WithdrawalMethodModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.accountName,
    required this.accountNumber,
    this.networkName,
    this.bankName,
    this.isDefault = false,
    required this.createdAt,
  });

  bool get isMobileMoney => type == WithdrawalMethodType.mobileMoney;
  bool get isBankAccount => type == WithdrawalMethodType.bankAccount;

  String get displayInstitution {
    if (isMobileMoney) {
      return networkName ?? 'Mobile Money';
    } else {
      return bankName ?? 'Bank Transfer';
    }
  }

  String get displayTitle => '$displayInstitution • $accountNumber';

  String get displaySubtitle => accountName;

  WithdrawalMethodModel copyWith({
    String? id,
    String? userId,
    WithdrawalMethodType? type,
    String? accountName,
    String? accountNumber,
    String? networkName,
    String? bankName,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return WithdrawalMethodModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      accountName: accountName ?? this.accountName,
      accountNumber: accountNumber ?? this.accountNumber,
      networkName: networkName ?? this.networkName,
      bankName: bankName ?? this.bankName,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'type': type.name,
      'accountName': accountName,
      'accountNumber': accountNumber,
      'networkName': networkName,
      'bankName': bankName,
      'isDefault': isDefault,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory WithdrawalMethodModel.fromMap(Map<String, dynamic> map) {
    return WithdrawalMethodModel(
      id: map['id'] as String? ?? 'wm_${DateTime.now().millisecondsSinceEpoch}',
      userId: map['userId'] as String? ?? '',
      type: (map['type'] as String?) == 'bankAccount'
          ? WithdrawalMethodType.bankAccount
          : WithdrawalMethodType.mobileMoney,
      accountName: map['accountName'] as String? ?? '',
      accountNumber: map['accountNumber'] as String? ?? '',
      networkName: map['networkName'] as String?,
      bankName: map['bankName'] as String?,
      isDefault: map['isDefault'] as bool? ?? false,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory WithdrawalMethodModel.fromJson(String source) =>
      WithdrawalMethodModel.fromMap(jsonDecode(source) as Map<String, dynamic>);
}

/// Helper to determine if a user's registration country is eligible for phone number (Mobile Money) withdrawals.
/// By default, Ghana (GH) is enabled, and additional countries can be configured in the Admin Dashboard.
bool isPhoneWithdrawalAllowed(String? userCountry, [List<String>? allowedCountries]) {
  if (userCountry == null || userCountry.trim().isEmpty) return false;
  final code = userCountry.trim().toUpperCase();
  final allowed = allowedCountries ?? const ['GH'];
  for (final raw in allowed) {
    final a = raw.trim().toUpperCase();
    if (code == a) return true;
    if (a == 'GH' && (code == 'GHANA' || code == 'GH' || code == 'GHA')) return true;
    if (a == 'NG' && (code == 'NIGERIA' || code == 'NG' || code == 'NGA')) return true;
    if (a == 'KE' && (code == 'KENYA' || code == 'KE' || code == 'KEN')) return true;
    if (a == 'ZA' && (code == 'SOUTH AFRICA' || code == 'ZA' || code == 'ZAF')) return true;
    if (a == 'UG' && (code == 'UGANDA' || code == 'UG' || code == 'UGA')) return true;
  }
  return false;
}

