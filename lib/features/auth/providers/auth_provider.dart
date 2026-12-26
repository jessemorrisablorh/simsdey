import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../security/providers/security_provider.dart';
import '../../security/services/security_storage_service.dart';
import '../models/user_model.dart';

final authStateProvider = StreamProvider<UserModel?>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.authStateChanges;
});

final currentUserProvider = Provider<UserModel?>((ref) {
  final asyncUser = ref.watch(authStateProvider);
  return asyncUser.value ?? ref.watch(authServiceProvider).currentUser;
});

class AuthController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> signIn(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(authServiceProvider).signInWithEmailAndPassword(email, password);
      AnalyticsService.instance.logLogin(method: 'email');
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
    required String country,
    String? referralCode,
  }) async {
    state = const AsyncValue.loading();
    try {
      // Clear any prior device security state so new account is completely isolated
      ref.read(securityProvider.notifier).reset();
      ref.read(appLockControllerProvider.notifier).unlock();
      await SecurityStorageService.clearLocalSettings(null);

      await ref.read(authServiceProvider).registerWithEmailAndPassword(
            email: email,
            password: password,
            fullName: fullName,
            country: country,
            referralCode: referralCode,
          );

      // Re-assert clean security state for the new user
      ref.read(securityProvider.notifier).reset();
      ref.read(appLockControllerProvider.notifier).unlock();

      AnalyticsService.instance.logSignUp(method: 'email', country: country);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    try {
      await ref.read(authServiceProvider).signInWithGoogle();
      AnalyticsService.instance.logLogin(method: 'google');
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    try {
      final currentUserId = ref.read(currentUserProvider)?.id;

      // 1. Immediately reset the in-memory security provider and unlock the barrier
      ref.read(securityProvider.notifier).reset();
      ref.read(appLockControllerProvider.notifier).unlock();

      // 2. Clear any lingering local security settings on this device
      await SecurityStorageService.clearLocalSettings(currentUserId);

      // 3. Complete auth sign out
      await ref.read(authServiceProvider).signOut();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> sendEmailVerification() async {
    state = const AsyncValue.loading();
    try {
      await ref.read(authServiceProvider).sendEmailVerification();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> checkEmailVerification() async {
    state = const AsyncValue.loading();
    try {
      final verified = await ref.read(authServiceProvider).reloadAndCheckEmailVerified();
      state = const AsyncValue.data(null);
      return verified;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<void> simulateVerifyEmail() async {
    state = const AsyncValue.loading();
    try {
      await ref.read(authServiceProvider).simulateVerifyEmail();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? country,
    String? profileImage,
  }) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(authServiceProvider).updateProfile(
            fullName: fullName,
            phoneNumber: phoneNumber,
            country: country,
            profileImage: profileImage,
          );
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> updatePassword(String newPassword) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(authServiceProvider).updatePassword(newPassword);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  void switchDemoRole(UserRole role) {
    ref.read(authServiceProvider).switchDemoUserRole(role);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AsyncValue<void>>(AuthController.new);
