class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String type; // 'deposit', 'esim', 'number', 'sms', 'support', 'security', 'kyc', 'general'
  final bool isRead;
  final DateTime createdAt;
  final String? actionRoute;
  final Map<String, dynamic>? metadata;

  const NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.isRead = false,
    required this.createdAt,
    this.actionRoute,
    this.metadata,
  });

  NotificationModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    String? type,
    bool? isRead,
    DateTime? createdAt,
    String? actionRoute,
    Map<String, dynamic>? metadata,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      actionRoute: actionRoute ?? this.actionRoute,
      metadata: metadata ?? this.metadata,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'body': body,
      'type': type,
      'isRead': isRead,
      'createdAt': createdAt.toIso8601String(),
      'actionRoute': actionRoute,
      'metadata': metadata,
    };
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    DateTime parsedDate;
    if (map['createdAt'] != null) {
      if (map['createdAt'] is String) {
        parsedDate = DateTime.tryParse(map['createdAt']) ?? DateTime.now();
      } else {
        try {
          parsedDate = (map['createdAt'] as dynamic).toDate();
        } catch (_) {
          parsedDate = DateTime.now();
        }
      }
    } else {
      parsedDate = DateTime.now();
    }

    return NotificationModel(
      id: docId ?? (map['id'] as String? ?? ''),
      userId: map['userId'] as String? ?? '',
      title: map['title'] as String? ?? 'Notification',
      body: map['body'] as String? ?? '',
      type: map['type'] as String? ?? 'general',
      isRead: map['isRead'] as bool? ?? false,
      createdAt: parsedDate,
      actionRoute: map['actionRoute'] as String?,
      metadata: map['metadata'] as Map<String, dynamic>?,
    );
  }
}

