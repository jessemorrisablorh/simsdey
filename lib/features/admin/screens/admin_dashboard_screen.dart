import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/countries.dart';
import '../../../core/services/ga4_report_service.dart';
import '../../../core/services/provider_balance_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/metric_card.dart';
import '../../auth/models/user_model.dart';
import '../models/admin_profit_model.dart';
import '../providers/admin_provider.dart';
import '../widgets/admin_withdraw_profit_dialog.dart';
import '../widgets/admin_withdrawal_permissions_dialog.dart';
import '../widgets/admin_send_notification_dialog.dart';

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(adminAnalyticsProvider);
    final profitAsync = ref.watch(adminProfitStreamProvider);
    final balancesAsync = ref.watch(providerBalancesStreamProvider);
    final ga4Async = ref.watch(adminGa4ReportProvider);
    final usersAsync = ref.watch(adminUsersStreamProvider);
    final users = usersAsync.value ?? const <UserModel>[];
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final profit = profitAsync.value ??
        const AdminProfitModel(
          netWithdrawableProfit: 0.0,
          totalEsimProfit: 0.0,
          totalSmsProfit: 0.0,
          totalNumberProfit: 0.0,
          totalPlatformFees: 0.0,
          customerEscrowBalance: 0.0,
          totalGrossRevenue: 0.0,
          totalSupplierCosts: 0.0,
          totalWithdrawnProfit: 0.0,
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Platform Performance & Financials',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Real-time telecommunications gross revenue, provider costs, and active service volumes.',
                      style: TextStyle(
                        color: AppColors.lightTextSecondary,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fiber_manual_record, color: AppColors.success, size: 7),
                    SizedBox(width: 5),
                    Text(
                      'Live Metrics',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.success),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 1. ADMIN NET PROFIT WALLET CARD (Redesigned, green border removed, expanded)
          _buildAdminProfitWalletCard(context, ref, profit, isDark),
          const SizedBox(height: 20),

          // Primary Financials Metrics Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 1000
                  ? 4
                  : constraints.maxWidth >= 550
                      ? 2
                      : 1;

              final childAspectRatio = crossAxisCount == 4
                  ? 1.55
                  : crossAxisCount == 2
                      ? 1.7
                      : 2.1;

              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: childAspectRatio,
                children: [
                  MetricCard(
                    title: 'Total Gross Revenue',
                    value: Formatters.formatCurrency(analytics.totalRevenue),
                    subtitle: 'All customer payments & deposits',
                    icon: Icons.attach_money_rounded,
                    iconColor: AppColors.primary,
                    trend: '+18.4%',
                  ),
                  MetricCard(
                    title: 'Today\'s Revenue',
                    value: Formatters.formatCurrency(analytics.todayRevenue),
                    subtitle: 'Processed past 24 hours',
                    icon: Icons.trending_up_rounded,
                    iconColor: AppColors.success,
                    trend: '+6.2%',
                  ),
                  MetricCard(
                    title: 'Provider COGS Cost',
                    value: Formatters.formatCurrency(analytics.providerCosts),
                    subtitle: 'Telnyx & wholesale telecom',
                    icon: Icons.account_balance_outlined,
                    iconColor: AppColors.warning,
                  ),
                  MetricCard(
                    title: 'Estimated Gross Margin',
                    value: Formatters.formatCurrency(analytics.estimatedGrossMargin),
                    subtitle: '${analytics.grossMarginPercentage.toStringAsFixed(1)}% profit margin',
                    icon: Icons.pie_chart_outline_rounded,
                    iconColor: AppColors.secondary,
                    trend: '+22.1%',
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),

          // 2. SUPPLIER API BALANCES & AUTO-TOPUP BUDGET MONITOR
          _buildSupplierBalancesCard(context, ref, balancesAsync, isDark),
          const SizedBox(height: 20),

          // Secondary Telecom Volumes Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 1000
                  ? 4
                  : constraints.maxWidth >= 550
                      ? 2
                      : 1;

              final childAspectRatio = crossAxisCount == 4
                  ? 1.55
                  : crossAxisCount == 2
                      ? 1.7
                      : 2.1;

              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: childAspectRatio,
                children: [
                  MetricCard(
                    title: 'Active eSIMs',
                    value: '${analytics.activeEsimsCount}',
                    subtitle: '${analytics.totalEsimSales} total packages sold',
                    icon: Icons.sim_card_outlined,
                    iconColor: AppColors.primary,
                  ),
                  MetricCard(
                    title: 'Active Phone Numbers',
                    value: '${analytics.activeNumbersCount}',
                    subtitle: '${analytics.totalNumberSales} rented to date',
                    icon: Icons.phone_iphone_outlined,
                    iconColor: AppColors.secondary,
                  ),
                  MetricCard(
                    title: 'SMS Message Volume',
                    value: '${analytics.smsVolume}',
                    subtitle: 'Transmitted outbound & inbound',
                    icon: Icons.message_outlined,
                    iconColor: AppColors.accent,
                  ),
                  MetricCard(
                    title: 'Call Minutes Terminated',
                    value: '${analytics.callMinutes} min',
                    subtitle: 'High-definition WebRTC voice',
                    icon: Icons.phone_forwarded_outlined,
                    iconColor: const Color(0xFFEA580C),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),

          // Broadcast Push Notification Quick Action
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [const Color(0xFFEFF6FF), Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : const Color(0xFFBFDBFE),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 600;
                final content = Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(30),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.campaign, color: AppColors.primary, size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Broadcast Push Notifications',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dispatch instant push alerts & in-app updates to all registered users or staff.',
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final actionBtn = ElevatedButton.icon(
                  onPressed: () => AdminSendNotificationDialog.show(context),
                  icon: const Icon(Icons.send_rounded, size: 14),
                  label: const Text(
                    'Compose Broadcast',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      content,
                      const SizedBox(height: 12),
                      actionBtn,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: content),
                    const SizedBox(width: 16),
                    actionBtn,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // User Demographics & Geographical Origin Card
          _buildUserDemographicsCard(context, users, isDark),
          const SizedBox(height: 24),

          // Google Analytics 4 (Web + iOS + Android) Card
          _buildGa4AnalyticsCard(context, ref, ga4Async, isDark),
          const SizedBox(height: 24),

          // Platform Health & Provider Gateway Status
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isSmall = constraints.maxWidth < 450;
                    final titleWidget = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Provider Gateway Architecture',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Configured in Secret Manager',
                          style: TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary),
                        ),
                      ],
                    );

                    final buttonWidget = OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                      ),
                      onPressed: () => context.go('/admin/providers'),
                      icon: const Icon(Icons.settings_outlined, size: 14),
                      label: const Text('Manage Credentials'),
                    );

                    if (isSmall) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          titleWidget,
                          const SizedBox(height: 10),
                          buttonWidget,
                        ],
                      );
                    }

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: titleWidget),
                        const SizedBox(width: 8),
                        buttonWidget,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                _buildProviderStatusRow(
                  name: 'eSIM Access Global API',
                  service: 'Primary eSIM Supplier (Self-Service Onboarding)',
                  status: 'Active (Default eSIM Engine)',
                  statusColor: AppColors.primary,
                ),
                const Divider(height: 18),
                _buildProviderStatusRow(
                  name: 'eSIM Go Digital Connectivity API',
                  service: 'Enterprise eSIM Supplier & SM-DP+ Failover',
                  status: 'Multi-Supplier Standby / Ready',
                  statusColor: AppColors.secondary,
                ),
                const Divider(height: 18),
                _buildProviderStatusRow(
                  name: 'Telnyx Global Telecommunications',
                  service: 'Direct DID Numbers, SMS & WebRTC Voice',
                  status: 'Active (Secret Manager Protected)',
                  statusColor: AppColors.info,
                ),
                const Divider(height: 18),
                _buildProviderStatusRow(
                  name: 'Hero-SMS / 5SIM Activations',
                  service: 'On-Demand SMS Verification & Routing',
                  status: 'Active (Production)',
                  statusColor: AppColors.success,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 1. ADMIN NET PROFIT WALLET CARD (Redesigned, Clean, Expanded)
  // -------------------------------------------------------------
  Widget _buildAdminProfitWalletCard(
    BuildContext context,
    WidgetRef ref,
    AdminProfitModel profit,
    bool isDark,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1.0,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Header & 0% Fee Badge (Overflow-proof)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Admin Net Profit Wallet',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Realized earnings • Excludes customer deposits',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.lightTextSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => AdminWithdrawalPermissionsDialog.show(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.primary.withAlpha(70)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.admin_panel_settings_rounded, color: AppColors.primary, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'Permissions',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(20),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.success.withAlpha(70)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user_rounded, color: AppColors.success, size: 12),
                    SizedBox(width: 4),
                    Text(
                      '0% Fee',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Main Balance & Withdrawal Action
          LayoutBuilder(
            builder: (context, constraints) {
              final isSmall = constraints.maxWidth < 450;
              final balanceWidget = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Withdrawable Net Profit',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lightTextSecondary,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Formatters.formatCurrency(profit.netWithdrawableProfit),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              );

              final actionButton = FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 1,
                ),
                onPressed: () => AdminWithdrawProfitDialog.show(context, profit),
                icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                label: const Text(
                  'Withdraw Profit (0% Fee)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              );

              if (isSmall) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    balanceWidget,
                    const SizedBox(height: 12),
                    SizedBox(width: double.infinity, child: actionButton),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: balanceWidget),
                  const SizedBox(width: 12),
                  actionButton,
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Profit Breakdown Breakdown Cards (Expanded responsive 2x2 or 4x1)
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cols = w >= 650 ? 4 : 2;
              const spacing = 8.0;
              final itemWidth = (w - (cols - 1) * spacing) / cols;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  SizedBox(
                    width: itemWidth,
                    child: _buildProfitBreakdownChip(
                      title: 'eSIM Markup',
                      value: Formatters.formatCurrency(profit.totalEsimProfit),
                      icon: Icons.sim_card_outlined,
                      color: AppColors.primary,
                      isDark: isDark,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _buildProfitBreakdownChip(
                      title: 'SMS OTP Profit',
                      value: Formatters.formatCurrency(profit.totalSmsProfit),
                      icon: Icons.sms_outlined,
                      color: AppColors.success,
                      isDark: isDark,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _buildProfitBreakdownChip(
                      title: 'Numbers Markup',
                      value: Formatters.formatCurrency(profit.totalNumberProfit),
                      icon: Icons.phone_iphone_outlined,
                      color: AppColors.secondary,
                      isDark: isDark,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _buildProfitBreakdownChip(
                      title: 'Platform Fees',
                      value: Formatters.formatCurrency(profit.totalPlatformFees),
                      icon: Icons.receipt_long_outlined,
                      color: AppColors.accent,
                      isDark: isDark,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),

          // Customer Escrow Quarantine Banner (Explicit Fund Isolation, Overflow-proof)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      color: AppColors.info,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Customer Escrow (Protected)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.info,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      Formatters.formatCurrency(profit.customerEscrowBalance),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.info,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Customer wallet deposits held in custodial trust. Strictly quarantined from admin profit.',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.3,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Gross: ${Formatters.formatCurrency(profit.totalGrossRevenue)}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'COGS: ${Formatters.formatCurrency(profit.totalSupplierCosts)}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Withdrawn: ${Formatters.formatCurrency(profit.totalWithdrawnProfit)}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Margin: ${profit.profitMarginPercentage.toStringAsFixed(1)}%',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.success),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfitBreakdownChip({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: color.withAlpha(20),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.lightTextSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 2. SUPPLIER API BALANCES & AUTO-TOPUP BUDGET MONITOR
  // -------------------------------------------------------------
  Widget _buildSupplierBalancesCard(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<ProviderAccountBalance>> balancesAsync,
    bool isDark,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1.0,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Refresh & Budget Info
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Supplier Balances & Auto-Topup',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Live balances across upstream telecom & payment gateways.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.lightTextSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => ref.read(adminControllerProvider.notifier).refreshBalances(),
                icon: const Icon(Icons.refresh_rounded, size: 14),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Balances Async Content
          balancesAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(strokeWidth: 2),
                    SizedBox(height: 10),
                    Text(
                      'Querying upstream provider balances...',
                      style: TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary),
                    ),
                  ],
                ),
              ),
            ),
            error: (err, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: Text(
                  'Could not query provider balances: $err',
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ),
            ),
            data: (balances) {
              if (balances.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'No supplier API credentials configured yet.',
                      style: TextStyle(color: AppColors.lightTextSecondary, fontSize: 12),
                    ),
                  ),
                );
              }

              return Column(
                children: balances.map((bal) {
                  return _buildProviderBalanceTile(context, ref, bal, isDark);
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProviderBalanceTile(
    BuildContext context,
    WidgetRef ref,
    ProviderAccountBalance bal,
    bool isDark,
  ) {
    final isLow = bal.isLow;
    final statusColor = isLow
        ? AppColors.error
        : bal.status == 'healthy'
            ? AppColors.success
            : AppColors.warning;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isLow
              ? AppColors.error.withAlpha(isDark ? 120 : 80)
              : isDark
                  ? const Color(0xFF334155)
                  : const Color(0xFFE2E8F0),
          width: isLow ? 1.5 : 1.0,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isSmall = constraints.maxWidth < 500;

          final mainDetails = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      bal.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withAlpha(20),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: statusColor.withAlpha(70)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isLow
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 11,
                          color: statusColor,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          isLow ? 'LOW' : bal.status.toUpperCase(),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (bal.balance != null)
                    Text(
                      '${bal.currency} ${bal.balance!.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isLow ? AppColors.error : AppColors.primary,
                      ),
                    )
                  else
                    Text(
                      bal.statusMessage,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  InkWell(
                    onTap: () => _showBudgetThresholdDialog(context, ref, bal),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Alert: < ${bal.currency} ${bal.minBudgetThreshold.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.lightTextSecondary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(Icons.edit_outlined, size: 11, color: AppColors.lightTextSecondary),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (isLow) ...[
                const SizedBox(height: 4),
                Text(
                  'Below threshold of ${bal.currency} ${bal.minBudgetThreshold.toStringAsFixed(0)}. Top up immediately.',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.error,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          );

          final topUpButton = FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: isLow ? AppColors.error : AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            onPressed: () => _handleTopUp(context, ref, bal),
            icon: const Icon(Icons.add_card_rounded, size: 14),
            label: const Text('Top Up'),
          );

          if (isSmall) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                mainDetails,
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: topUpButton),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: mainDetails),
              const SizedBox(width: 12),
              topUpButton,
            ],
          );
        },
      ),
    );
  }

  void _handleTopUp(
    BuildContext context,
    WidgetRef ref,
    ProviderAccountBalance bal,
  ) async {
    // 1. First, attempt to launch directly
    final success = await ProviderBalanceService.openRechargePortal(bal.rechargeUrl);

    // 2. Open dedicated Top Up Sheet for guaranteed access, link copying, and instructions
    if (!context.mounted) return;
    _showTopUpSheet(context, ref, bal, openedDirectly: success);
  }

  void _showTopUpSheet(
    BuildContext context,
    WidgetRef ref,
    ProviderAccountBalance bal, {
    bool openedDirectly = false,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).padding.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(80),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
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
                            'Top Up ${bal.displayName}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            bal.balance != null
                                ? 'Current Balance: ${bal.currency} ${bal.balance!.toStringAsFixed(2)}'
                                : 'Supplier Account Portal',
                            style: TextStyle(
                              fontSize: 12,
                              color: bal.isLow ? AppColors.error : AppColors.lightTextSecondary,
                              fontWeight: bal.isLow ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PORTAL URL',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lightTextSecondary,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        bal.rechargeUrl,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  _getProviderTopUpInstructions(bal.providerId),
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: bal.rechargeUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Copied ${bal.displayName} recharge link to clipboard',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy Link'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () async {
                          final launched = await ProviderBalanceService.openRechargePortal(
                            bal.rechargeUrl,
                          );
                          if (!launched && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not open external browser. Please use Copy Link to open on your device.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.open_in_browser_rounded, size: 16),
                        label: const Text('Open Browser'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ref.read(adminControllerProvider.notifier).refreshBalances();
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('I Finished Recharging • Refresh Balance'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _getProviderTopUpInstructions(String providerId) {
    switch (providerId.toLowerCase().trim()) {
      case 'esim_access':
      case 'esimaccess':
        return 'Log in to your eSIM Access developer console. Navigate to Finance > Recharge to add account credits for live eSIM profile generation.';
      case '5sim':
        return 'Log in to 5SIM and top up your account balance via Bank Card, Qiwi, or Crypto for multi-supplier failover.';
      case 'telnyx':
        return 'Open Telnyx Mission Control (portal.telnyx.com). Under Billing, top up account credits or enable auto-recharge for high-margin virtual numbers & SMS.';
      case 'paystack':
        return 'Paystack is your customer merchant gateway. Customer payments arrive here directly. View your available payout balance and settlements on your Paystack dashboard.';
      default:
        return 'Open your upstream supplier billing portal and deposit credits into your API account.';
    }
  }

  void _showBudgetThresholdDialog(
    BuildContext context,
    WidgetRef ref,
    ProviderAccountBalance bal,
  ) {
    final controller = TextEditingController(
      text: bal.minBudgetThreshold.toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.notifications_active_outlined, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Budget Alert: ${bal.displayName}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                'The system will mark this supplier as "LOW BALANCE" when the balance falls below this limit:',
                style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: InputDecoration(
                  prefixText: '${bal.currency} ',
                  labelText: 'Minimum Alert Threshold',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(controller.text.trim());
              if (val != null && val >= 0) {
                ref
                    .read(adminControllerProvider.notifier)
                    .updateProviderBudgetThreshold(bal.providerId, val);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppColors.success,
                    content: Text(
                      'Updated budget alert threshold to ${bal.currency} ${val.toStringAsFixed(2)} for ${bal.displayName}',
                    ),
                  ),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Save Alert Threshold'),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderStatusRow({
    required String name,
    required String service,
    required String status,
    required Color statusColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor.withAlpha(25),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: statusColor.withAlpha(80)),
              ),
              child: Text(
                status,
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: statusColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          service,
          style: const TextStyle(fontSize: 11.5, color: AppColors.lightTextSecondary),
        ),
      ],
    );
  }

  Widget _buildUserDemographicsCard(
    BuildContext context,
    List<UserModel> users,
    bool isDark,
  ) {
    // Group users by permanent signup country code
    final Map<String, int> countryCounts = {};
    for (final u in users) {
      final code = u.country.trim().toUpperCase();
      if (code.isNotEmpty) {
        countryCounts[code] = (countryCounts[code] ?? 0) + 1;
      }
    }

    final totalUsers = users.length;
    final sortedEntries = countryCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topEntry = sortedEntries.isNotEmpty ? sortedEntries.first : null;
    String topCountryName = 'None';
    if (topEntry != null) {
      final match = CountryData.allCountries.firstWhere(
        (c) => c.code.toUpperCase() == topEntry.key,
        orElse: () => CountryData(code: topEntry.key, name: topEntry.key, flag: '🌐'),
      );
      topCountryName = match.name;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withAlpha(25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.public_rounded, color: Color(0xFF10B981), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Customer Demographics by Sign-up Country',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Aggregated from permanent user registration country data ($totalUsers total registered users)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Top Market Pill / Highlight
          if (topEntry != null && totalUsers > 0) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                children: [
                  const Text('🏆', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Primary Market: $topCountryName (${topEntry.value} user${topEntry.value == 1 ? '' : 's'} • ${((topEntry.value / totalUsers) * 100).toStringAsFixed(1)}% share)',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          if (sortedEntries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'No registered customer country data available yet.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ),
            )
          else ...[
            const Divider(height: 1),
            const SizedBox(height: 12),
            ...sortedEntries.take(7).map((entry) {
              final count = entry.value;
              final percentage = totalUsers > 0 ? (count / totalUsers) * 100 : 0.0;
              final country = CountryData.allCountries.firstWhere(
                (c) => c.code.toUpperCase() == entry.key,
                orElse: () => CountryData(code: entry.key, name: entry.key, flag: '🌐'),
              );

              return Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CountryFlagAvatar(countryCode: entry.key, size: 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            country.name,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$count user${count == 1 ? '' : 's'} (${percentage.toStringAsFixed(1)}%)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: totalUsers > 0 ? count / totalUsers : 0.0,
                        minHeight: 5,
                        backgroundColor: isDark ? Colors.white12 : Colors.grey[200],
                        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (sortedEntries.length > 7)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+ ${sortedEntries.length - 7} other countr${sortedEntries.length - 7 == 1 ? 'y' : 'ies'} with registered users',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontStyle: FontStyle.italic,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildGa4AnalyticsCard(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<Ga4ReportData> ga4Async,
    bool isDark,
  ) {
    final report = ga4Async.value;
    final isLoading = ga4Async.isLoading;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(24),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.analytics_outlined, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Google Analytics 4 (Web & Mobile)',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Property ${report?.propertyId ?? '571571755'} • Unified GA4 Telemetry',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Refresh GA4 Metrics',
                onPressed: isLoading
                    ? null
                    : () => ref.invalidate(adminGa4ReportProvider),
                icon: isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 19),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isLoading && report == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (report != null && report.status) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.success.withAlpha(20),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fiber_manual_record, color: AppColors.success, size: 8),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${report.realtimeActiveUsers} active user${report.realtimeActiveUsers == 1 ? '' : 's'} right now',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 680 ? 4 : 2;
                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: cols == 4 ? 1.65 : 1.75,
                  children: [
                    _buildGa4StatTile('Users (7d)', '${report.summary7d.activeUsers}', '${report.summary7d.sessions} sessions', isDark),
                    _buildGa4StatTile('Users (30d)', '${report.summary30d.activeUsers}', '${report.summary30d.sessions} sessions', isDark),
                    _buildGa4StatTile('Views (30d)', '${report.summary30d.screenPageViews}', '${report.summary30d.eventCount} events', isDark),
                    _buildGa4StatTile('Purchases (30d)', '${report.summary30d.conversions}', 'eSIM, Numbers & OTP', isDark),
                  ],
                );
              },
            ),
            if (report.platforms.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Platforms (30d)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              ...report.platforms.map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.name.toUpperCase(),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${p.primaryCount} users • ${p.secondaryCount} sess',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
            if (report.topPages.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'Top Pages & Screens (30d)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              ...report.topPages.take(5).map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            p.name,
                            style: GoogleFonts.jetBrainsMono(fontSize: 11.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${p.primaryCount} views',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.warning.withAlpha(70)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      report?.message.isNotEmpty == true
                          ? report!.message
                          : 'Place your GA4 service account key on the server to display live analytics.',
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGa4StatTile(String label, String value, String sub, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBg : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

