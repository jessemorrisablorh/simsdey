import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/widgets/withdrawal_settings_sheet.dart';
import '../../wallet/models/withdrawal_method_model.dart';
import '../../wallet/providers/withdrawal_methods_provider.dart';
import '../models/admin_profit_model.dart';
import '../providers/admin_provider.dart';
import 'admin_withdrawal_permissions_dialog.dart';

class AdminWithdrawProfitDialog extends ConsumerStatefulWidget {
  final AdminProfitModel profit;

  const AdminWithdrawProfitDialog({super.key, required this.profit});

  static Future<void> show(BuildContext context, AdminProfitModel profit) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AdminWithdrawProfitDialog(profit: profit),
    );
  }

  @override
  ConsumerState<AdminWithdrawProfitDialog> createState() => _AdminWithdrawProfitDialogState();
}

class _AdminWithdrawProfitDialogState extends ConsumerState<AdminWithdrawProfitDialog> {
  late final TextEditingController _amountController;
  WithdrawalMethodModel? _selectedMethod;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.profit.netWithdrawableProfit > 0
          ? widget.profit.netWithdrawableProfit.toStringAsFixed(2)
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

  void _applyQuickPercent(double percent) {
    final amount = widget.profit.netWithdrawableProfit * percent;
    _amountController.text = amount.toStringAsFixed(2);
    setState(() => _errorMessage = null);
  }

  Future<void> _handleWithdraw(List<WithdrawalMethodModel> savedMethods) async {
    final user = ref.read(currentUserProvider);
    final isAuthorized = ref.read(firestoreServiceProvider).isUserAuthorizedToWithdraw(user?.email);
    if (!isAuthorized) {
      setState(() => _errorMessage = 'Access Denied: Your admin account (${user?.email ?? ""}) is not authorized to execute profit withdrawals.');
      return;
    }

    // Eligible methods: Admin can withdraw to phone (Mobile Money) and bank regardless of country
    final eligibleMethods = savedMethods;

    if (eligibleMethods.isEmpty) {
      final added = await WithdrawalSettingsSheet.show(
        context,
        openAddDirectly: true,
        allowAllPhonePayouts: true,
      );
      if (added != null && mounted) {
        setState(() {
          _selectedMethod = added;
          _errorMessage = null;
        });
      }
      return;
    }

    final enteredAmountUsd = _getEnteredAmount();
    if (enteredAmountUsd <= 0) {
      setState(() => _errorMessage = 'Please enter a valid profit amount to withdraw.');
      return;
    }

    if (enteredAmountUsd > widget.profit.netWithdrawableProfit + 0.001) {
      setState(
        () => _errorMessage =
            'Amount exceeds withdrawable profit. Maximum available is \$${widget.profit.netWithdrawableProfit.toStringAsFixed(2)} USD.',
      );
      return;
    }

    final method = _selectedMethod != null && eligibleMethods.any((m) => m.id == _selectedMethod!.id)
        ? _selectedMethod!
        : (eligibleMethods.any((m) => m.isDefault)
            ? eligibleMethods.firstWhere((m) => m.isDefault)
            : eligibleMethods.first);

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final success = await ref.read(adminControllerProvider.notifier).withdrawProfit(
            amountUsd: enteredAmountUsd,
            method: method,
            adminEmail: user?.email,
          );

      if (!mounted) return;

      if (success) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 4),
            content: Row(
              children: [
                const Icon(Icons.check_circle_outline_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Profit payout of \$${enteredAmountUsd.toStringAsFixed(2)} initiated to ${method.displayTitle} with 0% fee!',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Payout could not be processed. Please verify Paystack live keys.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final savedMethods = ref.watch(withdrawalMethodsProvider);
    final user = ref.watch(currentUserProvider);
    final isAuthorized = ref.watch(firestoreServiceProvider).isUserAuthorizedToWithdraw(user?.email);

    final enteredAmountUsd = _getEnteredAmount();
    final amountGhs = PaystackService.convertUsdToGhs(enteredAmountUsd);

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(80),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),

              // Title Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withAlpha(30),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Color(0xFF10B981),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Withdraw Admin Net Profit',
                            style: GoogleFonts.spaceGrotesk(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          const Text(
                            '0% Transaction Fee Exemption for Administrator',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF10B981),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.manage_accounts_outlined),
                      tooltip: 'Withdrawal Permissions',
                      onPressed: () => AdminWithdrawalPermissionsDialog.show(context),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Body
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(24),
                  children: [
                    if (!isAuthorized) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.error.withAlpha(20),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.error.withAlpha(60)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.gpp_bad_rounded, color: AppColors.error, size: 22),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Withdrawal Not Authorized',
                                    style: TextStyle(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Your admin account (${user?.email ?? "Unknown"}) is not authorized to withdraw funds from the Admin Wallet. Only administrators registered in Withdrawal Permissions can execute payouts.',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Profit Balance Card
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF065F46), Color(0xFF047857)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF10B981).withAlpha(50),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Withdrawable Platform Net Profit',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Chip(
                                label: Text(
                                  '0% FEE',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                                backgroundColor: Color(0xFFA7F3D0),
                                padding: EdgeInsets.zero,
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '\$${widget.profit.netWithdrawableProfit.toStringAsFixed(2)} USD',
                            style: GoogleFonts.spaceGrotesk(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '≈ ${PaystackService.formatGhs(PaystackService.convertUsdToGhs(widget.profit.netWithdrawableProfit))} available via Mobile Money / Bank',
                            style: const TextStyle(
                              color: Color(0xFFA7F3D0),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Amount Input
                    const Text(
                      'Enter Profit Amount to Withdraw (USD):',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() => _errorMessage = null),
                      style: GoogleFonts.spaceGrotesk(fontSize: 22, fontWeight: FontWeight.w700),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.attach_money_rounded),
                        hintText: '0.00',
                        filled: true,
                        fillColor: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Quick percentage chips
                    Row(
                      children: [
                        _buildQuickChip('25%', 0.25, isDark),
                        const SizedBox(width: 8),
                        _buildQuickChip('50%', 0.50, isDark),
                        const SizedBox(width: 8),
                        _buildQuickChip('75%', 0.75, isDark),
                        const SizedBox(width: 8),
                        _buildQuickChip('100% (All)', 1.0, isDark),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Payout Destination Selection
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Select Payout Destination:',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () async {
                            final added = await WithdrawalSettingsSheet.show(
                              context,
                              openAddDirectly: true,
                              allowAllPhonePayouts: true,
                            );
                            if (added != null && mounted) {
                              setState(() => _selectedMethod = added);
                            }
                          },
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Account', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    if (savedMethods.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.primary, size: 20),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'No payout account configured yet. Add your Mobile Money or Bank details.',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              onPressed: () async {
                                final added = await WithdrawalSettingsSheet.show(
                                  context,
                                  openAddDirectly: true,
                                  allowAllPhonePayouts: true,
                                );
                                if (added != null && mounted) {
                                  setState(() => _selectedMethod = added);
                                }
                              },
                              child: const Text('Add', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      )
                    else
                      ...savedMethods.map((m) {
                        final isSelected = _selectedMethod?.id == m.id ||
                            (_selectedMethod == null && m.isDefault);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _selectedMethod = m),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkCard : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFF10B981) : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                                  width: isSelected ? 2.0 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    m.isMobileMoney ? Icons.phone_android_rounded : Icons.account_balance_rounded,
                                    color: isSelected ? const Color(0xFF10B981) : AppColors.lightTextSecondary,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.displayInstitution,
                                          style: TextStyle(
                                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Text(
                                          '${m.accountNumber} • ${m.bankName ?? "Mobile Money"}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),

                    const SizedBox(height: 20),

                    // Summary Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          _buildSummaryRow('Profit to Withdraw:', '\$${enteredAmountUsd.toStringAsFixed(2)} USD'),
                          const SizedBox(height: 6),
                          _buildSummaryRow('Estimated Payout in GHS:', PaystackService.formatGhs(amountGhs)),
                          const SizedBox(height: 6),
                          _buildSummaryRow('Admin Platform Fee:', '0% (\$0.00 FREE)', isHighlight: true),
                          const Divider(height: 16),
                          _buildSummaryRow(
                            'Total Net Received:',
                            '\$${enteredAmountUsd.toStringAsFixed(2)} USD (${PaystackService.formatGhs(amountGhs)})',
                            isBold: true,
                          ),
                        ],
                      ),
                    ),

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withAlpha(25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(color: AppColors.error, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    // Action Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: (_isProcessing || !isAuthorized) ? null : () => _handleWithdraw(savedMethods),
                        icon: _isProcessing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.send_rounded, size: 20),
                        label: Text(
                          _isProcessing
                              ? 'Processing 0% Fee Payout...'
                              : (!isAuthorized
                                  ? 'Withdrawal Not Authorized'
                                  : 'Confirm & Withdraw Net Profit'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuickChip(String label, double percent, bool isDark) {
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () => _applyQuickPercent(percent),
        child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isBold = false, bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isHighlight ? const Color(0xFF10B981) : AppColors.lightTextSecondary,
              fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isBold || isHighlight ? FontWeight.w700 : FontWeight.w600,
            color: isHighlight ? const Color(0xFF10B981) : null,
          ),
        ),
      ],
    );
  }
}
