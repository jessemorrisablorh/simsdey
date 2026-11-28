import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AuthErrorHelper {
  /// Translates authentication errors from FirebaseAuthException, FirebaseException,
  /// PlatformException, or generic exceptions into clear, actionable messages.
  static String format(dynamic error) {
    if (error == null) {
      return 'An unexpected authentication error occurred. Please try again.';
    }

    String code = '';
    String rawMessage = '';

    if (error is FirebaseAuthException) {
      code = error.code.toLowerCase().trim();
      rawMessage = error.message ?? '';
    } else if (error is FirebaseException) {
      code = error.code.toLowerCase().trim();
      rawMessage = error.message ?? '';
    } else {
      final str = error.toString();
      rawMessage = str;
      // Extract code like [firebase_auth/wrong-password] or code: "wrong-password"
      final regex = RegExp(r'''(?:firebase_auth/|code:\s*["']?)([a-z0-9_-]+)''');
      final match = regex.firstMatch(str.toLowerCase());
      if (match != null) {
        code = match.group(1) ?? '';
      }
    }

    final lowerMsg = rawMessage.toLowerCase();

    // 1. Email already exists / already in use
    if (code == 'email-already-in-use' ||
        code == 'email-already-exists' ||
        code == 'credential-already-in-use' ||
        code == 'account-exists-with-different-credential' ||
        lowerMsg.contains('email-already-in-use') ||
        lowerMsg.contains('email already in use') ||
        lowerMsg.contains('email already exists') ||
        lowerMsg.contains('email is already registered')) {
      return 'This email already exists. Please sign in or use another email address.';
    }

    // 2. Password is wrong
    if (code == 'wrong-password' ||
        lowerMsg.contains('wrong-password') ||
        lowerMsg.contains('wrong password') ||
        lowerMsg.contains('password is wrong') ||
        lowerMsg.contains('password is incorrect') ||
        lowerMsg.contains('incorrect password')) {
      return 'Wrong password. Please check your password and try again.';
    }

    // 3. Invalid credentials
    if (code == 'invalid-credential' ||
        code == 'invalid-credentials' ||
        lowerMsg.contains('invalid-credential') ||
        lowerMsg.contains('invalid credential') ||
        lowerMsg.contains('invalid credentials')) {
      return 'Invalid credentials. Please verify your email and password and try again.';
    }

    // 4. User not found
    if (code == 'user-not-found' ||
        lowerMsg.contains('user-not-found') ||
        lowerMsg.contains('user not found') ||
        lowerMsg.contains('no user record')) {
      return 'No account found with this email. Please check your email or create an account.';
    }

    // 5. Invalid email address
    if (code == 'invalid-email' ||
        lowerMsg.contains('invalid-email') ||
        lowerMsg.contains('invalid email') ||
        lowerMsg.contains('badly formatted')) {
      return 'The email address is invalid. Please enter a valid email address.';
    }

    // 6. Weak password
    if (code == 'weak-password' ||
        lowerMsg.contains('weak-password') ||
        lowerMsg.contains('password is too weak') ||
        lowerMsg.contains('weak password')) {
      return 'Password is too weak. Please use at least 8 characters.';
    }

    // 7. User disabled
    if (code == 'user-disabled' ||
        lowerMsg.contains('user-disabled') ||
        lowerMsg.contains('user has been disabled')) {
      return 'This account has been disabled. Please contact customer support.';
    }

    // 8. Too many requests / temporary lock
    if (code == 'too-many-requests' ||
        lowerMsg.contains('too-many-requests') ||
        lowerMsg.contains('too many attempts') ||
        lowerMsg.contains('temporarily disabled')) {
      return 'Too many failed attempts. Please wait a few moments and try again.';
    }

    // 9. Network failure
    if (code == 'network-request-failed' ||
        lowerMsg.contains('network-request-failed') ||
        lowerMsg.contains('network connection') ||
        lowerMsg.contains('network error')) {
      return 'Network connection failed. Please check your internet connection.';
    }

    // 10. Channel error (missing fields or native bridge interruption)
    if (code == 'channel-error' || lowerMsg.contains('channel-error')) {
      return 'Please make sure all required fields are filled out correctly.';
    }

    // 11. Operation not allowed
    if (code == 'operation-not-allowed') {
      return 'Email/Password sign-in is not enabled in Firebase Authentication.';
    }

    if (rawMessage.isNotEmpty) {
      return rawMessage
          .replaceAll(RegExp(r'\[.*?\]'), '')
          .replaceFirst('Exception: ', '')
          .trim();
    }

    return 'Authentication error occurred ($code). Please try again.';
  }

  /// Displays a customized, floating, high-visibility SnackBar for auth notifications & errors.
  static void showAuthSnackBar(
    BuildContext context, {
    dynamic error,
    String? message,
    bool isError = true,
  }) {
    final text = message ?? format(error);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        elevation: 6,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: isError ? AppColors.error : AppColors.primaryDark,
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
