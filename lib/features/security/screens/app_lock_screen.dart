import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/security_settings_model.dart';
import '../providers/security_provider.dart';
import '../services/biometric_auth_service.dart';

class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen>
    with TickerProviderStateMixin {
  String _enteredPin = '';
  String? _errorMessage;
  bool _useBiometricView = false;
  bool _isAuthenticating = false;
  String _biometricLabel = 'Face ID / Fingerprint';
  bool _hasFaceId = false;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 12)
        .chain(CurveTween(curve: Curves.elasticIn))
        .animate(_shakeController);

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1800),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _detectBiometricCapabilities();

    final security = ref.read(securityProvider);
    if (security.lockType == SecurityLockType.biometric) {
      _useBiometricView = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _triggerBiometricAuth();
      });
    }
  }

  Future<void> _detectBiometricCapabilities() async {
    final label = await BiometricAuthService.getBiometricLabel();
    final faceId = await BiometricAuthService.hasFaceId();
    if (mounted) {
      setState(() {
        _biometricLabel = label;
        _hasFaceId = faceId;
      });
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _onKeyPress(String val) {
    if (_enteredPin.length >= 4) return;
    HapticFeedback.lightImpact();

    setState(() {
      _enteredPin += val;
      _errorMessage = null;
    });

    if (_enteredPin.length == 4) {
      _validatePin();
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorMessage = null;
    });
  }

  void _onClear() {
    HapticFeedback.mediumImpact();
    setState(() {
      _enteredPin = '';
      _errorMessage = null;
    });
  }

  Future<void> _validatePin() async {
    final securityNotifier = ref.read(securityProvider.notifier);
    final isValid = securityNotifier.verifyPin(_enteredPin);

    if (isValid) {
      HapticFeedback.heavyImpact();
      ref.read(appLockControllerProvider.notifier).unlock();
    } else {
      HapticFeedback.vibrate();
      _shakeController.forward(from: 0.0);
      setState(() {
        _errorMessage = 'Incorrect PIN. Please try again.';
        _enteredPin = '';
      });
    }
  }

  Future<void> _triggerBiometricAuth() async {
    if (_isAuthenticating) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _errorMessage = null;
      _isAuthenticating = true;
    });

    try {
      final authenticated = await BiometricAuthService.authenticate(
        reason: 'Authenticate with $_biometricLabel to unlock Simsdey',
      );

      if (!mounted) return;

      if (authenticated) {
        HapticFeedback.heavyImpact();
        ref.read(appLockControllerProvider.notifier).unlock();
      } else {
        HapticFeedback.vibrate();
        setState(() {
          _errorMessage = 'Authentication was cancelled or not recognized.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Biometric error: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isAuthenticating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final security = ref.watch(securityProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0A0F1D) : const Color(0xFFF8FAFC),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        const SizedBox(height: 20),

                        // Simsdey App Shield Badge Header
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            gradient: AppColors.walletGradient,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withAlpha(isDark ? 80 : 50),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.shield_rounded,
                            color: AppColors.primary,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 14),

                        Text(
                          '${AppConstants.appName} Security',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: isDark ? Colors.white : AppColors.darkBg,
                          ),
                        ),
                        const SizedBox(height: 4),

                        Text(
                          user != null && user.fullName.isNotEmpty
                              ? user.fullName
                              : (user?.email ?? 'Account Protected'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),

                        const SizedBox(height: 12),

                        // Main Body Content: Biometric or PIN
                        Expanded(
                          child: _useBiometricView
                              ? _buildBiometricView(isDark, security)
                              : _buildPinView(isDark, security),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBiometricView(bool isDark, SecuritySettings security) {
    final iconData = _hasFaceId
        ? Icons.face_retouching_natural_rounded
        : Icons.fingerprint_rounded;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28.0),
      child: Column(
        children: [
          const Spacer(flex: 2),

          // Central Animated Glowing Biometric Scanner Target
          GestureDetector(
            onTap: _triggerBiometricAuth,
            child: AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: _isAuthenticating ? 1.0 : _pulseAnimation.value,
                  child: child,
                );
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Outer subtle ripple glow
                  Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withAlpha(isDark ? 20 : 15),
                    ),
                  ),
                  // Middle ripple border
                  Container(
                    width: 124,
                    height: 124,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primary.withAlpha(isDark ? 35 : 25),
                      border: Border.all(
                        color: AppColors.primary.withAlpha(90),
                        width: 2,
                      ),
                    ),
                  ),
                  // Inner solid scanner target
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary,
                          AppColors.primary.withBlue(220),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withAlpha(120),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Icon(
                      iconData,
                      size: 52,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),

          Text(
            'Unlock with $_biometricLabel',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : AppColors.darkBg,
            ),
          ),
          const SizedBox(height: 8),

          Text(
            _hasFaceId
                ? 'Look directly at your camera or touch sensor to unlock'
                : 'Touch your fingerprint sensor or use Face ID to unlock',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.black54,
              height: 1.4,
            ),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.error.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],

          const Spacer(flex: 2),

          // Primary Scan Action Button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isAuthenticating ? null : _triggerBiometricAuth,
              icon: Icon(iconData, size: 20),
              label: Text(
                _isAuthenticating ? 'Scanning...' : 'Unlock with $_biometricLabel',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Switch to PIN option if available
          if (security.pinCode != null)
            TextButton.icon(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _useBiometricView = false;
                  _errorMessage = null;
                });
              },
              icon: const Icon(Icons.dialpad_rounded, size: 18),
              label: const Text(
                'Use 4-Digit PIN instead',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),

          TextButton(
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).signOut();
            },
            child: const Text(
              'Sign Out / Switch Account',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildPinView(bool isDark, SecuritySettings security) {
    return Column(
      children: [
        const Spacer(flex: 1),

        const Text(
          'Enter 4-Digit Security PIN',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 18),

        // Animated PIN Dots with Shake Feedback
        AnimatedBuilder(
          animation: _shakeAnimation,
          builder: (context, child) {
            final offset = _shakeAnimation.value *
                ((_shakeController.value * 12).toInt().isEven ? 1 : -1);
            return Transform.translate(
              offset: Offset(offset, 0),
              child: child,
            );
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(4, (index) {
              final isFilled = index < _enteredPin.length;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isFilled
                      ? AppColors.primary
                      : (isDark ? Colors.white24 : Colors.black12),
                  border: Border.all(
                    color: isFilled
                        ? AppColors.primary
                        : (isDark ? Colors.white38 : Colors.black26),
                    width: 1.5,
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 14),

        if (_errorMessage != null)
          Text(
            _errorMessage!,
            style: const TextStyle(
              color: AppColors.error,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          const SizedBox(height: 14),

        const Spacer(flex: 1),

        // Dialpad
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            children: [
              _buildKeyRow(['1', '2', '3'], isDark),
              const SizedBox(height: 12),
              _buildKeyRow(['4', '5', '6'], isDark),
              const SizedBox(height: 12),
              _buildKeyRow(['7', '8', '9'], isDark),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Biometric Quick Button
                  _buildKeyButton(
                    icon: _hasFaceId
                        ? Icons.face_retouching_natural_rounded
                        : Icons.fingerprint_rounded,
                    isDark: isDark,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _useBiometricView = true;
                        _errorMessage = null;
                      });
                      _triggerBiometricAuth();
                    },
                  ),
                  _buildKeyButton(
                    label: '0',
                    isDark: isDark,
                    onTap: () => _onKeyPress('0'),
                  ),
                  _buildKeyButton(
                    icon: Icons.backspace_outlined,
                    isDark: isDark,
                    onTap: _onBackspace,
                    onLongPress: _onClear,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Switch back to biometric prompt button
        TextButton.icon(
          onPressed: () {
            HapticFeedback.selectionClick();
            setState(() {
              _useBiometricView = true;
              _errorMessage = null;
            });
            _triggerBiometricAuth();
          },
          icon: Icon(
            _hasFaceId
                ? Icons.face_retouching_natural_rounded
                : Icons.fingerprint_rounded,
            size: 18,
          ),
          label: Text(
            'Unlock with $_biometricLabel',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),

        TextButton(
          onPressed: () async {
            await ref.read(authControllerProvider.notifier).signOut();
          },
          child: const Text(
            'Sign Out / Switch Account',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildKeyRow(List<String> keys, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: keys
          .map((k) => _buildKeyButton(
                label: k,
                isDark: isDark,
                onTap: () => _onKeyPress(k),
              ))
          .toList(),
    );
  }

  Widget _buildKeyButton({
    String? label,
    IconData? icon,
    required bool isDark,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(36),
        child: Container(
          width: 72,
          height: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: isDark ? const Color(0xFF161F30) : Colors.white,
            border: Border.all(
              color: isDark ? const Color(0xFF233044) : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 30 : 6),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: label != null
              ? Text(
                  label,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppColors.darkBg,
                  ),
                )
              : Icon(
                  icon,
                  size: 22,
                  color: isDark ? Colors.white70 : AppColors.darkBg,
                ),
        ),
      ),
    );
  }
}
