import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simsdey/core/constants/telecom_constants.dart';
import 'package:simsdey/core/models/currency_model.dart';
import 'package:simsdey/core/services/paystack_service.dart';
import 'package:simsdey/core/theme/app_colors.dart';
import 'package:simsdey/core/theme/app_theme.dart';
import 'package:simsdey/features/auth/models/user_model.dart';
import 'package:simsdey/features/auth/providers/auth_provider.dart';
import 'package:simsdey/features/esim/models/esim_model.dart';
import 'package:simsdey/features/esim/widgets/paystack_payment_sheet.dart';
import 'package:simsdey/features/wallet/screens/add_funds_screen.dart';
import 'package:simsdey/features/wallet/screens/paystack_checkout_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Make Payment Button & Flow Tests', () {
    testWidgets('AddFundsScreen Make Payment button replaces text with spinner and keeps button color', (tester) async {
      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(
            UserModel(
              id: 'test-user',
              email: 'test@simsdey.com',
              fullName: 'Test User',
              country: 'US',
              isEmailVerified: true,
              accountStatus: AccountStatus.active,
              createdAt: DateTime.now(),
            ),
          ),
        ],
      );

      final router = GoRouter(
        initialLocation: '/wallet/add-funds',
        routes: [
          GoRoute(
            path: '/wallet/add-funds',
            builder: (ctx, state) => const AddFundsScreen(),
          ),
          GoRoute(
            path: '/wallet/paystack-checkout',
            builder: (ctx, state) => const Scaffold(body: Text('Paystack Checkout Screen')),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find Make Payment button
      final buttonFinder = find.widgetWithText(ElevatedButton, 'Make Payment');
      expect(buttonFinder, findsOneWidget);

      final elevatedButton = tester.widget<ElevatedButton>(buttonFinder);
      expect(elevatedButton.style?.backgroundColor?.resolve({}), equals(AppColors.primary));

      // Tap Make Payment
      await tester.tap(buttonFinder);
      await tester.pump();

      // Button text should now be replaced with CircularProgressIndicator
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Make Payment'), findsNothing);

      // Verify button color is still primary (did not turn disabled/grey)
      final loadingButtonFinder = find.byType(ElevatedButton);
      final loadingButton = tester.widget<ElevatedButton>(loadingButtonFinder);
      expect(loadingButton.style?.backgroundColor?.resolve({}), equals(AppColors.primary));

      // Wait for Paystack initialization to complete and router to navigate
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Paystack Checkout Screen'), findsOneWidget);

      container.dispose();
    });

    testWidgets('PaystackPaymentSheet Make Payment button replaces text with spinner without changing color', (tester) async {
      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(
            UserModel(
              id: 'test-user',
              email: 'test@simsdey.com',
              fullName: 'Test User',
              country: 'US',
              isEmailVerified: true,
              accountStatus: AccountStatus.active,
              createdAt: DateTime.now(),
            ),
          ),
        ],
      );

      const plan = ESimProduct(
        id: 'plan-us-10gb',
        name: 'USA High-Speed 10GB',
        countryCode: 'US',
        countryName: 'United States',
        region: 'North America',
        category: ESimCategory.local,
        dataAllowanceMb: 10240,
        validityDays: 30,
        networkCoverage: '5G / LTE',
        supportedNetworks: ['AT&T', 'T-Mobile'],
        price: 25.0,
        providerCost: 15.0,
        provider: 'esim_access',
        instructions: 'Scan QR code in Settings',
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: PaystackPaymentSheet(plan: plan),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find Make Payment button
      final buttonFinder = find.widgetWithText(ElevatedButton, 'Make Payment');
      expect(buttonFinder, findsOneWidget);

      final button = tester.widget<ElevatedButton>(buttonFinder);
      expect(button.style?.backgroundColor?.resolve({}), equals(AppColors.primary));

      // Tap Make Payment
      await tester.tap(buttonFinder);
      await tester.pump();

      // Button text should be replaced with CircularProgressIndicator
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Make Payment'), findsNothing);

      // Button background color remains primary
      final loadingButton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(loadingButton.style?.backgroundColor?.resolve({}), equals(AppColors.primary));

      await tester.pump(const Duration(milliseconds: 650));
      container.dispose();
    });

    testWidgets('PaystackCheckoutScreen constructs and displays fallback safely without crashing', (tester) async {
      final container = ProviderContainer();

      const initResult = PaystackInitializeResult(
        success: true,
        reference: 'pstk_test_12345',
        authorizationUrl: 'https://checkout.paystack.com/sim_pstk_test_12345',
        amountGhs: 77.50,
        amountUsd: 5.0,
      );

      const currency = CurrencyModel(
        code: 'USD',
        name: 'US Dollar',
        symbol: '\$',
        usdRate: 1.0,
        flag: '🇺🇸',
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: const PaystackCheckoutScreen(
              initResult: initResult,
              usdAmount: 5.0,
              localAmount: 5.0,
              currency: currency,
              orderType: 'deposit',
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Paystack Secure Checkout'), findsOneWidget);
      expect(find.text('Paystack Payment Gateway'), findsOneWidget);

      container.dispose();
    });
  });
}
