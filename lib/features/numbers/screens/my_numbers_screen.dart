import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/phone_number_model.dart';
import '../providers/numbers_provider.dart';

class MyNumbersScreen extends ConsumerWidget {
  const MyNumbersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numbersAsync = ref.watch(userNumbersStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasPurchasedNumber = numbersAsync.value?.isNotEmpty ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Numbers'),
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/number-store'),
            icon: const Icon(Icons.add_call, size: 18),
            label: const Text('Rent Line', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: hasPurchasedNumber
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/number-store'),
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              icon: const Icon(Icons.add_call),
              label: const Text(
                'Rent Number',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: SafeArea(
        child: numbersAsync.when(
          data: (numbers) {
            if (numbers.isEmpty) {
              return EmptyStateView(
                icon: Icons.phone_disabled_rounded,
                title: 'No virtual numbers rented yet',
                message:
                    'Rent a private second phone number for SMS verification, business calls, and messaging.',
                actionLabel: 'Rent a Number',
                onAction: () => context.push('/number-store'),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: numbers.length,
              separatorBuilder: (_, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final num = numbers[index];
                return _buildNumberCard(context, ref, num, isDark);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error loading numbers: $e')),
        ),
      ),
    );
  }

  Widget _buildNumberCard(
    BuildContext context,
    WidgetRef ref,
    RentedNumber number,
    bool isDark,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CountryFlagAvatar(countryCode: number.countryCode, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        number.phoneNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${number.countryName} • ${number.numberType.displayName}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                StatusBadge.fromStatus(number.status.displayName),
              ],
            ),
            const SizedBox(height: 14),

            // Capabilities Checklist
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: number.supportsSms ? 'SMS Supported' : 'No SMS',
                  color: number.supportsSms
                      ? AppColors.success
                      : AppColors.error,
                  showDot: false,
                ),
                StatusBadge(
                  label: number.supportsVoice ? 'Voice Supported' : 'No Voice',
                  color: number.supportsVoice
                      ? AppColors.success
                      : AppColors.error,
                  showDot: false,
                ),
                StatusBadge(
                  label:
                      '${ref.watch(activeCurrencyProvider).format(number.renewalPrice, isUsd: true)} / ${number.billingPeriod.displayName}',
                  color: AppColors.info,
                  showDot: false,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Expiry info & Auto-renewal toggle
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 14,
                        color: AppColors.lightTextSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Expires ${Formatters.formatDate(number.expiresAt)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    const Text(
                      'Auto-Renew',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Switch(
                      value: number.autoRenew,
                      activeTrackColor: AppColors.primary,
                      onChanged: (val) {
                        ref
                            .read(numbersControllerProvider.notifier)
                            .toggleAutoRenew(number.id, val);
                      },
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 20),

            // Communication Shortcuts
            Row(
              children: [
                if (number.supportsSms)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/sms'),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Messages'),
                    ),
                  ),
                if (number.supportsSms && number.supportsVoice)
                  const SizedBox(width: 10),
                if (number.supportsVoice)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => context.push('/dialpad'),
                      icon: const Icon(Icons.phone_outlined, size: 18),
                      label: const Text('Dialer'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
