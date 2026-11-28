import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../auth/models/user_model.dart';
import '../providers/admin_provider.dart';
import '../widgets/admin_send_notification_dialog.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  final _searchController = TextEditingController();
  String _statusFilter = 'all'; // 'all', 'active', 'blocked'

  void _showAdjustBalanceDialog(UserModel user) {
    final amountController = TextEditingController();
    final reasonController = TextEditingController(text: 'Customer goodwill credit / support adjustment');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Adjust Balance: ${user.fullName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  decoration: const InputDecoration(
                    labelText: 'Adjustment Amount (+ or - USD)',
                    hintText: '10.00',
                    prefixIcon: Icon(Icons.attach_money),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: 'Audit Reason (Required for Compliance)',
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
              onPressed: () async {
                final amt = double.tryParse(amountController.text.trim());
                if (amt == null) return;
                Navigator.of(ctx).pop();
                await ref.read(adminControllerProvider.notifier).adjustUserBalance(
                      userId: user.id,
                      amount: amt,
                      reason: reasonController.text.trim(),
                    );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.success,
                      content: Text('Balance adjusted by ${Formatters.formatCurrency(amt)} (Audit logged).'),
                    ),
                  );
                }
              },
              child: const Text('Apply & Log'),
            ),
          ],
        );
      },
    );
  }

  void _showBlockUserDialog(UserModel user) {
    if (user.isBlocked) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle_outline, color: AppColors.success, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Unblock Customer Account',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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
                  'Are you sure you want to restore access for ${user.fullName} (${user.email})?',
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Their account status will be restored to Active, enabling full access to services and wallet.',
                  style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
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
              onPressed: () async {
                Navigator.of(ctx).pop();
                await ref.read(adminControllerProvider.notifier).unblockUser(user.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.success,
                      content: Text('Unblocked account for ${user.email} (Access restored).'),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
              ),
              child: const Text('Unblock & Restore'),
            ),
          ],
        ),
      );
    } else {
      final reasonController = TextEditingController(text: 'Administrative compliance review');
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.block_rounded, color: AppColors.error, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Block Customer Account',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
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
                  'Are you sure you want to block ${user.fullName} (${user.email})?',
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 12),
                const Text(
                  'The user will be immediately redirected to the Account Blocked screen and restricted from all telecommunication services.',
                  style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: reasonController,
                  decoration: const InputDecoration(
                    labelText: 'Reason for Block (Visible to customer)',
                    hintText: 'e.g. Terms of Service violation, fraud prevention',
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
              onPressed: () async {
                final reason = reasonController.text.trim();
                Navigator.of(ctx).pop();
                await ref.read(adminControllerProvider.notifier).blockUser(user.id, reason: reason);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.error,
                      content: Text('Blocked account for ${user.email} (Enforced immediately).'),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Block Account'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final usersAsync = ref.watch(adminUsersStreamProvider);
    final usersList = usersAsync.value ?? [];

    final query = _searchController.text.toLowerCase().trim();
    final allUsersCount = usersList.length;
    final activeUsersCount = usersList.where((u) => !u.isBlocked).length;
    final blockedUsersCount = usersList.where((u) => u.isBlocked).length;

    final filtered = usersList.where((u) {
      if (_statusFilter == 'active' && u.isBlocked) return false;
      if (_statusFilter == 'blocked' && !u.isBlocked) return false;
      if (query.isEmpty) return true;
      return u.fullName.toLowerCase().contains(query) ||
          u.email.toLowerCase().contains(query) ||
          u.country.toLowerCase().contains(query);
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isSmall = constraints.maxWidth < 600;
              final headerInfo = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customer Management',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${filtered.length} Registered Users',
                    style: const TextStyle(color: AppColors.lightTextSecondary, fontSize: 13),
                  ),
                ],
              );

              final broadcastButton = ElevatedButton.icon(
                onPressed: () => AdminSendNotificationDialog.show(context),
                icon: const Icon(Icons.campaign, size: 16),
                label: const Text(
                  'Broadcast Notification',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              );

              if (isSmall) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    headerInfo,
                    const SizedBox(height: 12),
                    broadcastButton,
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: headerInfo),
                  const SizedBox(width: 12),
                  broadcastButton,
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Search Bar
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search by name, email, or country...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),

          // Status filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('All ($allUsersCount)'),
                  selected: _statusFilter == 'all',
                  onSelected: (sel) {
                    if (sel) setState(() => _statusFilter = 'all');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Active ($activeUsersCount)'),
                  selected: _statusFilter == 'active',
                  onSelected: (sel) {
                    if (sel) setState(() => _statusFilter = 'active');
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: Text('Blocked ($blockedUsersCount)'),
                  selected: _statusFilter == 'blocked',
                  selectedColor: AppColors.error.withAlpha(35),
                  labelStyle: TextStyle(
                    color: _statusFilter == 'blocked' ? AppColors.error : null,
                    fontWeight: _statusFilter == 'blocked' ? FontWeight.w700 : null,
                  ),
                  onSelected: (sel) {
                    if (sel) setState(() => _statusFilter = 'blocked');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Users Table / Cards / Empty State
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40.0),
              child: EmptyStateView(
                icon: Icons.people_outline,
                title: 'No Registered Users',
                message: query.isEmpty
                    ? 'Registered customer accounts will appear here automatically.'
                    : 'No customer accounts match your search "$query".',
              ),
            )
          else
            ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final user = filtered[index];
              final isBlocked = user.isBlocked;

              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.push('/admin/user-details', extra: user),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CountryFlagAvatar(countryCode: user.country, size: 40),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          user.fullName,
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusBadge.fromStatus(user.accountStatus.displayName),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    user.email,
                                    style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: isBlocked ? 'Unblock User' : 'Block User',
                              icon: Icon(
                                isBlocked ? Icons.check_circle_outline : Icons.block,
                                color: isBlocked ? AppColors.success : AppColors.error,
                                size: 20,
                              ),
                              onPressed: () => _showBlockUserDialog(user),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              size: 20,
                              color: AppColors.lightTextTertiary,
                            ),
                          ],
                        ),
                        if (isBlocked && user.blockReason != null && user.blockReason!.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.error.withAlpha(20),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Block Reason: ${user.blockReason}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.error,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Verification: ${user.verificationStatus.displayName} • ${Formatters.formatDate(user.createdAt)}',
                                style: const TextStyle(fontSize: 11, color: AppColors.lightTextTertiary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () => _showAdjustBalanceDialog(user),
                              icon: const Icon(Icons.account_balance_wallet_outlined, size: 14),
                              label: const Text('Adjust Balance', style: TextStyle(fontSize: 11)),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
