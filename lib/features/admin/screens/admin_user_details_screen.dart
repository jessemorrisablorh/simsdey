import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/telecom_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/currency_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/models/user_model.dart';
import '../../calls/models/call_model.dart';
import '../../esim/models/esim_model.dart';
import '../../numbers/models/phone_number_model.dart';
import '../../numbers/models/sms_activation_model.dart';
import '../../wallet/models/transaction_model.dart';
import '../../wallet/models/wallet_model.dart';
import '../providers/admin_provider.dart';

class AdminUserDetailsScreen extends ConsumerStatefulWidget {
  final UserModel user;

  const AdminUserDetailsScreen({super.key, required this.user});

  @override
  ConsumerState<AdminUserDetailsScreen> createState() => _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState extends ConsumerState<AdminUserDetailsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _auditFilter = 'all'; // all, financial, services, calls, support

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showAdjustBalanceDialog(UserModel user) {
    final amountController = TextEditingController();
    final reasonController =
        TextEditingController(text: 'Admin manual balance adjustment / audit credit');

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
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true, signed: true),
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
                      content: Text(
                        'Balance adjusted by ${Formatters.formatCurrency(amt)} (Audit logged).',
                      ),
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

  void _toggleUserStatus(UserModel user) async {
    _showBlockUserDialog(user);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allUsers = ref.watch(adminUsersStreamProvider).value ?? [];
    // Keep user state in sync with stream updates
    final currentUser = allUsers.firstWhere(
      (u) => u.id == widget.user.id,
      orElse: () => widget.user,
    );

    final firestoreService = ref.watch(firestoreServiceProvider);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              currentUser.fullName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              currentUser.email,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Adjust Balance',
            icon: const Icon(Icons.account_balance_wallet_outlined),
            onPressed: () => _showAdjustBalanceDialog(currentUser),
          ),
          IconButton(
            tooltip: currentUser.isBlocked ? 'Unblock User' : 'Block User',
            icon: Icon(
              currentUser.isBlocked ? Icons.check_circle_outline : Icons.block,
              color: currentUser.isBlocked ? AppColors.success : AppColors.error,
            ),
            onPressed: () => _toggleUserStatus(currentUser),
          ),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: isDark ? Colors.white60 : Colors.black54,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_outlined, size: 20), text: 'Overview'),
            Tab(icon: Icon(Icons.devices_other_outlined, size: 20), text: 'Services'),
            Tab(icon: Icon(Icons.history_edu_outlined, size: 20), text: 'Full Audit'),
          ],
        ),
      ),
      body: StreamBuilder<WalletModel>(
        stream: firestoreService.watchWallet(currentUser.id),
        builder: (context, walletSnap) {
          final wallet = walletSnap.data ??
              WalletModel(
                id: 'w-${currentUser.id}',
                userId: currentUser.id,
                balance: 0.0,
                currency: 'USD',
                isFrozen: false,
                lastUpdatedAt: DateTime.now(),
              );

          return StreamBuilder<List<TransactionModel>>(
            stream: firestoreService.watchTransactions(currentUser.id),
            builder: (context, txSnap) {
              final transactions = txSnap.data ?? [];

              return StreamBuilder<List<ESimOrder>>(
                stream: firestoreService.watchESims(currentUser.id),
                builder: (context, esimSnap) {
                  final esims = esimSnap.data ?? [];

                  return StreamBuilder<List<RentedNumber>>(
                    stream: firestoreService.watchRentedNumbers(currentUser.id),
                    builder: (context, numberSnap) {
                      final numbers = numberSnap.data ?? [];

                      return StreamBuilder<List<SmsActivationOrder>>(
                        stream: firestoreService.watchSmsActivations(currentUser.id),
                        builder: (context, smsSnap) {
                          final activations = smsSnap.data ?? [];

                          return StreamBuilder<List<CallRecord>>(
                            stream: firestoreService.watchCallRecords(currentUser.id),
                            builder: (context, callSnap) {
                              final calls = callSnap.data ?? [];

                              return TabBarView(
                                controller: _tabController,
                                children: [
                                  // Tab 1: Overview
                                  _buildOverviewTab(
                                    context: context,
                                    user: currentUser,
                                    wallet: wallet,
                                    transactions: transactions,
                                    esims: esims,
                                    numbers: numbers,
                                    activations: activations,
                                    calls: calls,
                                    isDark: isDark,
                                  ),

                                  // Tab 2: Services (Active vs Expired)
                                  _buildServicesTab(
                                    context: context,
                                    esims: esims,
                                    numbers: numbers,
                                    activations: activations,
                                    isDark: isDark,
                                  ),

                                  // Tab 3: Full Audit Log
                                  _buildAuditTab(
                                    context: context,
                                    user: currentUser,
                                    transactions: transactions,
                                    calls: calls,
                                    activations: activations,
                                    isDark: isDark,
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 1: OVERVIEW & FINANCIAL STATS
  // -------------------------------------------------------------
  Widget _buildOverviewTab({
    required BuildContext context,
    required UserModel user,
    required WalletModel wallet,
    required List<TransactionModel> transactions,
    required List<ESimOrder> esims,
    required List<RentedNumber> numbers,
    required List<SmsActivationOrder> activations,
    required List<CallRecord> calls,
    required bool isDark,
  }) {
    // Financial calculations
    double totalDeposited = 0.0;
    double totalWithdrawn = 0.0;
    double totalSpent = 0.0;

    for (final tx in transactions) {
      if (tx.type == TransactionType.deposit) {
        totalDeposited += tx.amount;
      } else if (tx.type == TransactionType.withdrawal) {
        totalWithdrawn += tx.amount;
      } else if (tx.type == TransactionType.esimPurchase ||
          tx.type == TransactionType.numberRental ||
          tx.type == TransactionType.smsCharge ||
          tx.type == TransactionType.callCharge) {
        totalSpent += tx.amount;
      }
    }

    // Direct purchase sum verification
    final esimsCost = esims.fold(0.0, (acc, e) => acc + e.purchasePrice);
    final numbersCost = numbers.fold(0.0, (acc, n) => acc + n.purchasePrice);
    final activationsCost = activations.fold(0.0, (acc, a) => acc + a.priceUsd);
    final directItemSum = esimsCost + numbersCost + activationsCost;
    if (directItemSum > totalSpent) {
      totalSpent = directItemSum;
    }

    final activeEsims = esims.where((e) => !e.isExpired && e.status == ESimStatus.active).length;
    final activeNumbers = numbers.where((n) => n.isActive).length;
    final activeActivations = activations.where((a) => a.status.isWaiting).length;

    final userCurrency = CurrencyService.getCurrencyForCountry(user.country);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Redesigned Modern Profile Hero Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131C2E) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.primary.withAlpha(45),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 50 : 15),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: AppColors.primary.withAlpha(35),
                          child: Text(
                            (user.fullName.isNotEmpty ? user.fullName : user.email).substring(0, 2).toUpperCase(),
                            style: GoogleFonts.spaceGrotesk(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        Positioned(
                          right: -3,
                          bottom: -3,
                          child: CountryFlagAvatar(countryCode: user.country, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user.fullName.isNotEmpty ? user.fullName : 'Customer Account',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (user.isVerified) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.verified, color: AppColors.info, size: 18),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.lightTextSecondary,
                              fontFamily: 'monospace',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              user.phoneNumber!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.lightTextTertiary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Flowing Status Badges
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusBadge.fromStatus(user.accountStatus.displayName),
                    StatusBadge.fromStatus(user.verificationStatus.displayName),
                    if (user.role == UserRole.admin)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.orange.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.orange.withAlpha(60)),
                        ),
                        child: const Text(
                          'ADMIN',
                          style: TextStyle(
                            color: Colors.orange,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withAlpha(10) : Colors.black.withAlpha(10),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Corridor: ${user.country} (${userCurrency.code})',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                const SizedBox(height: 12),

                // UID & Registration Date
                Row(
                  children: [
                    Expanded(
                      child: _buildDetailItem(
                        label: 'Member Since',
                        value: Formatters.formatDate(user.createdAt),
                        icon: Icons.calendar_today_outlined,
                        isDark: isDark,
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: user.id));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('User ID copied to clipboard')),
                          );
                        },
                        child: _buildDetailItem(
                          label: 'User ID (Tap to Copy)',
                          value: user.id,
                          icon: Icons.copy,
                          isDark: isDark,
                          isMonospace: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Redesigned Live Wallet Card (Matching Simsdey Wallet Card)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.primary.withAlpha(60), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withAlpha(20),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withAlpha(30),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.account_balance_wallet_rounded, color: AppColors.primary, size: 16),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'LIVE WALLET BALANCE',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: wallet.isFrozen ? Colors.red.withAlpha(30) : Colors.green.withAlpha(30),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: wallet.isFrozen ? Colors.red.withAlpha(80) : Colors.green.withAlpha(80),
                        ),
                      ),
                      child: Text(
                        wallet.isFrozen ? 'LOCKED' : 'ACTIVE',
                        style: TextStyle(
                          color: wallet.isFrozen ? Colors.redAccent : Colors.greenAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    Formatters.formatCurrency(wallet.balance),
                    style: GoogleFonts.spaceGrotesk(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  userCurrency.code != 'USD'
                      ? '≈ ${userCurrency.format(wallet.balance * userCurrency.usdRate)}'
                      : 'Real-time available customer balance',
                  style: const TextStyle(
                    color: Colors.white60,
                    fontSize: 12,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: const Text(
                          'Adjust Balance',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                        onPressed: () => _showAdjustBalanceDialog(user),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: user.isBlocked ? AppColors.success : Colors.redAccent,
                          side: BorderSide(
                            color: user.isBlocked ? AppColors.success : Colors.redAccent.withAlpha(150),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: Icon(user.isBlocked ? Icons.check_circle_outline : Icons.block, size: 16),
                        label: Text(
                          user.isBlocked ? 'Restore' : 'Suspend',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                        ),
                        onPressed: () => _toggleUserStatus(user),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Financial Summary Cards Grid
          Text(
            'Financial Metrics & Volume',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  title: 'Total Deposited',
                  amount: Formatters.formatCurrency(totalDeposited),
                  subtitle: '${transactions.where((t) => t.type == TransactionType.deposit).length} top-ups',
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.success,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  title: 'Total Service Spend',
                  amount: Formatters.formatCurrency(totalSpent),
                  subtitle: '${esims.length + numbers.length + activations.length} orders',
                  icon: Icons.shopping_bag_outlined,
                  color: AppColors.secondary,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMetricCard(
                  title: 'Total Payouts',
                  amount: Formatters.formatCurrency(totalWithdrawn),
                  subtitle: '${transactions.where((t) => t.type == TransactionType.withdrawal).length} withdrawals',
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.warning,
                  isDark: isDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildMetricCard(
                  title: 'Recorded Events',
                  amount: '${transactions.length + calls.length}',
                  subtitle: 'Audit trail items',
                  icon: Icons.history_edu_outlined,
                  color: AppColors.primary,
                  isDark: isDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Active Services Snapshot
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Active Services Snapshot',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _tabController.animateTo(1),
                child: const Text('View All Services →', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildServiceBadge(
                  count: activeEsims,
                  label: 'Active eSIMs',
                  icon: Icons.sim_card_outlined,
                  color: AppColors.primary,
                ),
                Container(height: 36, width: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                _buildServiceBadge(
                  count: activeNumbers,
                  label: 'Rented Numbers',
                  icon: Icons.phone_android_outlined,
                  color: AppColors.secondary,
                ),
                Container(height: 36, width: 1, color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                _buildServiceBadge(
                  count: activeActivations,
                  label: 'SMS OTPs Pending',
                  icon: Icons.sms_outlined,
                  color: AppColors.accent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Compliance & Security Status Notice
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131C2E) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: user.isBlocked ? Colors.redAccent.withAlpha(80) : AppColors.success.withAlpha(60),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  user.isBlocked ? Icons.shield_outlined : Icons.verified_user_outlined,
                  color: user.isBlocked ? Colors.redAccent : AppColors.success,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.isBlocked ? 'Account Restricted / Compliance Hold' : 'Account in Good Standing',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: user.isBlocked ? Colors.redAccent : AppColors.success,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.isBlocked
                            ? 'This user is barred from VoIP routing, number leasing, and wallet transactions.'
                            : 'Full access to eSIM data bundles, global virtual numbers, and instant SMS OTP activations.',
                        style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailItem({
    required String label,
    required String value,
    required IconData icon,
    required bool isDark,
    bool isMonospace = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: AppColors.lightTextTertiary),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            fontFamily: isMonospace ? 'monospace' : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String amount,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.lightTextSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.lightTextTertiary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildServiceBadge({
    required int count,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    return Column(
      children: [
        Icon(icon, size: 22, color: color),
        const SizedBox(height: 4),
        Text(
          '$count',
          style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.lightTextSecondary),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 2: ACTIVE SERVICES VS EXPIRED SERVICES
  // -------------------------------------------------------------
  Widget _buildServicesTab({
    required BuildContext context,
    required List<ESimOrder> esims,
    required List<RentedNumber> numbers,
    required List<SmsActivationOrder> activations,
    required bool isDark,
  }) {
    final activeEsims = esims.where((e) => !e.isExpired && e.status == ESimStatus.active).toList();
    final expiredEsims = esims.where((e) => e.isExpired || e.status == ESimStatus.expired).toList();

    final activeNumbers = numbers.where((n) => n.isActive).toList();
    final expiredNumbers = numbers.where((n) => !n.isActive).toList();

    final activeActivations = activations.where((a) => a.status.isWaiting).toList();
    final completedActivations = activations.where((a) => !a.status.isWaiting).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: isDark ? AppColors.darkCard : Colors.white,
            child: const TabBar(
              labelColor: AppColors.primary,
              indicatorColor: AppColors.primary,
              tabs: [
                Tab(text: 'Active Services'),
                Tab(text: 'Expired / Inactive'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                // Active Services List
                _buildServicesList(
                  esims: activeEsims,
                  numbers: activeNumbers,
                  activations: activeActivations,
                  isActiveList: true,
                  isDark: isDark,
                ),

                // Expired Services List
                _buildServicesList(
                  esims: expiredEsims,
                  numbers: expiredNumbers,
                  activations: completedActivations,
                  isActiveList: false,
                  isDark: isDark,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServicesList({
    required List<ESimOrder> esims,
    required List<RentedNumber> numbers,
    required List<SmsActivationOrder> activations,
    required bool isActiveList,
    required bool isDark,
  }) {
    if (esims.isEmpty && numbers.isEmpty && activations.isEmpty) {
      return EmptyStateView(
        icon: isActiveList ? Icons.layers_clear_outlined : Icons.history_toggle_off,
        title: isActiveList ? 'No Active Services' : 'No Expired Services',
        message: isActiveList
            ? 'This customer does not currently hold any active eSIMs, rented phone numbers, or active SMS verifications.'
            : 'No expired services or past subscriptions found for this customer.',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // eSIMs Section
        if (esims.isNotEmpty) ...[
          _buildSectionHeader(
            title: '${isActiveList ? "Active" : "Expired"} eSIMs (${esims.length})',
            icon: Icons.sim_card_outlined,
          ),
          const SizedBox(height: 8),
          ...esims.map((e) => _buildEsimCard(e, isDark)),
          const SizedBox(height: 16),
        ],

        // Rented Numbers Section
        if (numbers.isNotEmpty) ...[
          _buildSectionHeader(
            title: '${isActiveList ? "Active" : "Expired"} Virtual Numbers (${numbers.length})',
            icon: Icons.phone_android_outlined,
          ),
          const SizedBox(height: 8),
          ...numbers.map((n) => _buildNumberCard(n, isDark)),
          const SizedBox(height: 16),
        ],

        // SMS Activations Section
        if (activations.isNotEmpty) ...[
          _buildSectionHeader(
            title: '${isActiveList ? "Pending" : "Completed / Expired"} SMS Verifications (${activations.length})',
            icon: Icons.sms_outlined,
          ),
          const SizedBox(height: 8),
          ...activations.map((a) => _buildActivationCard(a, isDark)),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _buildSectionHeader({required String title, required IconData icon}) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.spaceGrotesk(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildEsimCard(ESimOrder esim, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CountryFlagAvatar(countryCode: esim.countryCode, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      esim.planName,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'ICCID: ${esim.iccid}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.lightTextSecondary,
                        fontFamily: 'monospace',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              StatusBadge.fromStatus(esim.status.displayName),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Data: ${Formatters.formatDataAllowance(esim.dataRemainingMb)} left / ${Formatters.formatDataAllowance(esim.dataAllowanceMb)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Expires: ${Formatters.formatDate(esim.expiresAt)}',
                style: const TextStyle(fontSize: 11, color: AppColors.lightTextTertiary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: esim.usagePercent,
              backgroundColor: isDark ? Colors.white10 : Colors.black12,
              valueColor: AlwaysStoppedAnimation<Color>(
                esim.usagePercent > 0.9 ? AppColors.error : AppColors.primary,
              ),
              minHeight: 5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumberCard(RentedNumber number, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          CountryFlagAvatar(countryCode: number.countryCode, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  number.phoneNumber,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    fontFamily: 'monospace',
                  ),
                ),
                Text(
                  '${number.countryName} • ${number.capability.displayName}',
                  style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Expires: ${Formatters.formatDate(number.expiresAt)} (Auto-renew: ${number.autoRenew ? "On" : "Off"})',
                  style: const TextStyle(fontSize: 10, color: AppColors.lightTextTertiary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          StatusBadge.fromStatus(number.status.displayName),
        ],
      ),
    );
  }

  Widget _buildActivationCard(SmsActivationOrder activation, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          CountryFlagAvatar(countryCode: activation.countryCode, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${activation.serviceName} (${activation.phoneNumber})',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (activation.smsCode != null && activation.smsCode!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2.0),
                    child: Text(
                      'Code: ${activation.smsCode}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.success,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                Text(
                  'Ordered: ${Formatters.formatDateTime(activation.createdAt)} • \$${activation.priceUsd.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          StatusBadge.fromStatus(activation.status.displayName),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 3: FULL AUDIT TRAIL & ACTIVITY LOG
  // -------------------------------------------------------------
  Widget _buildAuditTab({
    required BuildContext context,
    required UserModel user,
    required List<TransactionModel> transactions,
    required List<CallRecord> calls,
    required List<SmsActivationOrder> activations,
    required bool isDark,
  }) {
    // Build combined audit items
    final auditItems = <_AuditEntry>[];

    // Transactions
    for (final tx in transactions) {
      auditItems.add(
        _AuditEntry(
          title: tx.type.displayName,
          description: tx.description,
          timestamp: tx.createdAt,
          category: 'financial',
          icon: tx.type == TransactionType.deposit
              ? Icons.arrow_downward_rounded
              : (tx.type == TransactionType.withdrawal
                  ? Icons.arrow_upward_rounded
                  : Icons.payment_outlined),
          amount: tx.type == TransactionType.deposit
              ? '+${Formatters.formatCurrency(tx.amount)}'
              : '-${Formatters.formatCurrency(tx.amount)}',
          status: tx.status,
          isCredit: tx.type == TransactionType.deposit,
        ),
      );
    }

    // Calls
    for (final call in calls) {
      final numberText = call.isOutgoing ? 'To: ${call.toNumber}' : 'From: ${call.fromNumber}';
      auditItems.add(
        _AuditEntry(
          title: 'Voice Call (${call.direction.name})',
          description: '$numberText • ${Formatters.formatDuration(call.durationSeconds)}',
          timestamp: call.startedAt,
          category: 'calls',
          icon: Icons.phone_in_talk_outlined,
          amount: call.totalCost > 0 ? '-${Formatters.formatCurrency(call.totalCost)}' : null,
          status: call.status.name,
          isCredit: false,
        ),
      );
    }

    // Activations
    for (final act in activations) {
      auditItems.add(
        _AuditEntry(
          title: 'SMS OTP Activation (${act.serviceName})',
          description: act.smsCode != null
              ? 'Received code: ${act.smsCode} on ${act.phoneNumber}'
              : 'Waiting for SMS verification on ${act.phoneNumber}',
          timestamp: act.createdAt,
          category: 'services',
          icon: Icons.sms_outlined,
          amount: '-${Formatters.formatCurrency(act.priceUsd)}',
          status: act.status.displayName,
          isCredit: false,
        ),
      );
    }

    // Sort chronologically (newest first)
    auditItems.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    final filtered = auditItems.where((item) {
      if (_auditFilter == 'all') return true;
      return item.category == _auditFilter;
    }).toList();

    return Column(
      children: [
        // Filter Pills
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: isDark ? AppColors.darkCard : Colors.white,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _buildFilterChip('All Activity', 'all'),
              const SizedBox(width: 8),
              _buildFilterChip('Financial & Wallet', 'financial'),
              const SizedBox(width: 8),
              _buildFilterChip('Services & SMS', 'services'),
              const SizedBox(width: 8),
              _buildFilterChip('Voice Calls', 'calls'),
            ],
          ),
        ),

        // Timeline List
        Expanded(
          child: filtered.isEmpty
              ? const EmptyStateView(
                  icon: Icons.history_outlined,
                  title: 'No Activity Found',
                  message: 'No recorded actions match the selected filter.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: (item.isCredit ? AppColors.success : AppColors.primary)
                                  .withAlpha(25),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              item.icon,
                              size: 18,
                              color: item.isCredit ? AppColors.success : AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.description,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.lightTextSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  Formatters.formatDateTime(item.timestamp),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.lightTextTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (item.amount != null) ...[
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  item.amount!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: item.isCredit ? AppColors.success : null,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                StatusBadge.fromStatus(item.status),
                              ],
                            ),
                          ] else ...[
                            StatusBadge.fromStatus(item.status),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _auditFilter == value;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: isSelected,
      onSelected: (_) => setState(() => _auditFilter = value),
      selectedColor: AppColors.primary.withAlpha(40),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _AuditEntry {
  final String title;
  final String description;
  final DateTime timestamp;
  final String category;
  final IconData icon;
  final String? amount;
  final String status;
  final bool isCredit;

  const _AuditEntry({
    required this.title,
    required this.description,
    required this.timestamp,
    required this.category,
    required this.icon,
    this.amount,
    required this.status,
    required this.isCredit,
  });
}
