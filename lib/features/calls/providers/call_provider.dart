import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:telnyx_webrtc/model/connection_status.dart';
import 'package:telnyx_webrtc/telnyx_webrtc.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/telecom_service.dart';
import '../../../core/services/telnyx_voip_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../numbers/models/phone_number_model.dart';
import '../../numbers/providers/numbers_provider.dart';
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

final voipStatusStreamProvider = StreamProvider<ConnectionStatus>((ref) async* {
  yield TelnyxVoipService.instance.status;
  yield* TelnyxVoipService.instance.statusStream;
});

class TalkCapacity {
  final int lineVoiceMinutes;
  final int packVoiceMinutes;
  final int walletVoiceMinutes;
  final int lineSmsCount;
  final int packSmsCount;
  final int walletSmsCount;
  final RentedNumber? matchedLine;

  const TalkCapacity({
    required this.lineVoiceMinutes,
    required this.packVoiceMinutes,
    required this.walletVoiceMinutes,
    required this.lineSmsCount,
    required this.packSmsCount,
    required this.walletSmsCount,
    this.matchedLine,
  });

  int get totalVoiceMinutes => lineVoiceMinutes + packVoiceMinutes + walletVoiceMinutes;
  int get totalSmsCount => lineSmsCount + packSmsCount + walletSmsCount;
}

class ActiveCallNotifier extends Notifier<ActiveCallState?> {
  static const int _maxSingleCallSecs = 3600;
  static const int _maxIncomingCallSecs = 1800;
  static const double _ratePerMinuteUsd = 0.05;

  Timer? _timer;
  StreamSubscription<CallRecord?>? _callDocSub;
  String? _activeBridgeControlId;
  String? _activeFromLineId;
  double _activeCallRateUsd = _ratePerMinuteUsd;
  bool _activeSupportsCredits = true;
  bool _endingCall = false;
  bool _firstMinuteBilled = false;
  int _billedMinutes = 0;
  double _billedUsd = 0.0;
  void Function()? _onIncomingCallNavigate;

  void setIncomingCallNavigator(void Function() navigator) {
    _onIncomingCallNavigate = navigator;
  }

  TalkCapacity computeTalkCapacity({String? fromNumber}) {
    final user = ref.read(currentUserProvider);
    final firestore = ref.read(firestoreServiceProvider);
    final walletBal = ref.read(walletStreamProvider).value?.balance ?? 0.0;
    final numbers = ref.read(userNumbersStreamProvider).value ?? [];
    final activeLines = numbers.where((n) => n.isActive).toList();

    RentedNumber? line;
    final cleanFrom = fromNumber != null && fromNumber.trim().isNotEmpty
        ? TelnyxTelecomProvider.normalizePhoneE164(fromNumber)
        : '';
    if (cleanFrom.isNotEmpty) {
      line = activeLines.cast<RentedNumber?>().firstWhere(
            (n) =>
                n != null &&
                TelnyxTelecomProvider.normalizePhoneE164(n.phoneNumber) == cleanFrom,
            orElse: () => null,
          );
    }

    final lineVoice = line != null
        ? line.remainingVoiceMinutes
        : activeLines.fold<int>(0, (sum, n) => sum + n.remainingVoiceMinutes);
    final lineSms = line != null
        ? line.remainingSmsCount
        : activeLines.fold<int>(0, (sum, n) => sum + n.remainingSmsCount);

    final uid = user?.id ?? '';
    final packVoice = (user?.talkVoiceMinutes ?? 0) > 0
        ? user!.talkVoiceMinutes
        : (uid.isNotEmpty ? firestore.getLocalPackVoiceMinutes(uid) : 0);
    final packSms = (user?.talkSmsCount ?? 0) > 0
        ? user!.talkSmsCount
        : (uid.isNotEmpty ? firestore.getLocalPackSmsCount(uid) : 0);

    final walletVoice = (walletBal / _ratePerMinuteUsd).floor();
    final walletSms = (walletBal / 0.02).floor();

    return TalkCapacity(
      lineVoiceMinutes: lineVoice,
      packVoiceMinutes: packVoice,
      walletVoiceMinutes: walletVoice,
      lineSmsCount: lineSms,
      packSmsCount: packSms,
      walletSmsCount: walletSms,
      matchedLine: line ?? (activeLines.isNotEmpty ? activeLines.first : null),
    );
  }

  @override
  ActiveCallState? build() {
    final voip = TelnyxVoipService.instance;
    voip.onIncomingInvite = _handleIncomingVoipInvite;
    voip.onCallStateChanged = _handleVoipCallStateChanged;
    voip.onRemoteBye = (_) {
      if (state != null) {
        unawaited(endCall(fromRemote: true));
      }
    };
    voip.onError = (msg) {
      final clean = msg.replaceAll(RegExp(r'telnyx', caseSensitive: false), 'carrier');
      if (state != null && state!.status != CallStatus.connected) {
        unawaited(
          endCall(
            fromRemote: true,
            reason: 'Call could not connect: $clean',
          ),
        );
      } else if (state == null) {
        rootScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('Voice connection notice: $clean')),
        );
      }
    };

    ref.onDispose(() {
      _timer?.cancel();
      _callDocSub?.cancel();
    });
    return null;
  }

  Future<bool> ensureVoipReady({String? callerNumber}) async {
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) return false;
    final telecom = ref.read(telecomServiceProvider);
    final firestore = ref.read(firestoreServiceProvider);
    final numbers = ref.read(userNumbersStreamProvider).value ?? [];
    final fallbackNum = callerNumber?.trim().isNotEmpty == true
        ? callerNumber!.trim()
        : (numbers.where((n) => n.isActive && n.supportsVoice).firstOrNull?.phoneNumber ?? '');

    return TelnyxVoipService.instance.ensureConnected(
      telecom: telecom,
      firestore: firestore,
      userId: user.id,
      callerName: user.fullName.isNotEmpty ? user.fullName : 'Simsdey User',
      callerNumber: fallbackNum,
    );
  }

  void _handleIncomingVoipInvite(IncomingInviteParams invite) {
    final fromNum = invite.callerIdNumber?.trim() ?? 'Unknown';
    final toNum = invite.calleeIdNumber?.trim() ?? '';
    final callerName = (invite.callerIdName?.trim().isNotEmpty == true)
        ? invite.callerIdName!.trim()
        : fromNum;
    final user = ref.read(currentUserProvider);
    final userId = user?.id ?? '';
    final callId = invite.callID?.trim().isNotEmpty == true
        ? invite.callID!.trim()
        : 'call-in-${DateTime.now().millisecondsSinceEpoch}';

    _timer?.cancel();
    _activeBridgeControlId = null;
    _activeFromLineId = null;
    _endingCall = false;
    _firstMinuteBilled = false;
    _billedMinutes = 0;
    _billedUsd = 0.0;

    state = ActiveCallState(
      callId: callId,
      callerNumber: fromNum,
      recipientNumber: toNum,
      contactName: callerName,
      direction: CallDirection.incoming,
      status: CallStatus.ringing,
      durationSeconds: 0,
      ratePerMinute: 0.0,
      maxAllowedSeconds: _maxIncomingCallSecs,
    );

    if (userId.isNotEmpty) {
      unawaited(
        ref.read(firestoreServiceProvider).addCallRecord(
              CallRecord(
                id: callId,
                userId: userId,
                fromNumber: fromNum,
                toNumber: toNum,
                contactName: callerName,
                direction: CallDirection.incoming,
                status: CallStatus.ringing,
                startedAt: DateTime.now(),
                ratePerMinute: 0.0,
                provider: 'telnyx_webrtc',
              ),
            ),
      );
    }

    _onIncomingCallNavigate?.call();
  }

  void _handleVoipCallStateChanged(CallState callState, Call call) {
    if (state == null) return;
    if (callState == CallState.active && state!.status != CallStatus.connected) {
      state = state!.copyWith(status: CallStatus.connected);
      _onCallConnected();
    } else if (callState == CallState.ringing &&
        state!.status != CallStatus.connected &&
        state!.status != CallStatus.ringing) {
      state = state!.copyWith(status: CallStatus.ringing);
    } else if (callState == CallState.done ||
        callState == CallState.dropped ||
        callState == CallState.error) {
      unawaited(endCall(fromRemote: true));
    }
  }

  void _onCallConnected() {
    if (state == null) return;
    if (state!.direction == CallDirection.outgoing && !_firstMinuteBilled) {
      _firstMinuteBilled = true;
      unawaited(_chargeMinuteUpfrontOrCutoff());
    }
    _startDurationTimer();
  }

  Future<void> _chargeMinuteUpfrontOrCutoff() async {
    final cur = state;
    if (cur == null || cur.direction != CallDirection.outgoing || _endingCall) return;

    final user = ref.read(currentUserProvider);
    final userId = user?.id ?? '';
    if (userId.isEmpty) {
      await endCall(reason: 'Account session ended.');
      return;
    }

    final firestore = ref.read(firestoreServiceProvider);
    bool charged = false;
    double minuteCost = 0.0;

    // Priority: 1. Line Starter Mins (US/CA/UK) -> 2. User Talk Pack Mins (US/CA/UK) -> 3. Wallet PAYG
    final lineId = _activeFromLineId;
    if (_activeSupportsCredits && lineId != null && lineId.isNotEmpty) {
      charged = await firestore.consumeLineVoiceMinute(lineId);
    }
    if (_activeSupportsCredits && !charged) {
      charged = await firestore.consumePackVoiceMinute(userId);
    }
    if (!charged) {
      final walletBal = ref.read(walletStreamProvider).value?.balance ?? 0.0;
      if (walletBal >= _activeCallRateUsd) {
        charged = await ref.read(walletControllerProvider.notifier).deduct(
              amount: _activeCallRateUsd,
              type: TransactionType.callCharge,
              description: 'Call minute #${_billedMinutes + 1} to ${cur.recipientNumber}',
              referenceId: cur.callId,
            );
        if (charged) {
          minuteCost = _activeCallRateUsd;
        }
      }
    }

    if (!charged) {
      await endCall(reason: 'Call ended: talk credits or wallet balance exhausted.');
      return;
    }

    _billedMinutes += 1;
    _billedUsd = double.parse((_billedUsd + minuteCost).toStringAsFixed(2));
    if (state != null) {
      state = state!.copyWith(
        billedMinutes: _billedMinutes,
        billedUsd: _billedUsd,
      );
    }
  }

  void _startDurationTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final cur = state;
      if (cur == null || cur.status != CallStatus.connected || _endingCall) return;

      final nextSec = cur.durationSeconds + 1;
      state = cur.copyWith(durationSeconds: nextSec);

      final maxSecs = cur.maxAllowedSeconds;
      if (maxSecs != null && nextSec >= maxSecs) {
        unawaited(
          endCall(
            reason: cur.direction == CallDirection.outgoing
                ? 'Call ended: maximum paid talk time reached.'
                : 'Incoming call reached 30-minute safety limit.',
          ),
        );
        return;
      }

      if (cur.direction == CallDirection.outgoing && nextSec > 0 && nextSec % 60 == 0) {
        unawaited(_chargeMinuteUpfrontOrCutoff());
      }
    });
  }

  Future<bool> startOutgoingCall({
    required String fromNumber,
    required String toNumber,
    String callbackPhone = '',
    String contactName = '',
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) {
      throw Exception('Please sign in before placing a call.');
    }

    final cleanFrom = TelnyxTelecomProvider.normalizePhoneE164(fromNumber);
    final cleanTo = TelnyxTelecomProvider.normalizePhoneE164(toNumber);
    final cleanCallback = callbackPhone.trim().isNotEmpty
        ? TelnyxTelecomProvider.normalizePhoneE164(callbackPhone)
        : '';

    final quote = OutboundDestinationPricing.quote(cleanTo);
    if (!quote.allowed) {
      throw Exception(quote.blockReason ?? 'Calls to this destination are not permitted.');
    }
    if (cleanCallback.isNotEmpty) {
      final cbQuote = OutboundDestinationPricing.quote(cleanCallback);
      if (!cbQuote.allowed) {
        throw Exception(cbQuote.blockReason ?? 'Callback bridge number is not permitted.');
      }
    }

    final cap = computeTalkCapacity(fromNumber: cleanFrom);
    final walletBal = ref.read(walletStreamProvider).value?.balance ?? 0.0;
    final walletMinsForDest = (walletBal / quote.voiceRateUsd).floor();
    final availableMinsForDest = quote.supportsCredits
        ? (cap.lineVoiceMinutes + cap.packVoiceMinutes + walletMinsForDest)
        : walletMinsForDest;

    if (availableMinsForDest < 1) {
      if (quote.supportsCredits) {
        throw Exception(
          'No voice minutes remaining (\$0.05/min). Top up your wallet or buy a Talk & Text Boost pack.',
        );
      }
      throw Exception(
        'Insufficient Wallet balance for ${quote.label} (\$${quote.voiceRateUsd.toStringAsFixed(2)}/min PAYG). Top up your wallet to call internationally.',
      );
    }

    final maxCallSeconds = math.min(availableMinsForDest * 60, _maxSingleCallSecs);
    final telecom = ref.read(telecomServiceProvider);
    final firestore = ref.read(firestoreServiceProvider);

    _endingCall = false;
    _firstMinuteBilled = false;
    _billedMinutes = 0;
    _billedUsd = 0.0;
    _activeFromLineId = cap.matchedLine?.id;
    _activeCallRateUsd = quote.voiceRateUsd;
    _activeSupportsCredits = quote.supportsCredits;

    // 1. Primary path: Direct In-App WebRTC VoIP call (works globally on Wi-Fi / 4G)
    if (cleanCallback.isEmpty) {
      final ready = await ensureVoipReady(callerNumber: cleanFrom);
      if (!ready) {
        throw Exception('Unable to connect in-app voice line. Check your internet connection and try again.');
      }

      final callDocId = 'call_${DateTime.now().millisecondsSinceEpoch}';
      final clientState = jsonEncode({
        'userId': user.id,
        'callDocId': callDocId,
        'fromNumber': cleanFrom,
        'toNumber': cleanTo,
      });

      final webRtcCall = TelnyxVoipService.instance.startOutboundCall(
        callerName: user.fullName.isNotEmpty ? user.fullName : cleanFrom,
        fromNumber: cleanFrom,
        toNumber: cleanTo,
        clientState: clientState,
      );

      _activeBridgeControlId = null;
      final callId = webRtcCall.callId ?? callDocId;
      await firestore.addCallRecord(
        CallRecord(
          id: callId,
          userId: user.id,
          fromNumber: cleanFrom,
          toNumber: cleanTo,
          contactName: contactName.isNotEmpty ? contactName : cleanTo,
          direction: CallDirection.outgoing,
          status: CallStatus.ringing,
          startedAt: DateTime.now(),
          ratePerMinute: quote.voiceRateUsd,
          provider: 'telnyx_webrtc',
        ),
      );

      state = ActiveCallState(
        callId: callId,
        callerNumber: cleanFrom,
        recipientNumber: cleanTo,
        contactName: contactName.isNotEmpty ? contactName : cleanTo,
        direction: CallDirection.outgoing,
        status: CallStatus.ringing,
        durationSeconds: 0,
        ratePerMinute: quote.voiceRateUsd,
        maxAllowedSeconds: maxCallSeconds,
      );
      return true;
    }

    // 2. Optional PSTN Call-Through Bridge fallback
    final CallRecord callRec;
    if (telecom is MultiSupplierTelecomProvider) {
      callRec = await telecom.initiateCall(
        userId: user.id,
        fromNumber: cleanFrom,
        toNumber: cleanTo,
        contactName: contactName,
        callbackPhone: cleanCallback,
      );
    } else {
      callRec = await telecom.initiateCall(
        userId: user.id,
        fromNumber: cleanFrom,
        toNumber: cleanTo,
        contactName: contactName,
      );
    }

    _activeBridgeControlId = callRec.provider;
    await firestore.addCallRecord(callRec);

    state = ActiveCallState(
      callId: callRec.id,
      callerNumber: cleanFrom,
      recipientNumber: cleanTo,
      contactName: contactName.isNotEmpty ? contactName : cleanTo,
      direction: CallDirection.outgoing,
      status: CallStatus.ringing,
      durationSeconds: 0,
      ratePerMinute: quote.voiceRateUsd,
      maxAllowedSeconds: maxCallSeconds,
    );

    await _callDocSub?.cancel();
    _callDocSub = firestore.watchCallRecord(callRec.id).listen((live) {
      if (live == null || state == null) return;
      if (live.status == CallStatus.connected && state!.status != CallStatus.connected) {
        state = state!.copyWith(status: CallStatus.connected);
        _onCallConnected();
      } else if (live.status == CallStatus.ended || live.status == CallStatus.missed) {
        unawaited(endCall(fromRemote: true));
      }
    });

    return true;
  }

  void receiveIncomingCall({
    required String callerNumber,
    required String recipientNumber,
    String contactName = 'Incoming Caller',
  }) {
    _firstMinuteBilled = false;
    _billedMinutes = 0;
    _billedUsd = 0.0;
    state = ActiveCallState(
      callId: 'call-in-${DateTime.now().millisecondsSinceEpoch}',
      callerNumber: callerNumber,
      recipientNumber: recipientNumber,
      contactName: contactName,
      direction: CallDirection.incoming,
      status: CallStatus.ringing,
      durationSeconds: 0,
      maxAllowedSeconds: _maxIncomingCallSecs,
    );
  }

  void acceptIncomingCall() {
    if (state == null) return;
    final user = ref.read(currentUserProvider);
    final callerName = user?.fullName.isNotEmpty == true ? user!.fullName : 'Simsdey User';
    if (TelnyxVoipService.instance.hasActiveCall) {
      TelnyxVoipService.instance.acceptIncomingCall(
        callerName: callerName,
        recipientNumber: state!.recipientNumber,
      );
    }
    state = state!.copyWith(status: CallStatus.connected);
    _onCallConnected();
  }

  void toggleMute() {
    if (state == null) return;
    final next = !state!.isMuted;
    TelnyxVoipService.instance.setMuted(next);
    state = state!.copyWith(isMuted: next);
  }

  void toggleSpeaker() {
    if (state == null) return;
    final next = !state!.isSpeakerOn;
    TelnyxVoipService.instance.setSpeaker(next);
    state = state!.copyWith(isSpeakerOn: next);
  }

  void sendDtmf(String digit) {
    TelnyxVoipService.instance.sendDtmf(digit);
  }

  Future<void> endCall({bool fromRemote = false, String? reason}) async {
    if (_endingCall || state == null) return;
    _endingCall = true;

    try {
      _timer?.cancel();
      _timer = null;
      await _callDocSub?.cancel();
      _callDocSub = null;

      final call = state!;
      final totalBilledUsd = _billedUsd;
      state = null;

      if (!fromRemote) {
        TelnyxVoipService.instance.hangupOrDecline();
        if (_activeBridgeControlId != null && _activeBridgeControlId!.isNotEmpty) {
          await ref.read(telecomServiceProvider).hangupCall(_activeBridgeControlId!);
        }
      }
      _activeBridgeControlId = null;
      _activeFromLineId = null;

      if (reason != null && reason.isNotEmpty) {
        rootScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(reason)),
        );
      }

      final user = ref.read(currentUserProvider);
      final userId = user?.id ?? '';

      // Minutes were billed minute-by-minute upfront via _chargeMinuteUpfrontOrCutoff().
      final record = CallRecord(
        id: call.callId,
        userId: userId,
        fromNumber: call.callerNumber,
        toNumber: call.recipientNumber,
        contactName: call.contactName,
        direction: call.direction,
        status: call.durationSeconds > 0
            ? CallStatus.ended
            : (call.direction == CallDirection.incoming ? CallStatus.declined : CallStatus.missed),
        startedAt: DateTime.now().subtract(Duration(seconds: call.durationSeconds)),
        endedAt: DateTime.now(),
        durationSeconds: call.durationSeconds,
        ratePerMinute: call.ratePerMinute,
        totalCost: totalBilledUsd,
        provider: 'telnyx_webrtc',
      );

      await ref.read(firestoreServiceProvider).addCallRecord(record);
    } finally {
      _endingCall = false;
      _firstMinuteBilled = false;
      _billedMinutes = 0;
      _billedUsd = 0.0;
    }
  }
}

final activeCallProvider = NotifierProvider<ActiveCallNotifier, ActiveCallState?>(ActiveCallNotifier.new);
