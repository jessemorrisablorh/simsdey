class FraudAlertModel {
  final String id;
  final String userId;
  final String userEmail;
  final String alertType; // 'excessive_sms', 'failed_payments', 'velocity_limit', 'suspicious_number_purchase'
  final String severity; // 'low', 'medium', 'high', 'critical'
  final String details;
  final DateTime timestamp;
  final String status; // 'open', 'investigating', 'resolved', 'dismissed'
  final String? resolvedBy;

  const FraudAlertModel({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.alertType,
    required this.severity,
    required this.details,
    required this.timestamp,
    this.status = 'open',
    this.resolvedBy,
  });

  factory FraudAlertModel.fromMap(Map<String, dynamic> map, String docId) {
    return FraudAlertModel(
      id: docId,
      userId: map['userId'] as String? ?? '',
      userEmail: map['userEmail'] as String? ?? '',
      alertType: map['alertType'] as String? ?? 'velocity_limit',
      severity: map['severity'] as String? ?? 'medium',
      details: map['details'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      status: map['status'] as String? ?? 'open',
      resolvedBy: map['resolvedBy'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userEmail': userEmail,
      'alertType': alertType,
      'severity': severity,
      'details': details,
      'timestamp': timestamp.toIso8601String(),
      'status': status,
      'resolvedBy': resolvedBy,
    };
  }

  FraudAlertModel copyWith({
    String? status,
    String? resolvedBy,
  }) {
    return FraudAlertModel(
      id: id,
      userId: userId,
      userEmail: userEmail,
      alertType: alertType,
      severity: severity,
      details: details,
      timestamp: timestamp,
      status: status ?? this.status,
      resolvedBy: resolvedBy ?? this.resolvedBy,
    );
  }
}

