import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/countries.dart';
import '../../../core/constants/country_media.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/esim_model.dart';
import '../providers/esim_provider.dart';
import 'esim_install_dialog.dart';
import '../widgets/paystack_payment_sheet.dart';

class CountryEsimPlansScreen extends ConsumerStatefulWidget {
  final CountryData country;

  const CountryEsimPlansScreen({super.key, required this.country});

  @override
  ConsumerState<CountryEsimPlansScreen> createState() => _CountryEsimPlansScreenState();
}

class _CountryEsimPlansScreenState extends ConsumerState<CountryEsimPlansScreen> {
  void _handleBuy(ESimProduct plan) async {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    final result = await PaystackPaymentSheet.show(context, plan);
    if (!mounted || result == null) return;
    if (result is ESimOrder) {
      showDialog(
        context: context,
        builder: (ctx) => ESimInstallDialog(order: result),
      );
    } else if (result is Map<String, dynamic>) {
      context.push('/wallet/paystack-checkout', extra: result);
    }
  }

  void _showNetworkDetailsSheet(
    BuildContext context,
    CountryData country,
    CountryMediaData media,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: isDark ? const Color(0xFF131D2E) : Colors.white,
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(80),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    CountryFlagAvatar(countryCode: country.code, size: 36),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${country.name} Network Coverage',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Primary Partner: ${media.primaryNetwork}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Supported Local Carriers',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: media.supportedNetworks.map((carrier) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(isDark ? 30 : 15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withAlpha(isDark ? 80 : 40),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.cell_tower_rounded,
                            size: 15,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            carrier,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withAlpha(18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF10B981).withAlpha(60),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.speed_rounded,
                        color: Color(0xFF10B981),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${media.speed} with seamless auto-switching on arrival. No physical SIM card or manual APN swap required.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark ? Colors.white70 : const Color(0xFF065F46),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mediaQuery = MediaQuery.of(context);
    final headerHeight = mediaQuery.size.height * 0.35;
    final media = CountryMediaRegistry.getMedia(
      widget.country.code,
      countryName: widget.country.name,
    );
    final plansAsync = ref.watch(countryEsimPlansProvider(widget.country.code));
    final loadedPlans = plansAsync.value;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // 1. FULL WIDTH HERO HEADER (0.35 * Height) with Real City Image & Dark Overlay
          SliverToBoxAdapter(
            child: _buildHeroHeader(
              context: context,
              mediaQuery: mediaQuery,
              headerHeight: headerHeight,
              media: media,
            ),
          ),

          // 2. DATA PLANS TITLE BAR
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Prepaid Data Packages',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Instant activation • 100% Digital eSIM',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                  if (loadedPlans != null && loadedPlans.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${loadedPlans.length} plans',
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
          ),

          // 3. PLANS CONTENT OR EMPTY STATE
          ...plansAsync.when(
            loading: () => [
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(strokeWidth: 2.5),
                      SizedBox(height: 14),
                      Text(
                        'Loading available eSIM packages...',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            error: (err, _) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                    child: EmptyStateView(
                      icon: Icons.sim_card_outlined,
                      title: 'Unable to load ${widget.country.name} eSIMs',
                      message: 'Please check your connection and try again.',
                      actionLabel: 'Retry',
                      onAction: () => ref.invalidate(countryEsimPlansProvider(widget.country.code)),
                    ),
                  ),
                ),
              ),
            ],
            data: (plans) {
              if (plans.isEmpty) {
                return [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                        child: EmptyStateView(
                          icon: Icons.sim_card_outlined,
                          title: 'No eSIM found for ${widget.country.name}',
                          message:
                              'There are currently no active mobile data packages available in ${widget.country.name} (${widget.country.code}). Please explore another country or check back soon.',
                          actionLabel: 'Select Another Country',
                          onAction: () => context.pop(),
                        ),
                      ),
                    ),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final plan = plans[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _buildPlanCard(context, plan, isDark),
                        );
                      },
                      childCount: plans.length,
                    ),
                  ),
                ),
              ];
            },
          ),

          // Bottom spacing
          const SliverToBoxAdapter(
            child: SizedBox(height: 36),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // HERO HEADER CONTAINER (Full Width, 0.35 * Height)
  // -------------------------------------------------------------
  Widget _buildHeroHeader({
    required BuildContext context,
    required MediaQueryData mediaQuery,
    required double headerHeight,
    required CountryMediaData media,
  }) {
    return SizedBox(
      width: double.infinity,
      height: headerHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Offline Real City / Landmark Photography Background (Bundled Asset)
          Image.asset(
            media.assetPath,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (context, error, stackTrace) {
              return Image.asset(
                'assets/landmarks/default.jpg',
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (context, err, st) {
                  return Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF0A192F), Color(0xFF1E3A8A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.public_rounded,
                        size: 80,
                        color: Colors.white24,
                      ),
                    ),
                  );
                },
              );
            },
          ),

          // 2. Rich Dark / Black Gradient Overlay
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.30, 0.65, 1.0],
                colors: [
                  Colors.black.withAlpha(160),
                  Colors.black.withAlpha(80),
                  Colors.black.withAlpha(190),
                  Colors.black.withAlpha(245),
                ],
              ),
            ),
          ),

          // 3. Circular Translucent Back Button (Top-Left)
          Positioned(
            top: mediaQuery.padding.top + 8,
            left: 16,
            child: FadeInDown(
              duration: const Duration(milliseconds: 300),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => context.pop(),
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withAlpha(130),
                      border: Border.all(
                        color: Colors.white.withAlpha(45),
                        width: 1,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 3b. Iconic Landmark Badge (Top-Right)
          if (media.landmarkName.isNotEmpty)
            Positioned(
              top: mediaQuery.padding.top + 10,
              right: 16,
              child: FadeInDown(
                duration: const Duration(milliseconds: 350),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(130),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withAlpha(40),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(60),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        size: 13,
                        color: Color(0xFF00E676),
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Text(
                          media.landmarkName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 4. Country Name, Flag & Network Indicator (Bottom-Left)
          Positioned(
            left: 20,
            right: 20,
            bottom: 22,
            child: FadeInUp(
              duration: const Duration(milliseconds: 350),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Country Flag + Country Name Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CountryFlagAvatar(
                        countryCode: widget.country.code,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.country.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.6,
                            height: 1.15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Green Dot + Network Name + Chevron Right Row
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _showNetworkDetailsSheet(context, widget.country, media),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF00E676), // Bright neon green dot
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0xFF00E676),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              media.primaryNetwork,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white70,
                              size: 20,
                            ),
                          ],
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
    );
  }

  // -------------------------------------------------------------
  // PLAN CARD WIDGET
  // -------------------------------------------------------------
  Widget _buildPlanCard(BuildContext context, ESimProduct plan, bool isDark) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      color: isDark ? AppColors.darkCard : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    plan.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    ref.watch(activeCurrencyProvider).format(plan.price, isUsd: true),
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: Formatters.formatDataAllowance(plan.dataAllowanceMb),
                  color: AppColors.primary,
                  showDot: false,
                ),
                StatusBadge(
                  label: '${plan.validityDays} Days',
                  color: AppColors.secondary,
                  showDot: false,
                ),
                StatusBadge(
                  label: plan.networkCoverage,
                  color: AppColors.accent,
                  showDot: false,
                ),
              ],
            ),
            const SizedBox(height: 14),
            CustomButton(
              label: 'Buy eSIM — ${ref.watch(activeCurrencyProvider).format(plan.price, isUsd: true)}',
              icon: Icons.flash_on_rounded,
              onPressed: () => _handleBuy(plan),
            ),
          ],
        ),
      ),
    );
  }
}
