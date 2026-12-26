import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/current_country_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/providers/auth_provider.dart';
import '../../security/providers/security_provider.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/app_security_sheet.dart';
import '../widgets/share_app_sheet.dart';
import '../widgets/currency_selection_sheet.dart';
import '../widgets/withdrawal_settings_sheet.dart';
import '../../esim/widgets/esim_compatibility_sheet.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final security = ref.watch(securityProvider);
    final currency = ref.watch(activeCurrencyProvider);
    final isMoMoAllowed = ref.watch(isCurrentCountryPhoneWithdrawalAllowedProvider);
    final currentCountryCode = ref.watch(currentCountryProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final securitySubtitle = security.isLockEnabled
        ? security.lockType.displayName
        : 'Disabled • Tap to configure';

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            tooltip: 'Share App',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => ShareAppSheet.show(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. User Profile Header Card
              FadeInDown(
                duration: const Duration(milliseconds: 350),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(isDark ? 40 : 15),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: AppColors.primary.withAlpha(30),
                            child: Text(
                              (user?.fullName.isNotEmpty ?? false)
                                  ? user!.fullName[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.fullName ?? 'User',
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user?.email ?? '',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.lightTextSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    StatusBadge.fromStatus(
                                      user?.verificationStatus.displayName ?? 'Active',
                                    ),
                                    const SizedBox(width: 8),
                                    CountryFlagAvatar(
                                      countryCode: user?.country ?? 'US',
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: TextButton.icon(
                              onPressed: () => EditProfileSheet.show(context),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text(
                                'Edit Profile',
                                style: TextStyle(fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Member since ${user?.createdAt.year ?? 2026}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.lightTextTertiary,
                              ),
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 2. Account & Security Section
              _buildSectionHeader('ACCOUNT & SECURITY'),
              const SizedBox(height: 10),

              FadeInUp(
                delay: const Duration(milliseconds: 100),
                duration: const Duration(milliseconds: 350),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Edit Profile (Name & Password)
                      _buildProfileTile(
                        icon: Icons.person_outline_rounded,
                        iconColor: AppColors.primary,
                        title: 'Edit Profile',
                        subtitle: 'Change your full name and password',
                        onTap: () => EditProfileSheet.show(context),
                      ),
                      _buildDivider(isDark),

                      // Security & App Lock (4-digit PIN or Biometric)
                      _buildProfileTile(
                        icon: Icons.shield_outlined,
                        iconColor: AppColors.secondary,
                        title: 'Security & App Lock',
                        subtitle: securitySubtitle,
                        trailing: security.isLockEnabled
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withAlpha(25),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Protected',
                                  style: TextStyle(
                                    color: AppColors.success,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : null,
                        onTap: () => AppSecuritySheet.show(context),
                      ),
                      _buildDivider(isDark),

                      // Currency Preference
                      _buildProfileTile(
                        icon: Icons.currency_exchange_rounded,
                        iconColor: AppColors.primary,
                        title: 'Display Currency',
                        subtitle: '${currency.flag} ${currency.name} (${currency.code} ${currency.symbol})',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withAlpha(25),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            currency.code,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        onTap: () => CurrencySelectionSheet.show(context),
                      ),
                      _buildDivider(isDark),

                      // Wallet & Billing
                      _buildProfileTile(
                        icon: Icons.account_balance_wallet_outlined,
                        iconColor: AppColors.info,
                        title: 'Wallet & Billing',
                        subtitle: 'Manage payment methods, funds, and receipts',
                        onTap: () => context.push('/wallet'),
                      ),
                      _buildDivider(isDark),

                      // Withdrawal Methods
                      _buildProfileTile(
                        icon: Icons.payments_outlined,
                        iconColor: AppColors.success,
                        title: 'Withdrawal Methods',
                        subtitle: isMoMoAllowed
                            ? 'Manage MoMo and bank accounts for payouts'
                            : 'Manage $currentCountryCode bank accounts for payouts',
                        onTap: () => WithdrawalSettingsSheet.show(context),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 2.5 Growth & Rewards Section
              _buildSectionHeader('GROWTH & REWARDS'),
              const SizedBox(height: 10),

              FadeInUp(
                delay: const Duration(milliseconds: 120),
                duration: const Duration(milliseconds: 350),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildProfileTile(
                        icon: Icons.card_giftcard_rounded,
                        iconColor: AppColors.primary,
                        title: 'Refer & Earn (\$3 Bonus)',
                        subtitle: 'Invite friends or earn 10% affiliate commission',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withAlpha(30),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            '\$3 Bonus',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        onTap: () => context.push('/referrals'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 2.6 Telecom Tools & Business Workspaces
              _buildSectionHeader('TELECOM & BUSINESS TOOLS'),
              const SizedBox(height: 10),

              FadeInUp(
                delay: const Duration(milliseconds: 140),
                duration: const Duration(milliseconds: 350),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildProfileTile(
                        icon: Icons.phonelink_setup_rounded,
                        iconColor: AppColors.info,
                        title: 'eSIM Compatibility Scanner',
                        subtitle: 'Instant hardware & 5G check for this phone',
                        onTap: () => EsimCompatibilitySheet.show(context),
                      ),
                      _buildDivider(isDark),
                      _buildProfileTile(
                        icon: Icons.cloud_off_rounded,
                        iconColor: AppColors.warning,
                        title: 'Offline Travel Vault',
                        subtitle: 'Zero-internet access to eSIM QR codes & airport APNs',
                        onTap: () => context.push('/offline-vault'),
                      ),
                      _buildDivider(isDark),
                      _buildProfileTile(
                        icon: Icons.business_center_rounded,
                        iconColor: AppColors.secondary,
                        title: 'Company & Agency Workspaces',
                        subtitle: 'Shared company treasury, staff numbers & limits',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withAlpha(25),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'B2B',
                            style: TextStyle(
                              color: AppColors.secondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        onTap: () => context.push('/workspaces'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 3. Support & Community Section
              _buildSectionHeader('SUPPORT & COMMUNITY'),
              const SizedBox(height: 10),

              FadeInUp(
                delay: const Duration(milliseconds: 150),
                duration: const Duration(milliseconds: 350),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Live Chat Support
                      _buildProfileTile(
                        icon: Icons.support_agent_rounded,
                        iconColor: AppColors.primary,
                        title: 'Live Chat Support',
                        subtitle: 'Chat directly with our support team in real-time',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.success,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Online',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.success,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.chevron_right, size: 20),
                          ],
                        ),
                        onTap: () => context.push('/support'),
                      ),
                      _buildDivider(isDark),

                      // Share Simsdey App
                      _buildProfileTile(
                        icon: Icons.share_rounded,
                        iconColor: AppColors.warning,
                        title: 'Share Simsdey App',
                        subtitle: 'Share download link & QR code with friends',
                        onTap: () => ShareAppSheet.show(context),
                      ),
                      _buildDivider(isDark),

                      // Follow Us & Social Channels
                      _buildProfileTile(
                        icon: Icons.public_rounded,
                        iconColor: AppColors.primary,
                        title: 'Follow Us & Community',
                        subtitle: 'Instagram, Facebook, and X (Twitter)',
                        onTap: () => _showSocialLinksSheet(context, ref),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // 4. Sign Out Button
              FadeInUp(
                delay: const Duration(milliseconds: 200),
                duration: const Duration(milliseconds: 350),
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await ref.read(authControllerProvider.notifier).signOut();
                    if (context.mounted) context.go('/login');
                  },
                  icon: const Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
                  label: const Text(
                    'Sign Out',
                    style: TextStyle(
                      color: AppColors.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Version Info Footer
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Image.asset(
                        'assets/icons/icon_rounded_1024.png',
                        width: 26,
                        height: 26,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${AppConstants.appName} v${AppConstants.appVersion}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.lightTextTertiary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.lightTextSecondary,
        letterSpacing: 0.6,
      ),
    );
  }

  Widget _buildProfileTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: iconColor.withAlpha(25),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
      ),
      trailing: trailing ?? const Icon(Icons.chevron_right, size: 20),
    );
  }

  Widget _buildDivider(bool isDark) {
    return Divider(
      height: 1,
      indent: 64,
      endIndent: 16,
      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
    );
  }

  void _showSocialLinksSheet(BuildContext context, WidgetRef ref) {
    final socialLinks = ref.read(firestoreServiceProvider).socialLinks;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black12,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Connect with Simsdey',
                  style: GoogleFonts.spaceGrotesk(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Join our global community for travel tips, promotions, and carrier alerts.',
                  style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
                const SizedBox(height: 20),

                // Instagram
                _buildSocialItem(
                  icon: Icons.camera_alt_outlined,
                  color: const Color(0xFFE1306C),
                  title: 'Instagram',
                  subtitle: socialLinks['instagram'] ?? 'https://instagram.com',
                  onTap: () async {
                    final uri = Uri.parse(socialLinks['instagram'] ?? 'https://instagram.com');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
                const SizedBox(height: 12),

                // Facebook
                _buildSocialItem(
                  icon: Icons.facebook_rounded,
                  color: const Color(0xFF1877F2),
                  title: 'Facebook',
                  subtitle: socialLinks['facebook'] ?? 'https://facebook.com',
                  onTap: () async {
                    final uri = Uri.parse(socialLinks['facebook'] ?? 'https://facebook.com');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
                const SizedBox(height: 12),

                // X (Twitter)
                _buildSocialItem(
                  icon: Icons.tag_rounded,
                  color: isDark ? Colors.white : Colors.black,
                  title: 'X (formerly Twitter)',
                  subtitle: socialLinks['x'] ?? 'https://x.com',
                  onTap: () async {
                    final uri = Uri.parse(socialLinks['x'] ?? 'https://x.com');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
                const SizedBox(height: 12),

                // TikTok
                _buildSocialItem(
                  icon: Icons.music_note_rounded,
                  color: isDark ? Colors.white : Colors.black,
                  title: 'TikTok',
                  subtitle: socialLinks['tiktok'] ?? 'https://tiktok.com',
                  onTap: () async {
                    final uri = Uri.parse(socialLinks['tiktok'] ?? 'https://tiktok.com');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
                const SizedBox(height: 12),

                // Telegram
                _buildSocialItem(
                  icon: Icons.send_rounded,
                  color: const Color(0xFF26A5E4),
                  title: 'Telegram',
                  subtitle: socialLinks['telegram'] ?? 'https://t.me',
                  onTap: () async {
                    final uri = Uri.parse(socialLinks['telegram'] ?? 'https://t.me');
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSocialItem({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            const Icon(Icons.arrow_outward_rounded, size: 16, color: AppColors.primary),
          ],
        ),
      ),
    );
  }
}
