class SupportMessage {
  final String id;
  final String userId;
  final String senderId;
  final String senderName;
  final String senderRole; // 'user' or 'admin'
  final String text;
  final DateTime timestamp;
  final bool isRead;

  const SupportMessage({
    required this.id,
    required this.userId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.text,
    required this.timestamp,
    this.isRead = false,
  });

  bool get isFromAdmin => senderRole == 'admin';
  bool get isFromUser => senderRole == 'user';

  factory SupportMessage.fromMap(Map<String, dynamic> map, String docId) {
    return SupportMessage(
      id: docId.isNotEmpty ? docId : (map['id'] as String? ?? ''),
      userId: map['userId'] as String? ?? '',
      senderId: map['senderId'] as String? ?? '',
      senderName: map['senderName'] as String? ?? 'Support Agent',
      senderRole: map['senderRole'] as String? ?? 'admin',
      text: map['text'] as String? ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      isRead: map['isRead'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'senderId': senderId,
      'senderName': senderName,
      'senderRole': senderRole,
      'text': text,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
    };
  }

  SupportMessage copyWith({
    String? id,
    String? userId,
    String? senderId,
    String? senderName,
    String? senderRole,
    String? text,
    DateTime? timestamp,
    bool? isRead,
  }) {
    return SupportMessage(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderRole: senderRole ?? this.senderRole,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
    );
  }
}

class SupportChatSession {
  final String id;
  final String userId;
  final String userName;
  final String userEmail;
  final String lastMessage;
  final DateTime lastMessageAt;
  final int unreadCount;
  final String status; // 'open', 'resolved'

  const SupportChatSession({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.lastMessage,
    required this.lastMessageAt,
    this.unreadCount = 0,
    this.status = 'open',
  });

  factory SupportChatSession.fromMap(Map<String, dynamic> map, String docId) {
    return SupportChatSession(
      id: docId.isNotEmpty ? docId : (map['id'] as String? ?? ''),
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Customer',
      userEmail: map['userEmail'] as String? ?? '',
      lastMessage: map['lastMessage'] as String? ?? '',
      lastMessageAt: map['lastMessageAt'] != null
          ? DateTime.tryParse(map['lastMessageAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'open',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'lastMessage': lastMessage,
      'lastMessageAt': lastMessageAt.toIso8601String(),
      'unreadCount': unreadCount,
      'status': status,
    };
  }

  SupportChatSession copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userEmail,
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
    String? status,
  }) {
    return SupportChatSession(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userEmail: userEmail ?? this.userEmail,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      status: status ?? this.status,
    );
  }
}

