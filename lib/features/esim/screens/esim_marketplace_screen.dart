import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/esim_model.dart';
import '../providers/esim_provider.dart';
import 'esim_install_dialog.dart';
import '../widgets/paystack_payment_sheet.dart';

class ESimMarketplaceScreen extends ConsumerStatefulWidget {
  const ESimMarketplaceScreen({super.key});

  @override
  ConsumerState<ESimMarketplaceScreen> createState() => _ESimMarketplaceScreenState();
}

class _ESimMarketplaceScreenState extends ConsumerState<ESimMarketplaceScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    ref.read(esimSearchFilterProvider.notifier).setSearch(text);
  }

  void _onCategoryChanged(ESimCategory? category) {
    ref.read(esimCategoryFilterProvider.notifier).setCategory(category);
  }

  void _handleBuyPlan(ESimProduct plan) async {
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

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(esimProductsProvider);
    final selectedCategory = ref.watch(esimCategoryFilterProvider);
    final controllerState = ref.watch(esimControllerProvider);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('eSIM Store'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/my-esims'),
            icon: const Icon(Icons.sim_card, size: 18),
            label: const Text('My eSIMs'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search Bar & Filter Tabs
            FadeInDown(
              duration: const Duration(milliseconds: 350),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Search destinations e.g. USA, UK, Europe...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _onSearchChanged('');
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Category Filter Chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildCategoryChip('All Plans', null, selectedCategory == null),
                          const SizedBox(width: 8),
                          _buildCategoryChip('Local', ESimCategory.local, selectedCategory == ESimCategory.local),
                          const SizedBox(width: 8),
                          _buildCategoryChip('Regional', ESimCategory.regional, selectedCategory == ESimCategory.regional),
                          const SizedBox(width: 8),
                          _buildCategoryChip('Global', ESimCategory.global, selectedCategory == ESimCategory.global),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),

            // Products Grid / List
            Expanded(
              child: productsAsync.when(
                data: (products) {
                  if (products.isEmpty) {
                    return const EmptyStateView(
                      icon: Icons.search_off_rounded,
                      title: 'No eSIM plans found',
                      message: 'Try adjusting your search criteria or destination filter.',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: products.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final plan = products[index];
                      return FadeInUp(
                        duration: const Duration(milliseconds: 300),
                        child: _buildPlanCard(context, plan, isDark, controllerState.isLoading),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading plans: $e')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip(String label, ESimCategory? category, bool isSelected) {
    return FilterChip(
      selected: isSelected,
      label: Text(label, style: const TextStyle(fontSize: 12)),
      onSelected: (_) => _onCategoryChanged(category),
      selectedColor: AppColors.primary.withAlpha(40),
      checkmarkColor: AppColors.primary,
    );
  }

  Widget _buildPlanCard(BuildContext context, ESimProduct plan, bool isDark, bool isBusy) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CountryFlagAvatar(countryCode: plan.countryCode, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${plan.countryName} • ${plan.networkCoverage}',
                        style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    ref.watch(activeCurrencyProvider).format(plan.price, isUsd: true),
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: '${Formatters.formatDataAllowance(plan.dataAllowanceMb)} Data',
                  color: AppColors.primary,
                  showDot: false,
                ),
                StatusBadge(
                  label: '${plan.validityDays} Days Validity',
                  color: AppColors.secondary,
                  showDot: false,
                ),
                StatusBadge(
                  label: plan.supportedNetworks.join(' / '),
                  color: AppColors.accent,
                  showDot: false,
                ),
              ],
            ),
            const SizedBox(height: 16),
            CustomButton(
              label: 'Buy Now — ${ref.watch(activeCurrencyProvider).format(plan.price, isUsd: true)}',
              isLoading: isBusy,
              onPressed: () => _handleBuyPlan(plan),
            ),
          ],
        ),
      ),
    );
  }
}
