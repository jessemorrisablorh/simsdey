import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/security_settings_model.dart';
import '../services/security_storage_service.dart';

class SecurityNotifier extends Notifier<SecuritySettings> {
  @override
  SecuritySettings build() {
    // React to user auth state changes
    final user = ref.watch(currentUserProvider);
    final userId = user?.id;

    if (userId == null || userId.isEmpty) {
      return const SecuritySettings(
        isLockEnabled: false,
        lockType: SecurityLockType.none,
        pinCode: null,
        lockOnExit: false,
      );
    }

    // Restore settings asynchronously for the authenticated user
    Future.microtask(() {
      if (ref.mounted) {
        _restoreSettings(userId);
      }
    });

    return const SecuritySettings(
      isLockEnabled: false,
      lockType: SecurityLockType.none,
      pinCode: null,
      lockOnExit: false,
    );
  }

  String? get _currentUserId => ref.read(currentUserProvider)?.id;

  Future<void> _restoreSettings(String userId) async {
    final loaded = await SecurityStorageService.loadSettings(userId);
    if (ref.mounted) {
      state = loaded;
    }
  }

  void reset() {
    state = const SecuritySettings(
      isLockEnabled: false,
      lockType: SecurityLockType.none,
      pinCode: null,
      lockOnExit: false,
    );
  }

  Future<void> toggleLock(bool enabled) async {
    if (!enabled) {
      state = state.copyWith(
        isLockEnabled: false,
        lockType: SecurityLockType.none,
      );
    } else {
      state = state.copyWith(
        isLockEnabled: true,
        lockType: state.lockType == SecurityLockType.none
            ? (state.pinCode != null ? SecurityLockType.pin : SecurityLockType.pin)
            : state.lockType,
      );
    }
    await SecurityStorageService.saveSettings(state, _currentUserId);
  }

  Future<void> setLockType(SecurityLockType type) async {
    state = state.copyWith(
      lockType: type,
      isLockEnabled: type != SecurityLockType.none,
    );
    await SecurityStorageService.saveSettings(state, _currentUserId);
  }

  Future<bool> setPin(String pin) async {
    if (pin.length != 4 || int.tryParse(pin) == null) {
      return false;
    }
    state = state.copyWith(
      pinCode: pin,
      lockType: SecurityLockType.pin,
      isLockEnabled: true,
    );
    await SecurityStorageService.saveSettings(state, _currentUserId);
    return true;
  }

  bool verifyPin(String enteredPin) {
    if (state.pinCode == null) return false;
    return state.pinCode == enteredPin;
  }
}

final securityProvider =
    NotifierProvider<SecurityNotifier, SecuritySettings>(SecurityNotifier.new);

/// Controls whether the app is currently locked behind the security barrier.
/// Independent of securityProvider to completely prevent circular dependencies.
class AppLockController extends Notifier<bool> {
  @override
  bool build() {
    // Defaults to true (locked). AppLockWrapper only displays the lock screen
    // if a user is authenticated and security.isLockEnabled is also true.
    return true;
  }

  void lock() {
    state = true;
  }

  void unlock() {
    state = false;
  }
}

final appLockControllerProvider =
    NotifierProvider<AppLockController, bool>(AppLockController.new);
