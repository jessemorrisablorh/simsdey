import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/connectivity_service.dart';

class ConnectivityListenerWrapper extends ConsumerStatefulWidget {
  final Widget child;

  const ConnectivityListenerWrapper({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<ConnectivityListenerWrapper> createState() =>
      _ConnectivityListenerWrapperState();
}

class _ConnectivityListenerWrapperState
    extends ConsumerState<ConnectivityListenerWrapper> {
  bool? _wasOffline;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkInitialState();
    });
  }

  Future<void> _checkInitialState() async {
    final service = ref.read(connectivityServiceProvider);
    final isOnline = await service.checkConnectivity();
    if (!mounted) return;

    if (!isOnline) {
      _wasOffline = true;
      _showOfflineSnackBar();
    } else {
      _wasOffline = false;
    }
  }

  void _showOfflineSnackBar() {
    rootScaffoldMessengerKey.currentState?.removeCurrentSnackBar();
    rootScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(40),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No Internet Connection',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Your device is offline. Reconnecting...',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFDC2626), // High-visibility crimson red
        duration: const Duration(days: 365), // Stays indefinitely while offline!
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        action: SnackBarAction(
          label: 'Retry',
          textColor: Colors.white,
          onPressed: () {
            ref.read(connectivityServiceProvider).checkConnectivity();
          },
        ),
      ),
    );
  }

  void _showBackOnlineSnackBar() {
    // 1. Immediately dismiss persistent offline SnackBar
    rootScaffoldMessengerKey.currentState?.removeCurrentSnackBar();

    // 2. Present 'You are back online' notification with auto-dismiss
    rootScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(40),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'You are back online',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981), // Emerald green
        duration: const Duration(seconds: 4), // Auto-dismisses after 4s
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listen reactively to connection changes
    ref.listen<AsyncValue<bool>>(isConnectedStreamProvider, (previous, next) {
      final isOnline = next.value;
      if (isOnline == null) return;

      if (!isOnline) {
        // Transitioned to OFFLINE
        _wasOffline = true;
        _showOfflineSnackBar();
      } else {
        // Transitioned to ONLINE
        if (_wasOffline == true) {
          _wasOffline = false;
          _showBackOnlineSnackBar();
        } else {
          _wasOffline = false;
        }
      }
    });

    return widget.child;
  }
}
