import '../../../core/constants/telecom_constants.dart';

class AdminAnalyticsSummary {
  final double totalRevenue;
  final double todayRevenue;
  final double monthlyRevenue;
  final int totalEsimSales;
  final int totalNumberSales;
  final int activeUsersCount;
  final int activeEsimsCount;
  final int activeNumbersCount;
  final int smsVolume;
  final int callMinutes;
  final double providerCosts;
  final double estimatedGrossMargin;

  const AdminAnalyticsSummary({
    required this.totalRevenue,
    required this.todayRevenue,
    required this.monthlyRevenue,
    required this.totalEsimSales,
    required this.totalNumberSales,
    required this.activeUsersCount,
    required this.activeEsimsCount,
    required this.activeNumbersCount,
    required this.smsVolume,
    required this.callMinutes,
    required this.providerCosts,
    required this.estimatedGrossMargin,
  });

  double get grossMarginPercentage =>
      totalRevenue > 0 ? ((estimatedGrossMargin / totalRevenue) * 100) : 0.0;
}

class AdminAuditLog {
  final String id;
  final String adminId;
  final String adminEmail;
  final String action;
  final String targetUserId;
  final String targetResource;
  final String details;
  final DateTime timestamp;

  const AdminAuditLog({
    required this.id,
    required this.adminId,
    required this.adminEmail,
    required this.action,
    required this.targetUserId,
    required this.targetResource,
    required this.details,
    required this.timestamp,
  });

  factory AdminAuditLog.fromMap(Map<String, dynamic> map, String docId) {
    return AdminAuditLog(
      id: docId,
      adminId: map['adminId'] as String? ?? '',
      adminEmail: map['adminEmail'] as String? ?? '',
      action: map['action'] as String? ?? '',
      targetUserId: map['targetUserId'] as String? ?? '',
      targetResource: map['targetResource'] as String? ?? '',
      details: map['details'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'adminId': adminId,
      'adminEmail': adminEmail,
      'action': action,
      'targetUserId': targetUserId,
      'targetResource': targetResource,
      'details': details,
      'timestamp': timestamp.toIso8601String(),
    };
  }
}

class VerificationRequest {
  final String id;
  final String userId;
  final String userEmail;
  final String userName;
  final String country;
  final String? idDocumentUrl;
  final String? selfieUrl;
  final String? addressDocumentUrl;
  final VerificationStatus status;
  final DateTime submittedAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? notes;

  const VerificationRequest({
    required this.id,
    required this.userId,
    required this.userEmail,
    required this.userName,
    required this.country,
    this.idDocumentUrl,
    this.selfieUrl,
    this.addressDocumentUrl,
    required this.status,
    required this.submittedAt,
    this.reviewedBy,
    this.reviewedAt,
    this.notes,
  });

  factory VerificationRequest.fromMap(Map<String, dynamic> map, String docId) {
    return VerificationRequest(
      id: docId,
      userId: map['userId'] as String? ?? '',
      userEmail: map['userEmail'] as String? ?? '',
      userName: map['userName'] as String? ?? '',
      country: map['country'] as String? ?? 'US',
      idDocumentUrl: map['idDocumentUrl'] as String?,
      selfieUrl: map['selfieUrl'] as String?,
      addressDocumentUrl: map['addressDocumentUrl'] as String?,
      status: VerificationStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => VerificationStatus.pending,
      ),
      submittedAt: map['submittedAt'] != null
          ? DateTime.tryParse(map['submittedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      reviewedBy: map['reviewedBy'] as String?,
      reviewedAt: map['reviewedAt'] != null
          ? DateTime.tryParse(map['reviewedAt'].toString())
          : null,
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userEmail': userEmail,
      'userName': userName,
      'country': country,
      'idDocumentUrl': idDocumentUrl,
      'selfieUrl': selfieUrl,
      'addressDocumentUrl': addressDocumentUrl,
      'status': status.name,
      'submittedAt': submittedAt.toIso8601String(),
      'reviewedBy': reviewedBy,
      'reviewedAt': reviewedAt?.toIso8601String(),
      'notes': notes,
    };
  }

  VerificationRequest copyWith({
    VerificationStatus? status,
    String? reviewedBy,
    DateTime? reviewedAt,
    String? notes,
  }) {
    return VerificationRequest(
      id: id,
      userId: userId,
      userEmail: userEmail,
      userName: userName,
      country: country,
      idDocumentUrl: idDocumentUrl,
      selfieUrl: selfieUrl,
      addressDocumentUrl: addressDocumentUrl,
      status: status ?? this.status,
      submittedAt: submittedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      notes: notes ?? this.notes,
    );
  }
}

class BroadcastNotificationModel {
  final String id;
  final String title;
  final String body;
  final String targetRole; // 'all', 'users', 'admins'
  final String type; // 'general', 'promotional', 'esim', 'number', 'security', 'support'
  final String? actionRoute;
  final int recipientCount;
  final String sentByAdminId;
  final String sentByAdminEmail;
  final DateTime sentAt;

  const BroadcastNotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.targetRole,
    required this.type,
    this.actionRoute,
    required this.recipientCount,
    required this.sentByAdminId,
    required this.sentByAdminEmail,
    required this.sentAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'targetRole': targetRole,
      'type': type,
      'actionRoute': actionRoute,
      'recipientCount': recipientCount,
      'sentByAdminId': sentByAdminId,
      'sentByAdminEmail': sentByAdminEmail,
      'sentAt': sentAt.toIso8601String(),
    };
  }

  factory BroadcastNotificationModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    DateTime parsedDate;
    if (map['sentAt'] is String) {
      parsedDate = DateTime.tryParse(map['sentAt']) ?? DateTime.now();
    } else {
      try {
        parsedDate = (map['sentAt'] as dynamic).toDate();
      } catch (_) {
        parsedDate = DateTime.now();
      }
    }

    return BroadcastNotificationModel(
      id: docId ?? (map['id'] as String? ?? ''),
      title: map['title'] as String? ?? '',
      body: map['body'] as String? ?? '',
      targetRole: map['targetRole'] as String? ?? 'all',
      type: map['type'] as String? ?? 'general',
      actionRoute: map['actionRoute'] as String?,
      recipientCount: (map['recipientCount'] as num?)?.toInt() ?? 0,
      sentByAdminId: map['sentByAdminId'] as String? ?? '',
      sentByAdminEmail: map['sentByAdminEmail'] as String? ?? '',
      sentAt: parsedDate,
    );
  }
}

