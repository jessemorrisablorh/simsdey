import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/analytics_service.dart';
import '../splash/screens/splash_screen.dart';
import '../auth/screens/welcome_screen.dart';
import '../auth/screens/login_screen.dart';
import '../auth/screens/register_screen.dart';
import '../auth/screens/forgot_password_screen.dart';
import '../auth/screens/verification_submission_screen.dart';
import '../auth/screens/account_blocked_screen.dart';
import '../auth/screens/account_blocked_appeal_screen.dart';
import '../home/screens/home_screen.dart';
import '../esim/screens/esim_marketplace_screen.dart';
import '../esim/screens/esim_country_screen.dart';
import '../esim/screens/country_esim_plans_screen.dart';
import '../esim/screens/my_esims_screen.dart';
import '../../../core/constants/countries.dart';
import '../numbers/screens/number_marketplace_screen.dart';
import '../numbers/screens/number_pricing_plans_screen.dart';
import '../numbers/models/phone_number_model.dart';
import '../numbers/screens/my_numbers_screen.dart';
import '../numbers/screens/sms_verification_marketplace_screen.dart';
import '../numbers/screens/sms_history_screen.dart';
import '../sms/screens/conversations_screen.dart';
import '../sms/screens/chat_screen.dart';
import '../calls/screens/dialpad_screen.dart';
import '../calls/screens/active_call_screen.dart';
import '../calls/screens/call_history_screen.dart';
import '../wallet/screens/wallet_screen.dart';
import '../wallet/screens/add_funds_screen.dart';
import '../wallet/screens/paystack_checkout_screen.dart';
import '../wallet/screens/withdraw_keypad_screen.dart';
import '../wallet/screens/withdraw_review_screen.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/models/currency_model.dart';
import '../profile/screens/profile_screen.dart';
import '../support/screens/support_chat_screen.dart';
import '../admin/screens/admin_layout_screen.dart';
import '../admin/screens/admin_user_details_screen.dart';
import '../admin/screens/admin_edit_provider_screen.dart';
import '../admin/models/provider_config_model.dart';
import '../auth/models/user_model.dart';
import '../referral/screens/referral_screen.dart';
import '../esim/screens/offline_vault_screen.dart';
import '../workspace/screens/workspace_screen.dart';
import 'main_scaffold.dart';

class GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _subscription;

  GoRouterRefreshStream(Stream<dynamic> stream) {
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final authService = ref.watch(authServiceProvider);
  final refreshStream = GoRouterRefreshStream(authService.authStateChanges);
  ref.onDispose(() => refreshStream.dispose());

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshStream,
    observers: [AnalyticsService.instance.observer],
    redirect: (context, state) {
      final currentUser = authService.currentUser;
      final isLoggedIn = currentUser != null;
      final location = state.matchedLocation;

      // 0. The splash screen handles its own timed entrance and transition
      if (location == '/splash') {
        return null;
      }

      final isAuthRoute = location == '/welcome' ||
          location == '/login' ||
          location == '/register' ||
          location == '/forgot-password';

      // 1. Unauthenticated users cannot access protected screens -> redirect to /welcome
      if (!isLoggedIn && !isAuthRoute) {
        return '/welcome';
      }

      // 2. Blocked accounts must be restricted to /blocked or /blocked-appeal
      if (isLoggedIn && currentUser.isBlocked) {
        if (location != '/blocked' && location != '/blocked-appeal') {
          return '/blocked';
        }
        return null;
      }

      // 3. Non-blocked authenticated users should not access blocked screens
      if (isLoggedIn && !currentUser.isBlocked && (location == '/blocked' || location == '/blocked-appeal')) {
        return '/home';
      }

      // 4. Authenticated users should not see onboarding/login screens -> redirect to /home
      if (isLoggedIn && (location == '/welcome' || location == '/login' || location == '/register')) {
        return '/home';
      }

      return null;
    },
    routes: [
      // Initial Launch Splash Screen
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),

      // Onboarding & Welcome Route
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),

      // Authentication Routes
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/verification',
        builder: (context, state) => const VerificationSubmissionScreen(),
      ),
      GoRoute(
        path: '/blocked',
        builder: (context, state) => const AccountBlockedScreen(),
      ),
      GoRoute(
        path: '/blocked-appeal',
        builder: (context, state) => const AccountBlockedAppealScreen(),
      ),

      // Main Navigation Shell (Tabs: eSIM, Verify, and Numbers)
      ShellRoute(
        builder: (context, state, child) => MainScaffold(child: child),
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/esim',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/verify',
            builder: (context, state) => const SmsVerificationMarketplaceScreen(),
          ),
          GoRoute(
            path: '/numbers',
            builder: (context, state) => const MyNumbersScreen(),
          ),
        ],
      ),

      // Standalone Feature Routes
      GoRoute(
        path: '/sms-verification',
        builder: (context, state) => const SmsVerificationMarketplaceScreen(),
      ),
      GoRoute(
        path: '/select-country',
        builder: (context, state) => const ESimCountryScreen(),
      ),
      GoRoute(
        path: '/country-esim-plans',
        builder: (context, state) {
          final country = state.extra as CountryData;
          return CountryEsimPlansScreen(country: country);
        },
      ),
      GoRoute(
        path: '/esim-marketplace',
        builder: (context, state) => const ESimMarketplaceScreen(),
      ),
      GoRoute(
        path: '/number-store',
        builder: (context, state) => const NumberMarketplaceScreen(),
      ),
      GoRoute(
        path: '/number-pricing',
        builder: (context, state) {
          final number = state.extra as AvailablePhoneNumber;
          return NumberPricingPlansScreen(number: number);
        },
      ),
      GoRoute(
        path: '/sms',
        builder: (context, state) => const ConversationsScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/support',
        builder: (context, state) => const SupportChatScreen(),
      ),
      GoRoute(
        path: '/my-esims',
        builder: (context, state) => const MyESimsScreen(),
      ),
      GoRoute(
        path: '/my-numbers',
        builder: (context, state) => const MyNumbersScreen(),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final contactNumber =
              state.uri.queryParameters['contactNumber'] ?? '';
          final fromNumber = state.uri.queryParameters['fromNumber'] ?? '';
          final name = state.uri.queryParameters['name'] ?? '';
          return ChatScreen(
            conversationId: id,
            contactNumber: contactNumber,
            fromNumber: fromNumber,
            contactName: name,
          );
        },
      ),
      GoRoute(
        path: '/dialpad',
        builder: (context, state) {
          final toNumber = state.uri.queryParameters['toNumber'];
          final fromNumber = state.uri.queryParameters['fromNumber'];
          final name = state.uri.queryParameters['name'];
          return DialpadScreen(
            initialToNumber: toNumber,
            initialFromNumber: fromNumber,
            initialContactName: name,
          );
        },
      ),
      GoRoute(
        path: '/active-call',
        builder: (context, state) => const ActiveCallScreen(),
      ),
      GoRoute(
        path: '/call-history',
        builder: (context, state) => const CallHistoryScreen(),
      ),
      GoRoute(
        path: '/sms-history',
        builder: (context, state) => const SmsHistoryScreen(),
      ),
      GoRoute(
        path: '/wallet',
        builder: (context, state) => const WalletScreen(),
      ),
      GoRoute(
        path: '/wallet/add-funds',
        builder: (context, state) => const AddFundsScreen(),
      ),
      GoRoute(
        path: '/wallet/withdraw',
        builder: (context, state) => const WithdrawKeypadScreen(),
      ),
      GoRoute(
        path: '/wallet/withdraw/review',
        builder: (context, state) {
          final extra = (state.extra as Map<String, dynamic>?) ?? {};
          final amountLocal = (extra['amountLocal'] as num?)?.toDouble() ?? 0.0;
          final amountUsd = (extra['amountUsd'] as num?)?.toDouble() ?? 0.0;
          return WithdrawReviewScreen(
            amountLocal: amountLocal,
            amountUsd: amountUsd,
          );
        },
      ),
      GoRoute(
        path: '/wallet/paystack-checkout',
        builder: (context, state) {
          final extra = (state.extra as Map<String, dynamic>?) ?? {};
          return PaystackCheckoutScreen(
            initResult: extra['initResult'] as PaystackInitializeResult? ??
                const PaystackInitializeResult(
                  success: false,
                  reference: '',
                  amountGhs: 0,
                  amountUsd: 0,
                ),
            usdAmount: (extra['usdAmount'] as num?)?.toDouble() ?? 0.0,
            localAmount: (extra['localAmount'] as num?)?.toDouble() ?? 0.0,
            currency: (extra['currency'] as CurrencyModel?) ??
                CurrencyModel(
                  code: 'USD',
                  name: 'US Dollar',
                  symbol: '\$',
                  usdRate: 1.0,
                  flag: '🇺🇸',
                ),
            orderType: extra['orderType'] as String? ?? 'deposit',
            orderMetadata: extra['orderMetadata'] as Map<String, dynamic>?,
          );
        },
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminLayoutScreen(),
      ),
      GoRoute(
        path: '/admin/user-details',
        builder: (context, state) {
          final user = state.extra as UserModel;
          return AdminUserDetailsScreen(user: user);
        },
      ),
      GoRoute(
        path: '/admin/edit-provider',
        builder: (context, state) {
          final config = state.extra as ProviderConfigModel;
          return AdminEditProviderScreen(config: config);
        },
      ),
      GoRoute(
        path: '/referrals',
        builder: (context, state) => const ReferralScreen(),
      ),
      GoRoute(
        path: '/offline-vault',
        builder: (context, state) => const OfflineVaultScreen(),
      ),
      GoRoute(
        path: '/workspaces',
        builder: (context, state) => const WorkspaceScreen(),
      ),
    ],
  );
});
