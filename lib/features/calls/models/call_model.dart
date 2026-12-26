import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/constants/telecom_constants.dart';

DateTime? _parseCallDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value != null) return DateTime.tryParse(value.toString());
  return null;
}

class CallRecord {
  final String id;
  final String userId;
  final String fromNumber;
  final String toNumber;
  final String contactName;
  final CallDirection direction;
  final CallStatus status;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final double ratePerMinute;
  final double totalCost;
  final String currency;
  final String provider;

  const CallRecord({
    required this.id,
    required this.userId,
    required this.fromNumber,
    required this.toNumber,
    required this.contactName,
    required this.direction,
    required this.status,
    required this.startedAt,
    this.endedAt,
    this.durationSeconds = 0,
    this.ratePerMinute = 0.03,
    this.totalCost = 0.0,
    this.currency = 'USD',
    this.provider = 'telnyx',
  });

  bool get isOutgoing => direction == CallDirection.outgoing;
  bool get isMissed => status == CallStatus.missed;

  factory CallRecord.fromMap(Map<String, dynamic> map, String docId) {
    return CallRecord(
      id: docId,
      userId: map['userId'] as String? ?? '',
      fromNumber: map['fromNumber'] as String? ?? '',
      toNumber: map['toNumber'] as String? ?? '',
      contactName: map['contactName'] as String? ?? '',
      direction: CallDirection.values.firstWhere(
        (e) => e.name == map['direction'],
        orElse: () => CallDirection.outgoing,
      ),
      status: CallStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => CallStatus.ended,
      ),
      startedAt: _parseCallDateTime(map['startedAt']) ?? DateTime.now(),
      endedAt: _parseCallDateTime(map['endedAt']),
      durationSeconds: (map['durationSeconds'] as num?)?.toInt() ?? 0,
      ratePerMinute: (map['ratePerMinute'] as num?)?.toDouble() ?? 0.03,
      totalCost: (map['totalCost'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'USD',
      provider: map['provider'] as String? ?? 'telnyx',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'fromNumber': fromNumber,
      'toNumber': toNumber,
      'contactName': contactName,
      'direction': direction.name,
      'status': status.name,
      'startedAt': startedAt.toIso8601String(),
      'endedAt': endedAt?.toIso8601String(),
      'durationSeconds': durationSeconds,
      'ratePerMinute': ratePerMinute,
      'totalCost': totalCost,
      'currency': currency,
      'provider': provider,
    };
  }
}

class ActiveCallState {
  final String callId;
  final String callerNumber;
  final String recipientNumber;
  final String contactName;
  final CallDirection direction;
  final CallStatus status;
  final int durationSeconds;
  final bool isMuted;
  final bool isSpeakerOn;
  final double ratePerMinute;
  final int? maxAllowedSeconds;
  final int billedMinutes;
  final double billedUsd;

  const ActiveCallState({
    required this.callId,
    required this.callerNumber,
    required this.recipientNumber,
    this.contactName = '',
    required this.direction,
    required this.status,
    this.durationSeconds = 0,
    this.isMuted = false,
    this.isSpeakerOn = false,
    this.ratePerMinute = 0.05,
    this.maxAllowedSeconds,
    this.billedMinutes = 0,
    this.billedUsd = 0.0,
  });

  int? get remainingSecondsBeforeCutoff {
    if (maxAllowedSeconds == null) return null;
    final rem = maxAllowedSeconds! - durationSeconds;
    return rem > 0 ? rem : 0;
  }

  ActiveCallState copyWith({
    CallStatus? status,
    int? durationSeconds,
    bool? isMuted,
    bool? isSpeakerOn,
    int? maxAllowedSeconds,
    int? billedMinutes,
    double? billedUsd,
  }) {
    return ActiveCallState(
      callId: callId,
      callerNumber: callerNumber,
      recipientNumber: recipientNumber,
      contactName: contactName,
      direction: direction,
      status: status ?? this.status,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      isMuted: isMuted ?? this.isMuted,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      ratePerMinute: ratePerMinute,
      maxAllowedSeconds: maxAllowedSeconds ?? this.maxAllowedSeconds,
      billedMinutes: billedMinutes ?? this.billedMinutes,
      billedUsd: billedUsd ?? this.billedUsd,
    );
  }
}

