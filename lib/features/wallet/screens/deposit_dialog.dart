import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../../core/services/payment_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/wallet_provider.dart';

class DepositDialog extends ConsumerStatefulWidget {
  const DepositDialog({super.key});

  @override
  ConsumerState<DepositDialog> createState() => _DepositDialogState();
}

class _DepositDialogState extends ConsumerState<DepositDialog> {
  final _amountController = TextEditingController(text: '25.00');
  String _selectedMethodId = 'stripe_card';
  bool _isProcessing = false;

  final List<double> _presetAmounts = [10.0, 25.0, 50.0, 100.0];

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _handleDeposit() async {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      Navigator.of(context).pop();
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount < 5.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimum deposit amount is \$5.00')),
      );
      return;
    }

    setState(() => _isProcessing = true);

    final selectedMethod = PaymentService.availableMethods.firstWhere(
      (m) => m.id == _selectedMethodId,
      orElse: () => PaymentService.availableMethods.first,
    );

    // Call server-side deposit controller
    final success = await ref.read(walletControllerProvider.notifier).deposit(
          amount: amount,
          paymentMethod: selectedMethod.name,
        );

    setState(() => _isProcessing = false);

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: success ? AppColors.success : AppColors.error,
          content: Text(
            success
                ? 'Successfully added ${Formatters.formatCurrency(amount)} to your wallet!'
                : 'Failed to process payment. Please try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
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
                            color: AppColors.primary.withAlpha(25),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'Add Money to Wallet',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Amount Presets
              Row(
                children: _presetAmounts.map((amt) {
                  final isSelected = _amountController.text == amt.toStringAsFixed(2);
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _amountController.text = amt.toStringAsFixed(2);
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: isSelected
                              ? (isDark ? AppColors.primaryLight : AppColors.primary)
                              : Colors.transparent,
                          foregroundColor: isSelected
                              ? (isDark ? AppColors.darkBg : Colors.white)
                              : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          '\$${amt.toInt()}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _amountController,
                label: 'Custom Deposit Amount (USD)',
                hint: '25.00',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                prefixIcon: Icons.attach_money,
                validator: (v) => Validators.validateAmount(v, min: 5.0, max: 5000.0),
              ),
              const SizedBox(height: 20),

              const Text(
                'Payment Method',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),

              // Payment Methods list
              Column(
                children: PaymentService.availableMethods.map((method) {
                  final isSelected = _selectedMethodId == method.id;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: InkWell(
                      onTap: () => setState(() => _selectedMethodId = method.id),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withAlpha(20)
                              : (isDark ? AppColors.darkCard : AppColors.lightSurface),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected ? AppColors.primary : AppColors.lightBorder,
                                  width: isSelected ? 6 : 1.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    method.name,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  ),
                                  Text(
                                    method.description,
                                    style: const TextStyle(
                                      fontSize: 11,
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
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              CustomButton(
                label: 'Confirm Deposit',
                isLoading: _isProcessing,
                onPressed: _handleDeposit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
