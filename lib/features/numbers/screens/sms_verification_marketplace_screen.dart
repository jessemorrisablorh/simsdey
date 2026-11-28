import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/countries.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/service_app_icon.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../models/sms_activation_model.dart';
import '../providers/sms_activation_provider.dart';

class SmsVerificationMarketplaceScreen extends ConsumerStatefulWidget {
  const SmsVerificationMarketplaceScreen({super.key});

  @override
  ConsumerState<SmsVerificationMarketplaceScreen> createState() =>
      _SmsVerificationMarketplaceScreenState();
}

class _SmsVerificationMarketplaceScreenState
    extends ConsumerState<SmsVerificationMarketplaceScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';
  Timer? _countdownTimer;

  final List<String> _categories = [
    'All',
    'Messaging',
    'AI & Tools',
    'Social',
    'Tech & Services',
    'Finance',
    'Entertainment',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    // Periodically tick every second to update remaining countdowns
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final active = ref.read(activeSmsActivationsProvider);
      if (active.isNotEmpty && mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(SmsVerificationMarketplaceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_tabController.length != 2) {
      _tabController.dispose();
      _tabController = TabController(length: 2, vsync: this);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _copy(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied $label to clipboard: $text')),
    );
  }

  void _openCountrySelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _CountrySelectionSheet(
        currentCountry: ref.read(selectedActivationCountryProvider),
        onSelected: (code) {
          ref.read(selectedActivationCountryProvider.notifier).setCountry(code);
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _showCheckoutSheet(SmsServiceOption service) async {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    final countryCode = ref.read(selectedActivationCountryProvider);
    final country = CountryData.allCountries.firstWhere(
      (c) => c.code.toUpperCase() == countryCode.toUpperCase(),
      orElse: () =>
          const CountryData(code: 'US', name: 'United States', flag: '🇺🇸'),
    );

    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ActivationCheckoutSheet(
        service: service,
        country: country,
        onOrderComplete: (order) {
          Navigator.pop(ctx);
          // Switch tab to Live Activations view
          _tabController.animateTo(1);
        },
      ),
    );
    if (!mounted || result == null) return;
    if (result is Map<String, dynamic>) {
      context.push('/wallet/paystack-checkout', extra: result);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tabController.length != 2) {
      _tabController.dispose();
      _tabController = TabController(length: 2, vsync: this);
    } else if (_tabController.index > 1) {
      _tabController.index = 0;
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final activeOrders = ref.watch(activeSmsActivationsProvider);
    final selectedCountryCode = ref.watch(selectedActivationCountryProvider);
    final searchQuery = ref.watch(serviceSearchQueryProvider);

    final selectedCountry = CountryData.allCountries.firstWhere(
      (c) => c.code.toUpperCase() == selectedCountryCode.toUpperCase(),
      orElse: () =>
          const CountryData(code: 'US', name: 'United States', flag: '🇺🇸'),
    );

    // Filter services
    final filteredServices = SmsServiceOption.defaultServices.where((s) {
      if (_selectedCategory != 'All' && s.category != _selectedCategory) {
        return false;
      }
      if (searchQuery.isNotEmpty) {
        return s.name.toLowerCase().contains(searchQuery) ||
            s.id.toLowerCase().contains(searchQuery);
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify'),
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
        actions: [
          IconButton(
            tooltip: 'Change Destination Country',
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  selectedCountry.flag,
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_drop_down, size: 18),
              ],
            ),
            onPressed: _openCountrySelector,
          ),
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history_rounded, color: AppColors.primary),
            onPressed: () => context.push('/sms-history'),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E293B)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark
                      ? AppColors.darkBorder
                      : AppColors.lightBorder.withAlpha(120),
                  width: 1,
                ),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: AppColors.onPrimary,
                unselectedLabelColor: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
                indicator: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withAlpha(90),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                tabs: [
                  const Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.bolt_rounded, size: 16),
                        SizedBox(width: 4),
                        Text('Get Code'),
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.radar_rounded, size: 16),
                        const SizedBox(width: 4),
                        const Text('Active Codes'),
                        if (activeOrders.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${activeOrders.length}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Active orders notification banner if waiting
            if (activeOrders.isNotEmpty && _tabController.index != 1) ...[
              FadeInDown(
                duration: const Duration(milliseconds: 300),
                child: Material(
                  color: AppColors.primary.withAlpha(20),
                  child: InkWell(
                    onTap: () => _tabController.animateTo(1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${activeOrders.length} active order: Waiting for ${activeOrders.first.serviceName} code on ${activeOrders.first.phoneNumber} (${activeOrders.first.remainingFormatted})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],

            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Catalog & Order Activation
                  _buildCatalogTab(
                    context,
                    ref,
                    filteredServices,
                    selectedCountry,
                    isDark,
                  ),

                  // Tab 2: Live Radar & Waiting Orders
                  _buildLiveRadarTab(context, activeOrders, isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCatalogTab(
    BuildContext context,
    WidgetRef ref,
    List<SmsServiceOption> services,
    CountryData country,
    bool isDark,
  ) {
    final theme = Theme.of(context);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
      children: [
        // Instant SMS Verification Marketplace Header
        FadeInUp(
          delay: const Duration(milliseconds: 100),
          duration: const Duration(milliseconds: 300),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.mark_email_read_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Instant SMS',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              height: 1.15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Verification',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              height: 1.15,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.success.withAlpha(60)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 12,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 4),
                    Text(
                      '100% Refund Guarantee',
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Full-Width Search Bar
        TextField(
          controller: _searchController,
          onChanged: (val) =>
              ref.read(serviceSearchQueryProvider.notifier).setSearch(val),
          decoration: InputDecoration(
            hintText: 'Search service e.g. WhatsApp, OpenAI, Telegram...',
            prefixIcon: const Icon(Icons.search, size: 20),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 16),
                    onPressed: () {
                      _searchController.clear();
                      ref
                          .read(serviceSearchQueryProvider.notifier)
                          .setSearch('');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),

        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _categories.map((cat) {
              final isSel = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 6.0),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: isSel,
                  onSelected: (val) {
                    if (val) setState(() => _selectedCategory = cat);
                  },
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                    color: isSel ? AppColors.onPrimary : null,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // Services Grid
        if (services.isEmpty)
          EmptyStateView(
            icon: Icons.search_off_rounded,
            title: 'No services found',
            message:
                'Try searching for another service like WhatsApp, Telegram, or Google.',
          )
        else
          ...services.map((s) {
            final wholesale = s.basePriceUsd;
            final retailUsd = double.parse(
              (wholesale * 1.45 + 0.15).toStringAsFixed(2),
            );
            final currency = ref.watch(activeCurrencyProvider);
            final retailPriceLocal = currency.fromUsd(retailUsd);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                  ),
                ),
                child: InkWell(
                  onTap: () => _showCheckoutSheet(s),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(14.0),
                    child: Row(
                      children: [
                        ServiceAppIcon(
                          serviceId: s.id,
                          size: 46,
                          borderRadius: 12,
                          fallbackIcon: s.icon,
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
                                      s.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.success.withAlpha(25),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${(s.successRate * 100).toInt()}%',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${country.flag} ${country.name} • ${s.category}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              currency.format(retailPriceLocal),
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            if (!currency.isUsd) ...[
                              const SizedBox(height: 1),
                              Text(
                                Formatters.formatCurrency(retailUsd),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Activate',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildLiveRadarTab(
    BuildContext context,
    List<SmsActivationOrder> activeOrders,
    bool isDark,
  ) {
    if (activeOrders.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: EmptyStateView(
            icon: Icons.radar_rounded,
            title: 'No active activations waiting',
            message:
                'Order a temporary number for WhatsApp, Telegram, OpenAI, or Google. Your received OTP code will appear right here in real time.',
            actionLabel: 'Browse Activation Services',
            onAction: () => _tabController.animateTo(0),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: activeOrders.length,
      separatorBuilder: (_, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final order = activeOrders[index];
        return _buildActiveOrderCard(context, order, isDark);
      },
    );
  }

  Widget _buildActiveOrderCard(
    BuildContext context,
    SmsActivationOrder order,
    bool isDark,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.primary.withAlpha(80), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row
            Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ServiceAppIcon(
                      serviceId: order.serviceId,
                      size: 42,
                      borderRadius: 12,
                    ),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? AppColors.darkCard : Colors.white,
                            width: 1.5,
                          ),
                        ),
                        child: CountryFlagAvatar(
                          countryCode: order.countryCode,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.serviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Temporary verification line (${order.countryName})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withAlpha(20),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.primary.withAlpha(60)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        order.remainingFormatted,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Number Display Box with Copy Button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'YOUR TEMPORARY NUMBER',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          order.phoneNumber,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _copy(order.phoneNumber, 'Phone Number'),
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('Copy'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Waiting Radar or Received OTP Section
            if (order.hasCode) ...[
              // Code Received Box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(20),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.success.withAlpha(80),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.success,
                          size: 18,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'SMS Code Received!',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      order.smsCode!,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () =>
                          _copy(order.smsCode!, 'Verification Code'),
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy Code'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (order.fullSmsText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        order.fullSmsText!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else ...[
              // Waiting for SMS box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withAlpha(40)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Listening for incoming SMS...',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Paste this number into your app. Code will appear instantly.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (!order.hasCode) ...[
              const SizedBox(height: 16),
              // Actions: Cancel & Refund / Test Receive Code
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Cancel & Refund?'),
                            content: const SingleChildScrollView(
                              child: Text(
                                'Are you sure? Because no SMS was received, 100% of your funds will be instantly refunded to your wallet.',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Keep Waiting'),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.error,
                                ),
                                child: const Text('Cancel & Refund'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await ref
                              .read(smsActivationControllerProvider.notifier)
                              .cancelAndRefund(order);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                backgroundColor: AppColors.success,
                                content: Text(
                                  'Order cancelled. 100% refunded to your balance!',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.error,
                      ),
                      label: const Text(
                        'Cancel & Refund',
                        style: TextStyle(color: AppColors.error),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Modal Sheet for Choosing Country
class _CountrySelectionSheet extends StatefulWidget {
  final String currentCountry;
  final ValueChanged<String> onSelected;

  const _CountrySelectionSheet({
    required this.currentCountry,
    required this.onSelected,
  });

  @override
  State<_CountrySelectionSheet> createState() => _CountrySelectionSheetState();
}

class _CountrySelectionSheetState extends State<_CountrySelectionSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = CountryData.allCountries.where((c) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return c.name.toLowerCase().contains(q) ||
          c.code.toLowerCase().contains(q);
    }).toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) {
        return Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey.withAlpha(70),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Select Country for SMS Line',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _query = val.trim()),
                decoration: InputDecoration(
                  hintText: 'Search country (e.g. USA, UK, Netherlands)...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scroll,
                itemCount: filtered.length,
                separatorBuilder: (_, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final c = filtered[index];
                  final isSel =
                      c.code.toUpperCase() ==
                      widget.currentCountry.toUpperCase();
                  return ListTile(
                    leading: CountryFlagAvatar(countryCode: c.code, size: 36),
                    title: Text(
                      c.name,
                      style: TextStyle(
                        fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      c.code,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                    trailing: isSel
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                          )
                        : const Icon(Icons.chevron_right, size: 18),
                    onTap: () => widget.onSelected(c.code),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Instant Checkout Sheet: Paystack / Cedis / Wallet
class _ActivationCheckoutSheet extends ConsumerStatefulWidget {
  final SmsServiceOption service;
  final CountryData country;
  final ValueChanged<SmsActivationOrder> onOrderComplete;

  const _ActivationCheckoutSheet({
    required this.service,
    required this.country,
    required this.onOrderComplete,
  });

  @override
  ConsumerState<_ActivationCheckoutSheet> createState() =>
      _ActivationCheckoutSheetState();
}

class _ActivationCheckoutSheetState
    extends ConsumerState<_ActivationCheckoutSheet> {
  bool _isProcessing = false;
  String? _errorMessage;

  double get _retailPriceUsd => double.parse(
    (widget.service.basePriceUsd * 1.45 + 0.15).toStringAsFixed(2),
  );

  double get _retailPriceGhs =>
      PaystackService.convertUsdToGhs(_retailPriceUsd);

  Future<void> _handlePayment() async {
    final user = ref.read(currentUserProvider);
    if (user != null && !user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    final wallet = ref.read(walletStreamProvider).value;
    final walletBalance = wallet?.balance ?? 0.0;
    final currency = ref.read(activeCurrencyProvider);

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      // 1. Universal Wallet-First Payment Check
      if (walletBalance >= _retailPriceUsd) {

        final order = await ref
            .read(smsActivationControllerProvider.notifier)
            .orderActivation(
              service: widget.service,
              countryCode: widget.country.code,
              countryName: widget.country.name,
              retailPriceUsd: _retailPriceUsd,
              retailPriceGhs: _retailPriceGhs,
              paymentMethod: 'wallet',
            );

        if (order != null && mounted) {
          Navigator.of(context).pop();
          widget.onOrderComplete(order);
        }
        return;
      }

      // 2. Insufficient Wallet Balance -> Initialize Payment Gateway via API
      final email = user?.email ?? 'customer@simsdey.com';

      final initResult = await PaystackService.initializeTransaction(
        email: email,
        amountUsd: _retailPriceUsd,
        amountGhs: _retailPriceGhs,
        planName: 'SMS Activation (${widget.service.name})',
        countryCode: widget.country.code,
        metadata: {
          'user_id': user?.id,
          'service_id': widget.service.id,
          'service_name': widget.service.name,
          'country_code': widget.country.code,
          'order_type': 'sms',
        },
      );

      if (!mounted) return;

      if (initResult.success && initResult.authorizationUrl != null) {
        final checkoutExtra = {
          'initResult': initResult,
          'usdAmount': _retailPriceUsd,
          'localAmount': currency.fromUsd(_retailPriceUsd),
          'currency': currency,
          'orderType': 'sms',
          'orderMetadata': {
            'service_id': widget.service.id,
            'service_name': widget.service.name,
            'country_code': widget.country.code,
          },
        };
        Navigator.of(context).pop(checkoutExtra);
        return;
      } else {
        setState(() {
          _isProcessing = false;
          _errorMessage = initResult.errorMessage ?? 'Unable to connect to payment gateway. Please try again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _errorMessage = 'Order failed: ${e.toString().replaceAll('Exception: ', '')}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currency = ref.watch(activeCurrencyProvider);
    final wallet = ref.watch(walletStreamProvider).value;
    final walletBalance = wallet?.balance ?? 0.0;
    final hasSufficientWallet = walletBalance >= _retailPriceUsd;

    final retailPriceLocal = currency.fromUsd(_retailPriceUsd);
    final walletBalanceLocal = currency.fromUsd(walletBalance);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 12,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(70),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            Row(
              children: [
                ServiceAppIcon(
                  serviceId: widget.service.id,
                  size: 46,
                  borderRadius: 12,
                  fallbackIcon: widget.service.icon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Activate ${widget.service.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        '${widget.country.flag} ${widget.country.name} • 15 Min Verification Window',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Price Summary Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Total Payable',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.lightTextSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            currency.format(retailPriceLocal),
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!currency.isUsd) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Base USD Equivalent',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.lightTextSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '\$$_retailPriceUsd USD',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Wallet Balance Status Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: hasSufficientWallet
                    ? AppColors.success.withAlpha(isDark ? 30 : 15)
                    : (isDark ? AppColors.darkCard : AppColors.lightBg),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: hasSufficientWallet
                      ? AppColors.success.withAlpha(80)
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    hasSufficientWallet
                        ? Icons.account_balance_wallet_rounded
                        : Icons.info_outline_rounded,
                    color: hasSufficientWallet
                        ? AppColors.success
                        : AppColors.lightTextSecondary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Simsdey Wallet Balance',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              currency.format(walletBalanceLocal),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: hasSufficientWallet
                                    ? AppColors.success
                                    : (isDark ? Colors.white70 : Colors.black87),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasSufficientWallet
                              ? 'Sufficient funds available • Instant deduction'
                              : 'Insufficient funds • Will proceed with secure payment gateway',
                          style: TextStyle(
                            fontSize: 11,
                            color: hasSufficientWallet
                                ? AppColors.success
                                : AppColors.lightTextSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Refund guarantee reassurance badge
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.success.withAlpha(15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 16,
                    color: AppColors.success,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Simsdey Guarantee: 100% automatic refund if no SMS verification code is received within 15 minutes.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.error.withAlpha(20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: AppColors.error,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            // Make Payment Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isProcessing ? () {} : _handlePayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  disabledBackgroundColor: AppColors.primary,
                  disabledForegroundColor: AppColors.onPrimary,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isProcessing
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text(
                        'Make Payment',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
