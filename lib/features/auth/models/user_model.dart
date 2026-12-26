import '../../../core/constants/telecom_constants.dart';
import '../../../core/services/currency_service.dart';

class UserModel {
  final String id;
  final String email;
  final String fullName;
  final String? phoneNumber;
  final String country;
  final String currency;
  final String? profileImage;
  final UserRole role;
  final AccountStatus accountStatus;
  final VerificationStatus verificationStatus;
  final bool isEmailVerified;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String? idDocumentUrl;
  final String? selfieUrl;
  final String? addressDocumentUrl;
  final String? complianceNotes;
  final String? blockReason;
  final String? referralCode;
  final String? referredBy;
  final String? referralCodeUsed;
  final double referralBonusCredit;
  final bool referralRewarded;
  final int talkVoiceMinutes;
  final int talkSmsCount;

  const UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    this.phoneNumber,
    this.country = 'US',
    this.currency = 'USD',
    this.profileImage,
    this.role = UserRole.customer,
    this.accountStatus = AccountStatus.active,
    this.verificationStatus = VerificationStatus.notStarted,
    this.isEmailVerified = false,
    required this.createdAt,
    this.updatedAt,
    this.idDocumentUrl,
    this.selfieUrl,
    this.addressDocumentUrl,
    this.complianceNotes,
    this.blockReason,
    this.referralCode,
    this.referredBy,
    this.referralCodeUsed,
    this.referralBonusCredit = 0.0,
    this.referralRewarded = false,
    this.talkVoiceMinutes = 0,
    this.talkSmsCount = 0,
  });

  bool get isActive => accountStatus == AccountStatus.active;
  bool get isSuspended => accountStatus == AccountStatus.suspended;
  bool get isBanned => accountStatus == AccountStatus.banned;
  bool get isBlocked => accountStatus == AccountStatus.banned || accountStatus == AccountStatus.suspended;
  bool get isVerified => verificationStatus == VerificationStatus.approved;
  bool get canMakePurchases => isEmailVerified && isActive && !isSuspended && !isBanned;
  bool get isAdmin => role.isAdminOrStaff;

  factory UserModel.fromMap(Map<String, dynamic> map, String docId) {
    return UserModel(
      id: docId.isNotEmpty ? docId : (map['userId'] as String? ?? map['id'] as String? ?? ''),
      email: map['email'] as String? ?? '',
      fullName: map['fullName'] as String? ?? 'User',
      phoneNumber: map['phoneNumber'] as String?,
      country: map['country'] as String? ?? 'US',
      currency: (map['currency'] as String?)?.isNotEmpty == true
          ? map['currency'] as String
          : CurrencyService.getCurrencyForCountry(map['country'] as String?).code,
      profileImage: map['profileImage'] as String?,
      role: UserRole.values.firstWhere(
        (e) => e.name == map['role'] || (map['role'] == 'user' && e == UserRole.customer),
        orElse: () => UserRole.customer,
      ),
      accountStatus: AccountStatus.values.firstWhere(
        (e) => e.name == map['accountStatus'],
        orElse: () => AccountStatus.active,
      ),
      verificationStatus: VerificationStatus.values.firstWhere(
        (e) => e.name == map['verificationStatus'],
        orElse: () => VerificationStatus.notStarted,
      ),
      isEmailVerified: (map['verified'] as bool?) ?? (map['isEmailVerified'] as bool?) ?? false,
      createdAt: map['datesignup'] != null
          ? DateTime.tryParse(map['datesignup'].toString()) ?? DateTime.now()
          : (map['createdAt'] != null
              ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
              : DateTime.now()),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString())
          : null,
      idDocumentUrl: map['idDocumentUrl'] as String?,
      selfieUrl: map['selfieUrl'] as String?,
      addressDocumentUrl: map['addressDocumentUrl'] as String?,
      complianceNotes: map['complianceNotes'] as String?,
      blockReason: (map['blockReason'] as String?) ?? (map['complianceNotes'] as String?),
      referralCode: map['referralCode'] as String?,
      referredBy: map['referredBy'] as String?,
      referralCodeUsed: map['referralCodeUsed'] as String?,
      referralBonusCredit: (map['referralBonusCredit'] as num?)?.toDouble() ?? 0.0,
      referralRewarded: map['referralRewarded'] as bool? ?? false,
      talkVoiceMinutes: (map['talkVoiceMinutes'] as num?)?.toInt() ?? 0,
      talkSmsCount: (map['talkSmsCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap({String? password}) {
    return {
      'userId': id,
      'id': id,
      'email': email,
      'fullName': fullName,
      'country': country,
      'password': ?password,
      'role': role == UserRole.customer ? 'user' : role.name,
      'verified': isEmailVerified,
      'isEmailVerified': isEmailVerified,
      'datesignup': createdAt.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': (updatedAt ?? DateTime.now()).toIso8601String(),
      'accountStatus': accountStatus.name,
      'verificationStatus': verificationStatus.name,
      'phoneNumber': phoneNumber,
      'profileImage': profileImage,
      'walletBalance': 0.0,
      'currency': currency,
      'authProvider': 'password',
      'idDocumentUrl': idDocumentUrl,
      'selfieUrl': selfieUrl,
      'addressDocumentUrl': addressDocumentUrl,
      'complianceNotes': complianceNotes,
      'blockReason': blockReason,
      if (referralCode != null) 'referralCode': referralCode,
      if (referredBy != null) 'referredBy': referredBy,
      if (referralCodeUsed != null) 'referralCodeUsed': referralCodeUsed,
      'referralBonusCredit': referralBonusCredit,
      'referralRewarded': referralRewarded,
      'talkVoiceMinutes': talkVoiceMinutes,
      'talkSmsCount': talkSmsCount,
    };
  }

  UserModel copyWith({
    String? email,
    String? fullName,
    String? phoneNumber,
    String? country,
    String? currency,
    String? profileImage,
    UserRole? role,
    AccountStatus? accountStatus,
    VerificationStatus? verificationStatus,
    bool? isEmailVerified,
    DateTime? updatedAt,
    String? idDocumentUrl,
    String? selfieUrl,
    String? addressDocumentUrl,
    String? complianceNotes,
    String? blockReason,
    String? referralCode,
    String? referredBy,
    String? referralCodeUsed,
    double? referralBonusCredit,
    bool? referralRewarded,
    int? talkVoiceMinutes,
    int? talkSmsCount,
  }) {
    return UserModel(
      id: id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      country: country ?? this.country,
      currency: currency ?? this.currency,
      profileImage: profileImage ?? this.profileImage,
      role: role ?? this.role,
      accountStatus: accountStatus ?? this.accountStatus,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      isEmailVerified: isEmailVerified ?? this.isEmailVerified,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      idDocumentUrl: idDocumentUrl ?? this.idDocumentUrl,
      selfieUrl: selfieUrl ?? this.selfieUrl,
      addressDocumentUrl: addressDocumentUrl ?? this.addressDocumentUrl,
      complianceNotes: complianceNotes ?? this.complianceNotes,
      blockReason: blockReason ?? this.blockReason,
      referralCode: referralCode ?? this.referralCode,
      referredBy: referredBy ?? this.referredBy,
      referralCodeUsed: referralCodeUsed ?? this.referralCodeUsed,
      referralBonusCredit: referralBonusCredit ?? this.referralBonusCredit,
      referralRewarded: referralRewarded ?? this.referralRewarded,
      talkVoiceMinutes: talkVoiceMinutes ?? this.talkVoiceMinutes,
      talkSmsCount: talkSmsCount ?? this.talkSmsCount,
    );
  }
}

