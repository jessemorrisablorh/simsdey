enum SecurityLockType {
  none,
  pin,
  biometric;

  String get displayName {
    switch (this) {
      case SecurityLockType.none:
        return 'Disabled';
      case SecurityLockType.pin:
        return '4-Digit PIN';
      case SecurityLockType.biometric:
        return 'Biometrics (Face ID / Fingerprint)';
    }
  }
}

class SecuritySettings {
  final bool isLockEnabled;
  final SecurityLockType lockType;
  final String? pinCode; // 4-digit PIN
  final bool lockOnExit;

  const SecuritySettings({
    this.isLockEnabled = false,
    this.lockType = SecurityLockType.none,
    this.pinCode,
    this.lockOnExit = true,
  });

  SecuritySettings copyWith({
    bool? isLockEnabled,
    SecurityLockType? lockType,
    String? pinCode,
    bool? lockOnExit,
  }) {
    return SecuritySettings(
      isLockEnabled: isLockEnabled ?? this.isLockEnabled,
      lockType: lockType ?? this.lockType,
      pinCode: pinCode ?? this.pinCode,
      lockOnExit: lockOnExit ?? this.lockOnExit,
    );
  }

  factory SecuritySettings.fromMap(Map<String, dynamic> map) {
    return SecuritySettings(
      isLockEnabled: map['isLockEnabled'] as bool? ?? false,
      lockType: SecurityLockType.values.firstWhere(
        (e) => e.name == map['lockType'],
        orElse: () => SecurityLockType.none,
      ),
      pinCode: map['pinCode'] as String?,
      lockOnExit: map['lockOnExit'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'isLockEnabled': isLockEnabled,
      'lockType': lockType.name,
      'pinCode': pinCode,
      'lockOnExit': lockOnExit,
    };
  }
}

