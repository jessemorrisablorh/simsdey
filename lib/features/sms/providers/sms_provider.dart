import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/fraud_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../models/message_model.dart';

final conversationsStreamProvider = StreamProvider<List<Conversation>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<Conversation>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchConversations(userId);
});

class SmsController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> sendSms({
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String text,
  }) async {
    if (text.trim().isEmpty) return false;
    state = const AsyncValue.loading();
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('User not authenticated.', StackTrace.current);
        return false;
      }
      final userId = user.id;

      // 1. Velocity limit check
      if (!FraudService.checkSmsVelocityAllowed(userId)) {
        state = AsyncValue.error(
          'Message velocity limit exceeded. Please wait a minute before sending again.',
          StackTrace.current,
        );
        return false;
      }

      // 2. Micro-deduction for SMS ($0.02)
      await ref.read(walletControllerProvider.notifier).deduct(
            amount: 0.02,
            type: TransactionType.smsCharge,
            description: 'Outbound SMS to $toNumber',
          );

      // 3. Send through telecom provider
      final telecom = ref.read(telecomServiceProvider);
      final msg = await telecom.sendSMS(
        userId: userId,
        conversationId: conversationId,
        fromNumber: fromNumber,
        toNumber: toNumber,
        messageText: text,
      );

      // 4. Record to Firestore
      await ref.read(firestoreServiceProvider).addMessage(msg);

      // 5. In Development Mode, simulate an interactive telecom reply after 2 seconds
      final isDevMode = ref.read(devModeEnabledProvider);
      if (isDevMode) {
        Future.delayed(const Duration(seconds: 2), () async {
          final reply = SmsMessage(
            id: 'msg-reply-${DateTime.now().millisecondsSinceEpoch}',
            conversationId: conversationId,
            userId: userId,
            senderNumber: toNumber,
            recipientNumber: fromNumber,
            text: 'Simulated Network Reply: Received "$text". Provider status: OK (200).',
            status: MessageStatus.received,
            direction: CallDirection.incoming,
            timestamp: DateTime.now(),
            cost: 0.0,
          );
          await ref.read(firestoreServiceProvider).addMessage(reply);
        });
      }

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final smsControllerProvider = NotifierProvider<SmsController, AsyncValue<void>>(SmsController.new);
