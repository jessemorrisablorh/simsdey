import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import 'admin_dashboard_screen.dart';
import 'admin_users_screen.dart';
import 'admin_verification_screen.dart';
import 'admin_pricing_screen.dart';
import 'admin_providers_screen.dart';
import 'admin_fraud_screen.dart';
import 'admin_support_screen.dart';
import 'admin_notifications_screen.dart';
import '../../../core/services/sound_service.dart';
import '../../support/providers/support_provider.dart';

class AdminLayoutScreen extends ConsumerStatefulWidget {
  const AdminLayoutScreen({super.key});

  @override
  ConsumerState<AdminLayoutScreen> createState() => _AdminLayoutScreenState();
}

class _AdminLayoutScreenState extends ConsumerState<AdminLayoutScreen> {
  int _selectedNavIndex = 0;

  final List<_AdminNavItem> _navItems = const [
    _AdminNavItem(title: 'Dashboard', icon: Icons.dashboard_outlined, activeIcon: Icons.dashboard),
    _AdminNavItem(title: 'Users', icon: Icons.people_outline, activeIcon: Icons.people),
    _AdminNavItem(title: 'Verification', icon: Icons.verified_user_outlined, activeIcon: Icons.verified_user),
    _AdminNavItem(title: 'Pricing Engine', icon: Icons.price_change_outlined, activeIcon: Icons.price_change),
    _AdminNavItem(title: 'Providers & APIs', icon: Icons.cloud_sync_outlined, activeIcon: Icons.cloud_sync),
    _AdminNavItem(title: 'Fraud & Security', icon: Icons.security_outlined, activeIcon: Icons.security),
    _AdminNavItem(title: 'Live Support', icon: Icons.support_agent_outlined, activeIcon: Icons.support_agent),
    _AdminNavItem(title: 'Push Notifications', icon: Icons.campaign_outlined, activeIcon: Icons.campaign),
  ];

  @override
  void dispose() {
    SoundService.stopRinger();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final isWideScreen = MediaQuery.of(context).size.width >= 900;

    ref.listen(adminSupportChatsProvider, (prev, next) {
      final prevList = prev?.value ?? [];
      final nextList = next.value ?? [];
      final hasNewCustomerMessage = nextList.any((session) {
        final prevMatch = prevList.where((p) => p.userId == session.userId).firstOrNull;
        return session.unreadCount > 0 &&
            (prevMatch == null || session.lastMessageAt.isAfter(prevMatch.lastMessageAt));
      });

      if (hasNewCustomerMessage) {
        SoundService.startIncomingSupportRinger(maxRings: 3);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFF59E0B),
            duration: const Duration(seconds: 5),
            content: const Row(
              children: [
                Icon(Icons.ring_volume, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Incoming support message from customer!',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: 'Open Chat',
              textColor: Colors.white,
              onPressed: () {
                SoundService.stopRinger();
                setState(() => _selectedNavIndex = 6);
              },
            ),
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Text(
          _navItems[_selectedNavIndex].title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton.icon(
            onPressed: () => context.go('/home'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.arrow_back, size: 13),
            label: const Text(
              'Back to App',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
      drawer: isWideScreen ? null : _buildDrawer(isDark),
      body: Row(
        children: [
          // Desktop SaaS Sidebar
          if (isWideScreen)
            Container(
              width: 240,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                border: Border(
                  right: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
              ),
              child: _buildSidebarContent(isDark),
            ),

          // Main Page Content
          Expanded(
            child: _buildSelectedPage(),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedPage() {
    switch (_selectedNavIndex) {
      case 0:
        return const AdminDashboardScreen();
      case 1:
        return const AdminUsersScreen();
      case 2:
        return const AdminVerificationScreen();
      case 3:
        return const AdminPricingScreen();
      case 4:
        return const AdminProvidersScreen();
      case 5:
        return const AdminFraudScreen();
      case 6:
        return const AdminSupportScreen();
      case 7:
        return const AdminNotificationsScreen();
      default:
        return const AdminDashboardScreen();
    }
  }

  Widget _buildDrawer(bool isDark) {
    return Drawer(
      child: SafeArea(
        child: _buildSidebarContent(isDark),
      ),
    );
  }

  Widget _buildSidebarContent(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withAlpha(60),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/icons/icon_rounded_1024.png',
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstants.appName,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  Text(
                    'Telecom Admin SaaS',
                    style: TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 12),

        Expanded(
          child: ListView.builder(
            itemCount: _navItems.length,
            itemBuilder: (context, index) {
              final item = _navItems[index];
              final isSelected = _selectedNavIndex == index;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 3.0),
                child: Material(
                  color: isSelected
                      ? AppColors.primary.withAlpha(25)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    leading: Icon(
                      isSelected ? item.activeIcon : item.icon,
                      color: isSelected ? AppColors.primary : AppColors.lightTextSecondary,
                      size: 20,
                    ),
                    title: Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected ? AppColors.primary : null,
                      ),
                    ),
                    onTap: () {
                      setState(() => _selectedNavIndex = index);
                      if (Navigator.of(context).canPop()) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ),

        // Bottom Staff Info
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
          ),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.accent,
                child: Text('A', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Executive Admin', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                    Text('Super Admin Role', style: TextStyle(fontSize: 10, color: AppColors.lightTextSecondary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminNavItem {
  final String title;
  final IconData icon;
  final IconData activeIcon;

  const _AdminNavItem({
    required this.title,
    required this.icon,
    required this.activeIcon,
  });
}
