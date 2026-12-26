import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/currency_model.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/widgets/withdrawal_settings_sheet.dart';
import '../../security/models/security_settings_model.dart';
import '../../security/providers/security_provider.dart';
import '../../security/services/biometric_auth_service.dart';
import '../models/withdrawal_method_model.dart';
import '../providers/wallet_provider.dart';
import '../providers/withdrawal_methods_provider.dart';

class WithdrawReviewScreen extends ConsumerStatefulWidget {
  final double amountLocal;
  final double amountUsd;

  const WithdrawReviewScreen({
    super.key,
    required this.amountLocal,
    required this.amountUsd,
  });

  @override
  ConsumerState<WithdrawReviewScreen> createState() =>
      _WithdrawReviewScreenState();
}

class _WithdrawReviewScreenState extends ConsumerState<WithdrawReviewScreen> {
  WithdrawalMethodModel? _selectedMethod;
  bool _isProcessing = false;
  String? _errorMessage;

  Future<void> _handleApprove({
    required CurrencyModel currency,
    required double netPayoutLocal,
    required double netPayoutUsd,
    required double feeLocal,
    required double feeUsd,
    required double netPayoutGhs,
    required WithdrawalMethodModel method,
    required bool isBiometricActive,
  }) async {
    setState(() => _errorMessage = null);

    // 1. Biometric Authentication Check
    if (isBiometricActive) {
      final biometricLabel = await BiometricAuthService.getBiometricLabel();
      final authenticated = await BiometricAuthService.authenticate(
        reason: 'Authenticate with $biometricLabel to approve payout of ${currency.format(netPayoutLocal)}',
      );

      if (!authenticated) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Biometric verification cancelled or failed. Payout not approved.';
          });
        }
        return;
      }
    }

    final user = ref.read(currentUserProvider);
    final userEmail = user?.email ?? 'customer@simsdey.com';

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      // 2. Initiate Paystack Transfer for net payout amount
      final transferResult = await PaystackService.initiateTransfer(
        amountUsd: netPayoutUsd,
        amountGhs: netPayoutGhs,
        method: method,
        userEmail: userEmail,
      );

      if (!transferResult.success) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _errorMessage = PaystackService.formatWithdrawalErrorMessage(
              transferResult.errorMessage,
            );
          });
        }
        return;
      }

      // 3. Deduct from Simsdey Wallet (gross amount requested) and record 1.5% fee
      final success = await ref
          .read(walletControllerProvider.notifier)
          .withdraw(
            amount: widget.amountUsd,
            fee: feeUsd,
            destination: method.displayTitle,
            reference: transferResult.reference,
          );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (success) {
        _showSuccessReceiptDialog(
          context,
          currency: currency,
          amountLocal: widget.amountLocal,
          amountUsd: widget.amountUsd,
          feeLocal: feeLocal,
          feeUsd: feeUsd,
          netPayoutLocal: netPayoutLocal,
          netPayoutGhs: netPayoutGhs,
          method: method,
          reference: transferResult.reference,
        );
      } else {
        setState(() {
          _errorMessage =
              'Could not update wallet balance. Please contact support.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Something is wrong please try again';
        });
      }
    }
  }

  void _showSuccessReceiptDialog(
    BuildContext context, {
    required CurrencyModel currency,
    required double amountLocal,
    required double amountUsd,
    required double feeLocal,
    required double feeUsd,
    required double netPayoutLocal,
    required double netPayoutGhs,
    required WithdrawalMethodModel method,
    required String reference,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF161F2E) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.success.withAlpha(25),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.success,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Withdrawal Approved!',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Your payout of ${currency.format(netPayoutLocal)} is being processed and sent to your account.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 20),

                // Receipt Breakdown Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildReceiptRow('Reference ID', reference),
                      const Divider(height: 16),
                      _buildReceiptRow('Destination', method.displayInstitution),
                      const Divider(height: 16),
                      _buildReceiptRow('Account', method.accountNumber),
                      const Divider(height: 16),
                      _buildReceiptRow('Gross Amount', currency.format(amountLocal)),
                      const Divider(height: 16),
                      _buildReceiptRow(
                        '${(ref.read(withdrawalFeeRateProvider).value ?? ref.read(firestoreServiceProvider).withdrawalFeePercentage).toStringAsFixed(1)}% Fee',
                        '-${currency.format(feeLocal)}',
                        valueColor: AppColors.error,
                      ),
                      const Divider(height: 16),
                      _buildReceiptRow(
                        'Net Payout',
                        currency.format(netPayoutLocal),
                        isBold: true,
                        valueColor: AppColors.success,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop(); // Dismiss dialog
                  context.go('/wallet'); // Return to wallet
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Done & Return to Wallet',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildReceiptRow(
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.lightTextSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
            ),
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(activeCurrencyProvider);
    final savedMethods = ref.watch(withdrawalMethodsProvider);
    final security = ref.watch(securityProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isBiometricActive = security.isLockEnabled &&
        security.lockType == SecurityLockType.biometric;

    // Resolve active method
    final method = _selectedMethod != null &&
            savedMethods.any((m) => m.id == _selectedMethod!.id)
        ? _selectedMethod!
        : (savedMethods.any((m) => m.isDefault)
            ? savedMethods.firstWhere((m) => m.isDefault)
            : (savedMethods.isNotEmpty ? savedMethods.first : null));

    // Dynamic Fee calculations
    final dynamicFeePct = ref.watch(withdrawalFeeRateProvider).value ??
        ref.watch(firestoreServiceProvider).withdrawalFeePercentage;
    final transactionFeeRate = dynamicFeePct / 100.0;

    final feeLocal = widget.amountLocal * transactionFeeRate;
    final feeUsd = widget.amountUsd * transactionFeeRate;
    final netPayoutLocal = (widget.amountLocal - feeLocal).clamp(0.0, double.infinity);
    final netPayoutUsd = (widget.amountUsd - feeUsd).clamp(0.0, double.infinity);

    final double netPayoutGhs;
    if (currency.code == 'GHS') {
      netPayoutGhs = netPayoutLocal;
    } else {
      final grossGhs = PaystackService.convertUsdToGhs(widget.amountUsd);
      netPayoutGhs = (grossGhs - (grossGhs * transactionFeeRate)).clamp(0.0, double.infinity);
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Review Withdrawal',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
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
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Hero Payout Summary Card
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'You are withdrawing',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.lightTextSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  currency.format(widget.amountLocal),
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 38,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.0,
                                    color: isDark ? Colors.white : AppColors.darkBg,
                                  ),
                                ),
                              ),
                              if (currency.code != 'USD') ...[
                                const SizedBox(height: 4),
                                Text(
                                  '≈ \$${widget.amountUsd.toStringAsFixed(2)} USD',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lightTextSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Itemized Fee & Total Breakdown Card
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TRANSACTION BREAKDOWN',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.lightTextSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Requested Amount
                              _buildBreakdownItem(
                                title: 'Withdrawal Amount',
                                subtitle: 'Gross amount requested',
                                value: currency.format(widget.amountLocal),
                                isDark: isDark,
                              ),
                              const Divider(height: 20),

                              // Dynamic Transaction Fee
                              _buildBreakdownItem(
                                title: 'Transaction Fee (${dynamicFeePct.toStringAsFixed(1)}%)',
                                subtitle: 'Rail transfer processing fee',
                                value: '-${currency.format(feeLocal)}',
                                valueColor: AppColors.error,
                                isDark: isDark,
                              ),
                              const Divider(height: 20),

                              // Net Payout Received
                              _buildBreakdownItem(
                                title: 'Net Amount Received',
                                subtitle: 'Amount credited to your account',
                                value: currency.format(netPayoutLocal),
                                isHighlight: true,
                                valueColor: AppColors.success,
                                isDark: isDark,
                              ),
                              const Divider(height: 20),

                              // Total Debited
                              _buildBreakdownItem(
                                title: 'Total Wallet Deduction',
                                subtitle: 'Subtracted from Simsdey wallet',
                                value: currency.format(widget.amountLocal),
                                isDark: isDark,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Payout Destination Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'PAYOUT DESTINATION',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color: AppColors.lightTextSecondary,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      final picked = await WithdrawalSettingsSheet.show(context);
                                      if (picked != null && mounted) {
                                        setState(() => _selectedMethod = picked);
                                      }
                                    },
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      'Change',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (method != null) ...[
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: method.isMobileMoney
                                            ? const Color(0xFFF59E0B).withAlpha(25)
                                            : const Color(0xFF3B82F6).withAlpha(25),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        method.isMobileMoney
                                            ? Icons.phone_android_rounded
                                            : Icons.account_balance_rounded,
                                        color: method.isMobileMoney
                                            ? const Color(0xFFF59E0B)
                                            : const Color(0xFF3B82F6),
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            method.displayInstitution,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${method.accountNumber} • ${method.accountName}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.lightTextSecondary,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ] else ...[
                                const Text(
                                  'No payout method selected. Please tap Change to add one.',
                                  style: TextStyle(
                                    color: AppColors.error,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // Biometric Security Badge
                        if (isBiometricActive) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.primary.withAlpha(40),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.fingerprint_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Biometric Verification Active: You will be asked to authenticate before the payout executes.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.error.withAlpha(20),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.error.withAlpha(60),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, color: AppColors.error, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(
                                      color: AppColors.error,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const Spacer(),
                        const SizedBox(height: 24),

                        // Approve Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isProcessing || method == null
                                ? null
                                : () => _handleApprove(
                                      currency: currency,
                                      netPayoutLocal: netPayoutLocal,
                                      netPayoutUsd: netPayoutUsd,
                                      feeLocal: feeLocal,
                                      feeUsd: feeUsd,
                                      netPayoutGhs: netPayoutGhs,
                                      method: method,
                                      isBiometricActive: isBiometricActive,
                                    ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              elevation: 0,
                            ),
                            child: _isProcessing
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        isBiometricActive
                                            ? Icons.fingerprint_rounded
                                            : Icons.verified_user_rounded,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        isBiometricActive
                                            ? 'Approve with Biometrics'
                                            : 'Approve & Withdraw',
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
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

  Widget _buildBreakdownItem({
    required String title,
    required String subtitle,
    required String value,
    Color? valueColor,
    bool isHighlight = false,
    required bool isDark,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: isHighlight ? 13.5 : 13,
                  fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.darkBg,
                ),
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.lightTextSecondary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: GoogleFonts.spaceGrotesk(
            fontSize: isHighlight ? 16 : 14,
            fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w700,
            color: valueColor ?? (isDark ? Colors.white : AppColors.darkBg),
          ),
        ),
      ],
    );
  }
}
