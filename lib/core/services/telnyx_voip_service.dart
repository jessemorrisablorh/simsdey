import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:telnyx_webrtc/model/connection_status.dart';
import 'package:telnyx_webrtc/telnyx_webrtc.dart';
import 'package:telnyx_webrtc/utils/logging/log_level.dart';
import 'firestore_service.dart';
import 'telecom_service.dart';

/// Singleton manager for Telnyx WebRTC in-app VoIP calls (outbound & inbound).
class TelnyxVoipService {
  TelnyxVoipService._();

  static final TelnyxVoipService instance = TelnyxVoipService._();

  TelnyxClient? _client;
  Call? _currentCall;
  IncomingInviteParams? _pendingInvite;
  String? _connectedUserId;
  String? _sipUsername;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  Future<bool>? _connectInFlight;
  Completer<bool>? _readyCompleter;

  final StreamController<ConnectionStatus> _statusController =
      StreamController<ConnectionStatus>.broadcast();

  Stream<ConnectionStatus> get statusStream => _statusController.stream;
  ConnectionStatus get status => _status;
  bool get isReady => _status == ConnectionStatus.clientReady;
  String? get sipUsername => _sipUsername;
  bool get hasActiveCall => _currentCall != null || _pendingInvite != null;

  void Function(IncomingInviteParams invite)? onIncomingInvite;
  void Function(CallState state, Call call)? onCallStateChanged;
  void Function(String? callId)? onRemoteBye;
  void Function(String message)? onError;

  void _updateStatus(ConnectionStatus next) {
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
    if (next == ConnectionStatus.clientReady &&
        _readyCompleter != null &&
        !_readyCompleter!.isCompleted) {
      _readyCompleter!.complete(true);
    }
  }

  Future<bool> ensureConnected({
    required TelecomProviderInterface telecom,
    required FirestoreService firestore,
    required String userId,
    String callerName = 'Simsdey User',
    String callerNumber = '',
  }) async {
    if (kIsWeb || userId.trim().isEmpty) return false;
    if (_client != null && isReady && _connectedUserId == userId) {
      return true;
    }
    if (_connectInFlight != null) {
      return _connectInFlight!;
    }

    final completer = Completer<bool>();
    _connectInFlight = completer.future;

    try {
      final session = await telecom.fetchWebRtcSession();
      final token = session['token']?.trim() ?? '';
      final sipUser = session['sipUsername']?.trim() ?? '';
      if (token.isEmpty) {
        throw Exception('Voice Carrier: Empty VoIP session token.');
      }

      _sipUsername = sipUser;
      _connectedUserId = userId;

      if (sipUser.isNotEmpty) {
        await firestore.syncUserSipUsername(userId, sipUser);
      }

      if (_client == null) {
        _client = TelnyxClient();
        _wireClient(_client!);
      } else if (_status != ConnectionStatus.disconnected) {
        _client!.disconnect();
      }

      _readyCompleter = Completer<bool>();
      _client!.connectWithToken(
        TokenConfig(
          sipToken: token,
          sipCallerIDName: callerName.isNotEmpty ? callerName : 'Simsdey User',
          sipCallerIDNumber: callerNumber,
          debug: kDebugMode,
          logLevel: kDebugMode ? LogLevel.info : LogLevel.error,
          autoReconnect: true,
          region: Region.auto,
          fallbackOnRegionFailure: true,
        ),
      );

      final ready = await _readyCompleter!.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => _status == ConnectionStatus.clientReady,
      );
      completer.complete(ready);
      return ready;
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e);
      }
      rethrow;
    } finally {
      _connectInFlight = null;
    }
  }

  void _wireClient(TelnyxClient client) {
    client.onConnectionStateChanged = (ConnectionStatus next) {
      _updateStatus(next);
    };

    client.onTelnyxError = (Object event) {
      debugPrint('[TelnyxVoipService] SDK error: $event');
      if (_readyCompleter != null && !_readyCompleter!.isCompleted) {
        _readyCompleter!.complete(false);
      }
      onError?.call(event.toString());
    };

    client.onSocketMessageReceived = (TelnyxMessage message) {
      switch (message.socketMethod) {
        case SocketMethod.invite:
          final invite = message.message.inviteParams;
          if (invite != null) {
            _pendingInvite = invite;
            onIncomingInvite?.call(invite);
          }
          break;
        case SocketMethod.bye:
          final byeCallId = message.message.byeParams?.callID;
          _pendingInvite = null;
          _currentCall = null;
          onRemoteBye?.call(byeCallId);
          break;
        default:
          break;
      }
    };
  }

  void _attachCallHandler(Call call) {
    _currentCall = call;
    call.callHandler.onCallStateChanged = (CallState callState) {
      if (callState == CallState.done ||
          callState == CallState.dropped ||
          callState == CallState.error) {
        if (_currentCall?.callId == call.callId) {
          _currentCall = null;
        }
      }
      onCallStateChanged?.call(callState, call);
    };
  }

  Call startOutboundCall({
    required String callerName,
    required String fromNumber,
    required String toNumber,
    required String clientState,
  }) {
    final client = _client;
    if (client == null || !isReady) {
      throw Exception('Voice Carrier: VoIP connection is not ready yet.');
    }
    final call = client.newInvite(
      callerName,
      fromNumber,
      toNumber,
      clientState,
    );
    _attachCallHandler(call);
    return call;
  }

  Call acceptIncomingCall({
    required String callerName,
    required String recipientNumber,
    String clientState = '',
  }) {
    final client = _client;
    final invite = _pendingInvite;
    if (client == null || invite == null) {
      throw Exception('No active incoming call invitation to answer.');
    }
    final call = client.acceptCall(
      invite,
      callerName,
      recipientNumber,
      clientState,
    );
    _pendingInvite = null;
    _attachCallHandler(call);
    return call;
  }

  void hangupOrDecline() {
    try {
      if (_currentCall != null) {
        _currentCall!.endCall();
        _currentCall = null;
      } else if (_pendingInvite?.callID != null) {
        final offer = _client?.getCallOrNull(_pendingInvite!.callID!);
        offer?.endCall();
      }
    } catch (e) {
      debugPrint('[TelnyxVoipService] hangup notice: $e');
    } finally {
      _pendingInvite = null;
      _currentCall = null;
    }
  }

  void setMuted(bool muted) {
    try {
      _currentCall?.setMuteState(muted);
    } catch (_) {}
  }

  void setSpeaker(bool speakerOn) {
    try {
      _currentCall?.enableSpeakerPhone(speakerOn);
    } catch (_) {}
  }

  void sendDtmf(String digit) {
    try {
      _currentCall?.dtmf(digit);
    } catch (_) {}
  }

  void disconnect() {
    try {
      hangupOrDecline();
      _client?.disconnect();
    } catch (_) {}
    _connectedUserId = null;
    _sipUsername = null;
    _updateStatus(ConnectionStatus.disconnected);
  }
}
