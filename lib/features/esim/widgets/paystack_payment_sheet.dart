import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../../referral/services/referral_service.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../models/esim_model.dart';
import '../providers/esim_provider.dart';

class PaystackPaymentSheet extends ConsumerStatefulWidget {
  final ESimProduct plan;

  const PaystackPaymentSheet({super.key, required this.plan});

  static Future<dynamic> show(BuildContext context, ESimProduct plan) {
    return showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PaystackPaymentSheet(plan: plan),
    );
  }

  @override
  ConsumerState<PaystackPaymentSheet> createState() =>
      _PaystackPaymentSheetState();
}

class _PaystackPaymentSheetState extends ConsumerState<PaystackPaymentSheet> {
  bool _isProcessing = false;
  String? _errorMessage;

  Future<void> _handlePayment() async {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    final wallet = ref.read(walletStreamProvider).value;
    final walletBalance = wallet?.balance ?? 0.0;
    final discountInfo = ReferralService().calculateDiscount(
      availableBonusCredit: user?.referralBonusCredit ?? 0.0,
      originalPriceUsd: widget.plan.price,
    );
    final bonusDiscountUsd = discountInfo.discountUsd;
    final planPriceUsd = discountInfo.payableUsd;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      // 1. Universal Wallet-First / Full-Bonus Payment Check
      if (planPriceUsd <= 0 || walletBalance >= planPriceUsd) {
        final order = await ref
            .read(esimControllerProvider.notifier)
            .purchaseEsim(widget.plan);
        if (order != null && mounted) {
          Navigator.of(context).pop(order);
        } else if (mounted) {
          final asyncErr = ref.read(esimControllerProvider).error;
          setState(() {
            _isProcessing = false;
            _errorMessage = asyncErr?.toString().replaceAll('Exception: ', '') ??
                'Unable to provision eSIM right now. No funds were charged.';
          });
        }
        return;
      }

      // 2. Insufficient Wallet Balance -> Precheck live eSIM inventory BEFORE opening Paystack
      await ref.read(telecomServiceProvider).precheckEsimPurchase(widget.plan);

      // 3. Initialize Payment Gateway via API
      final email = user?.email ?? 'customer@simsdey.com';
      final amountGhs = PaystackService.convertUsdToGhs(planPriceUsd);
      final currency = ref.read(activeCurrencyProvider);

      final initResult = await PaystackService.initializeTransaction(
        email: email,
        amountUsd: planPriceUsd,
        amountGhs: amountGhs,
        planName: widget.plan.name,
        countryCode: widget.plan.countryCode,
        metadata: {
          'user_id': user?.id,
          'plan_id': widget.plan.id,
          'country_name': widget.plan.countryName,
          'order_type': 'esim',
          'referral_discount_used': bonusDiscountUsd,
        },
      );

      if (!mounted) return;

      if (initResult.success && initResult.authorizationUrl != null) {
        final checkoutExtra = {
          'initResult': initResult,
          'usdAmount': planPriceUsd,
          'localAmount': currency.fromUsd(planPriceUsd),
          'currency': currency,
          'orderType': 'esim',
          'orderMetadata': {
            'plan': widget.plan,
            'referral_discount_used': bonusDiscountUsd,
          },
        };
        Navigator.of(context).pop(checkoutExtra);
        return;
      } else {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              initResult.errorMessage ??
              'Unable to connect to payment gateway. Please try again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage =
              'Payment error: ${e.toString().replaceAll('Exception: ', '')}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currency = ref.watch(activeCurrencyProvider);
    final user = ref.watch(currentUserProvider);
    final wallet = ref.watch(walletStreamProvider).value;
    final walletBalance = wallet?.balance ?? 0.0;

    final discountInfo = ReferralService().calculateDiscount(
      availableBonusCredit: user?.referralBonusCredit ?? 0.0,
      originalPriceUsd: widget.plan.price,
    );
    final bonusDiscountUsd = discountInfo.discountUsd;
    final netPayableUsd = discountInfo.payableUsd;
    final hasWelcomeCredit = (user?.referralBonusCredit ?? 0.0) > 0;
    final meetsReferralMin = discountInfo.meetsMinimumOrder;
    final hasSufficientWallet = netPayableUsd <= 0 || walletBalance >= netPayableUsd;

    final planPriceLocal = currency.fromUsd(netPayableUsd);
    final walletBalanceLocal = currency.fromUsd(walletBalance);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(70),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Plan Header (Clean, professional, NO Paystack badge)
            Row(
              children: [
                CountryFlagAvatar(
                  countryCode: widget.plan.countryCode,
                  size: 44,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.plan.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.plan.countryName} • ${Formatters.formatDataAllowance(widget.plan.dataAllowanceMb)} (${widget.plan.validityDays} Days)',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.lightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Order Price Summary Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Payable',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          currency.format(planPriceLocal),
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (bonusDiscountUsd > 0) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Referral Welcome Bonus',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '-${currency.format(currency.fromUsd(bonusDiscountUsd))}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ] else if (hasWelcomeCredit && !meetsReferralMin) ...[
                    Row(
                      children: [
                        const Icon(Icons.card_giftcard_rounded, size: 14, color: AppColors.warning),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '\$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} welcome bonus applies on \$${ReferralService.minQualifyingOrderUsd.toStringAsFixed(0)}+ orders (kept safe in your account)',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.warning,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Base USD Equivalent',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '\$${netPayableUsd.toStringAsFixed(2)} USD',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Wallet Balance Status Card (Check wallet first)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: hasSufficientWallet
                    ? AppColors.success.withAlpha(isDark ? 30 : 15)
                    : (isDark ? AppColors.darkCard : AppColors.lightBg),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: hasSufficientWallet
                      ? AppColors.success.withAlpha(80)
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    hasSufficientWallet
                        ? Icons.account_balance_wallet_rounded
                        : Icons.info_outline_rounded,
                    color: hasSufficientWallet
                        ? AppColors.success
                        : AppColors.lightTextSecondary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Flexible(
                              child: Text(
                                'Simsdey Wallet Balance',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                currency.format(walletBalanceLocal),
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: hasSufficientWallet
                                      ? AppColors.success
                                      : (isDark
                                            ? Colors.white70
                                            : Colors.black87),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasSufficientWallet
                              ? 'Sufficient funds available • Instant deduction'
                              : 'Insufficient funds • Will proceed with secure payment gateway',
                          style: TextStyle(
                            fontSize: 11,
                            color: hasSufficientWallet
                                ? AppColors.success
                                : AppColors.lightTextSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.error.withAlpha(20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: AppColors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Make Payment Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isProcessing ? () {} : _handlePayment,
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
                child: _isProcessing
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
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
          ],
        ),
      ),
    );
  }
}
