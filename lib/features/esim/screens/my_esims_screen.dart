import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/esim_model.dart';
import '../providers/esim_provider.dart';
import 'esim_install_dialog.dart';

class MyESimsScreen extends ConsumerWidget {
  const MyESimsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final esimsAsync = ref.watch(userEsimsStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasPurchasedEsim = esimsAsync.value?.isNotEmpty ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My eSIMs'),
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
        actions: [
          IconButton(
            tooltip: 'Add new plan',
            icon: const Icon(Icons.add_shopping_cart_outlined, color: AppColors.primary),
            onPressed: () => context.push('/select-country'),
          ),
        ],
      ),
      floatingActionButton: hasPurchasedEsim
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/select-country'),
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Purchase eSIM', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
      body: SafeArea(
        child: esimsAsync.when(
          data: (esims) {
            if (esims.isEmpty) {
              return EmptyStateView(
                icon: Icons.sim_card_outlined,
                title: 'No eSIMs purchased yet',
                message:
                    'Purchase high-speed global mobile data plans in over 190+ countries with instant digital activation.',
                actionLabel: 'Purchase eSIM',
                onAction: () => context.push('/select-country'),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: esims.length,
              separatorBuilder: (_, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final esim = esims[index];
                return _buildESimCard(context, esim, isDark);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) =>
              Center(child: Text('Error loading eSIMs: $error')),
        ),
      ),
    );
  }

  Widget _buildESimCard(BuildContext context, ESimOrder esim, bool isDark) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CountryFlagAvatar(countryCode: esim.countryCode, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        esim.planName,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ICCID: ${esim.iccid}',
                        style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge.fromStatus(esim.status.displayName),
              ],
            ),
            const SizedBox(height: 16),

            // Usage Progress
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '${Formatters.formatDataAllowance(esim.dataRemainingMb)} remaining',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${Formatters.formatDataAllowance(esim.dataUsedMb)} / ${Formatters.formatDataAllowance(esim.dataAllowanceMb)} used',
                    style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: esim.usagePercent,
                minHeight: 8,
                backgroundColor: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
              ),
            ),
            const SizedBox(height: 14),

            // Expiry info
            Row(
              children: [
                const Icon(Icons.schedule, size: 14, color: AppColors.lightTextSecondary),
                const SizedBox(width: 6),
                Text(
                  'Expires on ${Formatters.formatDate(esim.expiresAt)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => ESimInstallDialog(order: esim),
                      );
                    },
                    icon: const Icon(Icons.qr_code_2, size: 18),
                    label: const Text('Install / QR Code'),
                  ),
                ),
                if (esim.topUpAvailable) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Top-up data package options loaded.')),
                        );
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Top Up Data'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
