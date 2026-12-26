import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/phone_number_model.dart';
import '../providers/numbers_provider.dart';

class NumberMarketplaceScreen extends ConsumerStatefulWidget {
  const NumberMarketplaceScreen({super.key});

  @override
  ConsumerState<NumberMarketplaceScreen> createState() => _NumberMarketplaceScreenState();
}

class _NumberMarketplaceScreenState extends ConsumerState<NumberMarketplaceScreen> {
  void _handleRentNumber(AvailablePhoneNumber number) {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    context.push('/number-pricing', extra: number);
  }

  @override
  Widget build(BuildContext context) {
    final numbersAsync = ref.watch(availableNumbersProvider);
    final selectedCountry = ref.watch(numberCountryFilterProvider);
    final selectedCap = ref.watch(numberCapabilityFilterProvider);
    final controllerState = ref.watch(numbersControllerProvider);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Virtual Numbers'),
        actions: [
          IconButton(
            tooltip: 'Messages',
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            onPressed: () => context.push('/sms'),
          ),
          IconButton(
            tooltip: 'Phone Dialer',
            icon: const Icon(Icons.dialpad_rounded),
            onPressed: () => context.push('/dialpad'),
          ),
          IconButton(
            tooltip: 'SMS OTP Verification',
            icon: const Icon(Icons.mark_email_read_outlined),
            onPressed: () => context.push('/sms-verification'),
          ),
          IconButton(
            tooltip: 'My Numbers',
            icon: const Icon(Icons.phone_iphone),
            onPressed: () => context.push('/my-numbers'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Country and Capability Selectors
            FadeInDown(
              duration: const Duration(milliseconds: 350),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                child: Column(
                  children: [
                    // Country row
                    Row(
                      children: [
                        const Text(
                          'Destination:',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedCountry,
                                isExpanded: true,
                                items: const [
                                  DropdownMenuItem(value: 'US', child: Text('🇺🇸 United States (+1)')),
                                  DropdownMenuItem(value: 'CA', child: Text('🇨🇦 Canada (+1)')),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    ref.read(numberCountryFilterProvider.notifier).setCountry(val);
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Capability filter chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            selected: selectedCap == null,
                            label: const Text('All Capabilities', style: TextStyle(fontSize: 12)),
                            onSelected: (_) => ref.read(numberCapabilityFilterProvider.notifier).setCapability(null),
                            selectedColor: AppColors.primary.withAlpha(40),
                            checkmarkColor: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            selected: selectedCap == NumberCapability.smsAndVoice,
                            label: const Text('SMS + Voice', style: TextStyle(fontSize: 12)),
                            onSelected: (_) => ref.read(numberCapabilityFilterProvider.notifier).setCapability(NumberCapability.smsAndVoice),
                            selectedColor: AppColors.primary.withAlpha(40),
                            checkmarkColor: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            selected: selectedCap == NumberCapability.smsOnly,
                            label: const Text('SMS Only', style: TextStyle(fontSize: 12)),
                            onSelected: (_) => ref.read(numberCapabilityFilterProvider.notifier).setCapability(NumberCapability.smsOnly),
                            selectedColor: AppColors.primary.withAlpha(40),
                            checkmarkColor: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            selected: selectedCap == NumberCapability.voiceOnly,
                            label: const Text('Voice Only', style: TextStyle(fontSize: 12)),
                            onSelected: (_) => ref.read(numberCapabilityFilterProvider.notifier).setCapability(NumberCapability.voiceOnly),
                            selectedColor: AppColors.primary.withAlpha(40),
                            checkmarkColor: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),

            // Number inventory list
            Expanded(
              child: numbersAsync.when(
                data: (numbers) {
                  if (numbers.isEmpty) {
                    return const EmptyStateView(
                      icon: Icons.phone_disabled_rounded,
                      title: 'No numbers found',
                      message: 'No available numbers match this filter combination. Try another country or capability.',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: numbers.length,
                    separatorBuilder: (_, index) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final item = numbers[index];
                      return FadeInUp(
                        duration: const Duration(milliseconds: 300),
                        child: _buildNumberCard(context, item, isDark, controllerState.isLoading),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => EmptyStateView(
                  icon: Icons.phone_disabled_rounded,
                  title: 'Virtual numbers unavailable',
                  message: e.toString().replaceAll('Exception: ', ''),
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(availableNumbersProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNumberCard(
    BuildContext context,
    AvailablePhoneNumber item,
    bool isDark,
    bool isBusy,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CountryFlagAvatar(countryCode: item.countryCode, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.phoneNumber,
                        style: GoogleFonts.spaceGrotesk(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.countryName} • ${item.numberType.displayName}',
                        style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${ref.watch(activeCurrencyProvider).format(item.monthlyPrice, isUsd: true)}/mo',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
                      ),
                    ),
                    Text(
                      'or ${ref.watch(activeCurrencyProvider).format(item.weeklyPrice, isUsd: true)}/wk',
                      style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Capabilities Checklist
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: item.supportsSms ? '✓ SMS Enabled' : '✕ No SMS',
                  color: item.supportsSms ? AppColors.success : AppColors.error,
                  showDot: false,
                ),
                StatusBadge(
                  label: item.supportsVoice ? '✓ Voice Enabled' : '✕ No Voice',
                  color: item.supportsVoice ? AppColors.success : AppColors.error,
                  showDot: false,
                ),
                if (item.requiresIdentityVerification)
                  const StatusBadge(
                    label: 'ID Verification Required',
                    color: AppColors.warning,
                    showDot: true,
                  ),
              ],
            ),
            const SizedBox(height: 16),

            CustomButton(
              label: 'Get Number',
              isLoading: isBusy,
              onPressed: () => _handleRentNumber(item),
            ),
          ],
        ),
      ),
    );
  }
}
