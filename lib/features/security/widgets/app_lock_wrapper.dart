import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/security_provider.dart';
import '../screens/app_lock_screen.dart';

class AppLockWrapper extends ConsumerStatefulWidget {
  final Widget child;

  const AppLockWrapper({super.key, required this.child});

  @override
  ConsumerState<AppLockWrapper> createState() => _AppLockWrapperState();
}

class _AppLockWrapperState extends ConsumerState<AppLockWrapper>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Only lock when the app is actually placed in background (paused)
    // Avoid locking on inactive state which triggers during system Face ID / biometric dialogs
    if (state == AppLifecycleState.paused) {
      final user = ref.read(currentUserProvider);
      // ONLY lock if an authenticated user is currently logged in
      if (user != null) {
        final security = ref.read(securityProvider);
        if (security.isLockEnabled && security.lockOnExit) {
          ref.read(appLockControllerProvider.notifier).lock();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isLocked = ref.watch(appLockControllerProvider);
    final security = ref.watch(securityProvider);

    // CRITICAL: App lock screen MUST ONLY be presented when:
    // 1. A user is actively signed in (user != null) and not blocked
    // 2. Lock is enabled in settings (security.isLockEnabled == true)
    // 3. The app is in locked state (isLocked == true)
    final showLock = user != null && !user.isBlocked && security.isLockEnabled && isLocked;

    return Stack(
      children: [
        widget.child,
        if (showLock)
          const Positioned.fill(
            child: AppLockScreen(),
          ),
      ],
    );
  }
}
