import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/custom_button.dart';
import '../providers/admin_provider.dart';

class AdminSendNotificationDialog extends ConsumerStatefulWidget {
  final String? initialTargetUserId;
  final String? initialTargetUserName;
  final String? initialTargetRole;

  const AdminSendNotificationDialog({
    super.key,
    this.initialTargetUserId,
    this.initialTargetUserName,
    this.initialTargetRole,
  });

  static Future<int?> show(
    BuildContext context, {
    String? initialTargetUserId,
    String? initialTargetUserName,
    String? initialTargetRole,
  }) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => AdminSendNotificationDialog(
        initialTargetUserId: initialTargetUserId,
        initialTargetUserName: initialTargetUserName,
        initialTargetRole: initialTargetRole,
      ),
    );
  }

  @override
  ConsumerState<AdminSendNotificationDialog> createState() =>
      _AdminSendNotificationDialogState();
}

class _AdminSendNotificationDialogState
    extends ConsumerState<AdminSendNotificationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();

  late String _selectedTargetRole;
  String _selectedType = 'general';
  String? _selectedActionRoute;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _selectedTargetRole = widget.initialTargetRole ?? 'users';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _handleSend() async {
    if (!_formKey.currentState!.validate() || _isSending) return;

    setState(() => _isSending = true);

    try {
      final count = await ref
          .read(adminControllerProvider.notifier)
          .sendBroadcastNotification(
            title: _titleController.text.trim(),
            body: _bodyController.text.trim(),
            targetRole: _selectedTargetRole,
            type: _selectedType,
            actionRoute: _selectedActionRoute,
          );

      if (!mounted) return;
      setState(() => _isSending = false);

      Navigator.of(context).pop(count);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Notification delivered successfully to $count recipient(s)!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Failed to broadcast notification: $e'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(25),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.campaign, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Broadcast Notification',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Target Audience (Select Role)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),

              // Role Selector Chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildRoleChip(
                    role: 'users',
                    label: 'All Users',
                    icon: Icons.people_outline,
                  ),
                  _buildRoleChip(
                    role: 'admins',
                    label: 'Admins Only',
                    icon: Icons.admin_panel_settings_outlined,
                  ),
                  _buildRoleChip(
                    role: 'all',
                    label: 'Everyone',
                    icon: Icons.public,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Title Field
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Notification Title',
                  hintText: 'e.g. 50% Off Global eSIM Plans!',
                  prefixIcon: const Icon(Icons.title, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter notification title'
                    : null,
                maxLength: 65,
              ),
              const SizedBox(height: 12),

              // Message Body Field
              TextFormField(
                controller: _bodyController,
                decoration: InputDecoration(
                  labelText: 'Message Body',
                  hintText: 'Write the message every user will receive...',
                  prefixIcon: const Icon(Icons.message_outlined, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                maxLines: 3,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter message content'
                    : null,
                maxLength: 250,
              ),
              const SizedBox(height: 12),

              // Category / Type Dropdown
              DropdownButtonFormField<String>(
                initialValue: _selectedType,
                decoration: InputDecoration(
                  labelText: 'Notification Category',
                  prefixIcon: const Icon(Icons.category_outlined, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: const [
                  DropdownMenuItem(value: 'general', child: Text('📢 General Announcement')),
                  DropdownMenuItem(value: 'promotional', child: Text('🎁 Promotional / Discount')),
                  DropdownMenuItem(value: 'esim', child: Text('📶 eSIM Data Offer')),
                  DropdownMenuItem(value: 'number', child: Text('📱 Virtual Numbers Update')),
                  DropdownMenuItem(value: 'security', child: Text('🔒 Security & System Alert')),
                  DropdownMenuItem(value: 'support', child: Text('💬 Support Message')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _selectedType = val);
                },
              ),
              const SizedBox(height: 12),

              // Action Route
              DropdownButtonFormField<String?>(
                initialValue: _selectedActionRoute,
                decoration: InputDecoration(
                  labelText: 'Target Screen on Tap (Optional)',
                  prefixIcon: const Icon(Icons.touch_app_outlined, size: 18),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: const [
                  DropdownMenuItem(value: null, child: Text('None (Just Dismiss)')),
                  DropdownMenuItem(value: '/esim-marketplace', child: Text('eSIM Marketplace')),
                  DropdownMenuItem(value: '/number-store', child: Text('Virtual Numbers Store')),
                  DropdownMenuItem(value: '/sms-verification', child: Text('SMS OTP Verification')),
                  DropdownMenuItem(value: '/wallet', child: Text('Wallet Screen')),
                  DropdownMenuItem(value: '/support', child: Text('Live Support Chat')),
                ],
                onChanged: (val) => setState(() => _selectedActionRoute = val),
              ),
              const SizedBox(height: 16),

              // Live Preview Mockup
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF141C2B) : const Color(0xFFF3F7FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? const Color(0xFF23354E) : AppColors.primary.withAlpha(40),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.phone_android, size: 14, color: AppColors.primary),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Live Device Notification Preview',
                            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          'Just now',
                          style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _titleController.text.trim().isEmpty
                          ? 'Notification Title'
                          : _titleController.text.trim(),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _bodyController.text.trim().isEmpty
                          ? 'This is how your message will appear on customer devices.'
                          : _bodyController.text.trim(),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        SizedBox(
          width: 140,
          child: CustomButton(
            label: 'Send Now',
            icon: Icons.send_rounded,
            isLoading: _isSending,
            onPressed: _handleSend,
          ),
        ),
      ],
    );
  }

  Widget _buildRoleChip({
    required String role,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedTargetRole == role;
    return ChoiceChip(
      selected: isSelected,
      onSelected: (val) {
        if (val) setState(() => _selectedTargetRole = role);
      },
      avatar: Icon(
        icon,
        size: 15,
        color: isSelected ? Colors.white : AppColors.primary,
      ),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? Colors.white : null,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.lightBorder,
        ),
      ),
    );
  }
}
