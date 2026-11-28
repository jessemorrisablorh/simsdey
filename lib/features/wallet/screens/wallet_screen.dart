import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/models/currency_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../../profile/widgets/currency_selection_sheet.dart';
import '../models/transaction_model.dart';
import '../providers/wallet_provider.dart';
import 'withdraw_keypad_screen.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  TransactionType? _selectedFilter;

  void _navigateToAddFunds(BuildContext context) {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }
    context.push('/wallet/add-funds');
  }

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(walletStreamProvider);
    final txsAsync = ref.watch(transactionsStreamProvider);
    final currency = ref.watch(activeCurrencyProvider);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallet & Billing'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Add Money',
            icon: const Icon(Icons.add_circle_outline, color: AppColors.primary),
            onPressed: () => _navigateToAddFunds(context),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Balance Overview Card (Matches Home Screen)
              FadeInDown(
                duration: const Duration(milliseconds: 400),
                child: walletAsync.when(
                  data: (wallet) => _buildWalletCard(context, wallet, currency, isDark),
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Error: $e'),
                ),
              ),
              const SizedBox(height: 28),

              // Transaction Filters
              FadeInRight(
                duration: const Duration(milliseconds: 350),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Transaction History',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_selectedFilter != null)
                      TextButton(
                        onPressed: () => setState(() => _selectedFilter = null),
                        child: const Text('Clear Filter', style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _selectedFilter == null,
                      onSelected: (_) => setState(() => _selectedFilter = null),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('eSIM Purchases'),
                      selected: _selectedFilter == TransactionType.esimPurchase,
                      onSelected: (val) => setState(() => _selectedFilter = val ? TransactionType.esimPurchase : null),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Virtual Numbers'),
                      selected: _selectedFilter == TransactionType.numberRental,
                      onSelected: (val) => setState(() => _selectedFilter = val ? TransactionType.numberRental : null),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Deposits'),
                      selected: _selectedFilter == TransactionType.deposit,
                      onSelected: (val) => setState(() => _selectedFilter = val ? TransactionType.deposit : null),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Withdrawals'),
                      selected: _selectedFilter == TransactionType.withdrawal,
                      onSelected: (val) => setState(() => _selectedFilter = val ? TransactionType.withdrawal : null),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      label: const Text('Refunds'),
                      selected: _selectedFilter == TransactionType.refund,
                      onSelected: (val) => setState(() => _selectedFilter = val ? TransactionType.refund : null),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Transactions Stream
              txsAsync.when(
                data: (txList) {
                  final filteredList = _selectedFilter == null
                      ? txList
                      : txList.where((t) => t.type == _selectedFilter).toList();

                  if (filteredList.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: EmptyStateView(
                        icon: Icons.receipt_long_outlined,
                        title: 'No Transactions Found',
                        message: 'Purchases, rentals, deposits, and refunds will appear here in real-time.',
                      ),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredList.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) => _buildTransactionTile(filteredList[idx], currency, isDark),
                  );
                },
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) => Center(child: Text('Error loading transactions: $e')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWalletCard(
    BuildContext context,
    dynamic wallet,
    CurrencyModel currency,
    bool isDark,
  ) {
    final balance = wallet != null
        ? currency.format(wallet.balance, isUsd: true)
        : '${currency.symbol}0.00';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppColors.walletGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(45),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            // Decorative primary color circles design
            Positioned(
              top: -45,
              right: -45,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withAlpha(22),
                ),
              ),
            ),
            Positioned(
              top: -15,
              right: 35,
              child: Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withAlpha(35),
                ),
              ),
            ),
            Positioned(
              top: 25,
              right: -15,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primary.withAlpha(55),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -35,
              right: 70,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withAlpha(20),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 120,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withAlpha(80),
                ),
              ),
            ),

            // Card Foreground Content
            Padding(
              padding: const EdgeInsets.all(22.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Available Balance',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: () => CurrencySelectionSheet.show(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(currency.flag, style: const TextStyle(fontSize: 12)),
                              const SizedBox(width: 4),
                              Text(
                                currency.code,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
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
                      balance,
                      style: GoogleFonts.spaceGrotesk(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _navigateToAddFunds(context),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            'Add Funds',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.onPrimary,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => WithdrawKeypadScreen.start(context, ref),
                          icon: const Icon(Icons.outbox_rounded, size: 16, color: Colors.white),
                          label: const Text(
                            'Withdraw',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white30),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionTile(TransactionModel tx, CurrencyModel currency, bool isDark) {
    IconData icon;
    Color iconColor;
    String amountPrefix;
    Color amountColor;

    switch (tx.type) {
      case TransactionType.deposit:
        icon = Icons.arrow_downward_rounded;
        iconColor = AppColors.success;
        amountPrefix = '+';
        amountColor = AppColors.success;
        break;
      case TransactionType.withdrawal:
        icon = Icons.outbox_rounded;
        iconColor = AppColors.warning;
        amountPrefix = '-';
        amountColor = AppColors.error;
        break;
      case TransactionType.refund:
        icon = Icons.replay_rounded;
        iconColor = AppColors.secondary;
        amountPrefix = '+';
        amountColor = AppColors.secondary;
        break;
      default:
        icon = Icons.arrow_upward_rounded;
        iconColor = isDark ? Colors.white70 : AppColors.darkBg;
        amountPrefix = '-';
        amountColor = isDark ? Colors.white : AppColors.darkBg;
        break;
    }

    return FadeInUp(
      duration: const Duration(milliseconds: 300),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withAlpha(25),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          title: Text(
            tx.description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          subtitle: Text(
            Formatters.formatDateTime(tx.createdAt),
            style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$amountPrefix${currency.format(tx.amount, isUsd: true)}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: amountColor,
                ),
              ),
              const SizedBox(height: 2),
              StatusBadge(
                label: tx.status.toUpperCase(),
                showDot: false,
                fontSize: 10,
                color: tx.status == 'completed' ? AppColors.success : AppColors.warning,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
