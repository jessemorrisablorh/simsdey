import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/currency_model.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/current_country_service.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../admin/providers/admin_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/widgets/currency_selection_sheet.dart';
import '../../profile/widgets/withdrawal_settings_sheet.dart';
import '../models/withdrawal_method_model.dart';
import '../providers/wallet_provider.dart';
import '../providers/withdrawal_methods_provider.dart';

class WithdrawalDialog extends ConsumerStatefulWidget {
  final double? initialAmount;

  const WithdrawalDialog({super.key, this.initialAmount});

  static Future<void> show(BuildContext context, {double? initialAmount}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WithdrawalDialog(initialAmount: initialAmount),
    );
  }

  @override
  ConsumerState<WithdrawalDialog> createState() => _WithdrawalDialogState();
}

class _WithdrawalDialogState extends ConsumerState<WithdrawalDialog> {
  late final TextEditingController _amountController;
  WithdrawalMethodModel? _selectedMethod;
  bool _isProcessing = false;
  String? _errorMessage;

  double _getTransactionFeeRate() {
    final feePct = ref.read(firestoreServiceProvider).withdrawalFeePercentage;
    return feePct / 100.0;
  }

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.initialAmount != null && widget.initialAmount! > 0
          ? widget.initialAmount!.toStringAsFixed(2)
          : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  double _getEnteredAmount() {
    return double.tryParse(_amountController.text.trim()) ?? 0.0;
  }

  void _applyQuickPercent(double percent, double availableLocal) {
    final amount = (availableLocal * percent);
    _amountController.text = amount.toStringAsFixed(2);
    setState(() => _errorMessage = null);
  }

  Future<void> _handleWithdraw(
    double balanceUsd,
    List<WithdrawalMethodModel> savedMethods,
  ) async {
    final user = ref.read(currentUserProvider);

    // All saved withdrawal methods (Mobile Money & Bank Accounts) are eligible
    // so travelers with MoMo accounts or foreign bank accounts can withdraw seamlessly:
    final eligibleMethods = savedMethods;

    // 1. Check if user has eligible saved withdrawal methods
    if (eligibleMethods.isEmpty) {
      final added = await WithdrawalSettingsSheet.show(
        context,
        openAddDirectly: true,
      );
      if (added != null && mounted) {
        setState(() {
          _selectedMethod = added;
          _errorMessage = null;
        });
      }
      return;
    }

    final currency = ref.read(activeCurrencyProvider);
    final enteredAmountLocal = _getEnteredAmount();
    if (enteredAmountLocal <= 0) {
      setState(
        () => _errorMessage = 'Please enter a valid amount to withdraw.',
      );
      return;
    }

    final enteredAmountUsd = currency.toUsd(enteredAmountLocal);
    final availableLocal = currency.fromUsd(balanceUsd);

    if (enteredAmountUsd > balanceUsd + 0.001) {
      setState(
        () => _errorMessage =
            'Insufficient balance. Maximum available is ${currency.format(availableLocal)} (≈ \$${balanceUsd.toStringAsFixed(2)} USD).',
      );
      return;
    }

    if (enteredAmountUsd < 5.0) {
      setState(
        () => _errorMessage =
            'Minimum withdrawal is \$5.00 USD (${currency.format(currency.fromUsd(5.0))}).',
      );
      return;
    }

    final method =
        _selectedMethod != null &&
            eligibleMethods.any((m) => m.id == _selectedMethod!.id)
        ? _selectedMethod!
        : (eligibleMethods.any((m) => m.isDefault)
              ? eligibleMethods.firstWhere((m) => m.isDefault)
              : eligibleMethods.first);

    final userEmail = user?.email ?? 'customer@simsdey.com';

    // 1.5% transaction fee calculation
    // Dynamic transaction fee calculation
    final transactionFeeRate = _getTransactionFeeRate();
    final feeLocal = enteredAmountLocal * transactionFeeRate;
    final feeUsd = enteredAmountUsd * transactionFeeRate;
    final netPayoutLocal = (enteredAmountLocal - feeLocal).clamp(
      0.0,
      double.infinity,
    );
    final netPayoutUsd = (enteredAmountUsd - feeUsd).clamp(
      0.0,
      double.infinity,
    );

    // Equivalent Cedis for Paystack transfer
    final double netPayoutGhs;
    final double feeGhs;
    final double grossGhs;
    if (currency.code == 'GHS') {
      grossGhs = enteredAmountLocal;
      feeGhs = feeLocal;
      netPayoutGhs = netPayoutLocal;
    } else {
      grossGhs = PaystackService.convertUsdToGhs(enteredAmountUsd);
      feeGhs = grossGhs * transactionFeeRate;
      netPayoutGhs = (grossGhs - feeGhs).clamp(0.0, double.infinity);
    }

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      // 2. Execute Paystack Transfer API for the net payout amount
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
            amount: enteredAmountUsd,
            fee: feeUsd,
            destination: method.displayTitle,
            reference: transferResult.reference,
          );

      if (!mounted) return;
      setState(() => _isProcessing = false);

      if (success) {
        // Close sheet and show celebration receipt
        Navigator.of(context).pop();
        _showPayoutSuccessDialog(
          context,
          amountLocal: enteredAmountLocal,
          amountUsd: enteredAmountUsd,
          feeLocal: feeLocal,
          feeUsd: feeUsd,
          netPayoutLocal: netPayoutLocal,
          netPayoutGhs: netPayoutGhs,
          currency: currency,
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

  void _showPayoutSuccessDialog(
    BuildContext context, {
    required double amountLocal,
    required double amountUsd,
    required double feeLocal,
    required double feeUsd,
    required double netPayoutLocal,
    required double netPayoutGhs,
    required CurrencyModel currency,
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
          contentPadding: const EdgeInsets.all(24),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.success.withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.success,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Transfer Sent!',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Funds have been dispatched from our business account to your payout method.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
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
                      _buildReceiptRow(
                        'Requested Amount',
                        '${currency.format(amountLocal)} (≈ \$${amountUsd.toStringAsFixed(2)})',
                      ),
                      const SizedBox(height: 8),
                      _buildReceiptRow(
                        'Fee (${(_getTransactionFeeRate() * 100).toStringAsFixed(1)}%)',
                        '- ${currency.format(feeLocal)} (≈ \$${feeUsd.toStringAsFixed(2)})',
                      ),
                      const SizedBox(height: 8),
                      _buildReceiptRow(
                        'Net Dispatched',
                        '${currency.format(netPayoutLocal)} (${PaystackService.formatGhs(netPayoutGhs)})',
                      ),
                      const SizedBox(height: 8),
                      _buildReceiptRow(
                        'Destination',
                        method.displayInstitution,
                      ),
                      const SizedBox(height: 8),
                      _buildReceiptRow('Account', method.accountNumber),
                      const SizedBox(height: 8),
                      _buildReceiptRow('Recipient', method.accountName),
                      const SizedBox(height: 8),
                      _buildReceiptRow(
                        'Reference',
                        reference,
                        isMonospace: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReceiptRow(
    String label,
    String value, {
    bool isMonospace = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.lightTextSecondary,
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFamily: isMonospace ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeeRow(
    String label,
    String value, {
    required bool isDark,
    Color? valueColor,
    bool isBold = false,
    bool isSmall = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: isSmall ? 11 : 12,
              color: isSmall
                  ? AppColors.lightTextSecondary
                  : (isDark ? Colors.white70 : Colors.black87),
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isSmall ? 11 : 13,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w700,
              color: valueColor ?? (isDark ? Colors.white : AppColors.darkBg),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(walletStreamProvider);
    final savedMethods = ref.watch(withdrawalMethodsProvider);
    final currency = ref.watch(activeCurrencyProvider);
    final currentCountryCode = ref.watch(currentCountryProvider);
    final allowedPhoneCountries =
        ref.watch(phoneWithdrawalCountriesProvider).value ?? const ['GH'];
    final isMoMoAllowed = isPhoneWithdrawalAllowed(
      currentCountryCode,
      allowedPhoneCountries,
    );

    // All saved withdrawal methods (MoMo and Bank Accounts) are eligible
    final eligibleMethods = savedMethods;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final balanceUsd = walletAsync.maybeWhen(
      data: (w) => w.balance,
      orElse: () => 0.0,
    );
    final availableLocal = currency.fromUsd(balanceUsd);

    final selectedMethod =
        _selectedMethod != null &&
            eligibleMethods.any((m) => m.id == _selectedMethod!.id)
        ? _selectedMethod
        : (eligibleMethods.any((m) => m.isDefault)
              ? eligibleMethods.firstWhere((m) => m.isDefault)
              : (eligibleMethods.isNotEmpty ? eligibleMethods.first : null));

    final enteredAmountLocal = _getEnteredAmount();
    final enteredAmountUsd = currency.toUsd(enteredAmountLocal);

    final dynamicFeePct =
        ref.watch(withdrawalFeeRateProvider).value ??
        ref.watch(firestoreServiceProvider).withdrawalFeePercentage;
    final transactionFeeRate = dynamicFeePct / 100.0;

    final feeLocal = enteredAmountLocal * transactionFeeRate;
    final netPayoutLocal = (enteredAmountLocal - feeLocal).clamp(
      0.0,
      double.infinity,
    );

    final double netPayoutGhs;
    if (currency.code == 'GHS') {
      netPayoutGhs = netPayoutLocal;
    } else {
      final grossGhs = PaystackService.convertUsdToGhs(enteredAmountUsd);
      netPayoutGhs = (grossGhs - (grossGhs * transactionFeeRate)).clamp(
        0.0,
        double.infinity,
      );
    }

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F2E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pull Handle
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              // Title Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.outbox_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              'Withdraw',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        // Currency Switcher Chip
                        InkWell(
                          onTap: () => CurrencySelectionSheet.show(context),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  currency.flag,
                                  style: const TextStyle(fontSize: 14),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  currency.code,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white
                                        : AppColors.darkBg,
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down, size: 16),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Balance indicator
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF1E293B)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Available Balance',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.lightTextSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    currency.format(availableLocal),
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '≈ \$${balanceUsd.toStringAsFixed(2)} USD',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.lightTextSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withAlpha(25),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                PaystackService.formatGhs(
                                  balanceUsd *
                                      PaystackService.currentUsdToGhsRate,
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Withdrawal Amount Input in Selected Currency
                      Text(
                        'Withdrawal Amount (${currency.code})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() => _errorMessage = null),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          prefixIcon: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              currency.symbol,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 0,
                            minHeight: 0,
                          ),
                          hintText: '0.00',
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Quick Percent Chips based on Selected Currency
                      Row(
                        children: [
                          _buildQuickChip(
                            '25%',
                            () => _applyQuickPercent(0.25, availableLocal),
                          ),
                          const SizedBox(width: 8),
                          _buildQuickChip(
                            '50%',
                            () => _applyQuickPercent(0.50, availableLocal),
                          ),
                          const SizedBox(width: 8),
                          _buildQuickChip(
                            '75%',
                            () => _applyQuickPercent(0.75, availableLocal),
                          ),
                          const SizedBox(width: 8),
                          _buildQuickChip(
                            '100% (Max)',
                            () => _applyQuickPercent(1.0, availableLocal),
                          ),
                        ],
                      ),

                      // Live Fee Breakdown Card (1.5% Fee)
                      if (enteredAmountLocal > 0) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder,
                            ),
                          ),
                          child: Column(
                            children: [
                              _buildFeeRow(
                                'Withdrawal Amount',
                                currency.format(enteredAmountLocal),
                                isDark: isDark,
                              ),
                              const SizedBox(height: 6),
                              _buildFeeRow(
                                'Transaction Fee (${dynamicFeePct.toStringAsFixed(1)}%)',
                                '- ${currency.format(feeLocal)}',
                                isDark: isDark,
                                valueColor: const Color(0xFFF59E0B),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Divider(height: 1),
                              ),
                              _buildFeeRow(
                                'Net Payout Received',
                                currency.format(netPayoutLocal),
                                isDark: isDark,
                                isBold: true,
                                valueColor: AppColors.success,
                              ),
                              if (currency.code != 'GHS') ...[
                                const SizedBox(height: 4),
                                _buildFeeRow(
                                  'Est. Cedis Dispatched',
                                  PaystackService.formatGhs(netPayoutGhs),
                                  isDark: isDark,
                                  isSmall: true,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Payout Destination Method Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Payout Destination Method',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      (isMoMoAllowed
                                              ? AppColors.primary
                                              : const Color(0xFF3B82F6))
                                          .withAlpha(20),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  isMoMoAllowed
                                      ? 'MoMo & Bank'
                                      : '$currentCountryCode Bank Payout',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isMoMoAllowed
                                        ? AppColors.primary
                                        : const Color(0xFF3B82F6),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (eligibleMethods.isNotEmpty)
                            TextButton.icon(
                              onPressed: () async {
                                final added =
                                    await WithdrawalSettingsSheet.show(
                                      context,
                                      openAddDirectly: true,
                                    );
                                if (added != null && mounted) {
                                  setState(() {
                                    _selectedMethod = added;
                                  });
                                }
                              },
                              icon: const Icon(Icons.add, size: 14),
                              label: Text(
                                isMoMoAllowed ? 'Add Method' : 'Add Bank',
                                style: const TextStyle(fontSize: 12),
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Destination Section Check
                      if (eligibleMethods.isEmpty) ...[
                        // No eligible methods saved - prominent redirect card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withAlpha(20),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.warning.withAlpha(60),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isMoMoAllowed
                                        ? Icons.account_balance_wallet_outlined
                                        : Icons.account_balance_rounded,
                                    color: AppColors.warning,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    isMoMoAllowed
                                        ? 'No Payout Destination Linked'
                                        : 'No Bank Account Linked',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isMoMoAllowed
                                    ? 'Add a Mobile Money wallet (MTN, Telecel, AT Money) or a Bank Account to withdraw your wallet funds safely.'
                                    : 'Mobile Money is restricted in your detected region ($currentCountryCode). Direct bank transfer (ACH / Wire) is the enabled payout rail. Please link your Bank Account.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.lightTextSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final added =
                                      await WithdrawalSettingsSheet.show(
                                        context,
                                        openAddDirectly: true,
                                      );
                                  if (added != null && mounted) {
                                    setState(() {
                                      _selectedMethod = added;
                                    });
                                  }
                                },
                                icon: const Icon(Icons.add_rounded, size: 16),
                                label: Text(
                                  isMoMoAllowed
                                      ? 'Add Payout Method'
                                      : 'Add Bank Account',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: AppColors.onPrimary,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        // Selectable Saved Eligible Methods
                        ...eligibleMethods.map((m) {
                          final isSelected = selectedMethod?.id == m.id;
                          return InkWell(
                            onTap: () => setState(() => _selectedMethod = m),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : (isDark
                                            ? AppColors.darkBorder
                                            : AppColors.lightBorder),
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.lightTextSecondary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Icon(
                                    m.isMobileMoney
                                        ? Icons.phone_android_rounded
                                        : Icons.account_balance_rounded,
                                    size: 20,
                                    color: m.isMobileMoney
                                        ? const Color(0xFFF59E0B)
                                        : const Color(0xFF3B82F6),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.displayTitle,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                        Text(
                                          m.accountName,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.lightTextSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (m.isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withAlpha(25),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Text(
                                        'DEFAULT',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],

                      // Error message banner
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.error.withAlpha(20),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.error.withAlpha(60),
                            ),
                          ),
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
                      const SizedBox(height: 24),

                      // Confirm Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isProcessing
                              ? null
                              : () => _handleWithdraw(balanceUsd, savedMethods),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            disabledBackgroundColor: AppColors.primary,
                            foregroundColor: AppColors.onPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isProcessing
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  savedMethods.isEmpty
                                      ? 'Add Payout Method to Proceed'
                                      : 'Confirm Payment',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickChip(String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.primary.withAlpha(15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.primary.withAlpha(40)),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ),
      ),
    );
  }
}
