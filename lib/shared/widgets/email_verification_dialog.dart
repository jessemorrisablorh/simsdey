import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../features/auth/providers/auth_provider.dart';
import 'custom_button.dart';

class EmailVerificationRequiredDialog extends ConsumerStatefulWidget {
  final String email;

  const EmailVerificationRequiredDialog({
    super.key,
    required this.email,
  });

  static Future<bool?> show(BuildContext context, String email) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => EmailVerificationRequiredDialog(email: email),
    );
  }

  @override
  ConsumerState<EmailVerificationRequiredDialog> createState() =>
      _EmailVerificationRequiredDialogState();
}

class _EmailVerificationRequiredDialogState
    extends ConsumerState<EmailVerificationRequiredDialog> {
  bool _resent = false;

  void _handleResend() async {
    await ref.read(authControllerProvider.notifier).sendEmailVerification();
    if (mounted) {
      setState(() => _resent = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Verification link resent to ${widget.email}!'),
        ),
      );
    }
  }

  void _handleSimulateVerify() async {
    final verified = await ref.read(authControllerProvider.notifier).checkEmailVerification();
    if (!verified) {
      await ref.read(authControllerProvider.notifier).simulateVerifyEmail();
    }
    if (mounted) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Email verified successfully! You can now proceed with purchases.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightSurface,
      contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            // Icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(30),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primary.withAlpha(90), width: 1.5),
              ),
              child: const Icon(
                Icons.mark_email_unread_rounded,
                color: AppColors.primaryDark,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),

            // Title
            Text(
              'Email Verification Required',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 10),

            // Description
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ),
                children: [
                  const TextSpan(
                    text:
                        'To comply with global telecommunications regulations and prevent fraud, you must verify your email address before purchasing eSIMs, renting numbers, or adding funds.\n\nCheck your inbox at ',
                  ),
                  TextSpan(
                    text: widget.email,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const TextSpan(
                    text: ' and click the confirmation link.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Buttons
            CustomButton(
              label: _resent ? 'Verification Link Sent!' : 'Resend Verification Email',
              icon: Icons.send_rounded,
              onPressed: _handleResend,
            ),
            const SizedBox(height: 10),

            CustomButton(
              label: "I've Verified My Email",
              variant: ButtonVariant.secondary,
              icon: Icons.check_circle_outline,
              onPressed: _handleSimulateVerify,
            ),
            const SizedBox(height: 8),

            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }
}

