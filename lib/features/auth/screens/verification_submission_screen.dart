import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/app_providers.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/status_badge.dart';
import '../providers/auth_provider.dart';

class VerificationSubmissionScreen extends ConsumerStatefulWidget {
  const VerificationSubmissionScreen({super.key});

  @override
  ConsumerState<VerificationSubmissionScreen> createState() =>
      _VerificationSubmissionScreenState();
}

class _VerificationSubmissionScreenState
    extends ConsumerState<VerificationSubmissionScreen> {
  String? _idDocName;
  String? _selfieName;
  String? _addressDocName;
  bool _isSubmitting = false;

  void _simulateUpload(int step) {
    setState(() {
      if (step == 1) _idDocName = 'Passport_Scan_International.pdf';
      if (step == 2) _selfieName = 'Biometric_Live_Selfie.jpg';
      if (step == 3) _addressDocName = 'Utility_Bill_ProofOfAddress.pdf';
    });
  }

  void _handleSubmit() async {
    if (_idDocName == null || _selfieName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload both Government ID and Selfie to submit.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    await ref.read(authServiceProvider).submitIdentityVerification(
          idDocumentUrl: _idDocName!,
          selfieUrl: _selfieName!,
          addressDocumentUrl: _addressDocName,
        );
    setState(() => _isSubmitting = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.success,
          content: Text('Verification documents submitted successfully for compliance review.'),
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final currentStatus = user?.verificationStatus ?? VerificationStatus.notStarted;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Identity & Compliance'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header status card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(25),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Verification Status',
                              style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
                            ),
                            const SizedBox(height: 4),
                            StatusBadge.fromStatus(currentStatus.displayName),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  'Regulatory Telecom Compliance',
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Certain jurisdictions (such as Germany, France, and Singapore) legally require certified identity verification prior to leasing local mobile and geographic virtual numbers.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),

                // Step 1: ID Document
                _buildUploadTile(
                  icon: Icons.badge_outlined,
                  stepNumber: '1',
                  title: 'Government-Issued Photo ID',
                  subtitle: 'International Passport, Driver\'s License, or National Identity Card',
                  fileName: _idDocName,
                  onUpload: () => _simulateUpload(1),
                  isDark: isDark,
                ),
                const SizedBox(height: 14),

                // Step 2: Selfie Verification
                _buildUploadTile(
                  icon: Icons.camera_front_outlined,
                  stepNumber: '2',
                  title: 'Biometric Selfie Liveness Check',
                  subtitle: 'Clear, well-lit photo of your face confirming match with your ID document',
                  fileName: _selfieName,
                  onUpload: () => _simulateUpload(2),
                  isDark: isDark,
                ),
                const SizedBox(height: 14),

                // Step 3: Proof of Address
                _buildUploadTile(
                  icon: Icons.home_work_outlined,
                  stepNumber: '3',
                  title: 'Proof of Address (Optional for US/UK)',
                  subtitle: 'Utility bill, bank statement, or tenancy agreement issued within last 90 days',
                  fileName: _addressDocName,
                  onUpload: () => _simulateUpload(3),
                  isDark: isDark,
                ),
                const SizedBox(height: 32),

                CustomButton(
                  label: currentStatus == VerificationStatus.pending
                      ? 'Re-submit Updated Documents'
                      : 'Submit Verification for Review',
                  isLoading: _isSubmitting,
                  onPressed: _handleSubmit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUploadTile({
    required IconData icon,
    required String stepNumber,
    required String title,
    required String subtitle,
    required String? fileName,
    required VoidCallback onUpload,
    required bool isDark,
  }) {
    final hasFile = fileName != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasFile
              ? AppColors.success.withAlpha(120)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: hasFile ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: hasFile ? AppColors.success.withAlpha(25) : AppColors.primary.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              hasFile ? Icons.check_circle_outline : icon,
              size: 20,
              color: hasFile ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
                if (hasFile) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.attach_file, size: 14, color: AppColors.success),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: onUpload,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(60, 32),
            ),
            child: Text(
              hasFile ? 'Replace' : 'Upload',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
