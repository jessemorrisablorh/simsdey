import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/fraud_service.dart';
import '../../../core/services/telecom_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../numbers/models/phone_number_model.dart';
import '../../numbers/providers/numbers_provider.dart';
import '../../wallet/models/transaction_model.dart';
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

final conversationMessagesProvider =
    StreamProvider.family<List<SmsMessage>, String>((ref, conversationId) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty || conversationId.isEmpty) {
    return Stream.value(<SmsMessage>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchMessages(userId, conversationId);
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

      // 2. Destination pricing & credit source (US/CA/UK: Starter -> Pack -> Wallet $0.02 PAYG; Intl: Wallet PAYG)
      final cleanFrom = TelnyxTelecomProvider.normalizePhoneE164(fromNumber);
      final cleanTo = TelnyxTelecomProvider.normalizePhoneE164(toNumber);
      final quote = OutboundDestinationPricing.quote(cleanTo);
      if (!quote.allowed) {
        state = AsyncValue.error(
          quote.blockReason ?? 'SMS to this destination is not permitted.',
          StackTrace.current,
        );
        return false;
      }

      final firestore = ref.read(firestoreServiceProvider);
      final numbers = ref.read(userNumbersStreamProvider).value ?? [];
      final RentedNumber? matchingLine = numbers.cast<RentedNumber?>().firstWhere(
            (n) =>
                n != null &&
                n.isActive &&
                TelnyxTelecomProvider.normalizePhoneE164(n.phoneNumber) == cleanFrom,
            orElse: () => null,
          );
      final packSms = user.talkSmsCount > 0
          ? user.talkSmsCount
          : firestore.getLocalPackSmsCount(userId);
      final walletBal = ref.read(walletStreamProvider).value?.balance ?? 0.0;

      final String source;
      if (quote.supportsCredits && matchingLine != null && matchingLine.remainingSmsCount >= 1) {
        source = 'line';
      } else if (quote.supportsCredits && packSms >= 1) {
        source = 'pack';
      } else if (walletBal >= quote.smsRateUsd) {
        source = 'wallet';
      } else {
        final msg = quote.supportsCredits
            ? 'No SMS credits remaining (\$0.02/SMS). Top up your wallet or buy a Talk & Text Boost pack.'
            : 'Insufficient Wallet balance for SMS to ${quote.label} (\$${quote.smsRateUsd.toStringAsFixed(2)}/SMS PAYG).';
        state = AsyncValue.error(msg, StackTrace.current);
        return false;
      }

      // 3. Send through telecom provider FIRST (proxy handles authoritative server deduction when enabled)
      final telecom = ref.read(telecomServiceProvider);
      final sentMsg = await telecom.sendSMS(
        userId: userId,
        conversationId: conversationId,
        fromNumber: cleanFrom,
        toNumber: cleanTo,
        messageText: text,
      );

      // 4. Consume credit ONLY if server proxy did not already deduct it
      double chargedUsd = 0.0;
      if (sentMsg.serverBilled) {
        chargedUsd = sentMsg.cost;
        if (chargedUsd > 0) {
          await firestore.addTransaction(
            TransactionModel(
              id: 'tx-sms-${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              type: TransactionType.smsCharge,
              amount: chargedUsd,
              status: 'completed',
              description: 'Outbound SMS to $cleanTo (${quote.label})',
              createdAt: DateTime.now(),
            ),
          );
        }
      } else if (source == 'line' && matchingLine != null) {
        final consumed = await firestore.consumeLineSmsCount(matchingLine.id);
        if (!consumed) {
          final usedPack = await firestore.consumePackSmsCount(userId);
          if (!usedPack && walletBal >= quote.smsRateUsd) {
            await ref.read(walletControllerProvider.notifier).deduct(
                  amount: quote.smsRateUsd,
                  type: TransactionType.smsCharge,
                  description: 'Outbound SMS to $cleanTo',
                );
            chargedUsd = quote.smsRateUsd;
          }
        }
      } else if (source == 'pack') {
        final usedPack = await firestore.consumePackSmsCount(userId);
        if (!usedPack && walletBal >= quote.smsRateUsd) {
          await ref.read(walletControllerProvider.notifier).deduct(
                amount: quote.smsRateUsd,
                type: TransactionType.smsCharge,
                description: 'Outbound SMS to $cleanTo',
              );
          chargedUsd = quote.smsRateUsd;
        }
      } else {
        await ref.read(walletControllerProvider.notifier).deduct(
              amount: quote.smsRateUsd,
              type: TransactionType.smsCharge,
              description: 'Outbound SMS to $cleanTo (${quote.label})',
            );
        chargedUsd = quote.smsRateUsd;
      }

      final recordedMsg = SmsMessage(
        id: sentMsg.id,
        conversationId: sentMsg.conversationId,
        userId: sentMsg.userId,
        senderNumber: sentMsg.senderNumber,
        recipientNumber: sentMsg.recipientNumber,
        text: sentMsg.text,
        status: sentMsg.status,
        direction: sentMsg.direction,
        timestamp: sentMsg.timestamp,
        externalMessageId: sentMsg.externalMessageId,
        errorMessage: sentMsg.errorMessage,
        cost: chargedUsd,
      );

      // 5. Record to Firestore
      await firestore.addMessage(recordedMsg);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<void> syncInboundSms() async {
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) return;
    final telnyx = TelnyxTelecomProvider();
    final incoming = await telnyx.fetchBufferedInboundSms();
    if (incoming.isEmpty) return;

    final firestore = ref.read(firestoreServiceProvider);
    final ackIds = <String>[];
    for (final raw in incoming) {
      final rawId = (raw['id']?.toString() ?? '').trim();
      final fromNum = TelnyxTelecomProvider.normalizePhoneE164(raw['fromNumber']?.toString() ?? '');
      final toNum = TelnyxTelecomProvider.normalizePhoneE164(raw['toNumber']?.toString() ?? '');
      final bodyText = raw['text']?.toString() ?? '';
      if (rawId.isEmpty || fromNum.isEmpty || toNum.isEmpty || bodyText.isEmpty) {
        if (rawId.isNotEmpty) ackIds.add(rawId);
        continue;
      }

      final docId = 'tnx_in_${rawId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}';
      bool alreadyExists = false;
      if (Firebase.apps.isNotEmpty) {
        try {
          final snap = await FirebaseFirestore.instance.collection('messages').doc(docId).get();
          alreadyExists = snap.exists;
        } catch (_) {}
      }

      if (!alreadyExists) {
        final digits = fromNum.replaceAll(RegExp(r'\D'), '');
        final convId = 'conv_${user.id}_$digits';
        final receivedAt = DateTime.tryParse(raw['receivedAt']?.toString() ?? '') ?? DateTime.now();
        await firestore.addMessage(
          SmsMessage(
            id: docId,
            conversationId: convId,
            userId: user.id,
            senderNumber: fromNum,
            recipientNumber: toNum,
            text: bodyText,
            status: MessageStatus.received,
            direction: CallDirection.incoming,
            timestamp: receivedAt,
            externalMessageId: rawId,
            cost: 0.0,
          ),
        );
      }
      ackIds.add(rawId);
    }

    if (ackIds.isNotEmpty) {
      await telnyx.ackBufferedInboundSms(ackIds);
    }
  }
}

final smsControllerProvider = NotifierProvider<SmsController, AsyncValue<void>>(SmsController.new);
