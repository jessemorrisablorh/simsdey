import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'connectivity_service.dart';

/// Manages Firebase Cloud Messaging subscriptions (`user_<userId>`) and
/// foreground/background notification routing for incoming SMS and Voice Calls.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  bool _initialized = false;
  String? _subscribedUserId;
  StreamSubscription<RemoteMessage>? _fgSub;
  StreamSubscription<RemoteMessage>? _openSub;

  void Function(String route)? _navigateCallback;
  VoidCallback? _onIncomingCallSignal;

  void configureHandlers({
    required void Function(String route) onNavigate,
    VoidCallback? onIncomingCallSignal,
  }) {
    _navigateCallback = onNavigate;
    _onIncomingCallSignal = onIncomingCallSignal;
  }

  Future<void> syncUserSubscription(String? userId) async {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    final cleanUid = userId?.trim() ?? '';

    try {
      await _ensureInitialized();
      final messaging = FirebaseMessaging.instance;

      if (_subscribedUserId != null &&
          _subscribedUserId!.isNotEmpty &&
          _subscribedUserId != cleanUid) {
        try {
          await messaging.unsubscribeFromTopic('user_$_subscribedUserId');
        } catch (_) {}
        _subscribedUserId = null;
      }

      if (cleanUid.isNotEmpty && _subscribedUserId != cleanUid) {
        await messaging.subscribeToTopic('user_$cleanUid');
        _subscribedUserId = cleanUid;
      }
    } catch (e) {
      debugPrint('[PushNotificationService] sync notice: $e');
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized || kIsWeb || Firebase.apps.isEmpty) return;
    _initialized = true;

    final messaging = FirebaseMessaging.instance;
    try {
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('[PushNotificationService] permission notice: $e');
    }

    _fgSub?.cancel();
    _fgSub = FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    _openSub?.cancel();
    _openSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    try {
      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        _handleNotificationTap(initial);
      }
    } catch (_) {}
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type']?.toString() ?? '';

    if (type == 'INCOMING_CALL') {
      _onIncomingCallSignal?.call();
      return;
    }

    if (type == 'INCOMING_SMS') {
      final convId = data['conversationId']?.toString() ?? '';
      final fromNumber = data['fromNumber']?.toString() ?? '';
      final title = message.notification?.title ?? 'New SMS from $fromNumber';
      final body = message.notification?.body ?? '';

      rootScaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.primaryDark,
          duration: const Duration(seconds: 5),
          content: Text(
            body.isNotEmpty ? '$title: $body' : title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          action: convId.isNotEmpty
              ? SnackBarAction(
                  label: 'OPEN',
                  textColor: Colors.white,
                  onPressed: () {
                    _navigateCallback?.call(
                      '/chat/$convId?contactNumber=${Uri.encodeComponent(fromNumber)}',
                    );
                  },
                )
              : null,
        ),
      );
    }
  }

  void _handleNotificationTap(RemoteMessage message) {
    final data = message.data;
    final type = data['type']?.toString() ?? '';
    if (type == 'INCOMING_SMS') {
      final convId = data['conversationId']?.toString() ?? '';
      final fromNumber = data['fromNumber']?.toString() ?? '';
      if (convId.isNotEmpty) {
        _navigateCallback?.call(
          '/chat/$convId?contactNumber=${Uri.encodeComponent(fromNumber)}',
        );
      } else {
        _navigateCallback?.call('/sms');
      }
    } else if (type == 'INCOMING_CALL') {
      _onIncomingCallSignal?.call();
      _navigateCallback?.call('/dialpad');
    } else {
      final actionRoute = data['actionRoute']?.toString() ?? '';
      if (actionRoute.isNotEmpty) {
        _navigateCallback?.call(actionRoute);
      }
    }
  }
}
