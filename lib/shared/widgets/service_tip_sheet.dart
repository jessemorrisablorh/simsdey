import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';

class ServiceTipSheet extends StatefulWidget {
  final int initialTab;

  const ServiceTipSheet({super.key, this.initialTab = 0});

  static Future<void> show(BuildContext context, {int initialTab = 0}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ServiceTipSheet(initialTab: initialTab),
    );
  }

  @override
  State<ServiceTipSheet> createState() => _ServiceTipSheetState();
}

class _ServiceTipSheetState extends State<ServiceTipSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    final safeIndex = (widget.initialTab >= 0 && widget.initialTab <= 2)
        ? widget.initialTab
        : 0;
    _tabController = TabController(length: 3, vsync: this, initialIndex: safeIndex);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(80),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),

              // Title Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withAlpha(25),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lightbulb_rounded,
                        color: Color(0xFFF59E0B),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Service Guide & Tips',
                            style: GoogleFonts.spaceGrotesk(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          const Text(
                            'Understand what each service offers before buying',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Segmented Tabs
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: AppColors.primary,
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor:
                      isDark ? Colors.white60 : const Color(0xFF475569),
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                  dividerColor: Colors.transparent,
                  tabs: const [
                    Tab(
                      icon: Icon(Icons.sim_card_outlined, size: 18),
                      text: 'eSIM Data',
                    ),
                    Tab(
                      icon: Icon(Icons.mark_email_read_outlined, size: 18),
                      text: 'Verify OTP',
                    ),
                    Tab(
                      icon: Icon(Icons.phone_iphone_outlined, size: 18),
                      text: 'Numbers',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildESimTab(context, scrollController, isDark),
                    _buildVerifyTab(context, scrollController, isDark),
                    _buildNumbersTab(context, scrollController, isDark),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------
  // TAB 1: eSIM (Travel Cellular Data)
  // -------------------------------------------------------------
  Widget _buildESimTab(
    BuildContext context,
    ScrollController scrollController,
    bool isDark,
  ) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(20),
      children: [
        // Badge Header
        _buildServiceBadge(
          title: 'eSIM (Digital Travel Data)',
          badgeText: '✈️ Travel Data • 190+ Countries',
          color: const Color(0xFF10B981),
        ),
        const SizedBox(height: 14),

        // What is it?
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.wifi_tethering_rounded,
          iconColor: const Color(0xFF10B981),
          title: 'What is an eSIM?',
          description:
              'An eSIM is an embedded digital SIM profile downloaded straight to your phone via QR code. It gives you instant high-speed local 4G/5G mobile internet in foreign countries without swapping physical plastic SIM cards.',
        ),
        const SizedBox(height: 12),

        // When to choose eSIM
        _buildListCard(
          isDark: isDark,
          title: 'When to choose an eSIM:',
          items: const [
            'You are traveling abroad for vacation, study, or business.',
            'You need cellular data for Google Maps, Uber, browsing, social media, and translation.',
            'You want to avoid expensive international roaming fees from your home carrier.',
            'You want to keep your personal physical SIM in your phone for calls, while using cheap local data.',
          ],
        ),
        const SizedBox(height: 12),

        // How it works
        _buildStepsCard(
          isDark: isDark,
          steps: const [
            'Select your destination country and preferred data package (1GB, 3GB, 5GB, 10GB+).',
            'Scan the provided QR code or enter LPA code in phone Settings > Cellular/Mobile Data.',
            'Turn on "Data Roaming" for the eSIM line when you arrive at your destination.',
          ],
        ),
        const SizedBox(height: 12),

        // Important things to know
        _buildNoticeCard(
          isDark: isDark,
          icon: Icons.info_outline_rounded,
          iconColor: const Color(0xFF3B82F6),
          title: 'Good to know about eSIMs:',
          points: const [
            'Most eSIM packages are Data-Only (they do not come with a traditional phone number).',
            'WhatsApp, Telegram, FaceTime, and banking apps keep working seamlessly using the eSIM data connection.',
            'Your phone must be carrier-unlocked and support eSIM technology (iPhone XS+, Galaxy S20+, Pixel 3+, etc.).',
          ],
        ),
        const SizedBox(height: 14),

        // Comparison Cheat Sheet
        _buildComparisonCheatsheet(isDark, highlightIndex: 0),
        const SizedBox(height: 20),

        // Action Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(context);
              context.push('/select-country');
            },
            icon: const Icon(Icons.travel_explore_rounded, size: 20),
            label: const Text(
              'Browse 190+ eSIM Countries',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 2: Verify (One-Time SMS OTP)
  // -------------------------------------------------------------
  Widget _buildVerifyTab(
    BuildContext context,
    ScrollController scrollController,
    bool isDark,
  ) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(20),
      children: [
        // Badge Header
        _buildServiceBadge(
          title: 'SMS Verification (OTP)',
          badgeText: '🛡️ Disposable • 15–20 Mins • Auto-Refunded',
          color: const Color(0xFFF59E0B),
        ),
        const SizedBox(height: 14),

        // What is it?
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.sms_outlined,
          iconColor: const Color(0xFFF59E0B),
          title: 'What is SMS OTP Verification?',
          description:
              'A temporary, disposable phone number created strictly to receive a single SMS verification code (OTP) when creating an account on apps, websites, and online platforms.',
        ),
        const SizedBox(height: 12),

        // When to choose
        _buildListCard(
          isDark: isDark,
          title: 'When to choose SMS Verification:',
          items: const [
            'Signing up on WhatsApp, Telegram, Google, ChatGPT/OpenAI, TikTok, Tinder, Uber, etc.',
            'You want to protect your privacy and NOT expose your real phone number to data brokers.',
            'You only need a one-time verification code to activate an account.',
            'You want a fast, cheap solution without paying for a long-term phone plan.',
          ],
        ),
        const SizedBox(height: 12),

        // 100% Risk Free Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF10B981).withAlpha(15),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF10B981).withAlpha(60)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFF10B981), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '100% Risk-Free Guarantee',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'If the SMS verification code does not arrive within the countdown timer, your order is automatically canceled and 100% refunded to your wallet. You only pay when you receive the code!',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white70 : const Color(0xFF334155),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // How it works
        _buildStepsCard(
          isDark: isDark,
          steps: const [
            'Pick the service you want to register (e.g., WhatsApp, OpenAI) and select a country.',
            'Copy the provided phone number and paste it into the service registration page.',
            'Wait for the SMS code: it will appear automatically on your screen within seconds!',
          ],
        ),
        const SizedBox(height: 12),

        // Important things to know
        _buildNoticeCard(
          isDark: isDark,
          icon: Icons.timer_outlined,
          iconColor: const Color(0xFFF59E0B),
          title: 'Good to know about SMS Verification:',
          points: const [
            'Numbers are single-use disposable: they expire after 15–20 minutes and cannot be reused.',
            'Cannot make outgoing calls, receive phone calls, or send text messages.',
            'If you need a permanent number that you can keep for months, rent a line in the Numbers tab instead.',
          ],
        ),
        const SizedBox(height: 14),

        // Comparison Cheat Sheet
        _buildComparisonCheatsheet(isDark, highlightIndex: 1),
        const SizedBox(height: 20),

        // Action Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(context);
              context.go('/verify');
            },
            icon: const Icon(Icons.mark_email_read_rounded, size: 20),
            label: const Text(
              'Get an SMS Verification Code',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 3: Numbers (Rented Private Line)
  // -------------------------------------------------------------
  Widget _buildNumbersTab(
    BuildContext context,
    ScrollController scrollController,
    bool isDark,
  ) {
    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.all(20),
      children: [
        // Badge Header
        _buildServiceBadge(
          title: 'Rented Virtual Number',
          badgeText: '📞 Dedicated Line • 2-Way Calls & SMS',
          color: AppColors.primary,
        ),
        const SizedBox(height: 14),

        // What is it?
        _buildInfoCard(
          isDark: isDark,
          icon: Icons.phone_in_talk_rounded,
          iconColor: AppColors.primary,
          title: 'What is a Rented Number?',
          description:
              'A dedicated, private virtual phone number that you own and rent for a chosen duration (daily, weekly, or monthly). It stays active continuously for ongoing voice phone calls and two-way SMS.',
        ),
        const SizedBox(height: 12),

        // When to choose
        _buildListCard(
          isDark: isDark,
          title: 'When to choose a Rented Number:',
          items: const [
            'You need a long-term secondary phone line for your business, freelancing, or remote work.',
            'You want to make and receive crystal-clear phone calls directly through the built-in app dialer.',
            'You want to keep WhatsApp, Telegram, or social accounts active with future re-verification.',
            'Posting on online marketplaces (Craigslist, Facebook) without exposing your personal line.',
          ],
        ),
        const SizedBox(height: 12),

        // How it works
        _buildStepsCard(
          isDark: isDark,
          steps: const [
            'Choose your preferred country and rental period (daily, weekly, monthly).',
            'Your private number is provisioned instantly with carrier SID and full calling capabilities.',
            'Make phone calls using the in-app dialpad, receive incoming calls, and text anytime.',
            'Extend or renew the line before expiration to keep the exact same number permanently.',
          ],
        ),
        const SizedBox(height: 12),

        // Important things to know
        _buildNoticeCard(
          isDark: isDark,
          icon: Icons.security_rounded,
          iconColor: AppColors.primary,
          title: 'Good to know about Rented Lines:',
          points: const [
            'You have exclusive ownership of the phone number for the entire duration of your rental.',
            'Supports two-way voice calling (both inbound and outbound) and SMS text messages.',
            'Your caller ID shows your rented virtual line, keeping your personal SIM identity completely private.',
          ],
        ),
        const SizedBox(height: 14),

        // Comparison Cheat Sheet
        _buildComparisonCheatsheet(isDark, highlightIndex: 2),
        const SizedBox(height: 20),

        // Action Button
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(context);
              context.push('/number-store');
            },
            icon: const Icon(Icons.add_call, size: 20),
            label: const Text(
              'Rent a Private Number',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // HELPER WIDGETS
  // -------------------------------------------------------------
  Widget _buildServiceBadge({
    required String title,
    required String badgeText,
    required Color color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withAlpha(25),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withAlpha(70)),
          ),
          child: Text(
            badgeText,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withAlpha(25),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListCard({
    required bool isDark,
    required String title,
    required List<String> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('✓ ', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w800)),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white70 : const Color(0xFF475569),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepsCard({
    required bool isDark,
    required List<String> steps,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How it works:',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 8),
          ...steps.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final step = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$idx',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white70 : const Color(0xFF475569),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildNoticeCard({
    required bool isDark,
    required IconData icon,
    required Color iconColor,
    required String title,
    required List<String> points,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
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
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...points.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(fontWeight: FontWeight.w800)),
                  Expanded(
                    child: Text(
                      p,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonCheatsheet(bool isDark, {required int highlightIndex}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF374151) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.compare_arrows_rounded, size: 16, color: AppColors.primary),
              SizedBox(width: 6),
              Text(
                'Quick Decision Cheat Sheet:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildComparisonRow(
            emoji: '✈️',
            situation: 'Traveling abroad & need fast internet',
            service: 'eSIM Data',
            isHighlighted: highlightIndex == 0,
            isDark: isDark,
          ),
          const SizedBox(height: 6),
          _buildComparisonRow(
            emoji: '🔐',
            situation: 'One-time code to verify an app (WhatsApp, etc.)',
            service: 'Verify OTP',
            isHighlighted: highlightIndex == 1,
            isDark: isDark,
          ),
          const SizedBox(height: 6),
          _buildComparisonRow(
            emoji: '📱',
            situation: 'Ongoing 2nd phone number for calls & texts',
            service: 'Rented Number',
            isHighlighted: highlightIndex == 2,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonRow({
    required String emoji,
    required String situation,
    required String service,
    required bool isHighlighted,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isHighlighted
            ? AppColors.primary.withAlpha(20)
            : (isDark ? const Color(0xFF1F2937) : Colors.white),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isHighlighted
              ? AppColors.primary
              : (isDark ? const Color(0xFF374151) : const Color(0xFFE2E8F0)),
          width: isHighlighted ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              situation,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isHighlighted ? AppColors.primary : Colors.grey.withAlpha(40),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              service,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: isHighlighted ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

