import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/analytics_service.dart';
import 'core/services/push_notification_service.dart';
import 'core/services/telnyx_voip_service.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/calls/providers/call_provider.dart';
import 'features/numbers/providers/numbers_provider.dart';
import 'features/sms/providers/sms_provider.dart';
import 'features/navigation/app_router.dart';
import 'features/security/widgets/app_lock_wrapper.dart';
import 'shared/widgets/connectivity_listener_wrapper.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization notice: $e');
  }

  runApp(
    const ProviderScope(
      child: SimsdeyApp(),
    ),
  );
}

class SimsdeyApp extends ConsumerStatefulWidget {
  const SimsdeyApp({super.key});

  @override
  ConsumerState<SimsdeyApp> createState() => _SimsdeyAppState();
}

class _SimsdeyAppState extends ConsumerState<SimsdeyApp> {
  String _lastSyncedUid = '';
  bool _startupSmsSynced = false;

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final user = ref.watch(currentUserProvider);
    final numbers = ref.watch(userNumbersStreamProvider).value ?? [];
    final uid = user?.id ?? '';

    PushNotificationService.instance.configureHandlers(
      onNavigate: (route) => router.push(route),
      onIncomingCallSignal: () {
        ref.read(activeCallProvider.notifier).ensureVoipReady().catchError((_) => false);
      },
    );

    ref.read(activeCallProvider.notifier).setIncomingCallNavigator(() {
      router.push('/active-call');
    });

    if (uid != _lastSyncedUid) {
      _lastSyncedUid = uid;
      _startupSmsSynced = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        PushNotificationService.instance.syncUserSubscription(uid);
        AnalyticsService.instance.setUserId(uid.isEmpty ? null : uid);
        if (uid.isEmpty) {
          TelnyxVoipService.instance.disconnect();
        }
      });
    }

    final hasSmsNumber = numbers.any((n) => n.isActive && n.supportsSms);
    if (uid.isNotEmpty && hasSmsNumber && !_startupSmsSynced) {
      _startupSmsSynced = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(ref.read(smsControllerProvider.notifier).syncInboundSms());
      });
    }

    final hasVoiceNumber = numbers.any((n) => n.isActive && n.supportsVoice);
    if (uid.isNotEmpty && hasVoiceNumber && !TelnyxVoipService.instance.isReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(activeCallProvider.notifier).ensureVoipReady().catchError((_) => false);
      });
    }

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: router,
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      builder: (context, child) => ConnectivityListenerWrapper(
        child: AppLockWrapper(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
