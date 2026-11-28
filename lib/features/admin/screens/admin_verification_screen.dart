import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/admin_models.dart';
import '../providers/admin_provider.dart';

class AdminVerificationScreen extends ConsumerWidget {
  const AdminVerificationScreen({super.key});

  void _reviewDialog(BuildContext context, WidgetRef ref, VerificationRequest req) {
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Review: ${req.userName} (${req.country})'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('User: ${req.userEmail}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('SUBMITTED ARTIFACTS:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text('• Government ID: ${req.idDocumentUrl ?? "Passport_Scan_International.pdf"}', style: const TextStyle(fontSize: 12)),
                      Text('• Biometric Selfie: ${req.selfieUrl ?? "Biometric_Live_Selfie.jpg"}', style: const TextStyle(fontSize: 12)),
                      if (req.addressDocumentUrl != null)
                        Text('• Proof of Address: ${req.addressDocumentUrl}', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Compliance Review Notes',
                    hintText: 'e.g., ID verified against government database.',
                  ),
                  maxLines: 2,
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
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () {
                Navigator.of(ctx).pop();
                ref.read(adminControllerProvider.notifier).reviewVerification(
                      req.id,
                      false,
                      notesController.text.trim().isEmpty ? 'Rejected by compliance' : notesController.text.trim(),
                    );
              },
              child: const Text('Reject'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
              onPressed: () {
                Navigator.of(ctx).pop();
                ref.read(adminControllerProvider.notifier).reviewVerification(
                      req.id,
                      true,
                      notesController.text.trim().isEmpty ? 'Approved certified by KYC' : notesController.text.trim(),
                    );
              },
              child: const Text('Approve'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verificationsAsync = ref.watch(adminVerificationsProvider);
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
                  'Identity Verification & Compliance Queue',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                  maxLines: 2,
                ),
              ),
              const SizedBox(width: 8),
              const StatusBadge(label: 'KYC / Telecom AML', color: AppColors.primary, showDot: false),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Review user uploaded government identification and proof of address documents before unblocking leased virtual phone numbers.',
            style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
          ),
          const SizedBox(height: 24),

          verificationsAsync.when(
            data: (requests) {
              if (requests.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.verified_user_outlined,
                  title: 'No pending verifications',
                  message: 'The compliance review queue is currently empty.',
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: requests.length,
                separatorBuilder: (_, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final req = requests[index];
                  final isPending = req.status == VerificationStatus.pending;

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          CountryFlagAvatar(countryCode: req.country, size: 40),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        req.userName,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusBadge.fromStatus(req.status.displayName),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  req.userEmail,
                                  style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Submitted: ${Formatters.formatDateTime(req.submittedAt)}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.lightTextTertiary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (req.notes != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Notes: ${req.notes}',
                                    style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (isPending)
                            ElevatedButton(
                              onPressed: () => _reviewDialog(context, ref, req),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              child: const Text('Review', style: TextStyle(fontSize: 12)),
                            )
                          else
                            OutlinedButton(
                              onPressed: () => _reviewDialog(context, ref, req),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              child: const Text('Details', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading verification queue: $e')),
          ),
        ],
      ),
    );
  }
}
