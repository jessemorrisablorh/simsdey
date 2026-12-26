import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/providers/auth_provider.dart';
import '../../referral/services/referral_service.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../models/phone_number_model.dart';
import '../providers/numbers_provider.dart';

class NumberPricingPlansScreen extends ConsumerStatefulWidget {
  final AvailablePhoneNumber number;

  const NumberPricingPlansScreen({
    super.key,
    required this.number,
  });

  @override
  ConsumerState<NumberPricingPlansScreen> createState() => _NumberPricingPlansScreenState();
}

class _NumberPricingPlansScreenState extends ConsumerState<NumberPricingPlansScreen> {
  RentalBillingPeriod _selectedPeriod = RentalBillingPeriod.monthly;
  bool _isProcessing = false;

  double get _selectedPriceUsd {
    switch (_selectedPeriod) {
      case RentalBillingPeriod.daily:
        return widget.number.dailyPrice;
      case RentalBillingPeriod.weekly:
        return widget.number.weeklyPrice;
      case RentalBillingPeriod.monthly:
      default:
        return widget.number.monthlyPrice;
    }
  }

  Future<void> _handleContinue() async {
    if (_isProcessing) return;

    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    setState(() => _isProcessing = true);

    try {
      final originalPriceUsd = _selectedPriceUsd;
      final discountInfo = ReferralService().calculateDiscount(
        availableBonusCredit: user?.referralBonusCredit ?? 0.0,
        originalPriceUsd: originalPriceUsd,
      );
      final bonusDiscountUsd = discountInfo.discountUsd;
      final priceUsd = discountInfo.payableUsd;

      final wallet = ref.read(walletStreamProvider).value;
      final walletBalance = wallet?.balance ?? 0.0;
      final currency = ref.read(activeCurrencyProvider);

      // 1. Wallet-First / Full-Bonus Instant Deduction
      if (priceUsd <= 0 || walletBalance >= priceUsd) {
        final rented = await ref.read(numbersControllerProvider.notifier).rentNumber(
              number: widget.number,
              billingPeriod: _selectedPeriod,
            );

        if (!mounted) return;
        setState(() => _isProcessing = false);

        if (rented != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.success,
              content: Text('Successfully rented ${rented.phoneNumber}!'),
            ),
          );
          context.push('/my-numbers');
        } else {
          final error = ref.read(numbersControllerProvider).error;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.error,
              content: Text(error?.toString() ?? 'Failed to rent phone number.'),
            ),
          );
        }
      } else {
        // 2. Precheck carrier balance & live number availability BEFORE Paystack checkout
        await ref.read(numbersControllerProvider.notifier).precheckNumber(widget.number);

        // 3. Gateway Checkout (Paystack Mobile Money / Cards)
        final email = user?.email ?? 'customer@simsdey.com';
        final amountGhs = PaystackService.convertUsdToGhs(priceUsd);

        final initResult = await PaystackService.initializeTransaction(
          email: email,
          amountUsd: priceUsd,
          amountGhs: amountGhs,
          planName: 'Virtual Number: ${widget.number.phoneNumber}',
          countryCode: widget.number.countryCode,
          metadata: {
            'number_id': widget.number.id,
            'billing_period': _selectedPeriod.name,
            'order_type': 'number',
            'referral_discount_used': bonusDiscountUsd,
          },
        );

        if (!mounted) return;
        setState(() => _isProcessing = false);

        if (initResult.success && initResult.authorizationUrl != null) {
          context.push('/wallet/paystack-checkout', extra: {
            'initResult': initResult,
            'usdAmount': priceUsd,
            'localAmount': currency.fromUsd(priceUsd),
            'currency': currency,
            'orderType': 'number',
            'orderMetadata': {
              'number': widget.number,
              'period': _selectedPeriod,
              'referral_discount_used': bonusDiscountUsd,
            },
          });
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.error,
              content: Text(initResult.errorMessage ?? 'Payment initialization failed.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Error: $e'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(activeCurrencyProvider);
    final user = ref.watch(currentUserProvider);
    final wallet = ref.watch(walletStreamProvider).value;
    final walletBalance = wallet?.balance ?? 0.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final discountInfo = ReferralService().calculateDiscount(
      availableBonusCredit: user?.referralBonusCredit ?? 0.0,
      originalPriceUsd: _selectedPriceUsd,
    );
    final bonusDiscountUsd = discountInfo.discountUsd;
    final netPayableUsd = discountInfo.payableUsd;
    final hasWelcomeCredit = (user?.referralBonusCredit ?? 0.0) > 0;
    final meetsReferralMin = discountInfo.meetsMinimumOrder;
    final hasSufficientWallet = netPayableUsd <= 0 || walletBalance >= netPayableUsd;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rental Pricing Plans'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Virtual Number Hero Header Card
              _buildNumberHeaderCard(isDark),
              const SizedBox(height: 18),

              // 2. Section Header
              Row(
                children: [
                  const Icon(Icons.sell_outlined, size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Choose Your Plan',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 3. Pricing Cards (Monthly - Recommended, Weekly, Daily)
              _buildPricingCard(
                period: RentalBillingPeriod.monthly,
                title: 'Monthly Subscription',
                badgeText: '★ MOST POPULAR • BEST VALUE',
                subtitle: 'Full ongoing line • Auto-renews every 30 days',
                usdPrice: widget.number.monthlyPrice,
                dailyBreakdownUsd: widget.number.monthlyPrice / 30.0,
                features: const [
                  'Includes 20 Call Mins + 25 Outbound SMS',
                  'Unlimited incoming SMS & OTP verifications',
                  'In-App VoIP calling & call routing',
                  'Dedicated private line (cancel anytime)',
                ],
                isRecommended: true,
                isDark: isDark,
                currency: currency,
              ),
              const SizedBox(height: 12),

              _buildPricingCard(
                period: RentalBillingPeriod.weekly,
                title: 'Weekly Pass',
                badgeText: null,
                subtitle: '7 days active rental • Perfect for short trips',
                usdPrice: widget.number.weeklyPrice,
                dailyBreakdownUsd: widget.number.weeklyPrice / 7.0,
                features: const [
                  'Includes 10 Call Mins + 10 Outbound SMS',
                  'Unlimited incoming SMS & alerts',
                  'Inbound & outbound in-app VoIP calls',
                ],
                isRecommended: false,
                isDark: isDark,
                currency: currency,
              ),
              const SizedBox(height: 12),

              _buildPricingCard(
                period: RentalBillingPeriod.daily,
                title: 'Daily Pass',
                badgeText: null,
                subtitle: '24 hours active access • Fast single-use test',
                usdPrice: widget.number.dailyPrice,
                dailyBreakdownUsd: null,
                features: const [
                  'Includes 5 Call Mins + 5 Outbound SMS',
                  'Immediate 24-hour phone activation',
                  'Instant SMS & call testing access',
                ],
                isRecommended: false,
                isDark: isDark,
                currency: currency,
              ),
              const SizedBox(height: 18),

              // 4. Payment Method & Wallet Card
              if (bonusDiscountUsd > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.success.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.success.withAlpha(80)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded, size: 18, color: AppColors.success),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Referral Welcome Bonus Applied',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '-${currency.format(bonusDiscountUsd, isUsd: true)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (hasWelcomeCredit && !meetsReferralMin) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withAlpha(18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.warning.withAlpha(70)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.card_giftcard_rounded, size: 18, color: AppColors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} welcome bonus unlocks on orders of \$${ReferralService.minQualifyingOrderUsd.toStringAsFixed(0)}+ (kept safe for later).',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.warning,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _buildPaymentSummaryCard(
                walletBalance: walletBalance,
                hasSufficientWallet: hasSufficientWallet,
                isDark: isDark,
                currency: currency,
              ),
              const SizedBox(height: 20),

              // 5. Checkout Action Button
              CustomButton(
                label: netPayableUsd <= 0
                    ? 'Activate Free with Referral Bonus'
                    : hasSufficientWallet
                        ? 'Rent with Wallet (${currency.format(netPayableUsd, isUsd: true)})'
                        : 'Proceed to Payment (${currency.format(netPayableUsd, isUsd: true)})',
                isLoading: _isProcessing,
                onPressed: _handleContinue,
              ),
              const SizedBox(height: 12),

              // Trust statement
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.lock_outline, size: 14, color: AppColors.lightTextSecondary),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Encrypted & Instant Carrier Provisioning',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.lightTextSecondary,
                            fontSize: 11,
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumberHeaderCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF162133) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 8),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CountryFlagAvatar(countryCode: widget.number.countryCode, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.number.countryName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(20),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        widget.number.numberType.name.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.number.phoneNumber,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusBadge(
                      label: widget.number.supportsSms ? 'SMS Active' : 'No SMS',
                      color: widget.number.supportsSms ? AppColors.success : AppColors.error,
                      showDot: false,
                    ),
                    StatusBadge(
                      label: widget.number.supportsVoice ? 'Voice Active' : 'No Voice',
                      color: widget.number.supportsVoice ? AppColors.success : AppColors.error,
                      showDot: false,
                    ),
                    if (widget.number.requiresIdentityVerification)
                      const StatusBadge(
                        label: 'ID Required',
                        color: AppColors.warning,
                        showDot: true,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingCard({
    required RentalBillingPeriod period,
    required String title,
    required String? badgeText,
    required String subtitle,
    required double usdPrice,
    required double? dailyBreakdownUsd,
    required List<String> features,
    required bool isRecommended,
    required bool isDark,
    required dynamic currency,
  }) {
    final isSelected = _selectedPeriod == period;

    return InkWell(
      onTap: () => setState(() => _selectedPeriod = period),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF1E2D44) : const Color(0xFFF3F7FF))
              : (isDark ? const Color(0xFF141C2B) : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : (isRecommended
                    ? AppColors.primary.withAlpha(90)
                    : (isDark ? const Color(0xFF23354E) : AppColors.lightBorder)),
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: AppColors.primary.withAlpha(30),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Badge & Radio
            Row(
              children: [
                if (badgeText != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (badgeText != null) const Spacer(),
                // Custom Radio
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.lightBorder,
                      width: isSelected ? 6.5 : 2.0,
                    ),
                    color: isSelected ? Colors.white : Colors.transparent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Plan Title & Price Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? AppColors.primary : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        currency.format(usdPrice, isUsd: true),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: isSelected ? AppColors.primary : null,
                        ),
                      ),
                    ),
                    if (dailyBreakdownUsd != null)
                      Text(
                        '~${currency.format(dailyBreakdownUsd, isUsd: true)}/day',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, thickness: 0.5),
            const SizedBox(height: 10),

            // Feature List
            ...features.map(
              (f) => Padding(
                padding: const EdgeInsets.only(bottom: 4.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      size: 14,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white70 : Colors.black87,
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
    );
  }

  Widget _buildPaymentSummaryCard({
    required double walletBalance,
    required bool hasSufficientWallet,
    required bool isDark,
    required dynamic currency,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF162133) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Payment Source',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Wallet: ${currency.format(currency.fromUsd(walletBalance))}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: hasSufficientWallet ? AppColors.success : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: hasSufficientWallet
                  ? AppColors.success.withAlpha(20)
                  : Colors.orange.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  hasSufficientWallet ? Icons.check_circle_outline : Icons.payment,
                  size: 16,
                  color: hasSufficientWallet ? AppColors.success : Colors.orange[800],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasSufficientWallet
                        ? 'Instant wallet deduction • No gateway fees'
                        : 'Insufficient balance • Pay securely with Paystack (MoMo / Card)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: hasSufficientWallet ? AppColors.success : Colors.orange[900],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
