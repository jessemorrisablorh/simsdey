/// Telecom domain constants and enumerations
enum UserRole {
  customer,
  superAdmin,
  admin,
  support,
  financeManager,
  contentManager;

  String get displayName {
    switch (this) {
      case UserRole.customer:
        return 'Customer';
      case UserRole.superAdmin:
        return 'Super Admin';
      case UserRole.admin:
        return 'Admin';
      case UserRole.support:
        return 'Support';
      case UserRole.financeManager:
        return 'Finance Manager';
      case UserRole.contentManager:
        return 'Content Manager';
    }
  }

  bool get isAdminOrStaff => this != UserRole.customer;
}

enum AccountStatus {
  active,
  suspended,
  underReview,
  banned;

  String get displayName {
    switch (this) {
      case AccountStatus.active:
        return 'Active';
      case AccountStatus.suspended:
        return 'Suspended';
      case AccountStatus.underReview:
        return 'Under Review';
      case AccountStatus.banned:
        return 'Banned';
    }
  }
}

enum VerificationStatus {
  notStarted,
  pending,
  approved,
  rejected;

  String get displayName {
    switch (this) {
      case VerificationStatus.notStarted:
        return 'Not Started';
      case VerificationStatus.pending:
        return 'Pending Review';
      case VerificationStatus.approved:
        return 'Approved';
      case VerificationStatus.rejected:
        return 'Rejected';
    }
  }
}

enum ESimStatus {
  pending,
  readyToInstall,
  active,
  expired,
  suspended;

  String get displayName {
    switch (this) {
      case ESimStatus.pending:
        return 'Pending Provisioning';
      case ESimStatus.readyToInstall:
        return 'Ready to Install';
      case ESimStatus.active:
        return 'Active';
      case ESimStatus.expired:
        return 'Expired';
      case ESimStatus.suspended:
        return 'Suspended';
    }
  }
}

enum ESimCategory {
  local,
  regional,
  global;

  String get displayName {
    switch (this) {
      case ESimCategory.local:
        return 'Local eSIM';
      case ESimCategory.regional:
        return 'Regional eSIM';
      case ESimCategory.global:
        return 'Global eSIM';
    }
  }
}

enum NumberCapability {
  smsOnly,
  voiceOnly,
  smsAndVoice;

  String get displayName {
    switch (this) {
      case NumberCapability.smsOnly:
        return 'SMS Only';
      case NumberCapability.voiceOnly:
        return 'Voice Only';
      case NumberCapability.smsAndVoice:
        return 'SMS + Voice';
    }
  }

  bool get supportsSms => this == NumberCapability.smsOnly || this == NumberCapability.smsAndVoice;
  bool get supportsVoice => this == NumberCapability.voiceOnly || this == NumberCapability.smsAndVoice;
}

enum NumberType {
  mobile,
  local,
  tollFree;

  String get displayName {
    switch (this) {
      case NumberType.mobile:
        return 'Mobile';
      case NumberType.local:
        return 'Local';
      case NumberType.tollFree:
        return 'Toll-Free';
    }
  }
}

enum RentalBillingPeriod {
  daily,
  weekly,
  monthly,
  quarterly,
  annual;

  String get displayName {
    switch (this) {
      case RentalBillingPeriod.daily:
        return 'Daily';
      case RentalBillingPeriod.weekly:
        return 'Weekly';
      case RentalBillingPeriod.monthly:
        return 'Monthly';
      case RentalBillingPeriod.quarterly:
        return '3 Months';
      case RentalBillingPeriod.annual:
        return 'Annual';
    }
  }
}

enum NumberStatus {
  active,
  expiringSoon,
  expired,
  suspended,
  cancelled;

  String get displayName {
    switch (this) {
      case NumberStatus.active:
        return 'Active';
      case NumberStatus.expiringSoon:
        return 'Expiring Soon';
      case NumberStatus.expired:
        return 'Expired';
      case NumberStatus.suspended:
        return 'Suspended';
      case NumberStatus.cancelled:
        return 'Cancelled';
    }
  }
}

enum MessageStatus {
  sending,
  sent,
  delivered,
  failed,
  received;

  String get displayName {
    switch (this) {
      case MessageStatus.sending:
        return 'Sending...';
      case MessageStatus.sent:
        return 'Sent';
      case MessageStatus.delivered:
        return 'Delivered';
      case MessageStatus.failed:
        return 'Failed';
      case MessageStatus.received:
        return 'Received';
    }
  }
}

enum CallDirection {
  incoming,
  outgoing;

  String get displayName {
    switch (this) {
      case CallDirection.incoming:
        return 'Incoming';
      case CallDirection.outgoing:
        return 'Outgoing';
    }
  }
}

enum CallStatus {
  initiating,
  ringing,
  connected,
  ended,
  missed,
  declined,
  failed;

  String get displayName {
    switch (this) {
      case CallStatus.initiating:
        return 'Calling...';
      case CallStatus.ringing:
        return 'Ringing...';
      case CallStatus.connected:
        return 'Connected';
      case CallStatus.ended:
        return 'Ended';
      case CallStatus.missed:
        return 'Missed';
      case CallStatus.declined:
        return 'Declined';
      case CallStatus.failed:
        return 'Failed';
    }
  }
}

enum TransactionType {
  deposit,
  withdrawal,
  esimPurchase,
  numberRental,
  numberRenewal,
  smsCharge,
  callCharge,
  refund,
  adminAdjustment,
  promotionCredit;

  String get displayName {
    switch (this) {
      case TransactionType.deposit:
        return 'Wallet Deposit';
      case TransactionType.withdrawal:
        return 'Wallet Withdrawal';
      case TransactionType.esimPurchase:
        return 'eSIM Purchase';
      case TransactionType.numberRental:
        return 'Number Rental';
      case TransactionType.numberRenewal:
        return 'Number Renewal';
      case TransactionType.smsCharge:
        return 'SMS Outbound';
      case TransactionType.callCharge:
        return 'Call Minute Charge';
      case TransactionType.refund:
        return 'Refund';
      case TransactionType.adminAdjustment:
        return 'Admin Adjustment';
      case TransactionType.promotionCredit:
        return 'Promotion Credit';
    }
  }

  bool get isCredit =>
      this == TransactionType.deposit ||
      this == TransactionType.refund ||
      this == TransactionType.promotionCredit ||
      this == TransactionType.adminAdjustment;
}

enum ProviderEnvStatus {
  active,
  inactive,
  testing;

  String get displayName {
    switch (this) {
      case ProviderEnvStatus.active:
        return 'Active (Live)';
      case ProviderEnvStatus.inactive:
        return 'Inactive';
      case ProviderEnvStatus.testing:
        return 'Testing / Sandbox';
    }
  }
}

