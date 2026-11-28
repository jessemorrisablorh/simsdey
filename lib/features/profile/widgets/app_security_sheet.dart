import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../security/models/security_settings_model.dart';
import '../../security/providers/security_provider.dart';
import '../../security/services/biometric_auth_service.dart';

class AppSecuritySheet extends ConsumerStatefulWidget {
  const AppSecuritySheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const AppSecuritySheet(),
    );
  }

  @override
  ConsumerState<AppSecuritySheet> createState() => _AppSecuritySheetState();
}

class _AppSecuritySheetState extends ConsumerState<AppSecuritySheet> {
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  bool _showPinSetup = false;
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  void _savePin() {
    final pin = _pinController.text.trim();
    final confirm = _confirmPinController.text.trim();

    if (pin.length != 4 || int.tryParse(pin) == null) {
      setState(() => _errorMessage = 'PIN must be exactly 4 numeric digits.');
      return;
    }

    if (pin != confirm) {
      setState(() => _errorMessage = 'PIN codes do not match.');
      return;
    }

    ref.read(securityProvider.notifier).setPin(pin);
    setState(() {
      _showPinSetup = false;
      _errorMessage = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.success,
        content: Text('4-Digit PIN protection activated successfully!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final security = ref.watch(securityProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'App Security',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Protect Simsdey with biometric authentication or a private 4-digit PIN.',
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 20),

            // Master App Lock Toggle
            Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: SwitchListTile(
                title: const Text(
                  'Enable App Lock',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                subtitle: Text(
                  security.isLockEnabled
                      ? 'App lock active: required on open'
                      : 'Disabled: open app without prompt',
                  style: const TextStyle(fontSize: 12),
                ),
                value: security.isLockEnabled,
                activeThumbColor: AppColors.primary,
                onChanged: (enabled) {
                  ref.read(securityProvider.notifier).toggleLock(enabled);
                },
              ),
            ),

            if (security.isLockEnabled) ...[
              const SizedBox(height: 18),
              const Text(
                'SECURITY METHOD',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextSecondary,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 10),

              // Option 1: 4-digit PIN
              InkWell(
                onTap: () {
                  ref.read(securityProvider.notifier).setLockType(SecurityLockType.pin);
                  if (security.pinCode == null) {
                    setState(() => _showPinSetup = true);
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: security.lockType == SecurityLockType.pin
                          ? AppColors.primary
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: security.lockType == SecurityLockType.pin ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        security.lockType == SecurityLockType.pin
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: security.lockType == SecurityLockType.pin
                            ? AppColors.primary
                            : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.pin_outlined, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '4-Digit PIN',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              security.pinCode != null
                                  ? 'PIN is set (••••)'
                                  : 'Tap to configure your 4-digit PIN',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (security.pinCode != null)
                        TextButton(
                          onPressed: () => setState(() => _showPinSetup = true),
                          child: const Text('Change PIN', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Option 2: Biometric (Face ID / Fingerprint)
              InkWell(
                onTap: () async {
                  final isAvailable = await BiometricAuthService.isBiometricsAvailable();
                  if (!isAvailable) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: AppColors.warning,
                          content: Text(
                            'Biometrics not available or enrolled on this device. Please use 4-Digit PIN.',
                          ),
                        ),
                      );
                    }
                    return;
                  }

                  final authenticated = await BiometricAuthService.authenticate(
                    reason: 'Scan your biometric to confirm and activate biometric lock',
                  );

                  if (authenticated) {
                    ref.read(securityProvider.notifier).setLockType(SecurityLockType.biometric);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: AppColors.success,
                          content: Text('Biometric lock (Face ID / Fingerprint) enabled successfully!'),
                        ),
                      );
                    }
                  } else {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: AppColors.error,
                          content: Text('Biometric authentication cancelled or not recognized.'),
                        ),
                      );
                    }
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: security.lockType == SecurityLockType.biometric
                          ? AppColors.primary
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: security.lockType == SecurityLockType.biometric ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        security.lockType == SecurityLockType.biometric
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: security.lockType == SecurityLockType.biometric
                            ? AppColors.primary
                            : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Icon(Icons.fingerprint_rounded, size: 20),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Biometrics (Face ID / Fingerprint)',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Use device Touch ID, Face ID, or fingerprint scanner',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // PIN Setup view (if requested or not set yet)
              if (_showPinSetup || (security.lockType == SecurityLockType.pin && security.pinCode == null)) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.primary.withAlpha(50)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Set 4-Digit PIN',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _pinController,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        obscureText: true,
                        decoration: const InputDecoration(
                          hintText: 'Enter 4-digit PIN',
                          counterText: '',
                          prefixIcon: Icon(Icons.lock_outline, size: 18),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _confirmPinController,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        obscureText: true,
                        decoration: const InputDecoration(
                          hintText: 'Confirm 4-digit PIN',
                          counterText: '',
                          prefixIcon: Icon(Icons.lock_reset, size: 18),
                        ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _errorMessage!,
                          style: const TextStyle(color: AppColors.error, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => setState(() => _showPinSetup = false),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _savePin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.onPrimary,
                              ),
                              child: const Text('Save PIN'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
            const SizedBox(height: 24),

            CustomButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

