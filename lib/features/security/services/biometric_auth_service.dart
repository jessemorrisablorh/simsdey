import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class BiometricAuthService {
  static final LocalAuthentication _auth = LocalAuthentication();

  /// Check if device hardware and OS support biometric authentication
  static Future<bool> isBiometricsAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      final availableBiometrics = await _auth.getAvailableBiometrics();
      return canCheck || isSupported || availableBiometrics.isNotEmpty;
    } catch (e) {
      debugPrint('[BiometricAuth] Error checking biometrics: $e');
      // Do not prematurely block - allow authenticate attempt
      return true;
    }
  }

  /// Get list of available biometrics (face, fingerprint, iris)
  static Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (e) {
      debugPrint('[BiometricAuth] Error getting biometrics: $e');
      return [];
    }
  }

  /// Detect whether the primary biometric on this device is Face ID or Fingerprint
  static Future<String> getBiometricLabel() async {
    try {
      final types = await getAvailableBiometrics();
      if (types.contains(BiometricType.face)) {
        return 'Face ID';
      } else if (types.contains(BiometricType.fingerprint)) {
        return 'Fingerprint';
      } else if (types.contains(BiometricType.iris)) {
        return 'Iris Scan';
      }
    } catch (_) {}
    return 'Face ID / Fingerprint';
  }

  /// Check if device has Face ID
  static Future<bool> hasFaceId() async {
    try {
      final types = await getAvailableBiometrics();
      return types.contains(BiometricType.face);
    } catch (_) {
      return false;
    }
  }

  /// Check if device has Fingerprint
  static Future<bool> hasFingerprint() async {
    try {
      final types = await getAvailableBiometrics();
      return types.contains(BiometricType.fingerprint);
    } catch (_) {
      return false;
    }
  }

  /// Authenticate using device biometrics (Face ID or Fingerprint)
  static Future<bool> authenticate({
    String reason = 'Scan your Face ID or Fingerprint to unlock Simsdey',
  }) async {
    try {
      // 1. Primary authentication attempt with sticky session
      final authenticated = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // Allows Face ID / Touch ID / Fingerprint with device pass fallback
          useErrorDialogs: true,
          sensitiveTransaction: true,
        ),
      );
      return authenticated;
    } on PlatformException catch (e) {
      debugPrint('[BiometricAuth] PlatformException: ${e.code} - ${e.message}');
      // Fallback without sensitiveTransaction if platform rejected options
      try {
        final fallback = await _auth.authenticate(
          localizedReason: reason,
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
            useErrorDialogs: true,
          ),
        );
        return fallback;
      } catch (e2) {
        debugPrint('[BiometricAuth] Secondary authentication failed: $e2');
        return false;
      }
    } catch (e) {
      debugPrint('[BiometricAuth] General exception: $e');
      return false;
    }
  }

  /// Stop any ongoing biometric authentication
  static Future<void> stopAuthentication() async {
    try {
      await _auth.stopAuthentication();
    } catch (_) {}
  }
}
