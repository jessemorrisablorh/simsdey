import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../esim/providers/esim_provider.dart';
import '../../shared/widgets/service_tip_sheet.dart';
import '../calls/providers/call_provider.dart';
import '../numbers/providers/numbers_provider.dart';

class MainScaffold extends ConsumerWidget {
  final Widget child;

  const MainScaffold({super.key, required this.child});

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/verify') ||
        location.startsWith('/sms-verification')) {
      return 1;
    }
    if (location.startsWith('/numbers') ||
        location.startsWith('/my-numbers')) {
      return 2;
    }
    return 0; // /home or /esim
  }

  void _onItemTapped(int index, BuildContext context) {
    switch (index) {
      case 0:
        context.go('/home');
        break;
      case 1:
        context.go('/verify');
        break;
      case 2:
        context.go('/numbers');
        break;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeCall = ref.watch(activeCallProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final selectedIndex = _calculateSelectedIndex(context);

    // Determine if child screen has an active bottom-right FAB so we don't overlap
    final hasPurchasedEsim = ref.watch(userEsimsStreamProvider).value?.isNotEmpty ?? false;
    final hasPurchasedNumber = ref.watch(userNumbersStreamProvider).value?.isNotEmpty ?? false;
    final hasBottomOtherFab = (selectedIndex == 0 && hasPurchasedEsim) ||
        (selectedIndex == 2 && hasPurchasedNumber);
    final tipBottomOffset = hasBottomOtherFab ? 86.0 : 18.0;

    return Scaffold(
      body: Column(
        children: [
          // If an active call is ongoing, display prominent return-to-call banner at top!
          if (activeCall != null && activeCall.status == CallStatus.connected)
            Material(
              color: AppColors.success,
              child: InkWell(
                onTap: () => context.push('/active-call'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.phone_in_talk, color: Colors.white, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Active Call with ${activeCall.contactName.isNotEmpty ? activeCall.contactName : activeCall.recipientNumber} (${Formatters.formatDuration(activeCall.durationSeconds)})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const Text(
                        'TAP TO RETURN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Expanded(
            child: Stack(
              children: [
                child,
                // Floating Tip Button on eSIM, Verify, and Numbers tabs
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  right: 18,
                  bottom: tipBottomOffset,
                  child: _buildFloatingTipButton(context, selectedIndex, isDark),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        color: theme.scaffoldBackgroundColor,
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (idx) => _onItemTapped(idx, context),
          backgroundColor: theme.scaffoldBackgroundColor,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          indicatorColor: AppColors.primary.withAlpha(35),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.sim_card_outlined),
              selectedIcon:
                  Icon(Icons.sim_card_rounded, color: AppColors.primary),
              label: 'eSIM',
            ),
            NavigationDestination(
              icon: Icon(Icons.mark_email_read_outlined),
              selectedIcon:
                  Icon(Icons.mark_email_read_rounded, color: AppColors.primary),
              label: 'Verify',
            ),
            NavigationDestination(
              icon: Icon(Icons.phone_iphone_outlined),
              selectedIcon:
                  Icon(Icons.phone_iphone_rounded, color: AppColors.primary),
              label: 'Numbers',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingTipButton(
    BuildContext context,
    int selectedIndex,
    bool isDark,
  ) {
    return Semantics(
      button: true,
      label: 'Service Guide and Tips',
      child: Tooltip(
        message: 'Service Tips & Guide',
        child: Material(
          color: Colors.transparent,
          elevation: 6,
          shadowColor: Colors.black.withAlpha(isDark ? 160 : 70),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: InkWell(
            onTap: () => ServiceTipSheet.show(context, initialTab: selectedIndex),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 54,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                      : [Colors.white, const Color(0xFFF8FAFC)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withAlpha(isDark ? 160 : 190),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF59E0B).withAlpha(isDark ? 40 : 50),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lightbulb_rounded,
                    color: Color(0xFFF59E0B),
                    size: 22,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Tip',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

