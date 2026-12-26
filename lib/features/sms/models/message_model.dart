import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/telecom_constants.dart';

DateTime _parseSmsDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value != null) {
    return DateTime.tryParse(value.toString()) ?? DateTime.now();
  }
  return DateTime.now();
}

class Conversation {
  final String id;
  final String userId;
  final String userNumber;
  final String contactNumber;
  final String contactName;
  final String lastMessageText;
  final DateTime lastMessageTimestamp;
  final int unreadCount;
  final bool isMuted;

  const Conversation({
    required this.id,
    required this.userId,
    required this.userNumber,
    required this.contactNumber,
    required this.contactName,
    required this.lastMessageText,
    required this.lastMessageTimestamp,
    this.unreadCount = 0,
    this.isMuted = false,
  });

  factory Conversation.fromMap(Map<String, dynamic> map, String docId) {
    return Conversation(
      id: docId,
      userId: map['userId'] as String? ?? '',
      userNumber: map['userNumber'] as String? ?? '',
      contactNumber: map['contactNumber'] as String? ?? '',
      contactName: map['contactName'] as String? ?? '',
      lastMessageText: map['lastMessageText'] as String? ?? '',
      lastMessageTimestamp: _parseSmsDateTime(map['lastMessageTimestamp']),
      unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
      isMuted: map['isMuted'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userNumber': userNumber,
      'contactNumber': contactNumber,
      'contactName': contactName,
      'lastMessageText': lastMessageText,
      'lastMessageTimestamp': lastMessageTimestamp.toIso8601String(),
      'unreadCount': unreadCount,
      'isMuted': isMuted,
    };
  }

  Conversation copyWith({
    String? contactName,
    String? lastMessageText,
    DateTime? lastMessageTimestamp,
    int? unreadCount,
    bool? isMuted,
  }) {
    return Conversation(
      id: id,
      userId: userId,
      userNumber: userNumber,
      contactNumber: contactNumber,
      contactName: contactName ?? this.contactName,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageTimestamp: lastMessageTimestamp ?? this.lastMessageTimestamp,
      unreadCount: unreadCount ?? this.unreadCount,
      isMuted: isMuted ?? this.isMuted,
    );
  }
}

class SmsMessage {
  final String id;
  final String conversationId;
  final String userId;
  final String senderNumber;
  final String recipientNumber;
  final String text;
  final MessageStatus status;
  final CallDirection direction; // incoming vs outgoing
  final DateTime timestamp;
  final String? externalMessageId;
  final String? errorMessage;
  final double cost;
  final bool serverBilled;

  const SmsMessage({
    required this.id,
    required this.conversationId,
    required this.userId,
    required this.senderNumber,
    required this.recipientNumber,
    required this.text,
    required this.status,
    required this.direction,
    required this.timestamp,
    this.externalMessageId,
    this.errorMessage,
    this.cost = 0.02,
    this.serverBilled = false,
  });

  bool get isOutbound => direction == CallDirection.outgoing;

  factory SmsMessage.fromMap(Map<String, dynamic> map, String docId) {
    return SmsMessage(
      id: docId,
      conversationId: map['conversationId'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      senderNumber: map['senderNumber'] as String? ?? '',
      recipientNumber: map['recipientNumber'] as String? ?? '',
      text: map['text'] as String? ?? '',
      status: MessageStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => MessageStatus.received,
      ),
      direction: CallDirection.values.firstWhere(
        (e) => e.name == map['direction'],
        orElse: () => CallDirection.incoming,
      ),
      timestamp: _parseSmsDateTime(map['timestamp']),
      externalMessageId: map['externalMessageId'] as String?,
      errorMessage: map['errorMessage'] as String?,
      cost: (map['cost'] as num?)?.toDouble() ?? 0.02,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'conversationId': conversationId,
      'userId': userId,
      'senderNumber': senderNumber,
      'recipientNumber': recipientNumber,
      'text': text,
      'status': status.name,
      'direction': direction.name,
      'timestamp': timestamp.toIso8601String(),
      'externalMessageId': externalMessageId,
      'errorMessage': errorMessage,
      'cost': cost,
    };
  }
}

