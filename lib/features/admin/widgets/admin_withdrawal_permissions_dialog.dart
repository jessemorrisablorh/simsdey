import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/admin_provider.dart';

class AdminWithdrawalPermissionsDialog extends ConsumerStatefulWidget {
  const AdminWithdrawalPermissionsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => const AdminWithdrawalPermissionsDialog(),
    );
  }

  @override
  ConsumerState<AdminWithdrawalPermissionsDialog> createState() =>
      _AdminWithdrawalPermissionsDialogState();
}

class _AdminWithdrawalPermissionsDialogState
    extends ConsumerState<AdminWithdrawalPermissionsDialog> {
  final _emailController = TextEditingController();
  final _feeController = TextEditingController();
  List<String>? _emails;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _feeController.text = ref.read(firestoreServiceProvider).withdrawalFeePercentage.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  void _addEmail(String email) {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty) return;

    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(clean)) {
      setState(() => _errorMessage = 'Please enter a valid email address.');
      return;
    }

    final current = List<String>.from(_emails ?? []);
    if (current.contains(clean)) {
      setState(() => _errorMessage = '$clean is already in the authorized list.');
      return;
    }

    setState(() {
      current.add(clean);
      _emails = current;
      _emailController.clear();
      _errorMessage = null;
    });
  }

  void _removeEmail(String email) {
    final current = List<String>.from(_emails ?? []);
    current.remove(email.toLowerCase());
    setState(() {
      _emails = current;
      _errorMessage = null;
    });
  }

  Future<void> _handleSave() async {
    final listToSave = _emails ?? [];
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final newFee = double.tryParse(_feeController.text.trim());
      if (newFee != null && newFee >= 0) {
        await ref.read(firestoreServiceProvider).saveWithdrawalFeePercentage(newFee);
      }

      await ref
          .read(adminControllerProvider.notifier)
          .updateAuthorizedWithdrawalAdmins(listToSave);

      if (!mounted) return;

      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            listToSave.isEmpty
                ? 'Withdrawal permissions reset: All administrators can withdraw.'
                : 'Authorized withdrawal admins updated successfully (${listToSave.length} saved).',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = 'Failed to save permissions: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUser = ref.watch(currentUserProvider);
    final currentEmail = currentUser?.email.toLowerCase().trim();

    final asyncAuthorized = ref.watch(authorizedWithdrawalAdminsProvider);

    // Initialize state with live stream value once available
    if (_emails == null && asyncAuthorized.hasValue) {
      _emails = List<String>.from(asyncAuthorized.value ?? []);
    }

    final emailList = _emails ?? (asyncAuthorized.value ?? []);

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(22.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings_rounded,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Withdrawal Permissions',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'Configure which admins can withdraw profit',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 14),

              // Status Banner
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: emailList.isEmpty
                      ? const Color(0xFFF59E0B).withAlpha(20)
                      : const Color(0xFF10B981).withAlpha(20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: emailList.isEmpty
                        ? const Color(0xFFF59E0B).withAlpha(80)
                        : const Color(0xFF10B981).withAlpha(80),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      emailList.isEmpty
                          ? Icons.info_outline_rounded
                          : Icons.lock_outline_rounded,
                      color: emailList.isEmpty
                          ? const Color(0xFFD97706)
                          : const Color(0xFF059669),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        emailList.isEmpty
                            ? 'Open Access: Any registered Administrator can withdraw profit. Add admin emails below to restrict withdrawals to specific authorized admins only.'
                            : 'Restricted Access: Only the ${emailList.length} administrator(s) listed below are authorized to execute profit payouts.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: isDark ? Colors.white70 : const Color(0xFF334155),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Global Withdrawal Fee Setting Row
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.percent_rounded, size: 20, color: AppColors.primary),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Withdrawal Fee Rate', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          Text('Global percentage deducted on cashouts', style: TextStyle(fontSize: 11, color: AppColors.lightTextSecondary)),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      child: TextField(
                        controller: _feeController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          isDense: true,
                          suffixText: '%',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Add Email Input Field
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      onSubmitted: _addEmail,
                      decoration: InputDecoration(
                        hintText: 'admin@example.com',
                        prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
                        isDense: true,
                        filled: true,
                        fillColor: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _addEmail(_emailController.text),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),

              // Shortcut: Add current user's email if not already present
              if (currentEmail != null &&
                  currentEmail.isNotEmpty &&
                  !emailList.contains(currentEmail)) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _addEmail(currentEmail),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_add_alt_1_rounded, size: 14, color: AppColors.primary),
                          const SizedBox(width: 6),
                          Text(
                            'Add my email ($currentEmail)',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: AppColors.error, fontSize: 11.5),
                ),
              ],

              const SizedBox(height: 14),
              Text(
                'Authorized Administrators (${emailList.length}):',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),

              // List of Authorized Admins
              Expanded(
                child: emailList.isEmpty
                    ? Center(
                        child: Text(
                          'No specific administrators configured.\nAll admins currently have withdrawal rights.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.white38 : Colors.black38,
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: emailList.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final email = emailList[index];
                          final isMe = email == currentEmail;

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkCard : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  size: 18,
                                  color: isMe ? const Color(0xFF10B981) : AppColors.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          email,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981).withAlpha(30),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: const Text(
                                            'YOU',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF10B981),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.error,
                                  ),
                                  tooltip: 'Remove',
                                  onPressed: () => _removeEmail(email),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 14),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _isSaving ? null : _handleSave,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isSaving ? 'Saving...' : 'Save Permissions',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
