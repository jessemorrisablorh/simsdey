import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/fraud_alert_model.dart';
import '../providers/admin_provider.dart';

class AdminFraudScreen extends ConsumerWidget {
  const AdminFraudScreen({super.key});

  void _resolveAlertDialog(
    BuildContext context,
    WidgetRef ref,
    FraudAlertModel alert,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text('Security Incident: ${alert.alertType}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'User: ${alert.userEmail}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(alert.details, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 16),
                const Text(
                  'Enforcement Action:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.warning,
              ),
              onPressed: () {
                ref
                    .read(adminControllerProvider.notifier)
                    .resolveFraud(alert.id, 'Wallet Activity Frozen');
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'User wallet frozen. Incident marked resolved.',
                    ),
                  ),
                );
              },
              child: const Text('Freeze Wallet'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () {
                ref
                    .read(adminControllerProvider.notifier)
                    .resolveFraud(
                      alert.id,
                      'Account Suspended & Leased Numbers Revoked',
                    );
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Account suspended. Incident resolved.'),
                  ),
                );
              },
              child: const Text('Suspend Account'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alertsAsync = ref.watch(adminFraudAlertsProvider);
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Fraud Monitoring & Compliance Alarms',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                  maxLines: 2,
                ),
              ),
              const SizedBox(width: 8),
              const StatusBadge(
                label: 'Velocity & Anti-Abuse',
                color: AppColors.error,
                showDot: false,
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Automated detection for rapid number churn, SMS pumping velocity, 3D-Secure payment failures, and high-risk network traffic.',
            style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
          ),
          const SizedBox(height: 24),

          alertsAsync.when(
            data: (alerts) {
              if (alerts.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.shield_outlined,
                  title: 'No active security incidents',
                  message:
                      'The network is safe. No velocity limit anomalies detected.',
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: alerts.length,
                separatorBuilder: (_, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final alert = alerts[index];
                  final isOpen =
                      alert.status == 'open' || alert.status == 'investigating';

                  Color sevColor;
                  switch (alert.severity) {
                    case 'critical':
                    case 'high':
                      sevColor = AppColors.error;
                      break;
                    case 'medium':
                      sevColor = AppColors.warning;
                      break;
                    default:
                      sevColor = AppColors.info;
                      break;
                  }

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: sevColor.withAlpha(25),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.warning_amber_rounded,
                              color: sevColor,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      alert.alertType.toUpperCase(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: sevColor,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    StatusBadge(
                                      label: alert.severity.toUpperCase(),
                                      color: sevColor,
                                      showDot: false,
                                    ),
                                    StatusBadge.fromStatus(alert.status),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'User: ${alert.userEmail}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  alert.details,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.lightTextSecondary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        Formatters.formatDateTime(
                                          alert.timestamp,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.lightTextTertiary,
                                        ),
                                      ),
                                    ),
                                    if (isOpen) ...[
                                      const SizedBox(width: 8),
                                      ElevatedButton(
                                        onPressed: () => _resolveAlertDialog(
                                          context,
                                          ref,
                                          alert,
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.error,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        child: const Text(
                                          'Enforce Action',
                                          style: TextStyle(fontSize: 11),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (alert.resolvedBy != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Resolution: ${alert.resolvedBy}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
        ],
      ),
    );
  }
}
