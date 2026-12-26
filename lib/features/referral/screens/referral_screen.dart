import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:animate_do/animate_do.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/referral_provider.dart';
import '../services/referral_service.dart';

class ReferralScreen extends ConsumerWidget {
  const ReferralScreen({super.key});

  void _shareInvite(BuildContext context, String code) async {
    HapticFeedback.lightImpact();
    final message =
        'Get \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} welcome bonus on Simsdey for your next travel eSIM or US/UK verification number! ✈️\n\n'
        'Use my invite code: $code\n'
        'Download Simsdey: https://simsdey.com/app?ref=$code';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          subject: 'Here is \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} welcome credit on Simsdey!',
        ),
      );
    } catch (_) {
      Clipboard.setData(ClipboardData(text: message));
    }
  }

  void _copyCode(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.success,
        content: Text('Copied invite code: $code to clipboard!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showAffiliateModal(BuildContext context, WidgetRef ref) {
    final linkController = TextEditingController();
    final audienceController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFF131D31),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Creator & Affiliate Partner',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Earn a 10% lifetime cash commission on all eSIM and number purchases made by your audience. Withdrawable directly to Mobile Money (MoMo) or Bank.',
                style: TextStyle(fontSize: 12.5, color: AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: linkController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Social Profile / Channel Link (TikTok, IG, YouTube)',
                  labelStyle: const TextStyle(color: AppColors.lightTextSecondary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: audienceController,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Estimated Audience / Follower Count',
                  labelStyle: const TextStyle(color: AppColors.lightTextSecondary),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(
                label: 'Join Affiliate Partner Program',
                onPressed: () async {
                  if (linkController.text.trim().isNotEmpty) {
                    Navigator.pop(ctx);
                    final ok = await ref.read(referralControllerProvider.notifier).applyForAffiliate(
                          channelLink: linkController.text.trim(),
                          audience: audienceController.text.trim(),
                        );
                    if (context.mounted && ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          backgroundColor: AppColors.success,
                          content: Text('Welcome to the Simsdey Affiliate Partner Program! 🌟'),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRedeemCodeSheet(BuildContext context, WidgetRef ref) {
    final codeController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFF131D31),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Redeem a Friend\'s Code',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Enter an invite code to claim your \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} welcome discount on \$${ReferralService.minQualifyingOrderUsd.toStringAsFixed(0)}+ orders.',
                style: const TextStyle(fontSize: 12.5, color: AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: codeController,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                ),
                decoration: InputDecoration(
                  hintText: 'e.g. SIMS-ALEX-8F2B',
                  hintStyle: const TextStyle(color: Colors.white38),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              CustomButton(
                label: 'Claim \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} Bonus',
                onPressed: () async {
                  final code = codeController.text.trim();
                  if (code.isNotEmpty) {
                    Navigator.pop(ctx);
                    final ok = await ref
                        .read(referralControllerProvider.notifier)
                        .redeemCode(code);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: ok ? AppColors.success : AppColors.error,
                          content: Text(
                            ok
                                ? 'Bonus claimed! \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} welcome credit activated! 🎉'
                                : 'Invalid code or already redeemed.',
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final referralAsync = ref.watch(referralDataProvider);
    final user = ref.watch(currentUserProvider);
    final currency = ref.watch(activeCurrencyProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasAlreadyRedeemed = user?.referredBy != null && user!.referredBy!.isNotEmpty;
    final bonusCredit = user?.referralBonusCredit ?? 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Refer & Earn'),
        actions: [
          if (!hasAlreadyRedeemed)
            TextButton.icon(
              onPressed: () => _showRedeemCodeSheet(context, ref),
              icon: const Icon(Icons.card_giftcard, size: 16, color: AppColors.primary),
              label: const Text(
                'Have a code?',
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: referralAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (err, _) => Center(child: Text('Error loading referrals: $err')),
        data: (referral) {
          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bonusCredit > 0) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.success.withAlpha(22),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.success.withAlpha(90)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.card_giftcard_rounded, color: AppColors.success, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${currency.format(currency.fromUsd(bonusCredit))} Welcome Credit Active',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppColors.success,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Automatically applied as a discount on qualifying orders of ${currency.format(currency.fromUsd(ReferralService.minQualifyingOrderUsd))}+ (\$${ReferralService.minQualifyingOrderUsd.toStringAsFixed(0)}+ USD).',
                                style: const TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                // 1. Hero Viral Card ("Give $3, Get $3")
                FadeInDown(
                  duration: const Duration(milliseconds: 350),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF84CC16), Color(0xFF10B981)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withAlpha(90),
                          blurRadius: 20,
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
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF090D16).withAlpha(40),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'VIRAL REFERRAL PROGRAM',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: Color(0xFF090D16),
                                ),
                              ),
                            ),
                            const Text('🎁', style: TextStyle(fontSize: 24)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Earn on Every 1st Order',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: const Color(0xFF090D16),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Friends get \$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} off \$${ReferralService.minQualifyingOrderUsd.toStringAsFixed(0)}+ orders, and you earn \$0.10–\$${ReferralService.maxOneTimeRewardUsd.toStringAsFixed(2)} one-time cash the moment they complete their very first order (even Quick OTPs)!',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF131D31),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // 2. Personal Invite Code Card with One-Tap Copy & Native Share
                FadeInUp(
                  duration: const Duration(milliseconds: 350),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your Unique Referral Code',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF090D16) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.primary.withAlpha(80),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  referral.referralCode,
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2,
                                    color: AppColors.primary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy Code',
                                icon: const Icon(Icons.copy_rounded, color: AppColors.primary),
                                onPressed: () => _copyCode(context, referral.referralCode),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        CustomButton(
                          label: 'Share Invite Link & Code',
                          icon: Icons.share_rounded,
                          onPressed: () => _shareInvite(context, referral.referralCode),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // 3. Live Metrics Row
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricTile(
                        label: 'Friends Invited',
                        value: '${referral.totalInvited}',
                        icon: Icons.people_outline_rounded,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMetricTile(
                        label: 'Completed',
                        value: '${referral.totalConverted}',
                        icon: Icons.check_circle_outline_rounded,
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildMetricTile(
                        label: 'Total Earned',
                        value: currency.format(currency.fromUsd(referral.totalEarnedUsd)),
                        icon: Icons.monetization_on_outlined,
                        isDark: isDark,
                        valueColor: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 4. Influencer / Affiliate Tier Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: referral.isAffiliate
                          ? AppColors.primary
                          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      width: referral.isAffiliate ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text('🌟', style: TextStyle(fontSize: 22)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              referral.isAffiliate
                                  ? 'Verified Creator & Affiliate Partner'
                                  : 'Travel Creator & Affiliate Program',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              referral.isAffiliate
                                  ? 'Earn 10% lifetime recurring commission on every purchase.'
                                  : 'Earn 10% commission on all follower purchases with MoMo payouts.',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (!referral.isAffiliate)
                        OutlinedButton(
                          onPressed: () => _showAffiliateModal(context, ref),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                          child: const Text('Apply'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // 5. 3-Step "How it works"
                const Text(
                  'How it Works',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 12),
                _buildStepRow(
                  number: '1',
                  title: 'Send your code',
                  desc: 'Share your referral code or direct invite link with friends, travelers, or your social followers.',
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _buildStepRow(
                  number: '2',
                  title: 'They buy any service',
                  desc: 'Whether they buy a Quick OTP, virtual number, or a \$${ReferralService.minQualifyingOrderUsd.toStringAsFixed(0)}+ eSIM (\$${ReferralService.welcomeBonusUsd.toStringAsFixed(2)} off), their 1st purchase counts.',
                  isDark: isDark,
                ),
                const SizedBox(height: 10),
                _buildStepRow(
                  number: '3',
                  title: 'You earn \$0.10–\$${ReferralService.maxOneTimeRewardUsd.toStringAsFixed(2)} once',
                  desc: 'As soon as their first order finishes, your one-time reward (\$0.10 on OTPs up to \$${ReferralService.maxOneTimeRewardUsd.toStringAsFixed(2)} on \$12+ eSIMs) lands in your Simsdey wallet.',
                  isDark: isDark,
                ),
                const SizedBox(height: 24),

                // 6. Invited Friends History
                const Text(
                  'Invited Friends History',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 10),
                if (referral.referrals.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        'No referrals yet. Share your code to start earning cash!',
                        style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                      ),
                    ),
                  )
                else
                  ...referral.referrals.map((entry) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primary.withAlpha(25),
                            child: Text(
                              entry.refereeName.isNotEmpty ? entry.refereeName[0].toUpperCase() : 'F',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.refereeName,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  entry.hasPurchased
                                      ? '1st order completed • Joined ${entry.joinedAt.toLocal().toString().split(' ').first}'
                                      : 'Signed up ${entry.joinedAt.toLocal().toString().split(' ').first} • Waiting for 1st purchase',
                                  style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: entry.hasPurchased
                                  ? AppColors.success.withAlpha(25)
                                  : AppColors.warning.withAlpha(25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              entry.hasPurchased
                                  ? '+\$${(entry.rewardEarnedUsd > 0 ? entry.rewardEarnedUsd : 0.10).toStringAsFixed(2)} Rewarded'
                                  : 'Pending (1st order)',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: entry.hasPurchased ? AppColors.success : AppColors.warning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required bool isDark,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: valueColor ?? (isDark ? Colors.white : AppColors.darkBg),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, color: AppColors.lightTextSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildStepRow({
    required String number,
    required String title,
    required String desc,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.onPrimary,
                fontSize: 12,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: const TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary, height: 1.3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
