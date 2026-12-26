import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/widgets/currency_selection_sheet.dart';

class AddFundsScreen extends ConsumerStatefulWidget {
  const AddFundsScreen({super.key});

  @override
  ConsumerState<AddFundsScreen> createState() => _AddFundsScreenState();
}

class _AddFundsScreenState extends ConsumerState<AddFundsScreen> {
  String _amountStr = '50';
  bool _isInitializing = false;
  String? _errorMessage;

  double get _localAmount => double.tryParse(_amountStr) ?? 0.0;

  void _onKeyPress(String key) {
    HapticFeedback.lightImpact();
    setState(() {
      _errorMessage = null;

      if (key == '.') {
        if (_amountStr.contains('.')) return;
        _amountStr = _amountStr.isEmpty ? '0.' : '$_amountStr.';
        return;
      }

      // If text is currently '0', replace it with new digit
      if (_amountStr == '0') {
        _amountStr = key;
        return;
      }

      // Check decimal places constraint
      if (_amountStr.contains('.')) {
        final parts = _amountStr.split('.');
        if (parts.length > 1 && parts[1].length >= 2) {
          return; // Max 2 decimal digits
        }
      }

      // Max input length guard (e.g. 7 digits)
      if (_amountStr.replaceAll('.', '').length >= 7) return;

      _amountStr += key;
    });
  }

  void _onBackspace() {
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = null;
      if (_amountStr.isNotEmpty) {
        _amountStr = _amountStr.substring(0, _amountStr.length - 1);
        if (_amountStr.isEmpty) {
          _amountStr = '0';
        }
      }
    });
  }

  void _onClear() {
    HapticFeedback.mediumImpact();
    setState(() {
      _amountStr = '0';
      _errorMessage = null;
    });
  }

  void _addPreset(double addition) {
    HapticFeedback.selectionClick();
    setState(() {
      final current = double.tryParse(_amountStr) ?? 0.0;
      final updated = (current + addition);
      _amountStr = updated.truncateToDouble() == updated
          ? updated.toInt().toString()
          : updated.toStringAsFixed(2);
      _errorMessage = null;
    });
  }

  Future<void> _handleProceed() async {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    final currency = ref.read(activeCurrencyProvider);
    final localAmount = _localAmount;
    final usdAmount = currency.toUsd(localAmount);

    if (usdAmount < 5.0) {
      setState(() {
        _errorMessage = 'Minimum deposit is \$5.00 USD (${currency.format(currency.fromUsd(5.0))})';
      });
      return;
    }

    if (usdAmount > 5000.0) {
      setState(() {
        _errorMessage = 'Maximum single deposit is \$5,000.00 USD';
      });
      return;
    }

    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      final email = user?.email ?? 'customer@simsdey.com';
      final amountGhs = PaystackService.convertUsdToGhs(usdAmount);

      final initResult = await PaystackService.initializeTransaction(
        email: email,
        amountUsd: usdAmount,
        amountGhs: amountGhs,
        planName: 'Simsdey Wallet Deposit',
        countryCode: user?.country ?? 'US',
        metadata: {
          'user_id': user?.id,
          'customer_name': user?.fullName,
          'deposit_currency': currency.code,
          'local_amount': localAmount,
        },
      );

      if (!mounted) return;

      setState(() => _isInitializing = false);

      if (initResult.success && initResult.authorizationUrl != null) {
        // Navigate to authentic payment gateway checkout screen
        try {
          await context.push('/wallet/paystack-checkout', extra: {
            'initResult': initResult,
            'usdAmount': usdAmount,
            'localAmount': localAmount,
            'currency': currency,
            'orderType': 'deposit',
          });
        } catch (navError) {
          debugPrint('[AddFunds] Navigation error: $navError');
          if (mounted) {
            setState(() {
              _errorMessage = 'Could not open checkout: $navError';
            });
          }
        }
      } else {
        setState(() {
          _errorMessage = initResult.errorMessage ?? 'Unable to initialize payment gateway. Please try again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorMessage = 'Connection error: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(activeCurrencyProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final usdEquivalent = currency.toUsd(_localAmount);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Add Funds',
          overflow: TextOverflow.ellipsis,
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          // Currency indicator / switcher
          TextButton.icon(
            onPressed: () => CurrencySelectionSheet.show(context),
            icon: Text(currency.flag, style: const TextStyle(fontSize: 16)),
            label: Text(
              currency.code,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const SizedBox(height: 12),

                      // Amount Input Display Area
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          children: [
                            const Text(
                              'Enter Deposit Amount',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.lightTextSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Big Display Amount
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${currency.symbol} ',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    _amountStr.isEmpty ? '0' : _amountStr,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 48,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : AppColors.darkBg,
                                      letterSpacing: -1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),

                            // USD Equivalent notice
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : Colors.black.withAlpha(8),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '≈ \$${usdEquivalent.toStringAsFixed(2)} USD wallet balance',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white70 : Colors.black87,
                                ),
                              ),
                            ),

                            if (_errorMessage != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Quick Preset Addition Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            _buildPresetChip('+10', 10.0, currency, isDark),
                            _buildPresetChip('+25', 25.0, currency, isDark),
                            _buildPresetChip('+50', 50.0, currency, isDark),
                            _buildPresetChip('+100', 100.0, currency, isDark),
                            _buildPresetChip('+250', 250.0, currency, isDark),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // Custom Dial Pad (Numbers Keyboard)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: Column(
                          children: [
                            _buildDialpadRow(['1', '2', '3'], isDark),
                            const SizedBox(height: 12),
                            _buildDialpadRow(['4', '5', '6'], isDark),
                            const SizedBox(height: 12),
                            _buildDialpadRow(['7', '8', '9'], isDark),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _buildDialpadButton(
                                  label: '.',
                                  isDark: isDark,
                                  onTap: () => _onKeyPress('.'),
                                ),
                                _buildDialpadButton(
                                  label: '0',
                                  isDark: isDark,
                                  onTap: () => _onKeyPress('0'),
                                ),
                                _buildDialpadButton(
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

                      const Spacer(),

                      // Bottom Make Payment Button
                      Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _isInitializing ? () {} : _handleProceed,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              disabledBackgroundColor: AppColors.primary,
                              disabledForegroundColor: AppColors.onPrimary,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isInitializing
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Make Payment',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPresetChip(
    String label,
    double value,
    dynamic currency,
    bool isDark,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightBg,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        onPressed: () => _addPreset(value),
      ),
    );
  }

  Widget _buildDialpadRow(List<String> keys, bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: keys
          .map((k) => _buildDialpadButton(
                label: k,
                isDark: isDark,
                onTap: () => _onKeyPress(k),
              ))
          .toList(),
    );
  }

  Widget _buildDialpadButton({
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
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: isDark ? AppColors.darkCard : Colors.white,
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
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
