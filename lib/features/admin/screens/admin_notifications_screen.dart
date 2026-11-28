import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/admin_models.dart';
import '../providers/admin_provider.dart';

class AdminNotificationsScreen extends ConsumerStatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  ConsumerState<AdminNotificationsScreen> createState() => _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends ConsumerState<AdminNotificationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _searchHistoryController = TextEditingController();

  String _selectedTargetRole = 'users'; // 'users', 'admins', 'all'
  String _selectedType = 'general';
  String? _selectedActionRoute;
  int _previewMode = 0; // 0: iOS Lock Screen, 1: Android Shade, 2: In-App Toast
  bool _isSending = false;
  String _historyQuery = '';

  // Preset Campaign Templates for 1-Tap Autocomplete
  static const List<Map<String, String>> _campaignTemplates = [
    {
      'name': '✈️ 50% Off Flash Sale',
      'title': 'Limited Offer: 50% Off Global eSIMs! ✈️',
      'body': 'Travel the world connected! Enjoy 50% discount on 5GB & 10GB regional eSIM plans for the next 48 hours.',
      'type': 'promotional',
      'route': '/esim-marketplace',
    },
    {
      'name': '💰 Wallet Deposit Bonus',
      'title': 'Deposit \$20+ Today & Get \$3 Free Cash! 🎁',
      'body': 'Top up your Simsdey wallet with \$20 or more and receive an instant \$3.00 gift credit directly in your balance.',
      'type': 'promotional',
      'route': '/wallet',
    },
    {
      'name': '📱 Private Numbers In Stock',
      'title': 'Fresh US & UK Virtual Numbers Restocked 📱',
      'body': 'Need a private phone number for WhatsApp, Telegram, or business? Fresh non-VoIP carrier numbers are live now.',
      'type': 'number',
      'route': '/number-store',
    },
    {
      'name': '🛠️ Scheduled Maintenance',
      'title': 'Notice: Scheduled Core Network Upgrade 🛠️',
      'body': 'We are performing routine server optimizations tonight between 02:00 - 03:00 UTC. In-flight eSIM data remains unaffected.',
      'type': 'security',
      'route': '',
    },
    {
      'name': '🔒 Security Advisory',
      'title': 'Simsdey Security: Protect Your Account with App Lock',
      'body': 'Keep your wallet and private virtual numbers secure. Turn on Biometric Face ID or Fingerprint Lock in Profile Settings.',
      'type': 'security',
      'route': '',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    _searchHistoryController.dispose();
    super.dispose();
  }

  void _applyTemplate(Map<String, String> template) {
    setState(() {
      _titleController.text = template['title'] ?? '';
      _bodyController.text = template['body'] ?? '';
      _selectedType = template['type'] ?? 'general';
      final route = template['route'];
      _selectedActionRoute = (route != null && route.isNotEmpty) ? route : null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primary,
        duration: const Duration(milliseconds: 1400),
        content: Row(
          children: [
            const Icon(Icons.auto_fix_high, color: AppColors.onPrimary, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Template "${template['name']}" applied!',
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.onPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleBroadcast() async {
    if (!_formKey.currentState!.validate() || _isSending) return;

    final targetName = _selectedTargetRole == 'admins'
        ? 'all Admins & Staff'
        : (_selectedTargetRole == 'users' ? 'all registered Customers' : 'EVERYONE (Users + Admins)');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(25),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.campaign, color: AppColors.primary, size: 22),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Confirm Broadcast',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You are about to broadcast this push notification to $targetName:',
                style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withAlpha(40)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _titleController.text.trim(),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _bodyController.text.trim(),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'This action will deliver in-app notifications and background push messages immediately.',
                style: TextStyle(fontSize: 11, color: AppColors.lightTextTertiary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Confirm & Send'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSending = true);

    try {
      final count = await ref.read(adminControllerProvider.notifier).sendBroadcastNotification(
            title: _titleController.text.trim(),
            body: _bodyController.text.trim(),
            targetRole: _selectedTargetRole,
            type: _selectedType,
            actionRoute: _selectedActionRoute,
          );

      if (!mounted) return;
      setState(() {
        _isSending = false;
        _titleController.clear();
        _bodyController.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Broadcast successfully delivered to $count recipient(s)!',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );

      _tabController.animateTo(1);
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Error broadcasting notification: $e',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final usersAsync = ref.watch(adminUsersStreamProvider);
    final broadcastsAsync = ref.watch(adminBroadcastsStreamProvider);

    final allUsers = usersAsync.value ?? [];
    final totalUsersCount = allUsers.where((u) => !u.isAdmin).length;
    final totalAdminsCount = allUsers.where((u) => u.isAdmin).length;
    final broadcasts = broadcastsAsync.value ?? [];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Header stats banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF162133) : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(20),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.asset(
                              'assets/icons/icon_rounded_1024.png',
                              width: 28,
                              height: 28,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Global Push & Broadcast Hub',
                              style: GoogleFonts.spaceGrotesk(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Send instant in-app alerts and mobile push notifications by user role.',
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.white60 : AppColors.lightTextSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Audience Stat Chips
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Customers',
                          value: '$totalUsersCount',
                          icon: Icons.people_outline,
                          color: AppColors.primary,
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Admins & Staff',
                          value: '$totalAdminsCount',
                          icon: Icons.admin_panel_settings_outlined,
                          color: Colors.orange,
                          isDark: isDark,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMetricTile(
                          label: 'Broadcasts',
                          value: '${broadcasts.length}',
                          icon: Icons.history,
                          color: AppColors.success,
                          isDark: isDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Tab Bar
            TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: isDark ? Colors.white60 : AppColors.lightTextSecondary,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              tabs: const [
                Tab(
                  icon: Icon(Icons.edit_notifications_outlined, size: 18),
                  text: 'Compose Broadcast',
                ),
                Tab(
                  icon: Icon(Icons.history_toggle_off, size: 18),
                  text: 'Sent History',
                ),
              ],
            ),

            // Tab Views
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildComposeTab(isDark, totalUsersCount, totalAdminsCount),
                  _buildHistoryTab(broadcasts, isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposeTab(bool isDark, int usersCount, int adminsCount) {
    final targetCount = _selectedTargetRole == 'admins'
        ? adminsCount
        : (_selectedTargetRole == 'users' ? usersCount : (usersCount + adminsCount));

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Quick Campaign Templates
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF162133) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.bolt, size: 15, color: AppColors.primary),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '1-Tap Campaign Templates',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _campaignTemplates.map((template) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ActionChip(
                            avatar: const Icon(Icons.auto_awesome, size: 14, color: AppColors.primary),
                            label: Text(
                              template['name'] ?? '',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                            ),
                            backgroundColor: isDark ? const Color(0xFF1E2D44) : const Color(0xFFF1F5F9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: isDark ? const Color(0xFF2E4362) : AppColors.lightBorder,
                              ),
                            ),
                            onPressed: () => _applyTemplate(template),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Target Selection Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF162133) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.filter_list, size: 15, color: AppColors.primary),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '1. Target Audience Segment',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(20),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '~$targetCount Recipients',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildAudienceChip(
                        role: 'users',
                        title: 'All Customers',
                        subtitle: '$usersCount accounts',
                        icon: Icons.people_outline,
                      ),
                      _buildAudienceChip(
                        role: 'admins',
                        title: 'Admins & Staff',
                        subtitle: '$adminsCount staff',
                        icon: Icons.admin_panel_settings_outlined,
                      ),
                      _buildAudienceChip(
                        role: 'all',
                        title: 'Everyone (All)',
                        subtitle: '${usersCount + adminsCount} accounts',
                        icon: Icons.public,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Notification Details Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF162133) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(Icons.edit_note, size: 15, color: AppColors.primary),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '2. Notification Content',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Title Field
                  TextFormField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      labelText: 'Push Title',
                      hintText: 'e.g. 50% Off Global eSIM Plans! ✈️',
                      prefixIcon: const Icon(Icons.title, size: 18),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      counterText: '${_titleController.text.length}/65',
                      counterStyle: TextStyle(
                        fontSize: 10,
                        color: _titleController.text.length > 55 ? AppColors.warning : AppColors.lightTextTertiary,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a title' : null,
                    maxLength: 65,
                  ),
                  const SizedBox(height: 10),

                  // Message Body Field
                  TextFormField(
                    controller: _bodyController,
                    decoration: InputDecoration(
                      labelText: 'Message Body',
                      hintText: 'Type the push notification message...',
                      prefixIcon: const Icon(Icons.message_outlined, size: 18),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      counterText: '${_bodyController.text.length}/250',
                      counterStyle: TextStyle(
                        fontSize: 10,
                        color: _bodyController.text.length > 220 ? AppColors.warning : AppColors.lightTextTertiary,
                      ),
                    ),
                    maxLines: 3,
                    onChanged: (_) => setState(() {}),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter message body' : null,
                    maxLength: 250,
                  ),
                  const SizedBox(height: 12),

                  // Category & Action Route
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

                  DropdownButtonFormField<String?>(
                    initialValue: _selectedActionRoute,
                    decoration: InputDecoration(
                      labelText: 'On Tap Destination (In-App Deep Link)',
                      prefixIcon: const Icon(Icons.touch_app_outlined, size: 18),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Default (Open Notifications)')),
                      DropdownMenuItem(value: '/esim-marketplace', child: Text('eSIM Marketplace (/esim-marketplace)')),
                      DropdownMenuItem(value: '/number-store', child: Text('Virtual Numbers Store (/number-store)')),
                      DropdownMenuItem(value: '/sms-verification', child: Text('SMS OTP Marketplace (/sms-verification)')),
                      DropdownMenuItem(value: '/wallet', child: Text('Wallet & Top-up (/wallet)')),
                      DropdownMenuItem(value: '/referrals', child: Text('Referral Program (/referrals)')),
                      DropdownMenuItem(value: '/support', child: Text('Live Support Chat (/support)')),
                    ],
                    onChanged: (val) => setState(() => _selectedActionRoute = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Live Interactive Smartphone Mockup Preview
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141C2B) : const Color(0xFFF3F7FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF23354E) : AppColors.primary.withAlpha(50),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.smartphone, size: 16, color: AppColors.primary),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Live Device Preview',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Mode Selector
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text('iOS', style: TextStyle(fontSize: 10.5))),
                          ButtonSegment(value: 1, label: Text('Android', style: TextStyle(fontSize: 10.5))),
                          ButtonSegment(value: 2, label: Text('Toast', style: TextStyle(fontSize: 10.5))),
                        ],
                        selected: {_previewMode},
                        onSelectionChanged: (set) => setState(() => _previewMode = set.first),
                        style: ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Simulated Preview Widget
                  _buildDevicePreviewWidget(isDark),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Submit Button
            CustomButton(
              label: 'Broadcast Push Notification Now ($targetCount)',
              icon: Icons.send_rounded,
              isLoading: _isSending,
              onPressed: _handleBroadcast,
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildDevicePreviewWidget(bool isDark) {
    final titleText = _titleController.text.trim().isEmpty ? 'Your Notification Title' : _titleController.text.trim();
    final bodyText = _bodyController.text.trim().isEmpty
        ? 'The notification content will be displayed here on user lock screens and notification centers.'
        : _bodyController.text.trim();

    if (_previewMode == 0) {
      // iOS Lock Screen Banner Mockup
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E2D44) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(isDark ? 50 : 15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/icons/icon_rounded_1024.png',
                width: 38,
                height: 38,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        AppConstants.appName,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.lightTextSecondary),
                      ),
                      const SizedBox(width: 4),
                      const Text('•', style: TextStyle(fontSize: 10, color: AppColors.lightTextTertiary)),
                      const SizedBox(width: 4),
                      const Text('now', style: TextStyle(fontSize: 11, color: AppColors.lightTextTertiary)),
                      const Spacer(),
                      if (_selectedActionRoute != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withAlpha(20),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Open In-App',
                            style: TextStyle(fontSize: 9, color: AppColors.primary, fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    titleText,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bodyText,
                    style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white70 : AppColors.lightTextSecondary),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    } else if (_previewMode == 1) {
      // Android Notification Shade Mockup
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1F2B3E) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF2E4362) : AppColors.lightBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset(
                    'assets/icons/icon_rounded_1024.png',
                    width: 16,
                    height: 16,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Simsdey Telecom',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.lightTextSecondary),
                ),
                const SizedBox(width: 4),
                const Text('•', style: TextStyle(fontSize: 10, color: AppColors.lightTextTertiary)),
                const SizedBox(width: 4),
                const Text('Just now', style: TextStyle(fontSize: 10, color: AppColors.lightTextTertiary)),
                const Spacer(),
                const Icon(Icons.expand_more, size: 16, color: AppColors.lightTextTertiary),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titleText,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        bodyText,
                        style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white70 : AppColors.lightTextSecondary),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Center(
                    child: Icon(Icons.campaign, color: AppColors.primary, size: 20),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else {
      // In-App Toast Banner
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF090D16),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary.withAlpha(80)),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withAlpha(30),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/icons/icon_rounded_1024.png',
                width: 28,
                height: 28,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titleText,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    bodyText,
                    style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'View',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.onPrimary),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildHistoryTab(List<BroadcastNotificationModel> broadcasts, bool isDark) {
    if (broadcasts.isEmpty) {
      return const EmptyStateView(
        icon: Icons.campaign_outlined,
        title: 'No Broadcasts Sent Yet',
        message: 'All notifications sent across customer and staff channels will be logged here with recipient metrics.',
      );
    }

    final filtered = _historyQuery.isEmpty
        ? broadcasts
        : broadcasts.where((b) {
            final q = _historyQuery.toLowerCase();
            return b.title.toLowerCase().contains(q) ||
                b.body.toLowerCase().contains(q) ||
                b.targetRole.toLowerCase().contains(q);
          }).toList();

    return Column(
      children: [
        // Search Filter Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchHistoryController,
            decoration: InputDecoration(
              hintText: 'Search sent broadcast history...',
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: _historyQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 16),
                      onPressed: () {
                        _searchHistoryController.clear();
                        setState(() => _historyQuery = '');
                      },
                    )
                  : null,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onChanged: (val) => setState(() => _historyQuery = val.trim()),
          ),
        ),

        // History List
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    'No matching broadcasts found.',
                    style: TextStyle(color: AppColors.lightTextSecondary),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF162133) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? const Color(0xFF23354E) : AppColors.lightBorder,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusBadge(
                                label: item.targetRole == 'admins'
                                    ? 'Admins & Staff'
                                    : (item.targetRole == 'users' ? 'All Customers' : 'Everyone'),
                                color: item.targetRole == 'admins' ? Colors.orange : AppColors.primary,
                                showDot: false,
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withAlpha(20),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${item.recipientCount} delivered',
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.success),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatTime(item.sentAt),
                                style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : AppColors.lightTextSecondary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.title,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.body,
                            style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : AppColors.lightTextSecondary),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (item.actionRoute != null && item.actionRoute!.isNotEmpty)
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(Icons.link, size: 12, color: AppColors.primary),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'Action: ${item.actionRoute}',
                                          style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                const Spacer(),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    _titleController.text = item.title;
                                    _bodyController.text = item.body;
                                    _selectedType = item.type;
                                    _selectedTargetRole = item.targetRole;
                                    _selectedActionRoute = item.actionRoute;
                                  });
                                  _tabController.animateTo(0);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Broadcast copied to Composer!'),
                                      duration: Duration(milliseconds: 1200),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withAlpha(20),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.copy_rounded, size: 12, color: AppColors.primary),
                                      SizedBox(width: 4),
                                      Text(
                                        'Use as Template',
                                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 25 : 15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(40)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudienceChip({
    required String role,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedTargetRole == role;
    return InkWell(
      onTap: () => setState(() => _selectedTargetRole = role),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.lightBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? AppColors.onPrimary : AppColors.primary,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? AppColors.onPrimary : null,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10,
                    color: isSelected ? AppColors.onPrimary.withAlpha(200) : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}
