import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/currency_model.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/current_country_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../profile/widgets/currency_selection_sheet.dart';
import '../../profile/widgets/withdrawal_settings_sheet.dart';
import '../providers/wallet_provider.dart';
import '../providers/withdrawal_methods_provider.dart';

class WithdrawKeypadScreen extends ConsumerStatefulWidget {
  const WithdrawKeypadScreen({super.key});

  /// Entry point helper: Verifies user has payment method(s).
  /// If none added, evaluates current device country and opens bottom sheet:
  /// - Outside MoMo countries (e.g. USA): User is strictly told to add bank details and can only withdraw via bank.
  /// - Inside MoMo countries (e.g. Ghana): User can add MoMo or bank.
  static Future<void> start(BuildContext context, WidgetRef ref) async {
    // 1. Refresh live country detection so Ghana is immediately recognized
    await ref.read(currentCountryProvider.notifier).refresh();
    if (!context.mounted) return;

    final methods = ref.read(withdrawalMethodsProvider);
    if (methods.isEmpty) {
      // Show bottom sheet to add payment method directly
      final added = await WithdrawalSettingsSheet.show(
        context,
        openAddDirectly: true,
      );

      if (added == null || !context.mounted) {
        return;
      }
    }

    if (!context.mounted) return;
    context.push('/wallet/withdraw');
  }

  @override
  ConsumerState<WithdrawKeypadScreen> createState() =>
      _WithdrawKeypadScreenState();
}

class _WithdrawKeypadScreenState extends ConsumerState<WithdrawKeypadScreen> {
  String _amountString = '0';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Safety check on mount: If user opened route with no methods saved, prompt bottom sheet
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final methods = ref.read(withdrawalMethodsProvider);
      if (methods.isEmpty && mounted) {
        final added = await WithdrawalSettingsSheet.show(
          context,
          openAddDirectly: true,
        );
        if (added == null && mounted) {
          context.pop();
        }
      }
    });
  }

  void _onDigitPressed(String digit) {
    HapticFeedback.lightImpact();
    setState(() {
      _errorMessage = null;
      if (_amountString == '0') {
        _amountString = digit;
      } else {
        if (_amountString.contains('.')) {
          final parts = _amountString.split('.');
          if (parts.length > 1 && parts[1].length >= 2) {
            return; // Maximum 2 decimal places
          }
        } else if (_amountString.length >= 8) {
          return; // Max 8 integer digits
        }
        _amountString += digit;
      }
    });
  }

  void _onDecimalPressed() {
    HapticFeedback.lightImpact();
    setState(() {
      _errorMessage = null;
      if (!_amountString.contains('.')) {
        _amountString = _amountString.isEmpty ? '0.' : '$_amountString.';
      }
    });
  }

  void _onBackspacePressed() {
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = null;
      if (_amountString.length > 1) {
        _amountString = _amountString.substring(0, _amountString.length - 1);
      } else {
        _amountString = '0';
      }
    });
  }

  void _applyPercent(double percent, double availableLocal) {
    HapticFeedback.mediumImpact();
    setState(() {
      _errorMessage = null;
      final value = availableLocal * percent;
      _amountString = value > 0 ? value.toStringAsFixed(2) : '0';
    });
  }

  void _handleProceed({
    required double enteredLocal,
    required double enteredUsd,
    required double balanceUsd,
    required double availableLocal,
    required CurrencyModel currency,
  }) {
    if (enteredLocal <= 0) {
      setState(() => _errorMessage = 'Please enter an amount to withdraw.');
      return;
    }

    if (enteredUsd < 1.0) {
      setState(
        () => _errorMessage =
            'Minimum withdrawal is \$1.00 USD (${currency.format(currency.fromUsd(1.0))}).',
      );
      return;
    }

    if (enteredUsd > balanceUsd + 0.001) {
      setState(
        () => _errorMessage =
            'Insufficient balance. Maximum available is ${currency.format(availableLocal)}.',
      );
      return;
    }

    // Navigate to Review & Confirmation Screen
    context.push(
      '/wallet/withdraw/review',
      extra: {
        'amountLocal': enteredLocal,
        'amountUsd': enteredUsd,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(walletStreamProvider);
    final currency = ref.watch(activeCurrencyProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final balanceUsd = walletAsync.maybeWhen(
      data: (w) => w.balance,
      orElse: () => 0.0,
    );
    final availableLocal = currency.fromUsd(balanceUsd);

    final enteredLocal = double.tryParse(_amountString) ?? 0.0;
    final enteredUsd = currency.toUsd(enteredLocal);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Withdraw Funds',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          // Currency Selector Pill
          InkWell(
            onTap: () => CurrencySelectionSheet.show(context),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(currency.flag, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 4),
                  Text(
                    currency.code,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AppColors.darkBg,
                    ),
                  ),
                  const Icon(Icons.arrow_drop_down, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),

                        // Balance Chip
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(20),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.primary.withAlpha(40),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.account_balance_wallet_outlined,
                                  color: AppColors.primary,
                                  size: 15,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Available: ${currency.format(availableLocal)}',
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const Spacer(flex: 1),

                        // Amount Display Area
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    currency.symbol,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w700,
                                      color: enteredLocal > 0
                                          ? AppColors.primary
                                          : AppColors.lightTextSecondary,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _amountString,
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 48,
                                      fontWeight: FontWeight.w800,
                                      color: enteredLocal > 0
                                          ? (isDark ? Colors.white : AppColors.darkBg)
                                          : AppColors.lightTextSecondary,
                                      letterSpacing: -1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (currency.code != 'USD') ...[
                              const SizedBox(height: 4),
                              Text(
                                '≈ \$${enteredUsd.toStringAsFixed(2)} USD',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.lightTextSecondary,
                                ),
                              ),
                            ],
                            if (_errorMessage != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withAlpha(20),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ],
                        ),

                        const Spacer(flex: 1),

                        // Quick Preset Percentage Buttons
                        Row(
                          children: [
                            _buildPercentChip('25%', () => _applyPercent(0.25, availableLocal), isDark),
                            const SizedBox(width: 8),
                            _buildPercentChip('50%', () => _applyPercent(0.50, availableLocal), isDark),
                            const SizedBox(width: 8),
                            _buildPercentChip('75%', () => _applyPercent(0.75, availableLocal), isDark),
                            const SizedBox(width: 8),
                            _buildPercentChip('Max', () => _applyPercent(1.00, availableLocal), isDark, isHighlight: true),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // On-Screen Keypad
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            children: [
                              _buildKeypadRow(['1', '2', '3'], isDark),
                              const SizedBox(height: 12),
                              _buildKeypadRow(['4', '5', '6'], isDark),
                              const SizedBox(height: 12),
                              _buildKeypadRow(['7', '8', '9'], isDark),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  _buildKeypadButton(
                                    label: '.',
                                    onTap: _onDecimalPressed,
                                    isDark: isDark,
                                  ),
                                  const SizedBox(width: 12),
                                  _buildKeypadButton(
                                    label: '0',
                                    onTap: () => _onDigitPressed('0'),
                                    isDark: isDark,
                                  ),
                                  const SizedBox(width: 12),
                                  _buildKeypadButton(
                                    icon: Icons.backspace_outlined,
                                    onTap: _onBackspacePressed,
                                    isDark: isDark,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Proceed Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: enteredLocal > 0
                                ? () => _handleProceed(
                                      enteredLocal: enteredLocal,
                                      enteredUsd: enteredUsd,
                                      balanceUsd: balanceUsd,
                                      availableLocal: availableLocal,
                                      currency: currency,
                                    )
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              disabledBackgroundColor: isDark
                                  ? Colors.white12
                                  : Colors.grey[200],
                              disabledForegroundColor: isDark
                                  ? Colors.white24
                                  : Colors.grey[400],
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Proceed to Review',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward_rounded, size: 20),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPercentChip(
    String label,
    VoidCallback onTap,
    bool isDark, {
    bool isHighlight = false,
  }) {
    return Expanded(
      child: Material(
        color: isHighlight
            ? AppColors.primary
            : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isHighlight
                    ? Colors.white
                    : (isDark ? Colors.white70 : AppColors.darkBg),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> keys, bool isDark) {
    return Row(
      children: [
        _buildKeypadButton(
          label: keys[0],
          onTap: () => _onDigitPressed(keys[0]),
          isDark: isDark,
        ),
        const SizedBox(width: 12),
        _buildKeypadButton(
          label: keys[1],
          onTap: () => _onDigitPressed(keys[1]),
          isDark: isDark,
        ),
        const SizedBox(width: 12),
        _buildKeypadButton(
          label: keys[2],
          onTap: () => _onDigitPressed(keys[2]),
          isDark: isDark,
        ),
      ],
    );
  }

  Widget _buildKeypadButton({
    String? label,
    IconData? icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return Expanded(
      child: Material(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                width: 1,
              ),
            ),
            child: icon != null
                ? Icon(
                    icon,
                    size: 22,
                    color: isDark ? Colors.white70 : AppColors.darkBg,
                  )
                : Text(
                    label ?? '',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : AppColors.darkBg,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
