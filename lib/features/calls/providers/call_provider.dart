import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../models/call_model.dart';

final callRecordsStreamProvider = StreamProvider<List<CallRecord>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<CallRecord>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchCallRecords(userId);
});

class ActiveCallNotifier extends Notifier<ActiveCallState?> {
  Timer? _timer;

  @override
  ActiveCallState? build() {
    ref.onDispose(() {
      _timer?.cancel();
    });
    return null;
  }

  Future<void> startOutgoingCall({
    required String fromNumber,
    required String toNumber,
    String contactName = '',
  }) async {
    // 1. Initial State: Initiating
    state = ActiveCallState(
      callId: 'call-${DateTime.now().millisecondsSinceEpoch}',
      callerNumber: fromNumber,
      recipientNumber: toNumber,
      contactName: contactName.isNotEmpty ? contactName : toNumber,
      direction: CallDirection.outgoing,
      status: CallStatus.initiating,
      durationSeconds: 0,
    );

    // 2. Ringing after 1 second
    await Future.delayed(const Duration(seconds: 1));
    if (state == null) return;
    state = state!.copyWith(status: CallStatus.ringing);

    // 3. Connected after 2 seconds
    await Future.delayed(const Duration(seconds: 2));
    if (state == null) return;
    state = state!.copyWith(status: CallStatus.connected);

    // 4. Start call duration timer
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state != null && state!.status == CallStatus.connected) {
        state = state!.copyWith(durationSeconds: state!.durationSeconds + 1);
      }
    });
  }

  void receiveIncomingCall({
    required String callerNumber,
    required String recipientNumber,
    String contactName = 'Incoming Caller',
  }) {
    state = ActiveCallState(
      callId: 'call-in-${DateTime.now().millisecondsSinceEpoch}',
      callerNumber: callerNumber,
      recipientNumber: recipientNumber,
      contactName: contactName,
      direction: CallDirection.incoming,
      status: CallStatus.ringing,
      durationSeconds: 0,
    );
  }

  void acceptIncomingCall() {
    if (state == null) return;
    state = state!.copyWith(status: CallStatus.connected);

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state != null && state!.status == CallStatus.connected) {
        state = state!.copyWith(durationSeconds: state!.durationSeconds + 1);
      }
    });
  }

  void toggleMute() {
    if (state == null) return;
    state = state!.copyWith(isMuted: !state!.isMuted);
  }

  void toggleSpeaker() {
    if (state == null) return;
    state = state!.copyWith(isSpeakerOn: !state!.isSpeakerOn);
  }

  Future<void> endCall() async {
    _timer?.cancel();
    _timer = null;

    if (state == null) return;
    final call = state!;
    final user = ref.read(currentUserProvider);
    final userId = user?.id ?? '';

    // Calculate call cost (billed per minute rounded up)
    final minutes = (call.durationSeconds / 60.0).ceil();
    final cost = call.direction == CallDirection.outgoing ? (minutes * call.ratePerMinute) : 0.0;

    // Record to Firestore
    final record = CallRecord(
      id: call.callId,
      userId: userId,
      fromNumber: call.callerNumber,
      toNumber: call.recipientNumber,
      contactName: call.contactName,
      direction: call.direction,
      status: call.durationSeconds > 0 ? CallStatus.ended : CallStatus.declined,
      startedAt: DateTime.now().subtract(Duration(seconds: call.durationSeconds)),
      endedAt: DateTime.now(),
      durationSeconds: call.durationSeconds,
      ratePerMinute: call.ratePerMinute,
      totalCost: cost,
    );

    await ref.read(firestoreServiceProvider).addCallRecord(record);

    // Deduct wallet for outgoing calls
    if (cost > 0) {
      await ref.read(walletControllerProvider.notifier).deduct(
            amount: cost,
            type: TransactionType.callCharge,
            description: 'Call to ${call.recipientNumber} ($minutes min)',
            referenceId: call.callId,
          );
    }

    state = null;
  }
}

final activeCallProvider = NotifierProvider<ActiveCallNotifier, ActiveCallState?>(ActiveCallNotifier.new);
