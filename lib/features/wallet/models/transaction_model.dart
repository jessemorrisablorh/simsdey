import '../../../core/constants/telecom_constants.dart';

class TransactionModel {
  final String id;
  final String userId;
  final TransactionType type;
  final double amount;
  final String currency;
  final String status; // 'completed', 'pending', 'failed'
  final String description;
  final String? referenceId; // e.g. eSIM order ID or phone number
  final DateTime createdAt;
  final double fee;

  const TransactionModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    this.currency = 'USD',
    this.status = 'completed',
    required this.description,
    this.referenceId,
    required this.createdAt,
    this.fee = 0.0,
  });

  bool get isCredit => type.isCredit;

  factory TransactionModel.fromMap(Map<String, dynamic> map, String docId) {
    return TransactionModel(
      id: docId,
      userId: map['userId'] as String? ?? '',
      type: TransactionType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => TransactionType.deposit,
      ),
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      currency: map['currency'] as String? ?? 'USD',
      status: map['status'] as String? ?? 'completed',
      description: map['description'] as String? ?? '',
      referenceId: map['referenceId'] as String?,
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      fee: (map['fee'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'type': type.name,
      'amount': amount,
      'currency': currency,
      'status': status,
      'description': description,
      'referenceId': referenceId,
      'createdAt': createdAt.toIso8601String(),
      'fee': fee,
    };
  }
}

