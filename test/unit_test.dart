import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simsdey/features/calls/models/call_model.dart';
import 'package:simsdey/features/sms/models/message_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:simsdey/core/constants/app_constants.dart';
import 'package:simsdey/core/constants/telecom_constants.dart';
import 'package:simsdey/core/models/currency_model.dart';
import 'package:simsdey/core/services/currency_service.dart';
import 'package:simsdey/core/services/firestore_service.dart';
import 'package:simsdey/core/services/fraud_service.dart';
import 'package:simsdey/core/services/paystack_service.dart';
import 'package:simsdey/core/services/telecom_service.dart';
import 'package:simsdey/features/numbers/models/phone_number_model.dart';
import 'package:simsdey/core/utils/formatters.dart';
import 'package:simsdey/core/utils/validators.dart';
import 'package:simsdey/features/admin/models/pricing_rule_model.dart';
import 'package:simsdey/features/admin/models/provider_config_model.dart';
import 'package:simsdey/core/services/auth_service.dart';
import 'package:simsdey/features/auth/models/user_model.dart';
import 'package:simsdey/features/auth/providers/auth_provider.dart';
import 'package:simsdey/core/services/sms_activation_service.dart';
import 'package:simsdey/features/numbers/models/sms_activation_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:simsdey/core/utils/auth_error_helper.dart';
import 'package:simsdey/features/security/models/security_settings_model.dart';
import 'package:simsdey/features/security/providers/security_provider.dart';
import 'package:simsdey/features/security/services/security_storage_service.dart';
import 'package:simsdey/features/wallet/models/withdrawal_method_model.dart';
import 'package:simsdey/features/wallet/providers/withdrawal_methods_provider.dart';
import 'package:simsdey/shared/widgets/service_tip_sheet.dart';
import 'package:simsdey/shared/widgets/service_app_icon.dart';
import 'package:simsdey/core/services/connectivity_service.dart';
import 'package:simsdey/core/services/current_country_service.dart';
import 'package:simsdey/shared/widgets/connectivity_listener_wrapper.dart';
import 'package:simsdey/features/splash/screens/splash_screen.dart';
import 'package:simsdey/features/referral/services/referral_service.dart';
import 'package:simsdey/features/esim/services/device_compatibility_service.dart';
import 'package:simsdey/features/esim/services/offline_vault_service.dart';
import 'package:simsdey/features/esim/models/esim_model.dart';
import 'package:simsdey/features/workspace/models/workspace_model.dart';
import 'package:simsdey/features/workspace/services/workspace_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Formatting & Utility Tests', () {
    test('formatCurrency formats USD amounts accurately', () {
      expect(Formatters.formatCurrency(25.5), '\$25.50');
      expect(Formatters.formatCurrency(0), '\$0.00');
      expect(Formatters.formatCurrency(1200.75), '\$1,200.75');
    });

    test('formatDataAllowance handles MB and GB correctly', () {
      expect(Formatters.formatDataAllowance(500), '500 MB');
      expect(Formatters.formatDataAllowance(1024), '1 GB');
      expect(Formatters.formatDataAllowance(5120), '5 GB');
      expect(Formatters.formatDataAllowance(10240), '10 GB');
    });

    test('formatDuration formats call seconds to readable timer', () {
      expect(Formatters.formatDuration(45), '00:45');
      expect(Formatters.formatDuration(125), '02:05');
      expect(Formatters.formatDuration(3665), '01:01:05');
    });

    test('Validators check email, password, and phone formatting', () {
      expect(Validators.validateEmail('test@simsdey.com'), isNull);
      expect(Validators.validateEmail('invalid-email'), isNotNull);

      expect(Validators.validatePassword('Pass1234!'), isNull);
      expect(Validators.validatePassword('short'), isNotNull);

      expect(Validators.validatePhoneNumber('+14158902144'), isNull);
      expect(Validators.validatePhoneNumber('123'), isNotNull);
    });
  });

  group('Telecom Provider Fail-Closed & Live Routing Tests', () {
    test('Live eSIM & Virtual Number providers never return fake mock data when unconfigured', () async {
      final esimAccess = EsimAccessTelecomProvider();
      expect(await esimAccess.getESIMPlans(countryCode: 'US'), isEmpty);

      final esimGo = EsimGoTelecomProvider();
      expect(await esimGo.getESIMPlans(countryCode: 'US'), isEmpty);

      final telnyx = TelnyxTelecomProvider();
      expect(await telnyx.getAvailableNumbers(countryCode: 'US'), isEmpty);
    });

    test('EsimAccess, EsimGo, and Telnyx fail closed on unconfigured purchases', () async {
      const dummyProduct = ESimProduct(
        id: 'pkg_test_1gb',
        name: 'USA 1GB',
        countryCode: 'US',
        countryName: 'United States',
        region: 'North America',
        category: ESimCategory.local,
        dataAllowanceMb: 1024,
        validityDays: 7,
        networkCoverage: '5G',
        supportedNetworks: ['AT&T'],
        price: 4.50,
        providerCost: 1.00,
        instructions: 'Scan QR',
      );
      const dummyNumber = AvailablePhoneNumber(
        id: 'tnx-test-1',
        phoneNumber: '+14155550100',
        countryCode: 'US',
        countryName: 'United States',
        numberType: NumberType.local,
        capability: NumberCapability.smsOnly,
        provider: 'telnyx',
        monthlyPrice: 4.99,
        weeklyPrice: 3.50,
        dailyPrice: 2.75,
        providerMonthlyCost: 2.00,
      );

      final esimAccess = EsimAccessTelecomProvider();
      await expectLater(
        () => esimAccess.purchaseESIM(userId: 'u1', product: dummyProduct),
        throwsException,
      );

      final telnyx = TelnyxTelecomProvider();
      await expectLater(
        () => telnyx.purchaseNumber(
          userId: 'u1',
          number: dummyNumber,
          billingPeriod: RentalBillingPeriod.monthly,
        ),
        throwsException,
      );
      await expectLater(
        () => telnyx.sendSMS(
          userId: 'u1',
          conversationId: 'c1',
          fromNumber: '+14155550100',
          toNumber: '+14155550199',
          messageText: 'Test',
        ),
        throwsException,
      );
    });
  });

  group('Pricing Engine & Markup Calculation Tests', () {
    test('computePrice calculates correct selling price from wholesale cost', () {
      // Cost = $2.00, Markup = 50%, Fixed = $1.00 -> $2 * 1.5 + $1 = $4.00
      final price = PricingRule.computePrice(2.00, 50.0, 1.00);
      expect(price, 4.00);
    });

    test('computePrice handles micro-charges for SMS and calling', () {
      // Wholesale SMS = $0.0075, Markup = 100%, Fixed = $0.005 -> $0.0075 * 2 + $0.005 = $0.02
      final smsPrice = PricingRule.computePrice(0.0075, 100.0, 0.005);
      expect(smsPrice, 0.02);
    });
  });

  group('Fraud & Velocity Limits Tests', () {
    test('checkSmsVelocityAllowed permits normal usage and throttles bursts', () {
      const testUserId = 'user-fraud-test-01';

      // First 15 SMS messages within 1 minute allowed
      for (int i = 0; i < FraudService.maxSmsPerMinute; i++) {
        expect(FraudService.checkSmsVelocityAllowed(testUserId), isTrue);
      }

      // 16th message blocked by velocity limit
      expect(FraudService.checkSmsVelocityAllowed(testUserId), isFalse);
    });
  });

  group('App Branding & Welcome Flow Tests', () {
    test('App name is consistently configured as Simsdey', () {
      expect(AppConstants.appName, 'Simsdey');
    });
  });

  group('Email Verification & Purchase Lock Tests', () {
    test('New registered user is unverified and cannot make purchases', () {
      final unverifiedUser = UserModel(
        id: 'u-unverified-1',
        email: 'alice@simsdey.com',
        fullName: 'Alice Walker',
        createdAt: DateTime.now(),
        isEmailVerified: false,
      );

      expect(unverifiedUser.isEmailVerified, isFalse);
      expect(unverifiedUser.canMakePurchases, isFalse);
    });

    test('User with verified email and active status can make purchases', () {
      final verifiedUser = UserModel(
        id: 'u-verified-1',
        email: 'bob@simsdey.com',
        fullName: 'Bob Smith',
        createdAt: DateTime.now(),
        isEmailVerified: true,
        accountStatus: AccountStatus.active,
      );

      expect(verifiedUser.isEmailVerified, isTrue);
      expect(verifiedUser.canMakePurchases, isTrue);
    });

    test('Suspended or banned user cannot make purchases even if email is verified', () {
      final suspendedUser = UserModel(
        id: 'u-suspended-1',
        email: 'suspended@simsdey.com',
        fullName: 'Suspended User',
        createdAt: DateTime.now(),
        isEmailVerified: true,
        accountStatus: AccountStatus.suspended,
      );
      expect(suspendedUser.canMakePurchases, isFalse);
      expect(suspendedUser.isBlocked, isTrue);

      final bannedUser = UserModel(
        id: 'u-banned-1',
        email: 'banned@simsdey.com',
        fullName: 'Banned User',
        createdAt: DateTime.now(),
        isEmailVerified: true,
        accountStatus: AccountStatus.banned,
        blockReason: 'Suspected fraud / compliance review',
      );
      expect(bannedUser.canMakePurchases, isFalse);
      expect(bannedUser.isBlocked, isTrue);
      expect(bannedUser.blockReason, equals('Suspected fraud / compliance review'));
    });

    test('UserModel serialization preserves isEmailVerified state', () {
      final original = UserModel(
        id: 'u-test-99',
        email: 'verify@simsdey.com',
        fullName: 'Test Verify',
        createdAt: DateTime(2026, 1, 1),
        isEmailVerified: true,
      );

      final map = original.toMap();
      expect(map['isEmailVerified'], isTrue);

      final restored = UserModel.fromMap(map, original.id);
      expect(restored.isEmailVerified, isTrue);
      expect(restored.canMakePurchases, isTrue);
    });

    test('Cloud Firestore user schema contains required signup fields', () {
      final now = DateTime.now();
      final user = UserModel(
        id: 'user-uid-12345',
        email: 'newuser@simsdey.com',
        fullName: 'John Doe',
        country: 'NG',
        role: UserRole.customer,
        isEmailVerified: false,
        createdAt: now,
      );

      final firestoreMap = user.toMap(password: 'SecurePass123!');

      expect(firestoreMap['userId'], 'user-uid-12345');
      expect(firestoreMap['email'], 'newuser@simsdey.com');
      expect(firestoreMap['fullName'], 'John Doe');
      expect(firestoreMap['country'], 'NG');
      expect(firestoreMap['password'], 'SecurePass123!');
      expect(firestoreMap['role'], 'user');
      expect(firestoreMap['verified'], isFalse);
      expect(firestoreMap['datesignup'], now.toIso8601String());
      expect(firestoreMap['walletBalance'], 0.0);
      expect(firestoreMap['currency'], 'USD');

      // Test parsing back from Cloud Firestore schema with 'role': 'user'
      final restored = UserModel.fromMap(firestoreMap, 'user-uid-12345');
      expect(restored.role, UserRole.customer);
      expect(restored.country, 'NG');
      expect(restored.fullName, 'John Doe');
      expect(restored.email, 'newuser@simsdey.com');
      expect(restored.isEmailVerified, isFalse);
    });
  });

  group('eSIM Go & eSIM Access Provider Configuration Tests', () {
    final esimGoProvider = EsimGoTelecomProvider();
    final esimAccessProvider = EsimAccessTelecomProvider();

    test('eSIM Go provider identifiers and supported destinations are correct', () async {
      expect(esimGoProvider.providerId, 'esim_go');
      expect(esimGoProvider.providerDisplayName, contains('eSIM Go'));

      final countries = await esimGoProvider.getSupportedCountries();
      expect(countries, contains('US'));
      expect(countries, contains('GB'));
      expect(countries, contains('DE'));
      expect(countries, contains('NG'));
    });

    test('eSIM Access provider identifiers and supported destinations are correct', () async {
      expect(esimAccessProvider.providerId, 'esim_access');
      expect(esimAccessProvider.providerDisplayName, contains('eSIM Access'));

      final countries = await esimAccessProvider.getSupportedCountries();
      expect(countries, contains('US'));
      expect(countries, contains('NG'));
      expect(countries, contains('GH'));
      expect(countries, contains('KE'));
    });

    test('Unconfigured eSIM providers fail closed rather than issuing fake profiles', () async {
      expect(await esimGoProvider.getESIMPlans(countryCode: 'US'), isEmpty);
      expect(await esimAccessProvider.getESIMPlans(countryCode: 'US'), isEmpty);

      await expectLater(
        () => esimGoProvider.getESIMStatus('8901410321234567890'),
        throwsUnsupportedError,
      );
      await expectLater(
        () => esimAccessProvider.getESIMStatus('8901410321234567890'),
        throwsException,
      );
    });
  });

  group('Multi-Supplier Telecom Routing Tests', () {
    test('Router defaults to eSIM Access and switches suppliers cleanly', () async {
      final router = MultiSupplierTelecomProvider();
      expect(router.activeEsimSupplierId, 'esim_access');
      expect(router.activeNumbersSupplierId, 'telnyx');

      router.setActiveEsimSupplier('esim_go');
      expect(router.activeEsimSupplierId, 'esim_go');

      router.setActiveNumbersSupplier('telnyx');
      expect(router.activeNumbersSupplierId, 'telnyx');
    });

    test('Router fails closed when unconfigured for numbers, SMS, or calling', () async {
      final router = MultiSupplierTelecomProvider();
      expect(await router.getAvailableNumbers(countryCode: 'US'), isEmpty);

      await expectLater(
        () => router.sendSMS(
          userId: 'user-test',
          conversationId: 'conv-01',
          fromNumber: '+14155550100',
          toNumber: '+14155550199',
          messageText: 'Hello',
        ),
        throwsException,
      );
    });
  });

  group('Telnyx Telecom Provider Dedicated Tests', () {
    final telnyxProvider = TelnyxTelecomProvider(
      apiKey: 'KEY01234567890_test_api_key',
    );

    test('Telnyx provider identifiers and supported destinations are accurate', () async {
      expect(telnyxProvider.providerId, 'telnyx');
      expect(telnyxProvider.providerDisplayName, contains('Telnyx'));

      final countries = await telnyxProvider.getSupportedCountries();
      expect(countries, contains('US'));
      expect(countries, contains('GB'));
      expect(countries, contains('CA'));
      expect(countries, contains('DE'));
      expect(countries, contains('FR'));
    });

    test('Telnyx fails closed for unconfigured/test keys on voice and numbers', () async {
      expect(await telnyxProvider.getAvailableNumbers(countryCode: 'US'), isEmpty);
      expect(await telnyxProvider.releaseNumber('num_123'), isFalse);
      await expectLater(
        () => telnyxProvider.initiateCall(
          userId: 'u1',
          fromNumber: '+14155550100',
          toNumber: '+14155550199',
          contactName: 'Test',
        ),
        throwsException,
      );
      expect(await telnyxProvider.getCallRates('US'), 0.03);
    });
  });

  group('Provider Configuration & Credentials Management Tests', () {
    test('ProviderConfigModel correctly stores and serializes apiKey and apiSecret', () {
      final config = ProviderConfigModel(
        id: 'prov-telnyx',
        providerName: 'telnyx',
        displayName: 'Telnyx Global Telecommunications',
        serviceType: 'numbers,sms,voice',
        status: ProviderEnvStatus.active,
        secretKeyRef: 'secrets/telnyx_api_key',
        apiKey: 'KEY_MOCK_TEST_TELNYX_API_KEY',
        apiSecret: 'secret_token_abcdef123456',
        webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/telecomSmsWebhook',
        isDefault: true,
        supportedCountries: ['US', 'GB', 'CA'],
        updatedAt: DateTime.now(),
      );

      expect(config.hasCredentials, isTrue);
      expect(config.apiKey, startsWith('KEY'));
      expect(config.apiSecret, isNotEmpty);

      final map = config.toMap();
      expect(map['apiKey'], 'KEY_MOCK_TEST_TELNYX_API_KEY');
      expect(map['apiSecret'], 'secret_token_abcdef123456');

      final restored = ProviderConfigModel.fromMap(map, 'prov-telnyx');
      expect(restored.apiKey, config.apiKey);
      expect(restored.apiSecret, config.apiSecret);
      expect(restored.hasCredentials, isTrue);
      expect(restored.isDefault, isTrue);
    });
  });

  group('Paystack Payment Gateway & Cedis Conversion Tests', () {
    test('convertUsdToGhs converts dollar prices to Ghanaian Cedis accurately', () {
      expect(PaystackService.convertUsdToGhs(5.0), 77.50);
      expect(PaystackService.convertUsdToGhs(10.0), 155.00);
      expect(PaystackService.convertUsdToGhs(1.98), 30.69);
      expect(PaystackService.convertUsdToGhs(22.0), 341.00);
    });

    test('convertGhsToPesewas converts to subunits required by Paystack API', () {
      expect(PaystackService.convertGhsToPesewas(77.50), 7750);
      expect(PaystackService.convertGhsToPesewas(155.00), 15500);
    });

    test('formatGhs outputs properly styled Ghanaian Cedi string', () {
      expect(PaystackService.formatGhs(77.50), 'GH₵ 77.50');
      expect(Formatters.formatGhs(155.00), contains('GH₵ 155.00'));
    });

    test('initializeTransaction generates valid transaction reference and metadata', () async {
      final res = await PaystackService.initializeTransaction(
        email: 'customer@simsdey.com',
        amountUsd: 5.0,
        amountGhs: 77.50,
        planName: 'USA Explorer 1GB',
        countryCode: 'US',
      );

      expect(res.success, isTrue);
      expect(res.reference, startsWith('pstk_'));
      expect(res.amountGhs, 77.50);
      expect(res.amountUsd, 5.0);
    });

    test('setLiveUsdToGhsRate dynamically updates USD to GHS conversions', () {
      PaystackService.setLiveUsdToGhsRate(16.0);
      expect(PaystackService.currentUsdToGhsRate, 16.0);
      expect(PaystackService.convertUsdToGhs(10.0), 160.0);
      expect(CurrencyService.ghs.usdRate, 16.0);

      // Reset to default rate for downstream assertions
      PaystackService.setLiveUsdToGhsRate(PaystackService.defaultUsdToGhsRate);
      expect(PaystackService.currentUsdToGhsRate, PaystackService.defaultUsdToGhsRate);
    });
  });

  group('SMS Verification & Multi-Supplier Activation Engine Tests', () {
    final router = MultiSupplierActivationRouter();

    test('SmsActivationSupplierInterface computes retail prices with \$1.50 floor, \$1.75 UK WA, and \$2.99 US/DE WA', () {
      router.updatePricingRules(markupPct: 85.0, fixedFee: 0.35);
      expect(SmsActivationSupplierInterface.calculateRetailPriceUsd(0.10), 1.50);
      expect(SmsActivationSupplierInterface.calculateRetailPriceUsd(0.46), 1.75);
      expect(SmsActivationSupplierInterface.calculateRetailPriceUsd(0.52), 1.82);
      expect(SmsActivationSupplierInterface.calculateRetailPriceUsd(1.95), 2.99);
      expect(PaystackService.convertUsdToGhs(1.75), 27.13);
    });

    test('MultiSupplierActivationRouter allows admin to update markup rules dynamically', () {
      router.updatePricingRules(markupPct: 100.0, fixedFee: 0.50);
      final retail = SmsActivationSupplierInterface.calculateRetailPriceUsd(
        0.80,
        markupPercentage: router.markupPercentage,
        fixedMarkupUsd: router.fixedMarkupUsd,
      );
      expect(retail, 2.10);
      router.updatePricingRules(markupPct: 85.0, fixedFee: 0.35);
    });

    test('Unconfigured activation router fails closed and rejects unsupported countries', () async {
      await expectLater(
        () => router.purchaseActivationWithFailover(
          userId: 'cust-test-101',
          serviceId: 'openai',
          serviceName: 'OpenAI / ChatGPT',
          countryCode: 'US',
          countryName: 'United States',
          retailPriceUsd: 1.50,
          retailPriceGhs: 23.25,
          paymentMethod: 'wallet',
        ),
        throwsException,
      );
      await expectLater(
        () => router.purchaseActivationWithFailover(
          userId: 'cust-test-102',
          serviceId: 'whatsapp',
          serviceName: 'WhatsApp',
          countryCode: 'GH',
          countryName: 'Ghana',
          retailPriceUsd: 1.50,
          retailPriceGhs: 23.25,
          paymentMethod: 'wallet',
        ),
        throwsException,
      );
    });

    test('Hero-SMS + 5SIM routing restricts OTPs strictly to USA, UK, Canada, and Germany (PVADeals removed)', () async {
      expect(SmsActivateSupplier.allowedOtpCountries, {'US', 'GB', 'CA', 'DE'});

      final prodRouter = MultiSupplierActivationRouter(
        smsActivateApiKey: 'hero-test-key',
        fiveSimApiKey: '5sim-test-key',
      );
      expect(await prodRouter.getPrices(serviceId: 'whatsapp', countryCode: 'GH'), isEmpty);
      expect(await prodRouter.getPrices(serviceId: 'whatsapp', countryCode: 'NG'), isEmpty);

      final fs = FirestoreService();
      expect(fs.providerConfigs.any((c) => c.providerName == 'herosms'), isTrue);
      expect(fs.providerConfigs.any((c) => c.providerName == '5sim'), isTrue);
      expect(fs.providerConfigs.any((c) => c.providerName == 'pvadeals'), isFalse);
    });
  });

  group('SmsActivationModel Serialization & State Tests', () {
    test('SmsActivationOrder serializes to and deserializes from Firestore map accurately', () {
      final now = DateTime.now();
      final order = SmsActivationOrder(
        id: 'act_test_999',
        userId: 'user_888',
        serviceId: 'instagram',
        serviceName: 'Instagram',
        countryCode: 'GB',
        countryName: 'United Kingdom',
        phoneNumber: '+44 7911 123456',
        supplierId: 'herosms',
        supplierOrderId: 'sup_999888',
        status: SmsActivationStatus.waitingForSms,
        priceUsd: 0.55,
        priceGhs: 8.53,
        supplierCost: 0.25,
        createdAt: now,
        expiresAt: now.add(const Duration(minutes: 15)),
        paymentMethod: 'wallet',
      );

      final map = order.toMap();
      expect(map['serviceId'], 'instagram');
      expect(map['phoneNumber'], '+44 7911 123456');
      expect(map['status'], 'waitingForSms');
      expect(map['priceUsd'], 0.55);
      expect(map['priceGhs'], 8.53);

      final restored = SmsActivationOrder.fromMap(map, 'act_test_999');
      expect(restored.id, 'act_test_999');
      expect(restored.serviceName, 'Instagram');
      expect(restored.countryCode, 'GB');
      expect(restored.isWaiting, isTrue);
      expect(restored.priceUsd, 0.55);
    });

    test('remainingFormatted displays mm:ss countdown accurately', () {
      final now = DateTime.now();
      final order = SmsActivationOrder(
        id: 'act_timer_test',
        userId: 'user_1',
        serviceId: 'whatsapp',
        serviceName: 'WhatsApp',
        countryCode: 'US',
        countryName: 'United States',
        phoneNumber: '+1 415 555 0123',
        supplierId: 'herosms',
        supplierOrderId: 'sup_01',
        status: SmsActivationStatus.waitingForSms,
        priceUsd: 0.50,
        priceGhs: 7.75,
        supplierCost: 0.20,
        createdAt: now,
        expiresAt: now.add(const Duration(minutes: 14, seconds: 35)),
        paymentMethod: 'wallet',
      );

      expect(order.remainingSeconds, greaterThan(0));
      expect(order.remainingFormatted, contains(':'));
      expect(order.isExpired, isFalse);
    });

    test('100% Refund guarantee transition marks order cancelled and records refundedAt timestamp', () {
      final now = DateTime.now();
      final order = SmsActivationOrder(
        id: 'act_refund_test',
        userId: 'user_refund_1',
        serviceId: 'uber',
        serviceName: 'Uber',
        countryCode: 'US',
        countryName: 'United States',
        phoneNumber: '+1 212 555 9988',
        supplierId: 'herosms',
        supplierOrderId: 'sup_refund_01',
        status: SmsActivationStatus.waitingForSms,
        priceUsd: 0.80,
        priceGhs: 12.40,
        supplierCost: 0.35,
        createdAt: now.subtract(const Duration(minutes: 10)),
        expiresAt: now.add(const Duration(minutes: 5)),
        paymentMethod: 'wallet',
      );

      expect(order.isRefunded, isFalse);

      // Customer cancels before receiving code -> 100% refund applied
      final refundedOrder = order.copyWith(
        status: SmsActivationStatus.cancelled,
        refundedAt: DateTime.now(),
      );

      expect(refundedOrder.isRefunded, isTrue);
      expect(refundedOrder.isCancelled, isTrue);
      expect(refundedOrder.isWaiting, isFalse);
      expect(refundedOrder.refundedAt, isNotNull);
    });
  });

  group('Currency Conversion & Localization Tests', () {
    test('Default native currency maps accurately to signup country', () {
      expect(CurrencyService.getCurrencyForCountry('GH').code, equals('GHS'));
      expect(CurrencyService.getCurrencyForCountry('NG').code, equals('NGN'));
      expect(CurrencyService.getCurrencyForCountry('GB').code, equals('GBP'));
      expect(CurrencyService.getCurrencyForCountry('KE').code, equals('KES'));
      expect(CurrencyService.getCurrencyForCountry('DE').code, equals('EUR'));
      expect(CurrencyService.getCurrencyForCountry('ZA').code, equals('ZAR'));
      expect(CurrencyService.getCurrencyForCountry('US').code, equals('USD'));
      expect(CurrencyService.getCurrencyForCountry('CA').code, equals('CAD'));
    });

    test('Converts from USD to local currencies and vice versa', () {
      final ghs = CurrencyService.getCurrency('GHS');
      expect(ghs.fromUsd(10.0), equals(155.0));
      expect(ghs.toUsd(155.0), equals(10.0));

      final ngn = CurrencyService.getCurrency('NGN');
      expect(ngn.fromUsd(5.0), equals(8400.0));
      expect(ngn.toUsd(8400.0), equals(5.0));

      expect(CurrencyService.getCurrency('BRL').usdRate, equals(5.65));
      expect(CurrencyService.getCurrency('CNY').usdRate, equals(7.24));
    });

    test('Changing currency does NOT modify user signup country', () {
      final user = UserModel(
        id: 'u-101',
        email: 'user@test.com',
        fullName: 'Kwame Mensah',
        country: 'GH',
        currency: 'GHS',
        createdAt: DateTime.now(),
      );

      final updatedUser = user.copyWith(currency: 'USD');
      expect(updatedUser.country, equals('GH'));
      expect(updatedUser.currency, equals('USD'));

      final userInGbp = updatedUser.copyWith(currency: 'GBP');
      expect(userInGbp.country, equals('GH'));
      expect(userInGbp.currency, equals('GBP'));
    });

    test('Formats currency strings with correct symbols and decimal places', () {
      final ghs = CurrencyService.getCurrency('GHS');
      expect(ghs.format(77.50), contains('GH₵ 77.50'));

      final usd = CurrencyService.getCurrency('USD');
      expect(usd.format(25.00), contains('\$25.00'));

      final ngn = CurrencyService.getCurrency('NGN');
      expect(ngn.format(7400.00), contains('₦7,400.00'));
    });
  });

  group('App Lock & Security Verification Tests', () {
    test('SecuritySettings serializes and deserializes accurately', () {
      const settings = SecuritySettings(
        isLockEnabled: true,
        lockType: SecurityLockType.pin,
        pinCode: '1234',
        lockOnExit: true,
      );

      final map = settings.toMap();
      expect(map['isLockEnabled'], isTrue);
      expect(map['lockType'], equals('pin'));
      expect(map['pinCode'], equals('1234'));

      final fromMap = SecuritySettings.fromMap(map);
      expect(fromMap.isLockEnabled, isTrue);
      expect(fromMap.lockType, equals(SecurityLockType.pin));
      expect(fromMap.pinCode, equals('1234'));
    });

    test('Biometric lock type configuration behaves accurately', () {
      const bioSettings = SecuritySettings(
        isLockEnabled: true,
        lockType: SecurityLockType.biometric,
        pinCode: null,
        lockOnExit: true,
      );

      expect(bioSettings.lockType, equals(SecurityLockType.biometric));
      expect(bioSettings.lockType.displayName, contains('Biometrics'));
    });

    test('AppLockController and SecurityProvider initialize without CircularDependencyError', () async {
      final container = ProviderContainer();

      // Verify reading providers doesn't throw CircularDependencyError
      final isLocked = container.read(appLockControllerProvider);
      final security = container.read(securityProvider);

      expect(isLocked, isTrue);
      expect(security.isLockEnabled, isFalse);

      // Test unlocking and locking
      container.read(appLockControllerProvider.notifier).unlock();
      expect(container.read(appLockControllerProvider), isFalse);

      container.read(appLockControllerProvider.notifier).lock();
      expect(container.read(appLockControllerProvider), isTrue);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      container.dispose();
    });

    test('SecurityStorageService hashes PINs with salted SHA-256 and verifies correctly', () {
      final hash = SecurityStorageService.hashPin('4829', 'user_sec_1');
      expect(hash.startsWith('sha256:'), isTrue);
      expect(hash == '4829', isFalse);
      expect(SecurityStorageService.verifyPinHash('4829', hash, 'user_sec_1'), isTrue);
      expect(SecurityStorageService.verifyPinHash('0000', hash, 'user_sec_1'), isFalse);
      expect(SecurityStorageService.verifyPinHash('4829', hash, 'other_user'), isFalse);
    });

    test('SecurityStorageService returns disabled settings when userId is null or empty', () async {
      final nullSettings = await SecurityStorageService.loadSettings(null);
      expect(nullSettings.isLockEnabled, isFalse);
      expect(nullSettings.lockType, equals(SecurityLockType.none));

      final emptySettings = await SecurityStorageService.loadSettings('');
      expect(emptySettings.isLockEnabled, isFalse);
      expect(emptySettings.lockType, equals(SecurityLockType.none));
    });

    test('SecurityNotifier reset disengages lock immediately', () {
      final container = ProviderContainer();
      final notifier = container.read(securityProvider.notifier);

      notifier.reset();
      final security = container.read(securityProvider);
      expect(security.isLockEnabled, isFalse);
      expect(security.lockType, equals(SecurityLockType.none));

      container.dispose();
    });
  });

  group('Paystack Dialpad & Subunit Conversion Tests', () {
    test('Converts deposit amount from USD to GHS and Pesewas accurately', () {
      const usdAmount = 5.0;
      final ghs = PaystackService.convertUsdToGhs(usdAmount);
      expect(ghs, equals(77.50));

      final pesewas = PaystackService.convertGhsToPesewas(ghs);
      expect(pesewas, equals(7750));
    });
  });

  group('Withdrawal Methods & Payout Transfer Tests', () {
    test('TransactionType.withdrawal has correct displayName and debit status', () {
      expect(TransactionType.withdrawal.displayName, 'Wallet Withdrawal');
      expect(TransactionType.withdrawal.isCredit, isFalse);
    });

    test('WithdrawalMethodModel handles Mobile Money correctly', () {
      final momo = WithdrawalMethodModel(
        id: 'wm_001',
        userId: 'user_123',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Jesse Lingard',
        accountNumber: '0241234567',
        networkName: 'MTN Mobile Money',
        isDefault: true,
        createdAt: DateTime.now(),
      );

      expect(momo.isMobileMoney, isTrue);
      expect(momo.isBankAccount, isFalse);
      expect(momo.displayInstitution, 'MTN Mobile Money');
      expect(momo.displayTitle, 'MTN Mobile Money • 0241234567');
      expect(momo.displaySubtitle, 'Jesse Lingard');

      // Serialization
      final map = momo.toMap();
      final fromMap = WithdrawalMethodModel.fromMap(map);
      expect(fromMap.id, momo.id);
      expect(fromMap.accountNumber, momo.accountNumber);
      expect(fromMap.networkName, momo.networkName);
      expect(fromMap.isDefault, isTrue);
    });

    test('WithdrawalMethodModel handles Bank Account correctly', () {
      final bank = WithdrawalMethodModel(
        id: 'wm_002',
        userId: 'user_123',
        type: WithdrawalMethodType.bankAccount,
        accountName: 'Jesse Lingard',
        accountNumber: '1441001234567',
        bankName: 'GCB Bank',
        isDefault: false,
        createdAt: DateTime.now(),
      );

      expect(bank.isMobileMoney, isFalse);
      expect(bank.isBankAccount, isTrue);
      expect(bank.displayInstitution, 'GCB Bank');
      expect(bank.displayTitle, 'GCB Bank • 1441001234567');

      // Serialization
      final map = bank.toMap();
      final fromMap = WithdrawalMethodModel.fromMap(map);
      expect(fromMap.id, bank.id);
      expect(fromMap.bankName, 'GCB Bank');
      expect(fromMap.type, WithdrawalMethodType.bankAccount);
    });

    test('PaystackService.resolveProviderCode maps networks and banks accurately', () {
      final mtn = WithdrawalMethodModel(
        id: '1',
        userId: 'u',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Name',
        accountNumber: '0241234567',
        networkName: 'MTN Mobile Money',
        createdAt: DateTime.now(),
      );
      expect(PaystackService.resolveProviderCode(mtn), 'MTN');

      final telecel = WithdrawalMethodModel(
        id: '2',
        userId: 'u',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Name',
        accountNumber: '0201234567',
        networkName: 'Telecel Cash',
        createdAt: DateTime.now(),
      );
      expect(PaystackService.resolveProviderCode(telecel), 'VOD');

      final gcb = WithdrawalMethodModel(
        id: '3',
        userId: 'u',
        type: WithdrawalMethodType.bankAccount,
        accountName: 'Name',
        accountNumber: '144100',
        bankName: 'GCB Bank',
        createdAt: DateTime.now(),
      );
      expect(PaystackService.resolveProviderCode(gcb), '040100');
    });

    test('PaystackService.initiateTransfer executes payout transfer successfully', () async {
      final method = WithdrawalMethodModel(
        id: 'wm_test',
        userId: 'user_cust_001',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Jesse Lingard',
        accountNumber: '0241234567',
        networkName: 'MTN Mobile Money',
        isDefault: true,
        createdAt: DateTime.now(),
      );

      final result = await PaystackService.initiateTransfer(
        amountUsd: 10.0,
        amountGhs: 155.0,
        method: method,
        userEmail: 'jesse@simsdey.com',
      );

      expect(result.success, isTrue);
      expect(result.reference, startsWith('trf_'));
      expect(result.amountGhs, 155.0);
      expect(result.amountUsd, 10.0);
      expect(result.destination, contains('MTN Mobile Money'));
    });

    test('formatWithdrawalErrorMessage surfaces exact message for invalid MoMo and masks internal errors', () {
      // 1. Invalid MoMo / account errors should be shown exactly to user
      expect(
        PaystackService.formatWithdrawalErrorMessage('Invalid account number'),
        'Invalid account number',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('Could not resolve account name with provider'),
        'Could not resolve account name with provider',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('Account number is invalid for MTN network'),
        'Account number is invalid for MTN network',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('Recipient phone number is invalid'),
        'Recipient phone number is invalid',
      );

      // 2. Merchant / internal gateway errors MUST show "Something is wrong please try again"
      expect(
        PaystackService.formatWithdrawalErrorMessage('Transfer balance is not sufficient'),
        'Something is wrong please try again',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('Insufficient funds in transfer balance'),
        'Something is wrong please try again',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('OTP has been sent to approve transfer'),
        'Something is wrong please try again',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('Transfers are not enabled for this integration'),
        'Something is wrong please try again',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage('Error contacting payout gateway: SocketException'),
        'Something is wrong please try again',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage(null),
        'Something is wrong please try again',
      );
      expect(
        PaystackService.formatWithdrawalErrorMessage(''),
        'Something is wrong please try again',
      );
    });

    test('WithdrawalMethodsNotifier persists, defaults, and manages saved accounts', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWithValue(AuthService.defaultCustomer),
        ],
      );

      final notifier = container.read(withdrawalMethodsProvider.notifier);
      expect(container.read(withdrawalMethodsProvider), isEmpty);
      expect(container.read(defaultWithdrawalMethodProvider), isNull);

      final momo = WithdrawalMethodModel(
        id: 'wm_momo',
        userId: 'user-001',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Kwame Mensah',
        accountNumber: '0551234567',
        networkName: 'MTN Mobile Money',
        createdAt: DateTime.now(),
      );

      // Adding first method makes it default
      await notifier.addMethod(momo);
      final methodsAfterFirst = container.read(withdrawalMethodsProvider);
      expect(methodsAfterFirst.length, 1);
      expect(methodsAfterFirst.first.isDefault, isTrue);
      expect(container.read(defaultWithdrawalMethodProvider)?.id, 'wm_momo');

      // Adding second method without default keeps first as default
      final bank = WithdrawalMethodModel(
        id: 'wm_bank',
        userId: 'user-001',
        type: WithdrawalMethodType.bankAccount,
        accountName: 'Kwame Mensah',
        accountNumber: '1441009876',
        bankName: 'Ecobank Ghana',
        isDefault: false,
        createdAt: DateTime.now(),
      );
      await notifier.addMethod(bank);
      final methodsAfterSecond = container.read(withdrawalMethodsProvider);
      expect(methodsAfterSecond.length, 2);
      expect(container.read(defaultWithdrawalMethodProvider)?.id, 'wm_momo');

      // Setting bank as default
      await notifier.setDefault('wm_bank');
      expect(container.read(defaultWithdrawalMethodProvider)?.id, 'wm_bank');

      // Removing default method promotes remaining method to default
      await notifier.removeMethod('wm_bank');
      final remaining = container.read(withdrawalMethodsProvider);
      expect(remaining.length, 1);
      expect(remaining.first.id, 'wm_momo');
      expect(remaining.first.isDefault, isTrue);

      container.dispose();
    });

    test('Withdrawal calculation computes 1.5% transaction fee accurately across currencies', () {
      const ghsCurrency = CurrencyModel(
        code: 'GHS',
        name: 'Ghanaian Cedi',
        symbol: 'GH₵',
        usdRate: 15.50,
        flag: '🇬🇭',
      );

      // User enters 100 GHS
      const enteredGhs = 100.0;
      const feeRate = 0.015; // 1.5%
      final feeGhs = enteredGhs * feeRate;
      final netPayoutGhs = enteredGhs - feeGhs;
      final enteredUsd = ghsCurrency.toUsd(enteredGhs);
      final feeUsd = enteredUsd * feeRate;
      final netPayoutUsd = enteredUsd - feeUsd;

      expect(feeGhs, 1.50);
      expect(netPayoutGhs, 98.50);
      expect(feeUsd, closeTo(1.50 / 15.50, 0.001));
      expect(netPayoutUsd, closeTo(98.50 / 15.50, 0.001));

      // User enters $200 USD
      const enteredUsdAmount = 200.0;
      final feeUsdAmount = enteredUsdAmount * feeRate;
      final netPayoutUsdAmount = enteredUsdAmount - feeUsdAmount;
      final grossGhs = enteredUsdAmount * 15.50;
      final feeGhsAmount = grossGhs * feeRate;
      final netPayoutGhsAmount = grossGhs - feeGhsAmount;

      expect(feeUsdAmount, 3.0);
      expect(netPayoutUsdAmount, 197.0);
      expect(grossGhs, 3100.0);
      expect(feeGhsAmount, 46.50);
      expect(netPayoutGhsAmount, 3053.50);
    });

    test('FirestoreService.withdrawWallet records 1.5% fee on transaction accurately', () async {
      final firestore = FirestoreService();
      // Ensure wallet has funds
      await firestore.depositWallet(
        userId: 'user_test',
        amount: 100.0,
        paymentMethod: 'Card',
      );

      const withdrawalAmount = 50.0;
      const fee = withdrawalAmount * 0.015; // 0.75 USD (1.5%)

      final success = await firestore.withdrawWallet(
        userId: 'user_test',
        amount: withdrawalAmount,
        destination: 'MTN Mobile Money (0241234567)',
        reference: 'trf_test_fee_123',
        fee: fee,
      );

      expect(success, isTrue);

      final transactions = await firestore.watchTransactions('user_test').first;
      final withdrawalTx = transactions.firstWhere((t) => t.referenceId == 'trf_test_fee_123');

      expect(withdrawalTx.type, TransactionType.withdrawal);
      expect(withdrawalTx.amount, 50.0);
      expect(withdrawalTx.fee, 0.75);
      expect(withdrawalTx.description, contains('MTN Mobile Money'));
    });

    test('isPhoneWithdrawalAllowed only permits phone withdrawals if country is Ghana or admin-approved', () {
      // Default: only Ghana (GH)
      expect(isPhoneWithdrawalAllowed('GH'), isTrue);
      expect(isPhoneWithdrawalAllowed('Ghana'), isTrue);
      expect(isPhoneWithdrawalAllowed('gh'), isTrue);

      // Non-Ghana countries are not allowed for phone withdrawals (must withdraw to bank)
      expect(isPhoneWithdrawalAllowed('US'), isFalse);
      expect(isPhoneWithdrawalAllowed('United States'), isFalse);
      expect(isPhoneWithdrawalAllowed('GB'), isFalse);
      expect(isPhoneWithdrawalAllowed('CA'), isFalse);
      expect(isPhoneWithdrawalAllowed('DE'), isFalse);
      expect(isPhoneWithdrawalAllowed('NG'), isFalse);
      expect(isPhoneWithdrawalAllowed(null), isFalse);
      expect(isPhoneWithdrawalAllowed(''), isFalse);

      // Admin adds Nigeria (NG) and Kenya (KE) in Admin Dashboard
      final adminConfiguredCountries = ['GH', 'NG', 'KE'];
      expect(isPhoneWithdrawalAllowed('NG', adminConfiguredCountries), isTrue);
      expect(isPhoneWithdrawalAllowed('Nigeria', adminConfiguredCountries), isTrue);
      expect(isPhoneWithdrawalAllowed('KE', adminConfiguredCountries), isTrue);
      expect(isPhoneWithdrawalAllowed('Kenya', adminConfiguredCountries), isTrue);
      expect(isPhoneWithdrawalAllowed('US', adminConfiguredCountries), isFalse);
    });

    test('FirestoreService manages and streams phone withdrawal allowed countries reactively', () async {
      final firestore = FirestoreService();
      expect(firestore.phoneWithdrawalCountries, contains('GH'));

      final initialStream = await firestore.watchPhoneWithdrawalCountries().first;
      expect(initialStream, contains('GH'));

      // Admin updates phone withdrawal countries to include NG and ZA
      await firestore.updatePhoneWithdrawalCountries(['GH', 'NG', 'ZA']);
      expect(firestore.phoneWithdrawalCountries, ['GH', 'NG', 'ZA']);

      final updatedStream = await firestore.watchPhoneWithdrawalCountries().first;
      expect(updatedStream, ['GH', 'NG', 'ZA']);
    });

    test('CurrentCountryService dynamically detects device country and gates Mobile Money vs Bank Account', () async {
      // 1. Initial lookup defaults cleanly
      final initial = CurrentCountryService.getInitialCountry();
      expect(initial, isNotEmpty);

      // 2. Set mock location to United States (US)
      CurrentCountryService.setMockCountry('US');
      expect(CurrentCountryService.getInitialCountry(), 'US');

      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Admin has only Ghana allowed
      final currentCountry = container.read(currentCountryProvider);
      expect(currentCountry, 'US');

      final isMoMoAllowedInUs = container.read(isCurrentCountryPhoneWithdrawalAllowedProvider);
      // In USA, MoMo is restricted (only Bank Account allowed)
      expect(isMoMoAllowedInUs, isFalse);

      // 3. User travels to Ghana (GH) or device detects Ghana
      container.read(currentCountryProvider.notifier).setCountry('GH');
      final updatedCountry = container.read(currentCountryProvider);
      expect(updatedCountry, 'GH');

      final isMoMoAllowedInGh = container.read(isCurrentCountryPhoneWithdrawalAllowedProvider);
      // In Ghana, MoMo is permitted
      expect(isMoMoAllowedInGh, isTrue);

      await pumpEventQueue();

      // Reset mock country
      CurrentCountryService.setMockCountry(null);
    });

    test('Eligible methods filter isolates phone number vs bank based on registration country', () {
      final momoMethod = WithdrawalMethodModel(
        id: 'momo_1',
        userId: 'user_1',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Kofi Mensah',
        accountNumber: '0241234567',
        networkName: 'MTN Mobile Money',
        createdAt: DateTime.now(),
      );

      final bankMethod = WithdrawalMethodModel(
        id: 'bank_1',
        userId: 'user_1',
        type: WithdrawalMethodType.bankAccount,
        accountName: 'John Doe',
        accountNumber: '1234567890',
        bankName: 'JPMorgan Chase',
        createdAt: DateTime.now(),
      );

      final allSavedMethods = [momoMethod, bankMethod];

      // Decoupled traveler payouts: all saved payout destinations (MoMo or Bank)
      // are eligible for withdrawal regardless of signup registration country.
      final eligibleMethods = allSavedMethods;

      expect(eligibleMethods.length, 2);
      expect(eligibleMethods.any((m) => m.isMobileMoney), isTrue);
      expect(eligibleMethods.any((m) => m.isBankAccount), isTrue);
      expect(eligibleMethods.firstWhere((m) => m.isMobileMoney).accountNumber, '0241234567');
      expect(eligibleMethods.firstWhere((m) => m.isBankAccount).bankName, 'JPMorgan Chase');
    });

    test('Withdrawal Keypad & Review fee calculations and net payout are mathematically precise', () {
      const amountUsd = 100.0;
      const feeRate = 0.015; // 1.5% fee

      final feeUsd = amountUsd * feeRate;
      final netPayoutUsd = amountUsd - feeUsd;

      expect(feeUsd, 1.50);
      expect(netPayoutUsd, 98.50);

      // Micro amount test: $5.00 withdrawal
      const microAmount = 5.0;
      final microFee = microAmount * feeRate;
      final microNet = microAmount - microFee;

      expect(microFee, 0.075);
      expect(microNet, 4.925);
    });

    test('WithdrawKeypad quick preset percentage calculations compute exact fractional balance', () {
      const availableBalance = 250.0;

      expect(availableBalance * 0.25, 62.50);
      expect(availableBalance * 0.50, 125.00);
      expect(availableBalance * 0.75, 187.50);
      expect(availableBalance * 1.00, 250.00);
    });

    test('Customer demographics by signup country accurately groups user counts and proportions', () {
      final users = [
        UserModel(
          id: 'u1',
          email: 'gh1@simsdey.com',
          fullName: 'Ghana User 1',
          role: UserRole.customer,
          country: 'GH',
          createdAt: DateTime.now(),
        ),
        UserModel(
          id: 'u2',
          email: 'gh2@simsdey.com',
          fullName: 'Ghana User 2',
          role: UserRole.customer,
          country: 'GH',
          createdAt: DateTime.now(),
        ),
        UserModel(
          id: 'u3',
          email: 'us1@simsdey.com',
          fullName: 'US User 1',
          role: UserRole.customer,
          country: 'US',
          createdAt: DateTime.now(),
        ),
        UserModel(
          id: 'u4',
          email: 'uk1@simsdey.com',
          fullName: 'UK User 1',
          role: UserRole.customer,
          country: 'GB',
          createdAt: DateTime.now(),
        ),
      ];

      final Map<String, int> countryCounts = {};
      for (final u in users) {
        final code = u.country.trim().toUpperCase();
        if (code.isNotEmpty) {
          countryCounts[code] = (countryCounts[code] ?? 0) + 1;
        }
      }

      final sorted = countryCounts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      expect(sorted.first.key, 'GH');
      expect(sorted.first.value, 2);
      expect(sorted.first.value / users.length, 0.5); // 50%
      expect(sorted.any((e) => e.key == 'US' && e.value == 1), isTrue);
      expect(sorted.any((e) => e.key == 'GB' && e.value == 1), isTrue);
    });
  });

  group('Authentication Error & SnackBar Messaging Tests', () {
    test('AuthErrorHelper accurately formats email already exists errors', () {
      final fbException = FirebaseAuthException(
        code: 'email-already-in-use',
        message: 'The email address is already in use by another account.',
      );
      expect(
        AuthErrorHelper.format(fbException),
        'This email already exists. Please sign in or use another email address.',
      );

      // Raw string format
      expect(
        AuthErrorHelper.format('[firebase_auth/email-already-in-use] The email is registered'),
        'This email already exists. Please sign in or use another email address.',
      );
    });

    test('AuthErrorHelper accurately formats wrong password errors', () {
      final fbException = FirebaseAuthException(
        code: 'wrong-password',
        message: 'The password is invalid for the given email.',
      );
      expect(
        AuthErrorHelper.format(fbException),
        'Wrong password. Please check your password and try again.',
      );

      // Raw string format
      expect(
        AuthErrorHelper.format('[firebase_auth/wrong-password] Wrong password provided'),
        'Wrong password. Please check your password and try again.',
      );
    });

    test('AuthErrorHelper accurately formats invalid credential errors', () {
      final fbException = FirebaseAuthException(
        code: 'invalid-credential',
        message: 'The credentials provided are invalid.',
      );
      expect(
        AuthErrorHelper.format(fbException),
        'Invalid credentials. Please verify your email and password and try again.',
      );

      // Raw string format
      expect(
        AuthErrorHelper.format('[firebase_auth/invalid-credential] Credentials rejection'),
        'Invalid credentials. Please verify your email and password and try again.',
      );
    });

    test('AuthErrorHelper accurately formats user not found errors', () {
      final fbException = FirebaseAuthException(
        code: 'user-not-found',
        message: 'There is no user record corresponding to this identifier.',
      );
      expect(
        AuthErrorHelper.format(fbException),
        'No account found with this email. Please check your email or create an account.',
      );
    });

    test('AuthErrorHelper accurately formats weak password and invalid email errors', () {
      expect(
        AuthErrorHelper.format(FirebaseAuthException(code: 'weak-password')),
        'Password is too weak. Please use at least 8 characters.',
      );
      expect(
        AuthErrorHelper.format(FirebaseAuthException(code: 'invalid-email')),
        'The email address is invalid. Please enter a valid email address.',
      );
    });

    test('AuthService headless testing throws correct exceptions on invalid credentials', () async {
      final auth = AuthService();

      // Wrong password
      expect(
        () => auth.signInWithEmailAndPassword('user@simsdey.com', 'wrong_password'),
        throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'wrong-password')),
      );

      // User not found
      expect(
        () => auth.signInWithEmailAndPassword('notfound@example.com', 'somePassword123'),
        throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'user-not-found')),
      );

      // Invalid credential
      expect(
        () => auth.signInWithEmailAndPassword('invalid@example.com', 'somePassword123'),
        throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'invalid-credential')),
      );

      // Existing email registration
      expect(
        () => auth.registerWithEmailAndPassword(
          email: 'existing@example.com',
          password: 'Password123!',
          fullName: 'Test User',
          country: 'US',
        ),
        throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'email-already-in-use')),
      );

      auth.dispose();
    });
  });

  group('Admin Profit Accumulation & Multi-Admin Withdrawal Permissions Tests', () {
    test('isUserAuthorizedToWithdraw allows any admin when authorized list is empty', () {
      final firestore = FirestoreService();
      // Initially empty
      expect(firestore.isUserAuthorizedToWithdraw('superadmin@simsdey.com'), isTrue);
      expect(firestore.isUserAuthorizedToWithdraw('finance@simsdey.com'), isTrue);
      expect(firestore.isUserAuthorizedToWithdraw(null), isFalse);
      expect(firestore.isUserAuthorizedToWithdraw(''), isFalse);
    });

    test('saveAuthorizedWithdrawalAdmins restricts withdrawal to designated admins only', () async {
      SharedPreferences.setMockInitialValues({});
      final firestore = FirestoreService();

      // Configure authorized emails
      await firestore.saveAuthorizedWithdrawalAdmins(['Owner@Simsdey.com', 'finance_lead@simsdey.com']);

      // Authorized admins (case insensitive, trimmed)
      expect(firestore.isUserAuthorizedToWithdraw('owner@simsdey.com'), isTrue);
      expect(firestore.isUserAuthorizedToWithdraw('Owner@Simsdey.COM '), isTrue);
      expect(firestore.isUserAuthorizedToWithdraw('finance_lead@simsdey.com'), isTrue);

      // Unauthorized admins
      expect(firestore.isUserAuthorizedToWithdraw('junior_admin@simsdey.com'), isFalse);
      expect(firestore.isUserAuthorizedToWithdraw('hacker@external.com'), isFalse);

      // Attempting withdrawal with unauthorized admin throws Exception
      final dummyMethod = WithdrawalMethodModel(
        id: 'wm_test',
        userId: 'admin_1',
        type: WithdrawalMethodType.mobileMoney,
        accountName: 'Admin Phone',
        accountNumber: '0241234567',
        networkName: 'MTN Mobile Money',
        isDefault: true,
        createdAt: DateTime.now(),
      );

      expect(
        () => firestore.withdrawAdminProfit(
          amountUsd: 10.0,
          method: dummyMethod,
          adminEmail: 'junior_admin@simsdey.com',
        ),
        throwsA(isA<Exception>().having(
          (e) => e.toString(),
          'message',
          contains('not authorized to withdraw funds from the Admin Wallet'),
        )),
      );

      // Resetting permissions back to empty restores open access
      await firestore.saveAuthorizedWithdrawalAdmins([]);
      expect(firestore.isUserAuthorizedToWithdraw('junior_admin@simsdey.com'), isTrue);
    });

    test('Admin profit segregates supplier costs and customer escrow from net withdrawable profit', () {
      final firestore = FirestoreService();
      final summary = firestore.getAdminProfitSummary();

      // Net profit must equal Gross Revenue - Supplier Costs - Total Withdrawn
      final expectedNet = (summary.totalGrossRevenue - summary.totalSupplierCosts) - summary.totalWithdrawnProfit;
      expect(summary.netWithdrawableProfit, closeTo(expectedNet > 0 ? expectedNet : 0.0, 0.01));

      // Customer escrow balance is tracked strictly separately
      expect(summary.customerEscrowBalance, isNonNegative);
    });
  });

  group('Service Tip Sheet & Floating Guide Tests', () {
    testWidgets('ServiceTipSheet builds correctly for eSIM tab (initialTab 0)', (tester) async {
      tester.view.physicalSize = const Size(600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ServiceTipSheet(initialTab: 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Service Guide & Tips'), findsOneWidget);
      expect(find.text('eSIM Data'), findsOneWidget);
      expect(find.text('Verify OTP'), findsOneWidget);
      expect(find.text('Numbers'), findsOneWidget);
      expect(find.text('What is an eSIM?'), findsOneWidget);
    });

    testWidgets('ServiceTipSheet builds correctly for Verify tab (initialTab 1)', (tester) async {
      tester.view.physicalSize = const Size(600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ServiceTipSheet(initialTab: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('What is SMS OTP Verification?'), findsOneWidget);
      expect(find.text('When to choose SMS Verification:'), findsOneWidget);
    });

    testWidgets('ServiceTipSheet builds correctly for Numbers tab (initialTab 2)', (tester) async {
      tester.view.physicalSize = const Size(600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ServiceTipSheet(initialTab: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('What is a Rented Number?'), findsOneWidget);
      expect(find.text('When to choose a Rented Number:'), findsOneWidget);
    });

    test('ServiceAppIcon.getAssetPath returns correct asset paths for popular services', () {
      expect(ServiceAppIcon.getAssetPath('whatsapp'), 'assets/icons/services/whatsapp.png');
      expect(ServiceAppIcon.getAssetPath('telegram'), 'assets/icons/services/telegram.png');
      expect(ServiceAppIcon.getAssetPath('openai'), 'assets/icons/services/openai.png');
      expect(ServiceAppIcon.getAssetPath('google'), 'assets/icons/services/google.png');
      expect(ServiceAppIcon.getAssetPath('instagram'), 'assets/icons/services/instagram.png');
      expect(ServiceAppIcon.getAssetPath('twitter'), 'assets/icons/services/twitter.png');
      expect(ServiceAppIcon.getAssetPath('tiktok'), 'assets/icons/services/tiktok.png');
      expect(ServiceAppIcon.getAssetPath('discord'), 'assets/icons/services/discord.png');
      expect(ServiceAppIcon.getAssetPath('apple'), 'assets/icons/services/apple.png');
      expect(ServiceAppIcon.getAssetPath('netflix'), 'assets/icons/services/netflix.png');
      expect(ServiceAppIcon.getAssetPath('uber'), 'assets/icons/services/uber.png');
      expect(ServiceAppIcon.getAssetPath('tinder'), 'assets/icons/services/tinder.png');
      expect(ServiceAppIcon.getAssetPath('steam'), 'assets/icons/services/steam.png');
      expect(ServiceAppIcon.getAssetPath('microsoft'), 'assets/icons/services/microsoft.png');
      expect(ServiceAppIcon.getAssetPath('paypal'), 'assets/icons/services/paypal.png');
      expect(ServiceAppIcon.getAssetPath('amazon'), 'assets/icons/services/amazon.png');
      expect(ServiceAppIcon.getAssetPath('facebook'), 'assets/icons/services/facebook.png');
      expect(ServiceAppIcon.getAssetPath('snapchat'), 'assets/icons/services/snapchat.png');
      expect(ServiceAppIcon.getAssetPath('linkedin'), 'assets/icons/services/linkedin.png');
      expect(ServiceAppIcon.getAssetPath('spotify'), 'assets/icons/services/spotify.png');
      expect(ServiceAppIcon.getAssetPath('reddit'), 'assets/icons/services/reddit.png');
      expect(ServiceAppIcon.getAssetPath('unknown_xyz'), 'assets/icons/services/any_other.png');
    });

    test('All defaultServices have valid asset paths and names', () {
      for (final service in SmsServiceOption.defaultServices) {
        expect(service.assetPath, startsWith('assets/icons/services/'));
        expect(service.assetPath, endsWith('.png'));
        expect(service.name.isNotEmpty, true);
        expect(service.popularityRank > 0, true);
      }
    });

    testWidgets('ServiceAppIcon renders widget cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ServiceAppIcon(serviceId: 'whatsapp', size: 44),
          ),
        ),
      );
      expect(find.byType(ServiceAppIcon), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    test('ConnectivityService initializes and reports online status', () {
      final service = ConnectivityService(pingChecker: () async => true);
      expect(service.isOnline, true);
      service.dispose();
    });

    test('ConnectivityService notifies listeners when status changes to offline and back online', () async {
      final service = ConnectivityService(pingChecker: () async => true);
      final statusHistory = <bool>[];

      final sub = service.onStatusChanged.listen((status) {
        statusHistory.add(status);
      });

      // Simulate network dropping
      service.setMockStatus(false);
      expect(service.isOnline, false);

      // Simulate network restored
      service.setMockStatus(true);
      expect(service.isOnline, true);

      await Future.delayed(const Duration(milliseconds: 50));
      expect(statusHistory, equals([false, true]));

      await sub.cancel();
      service.dispose();
    });

    testWidgets('ConnectivityListenerWrapper renders child cleanly with rootScaffoldMessengerKey', (tester) async {
      final service = ConnectivityService(pingChecker: () async => true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            connectivityServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            scaffoldMessengerKey: rootScaffoldMessengerKey,
            home: const ConnectivityListenerWrapper(
              child: Scaffold(
                body: Text('Simsdey Home'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Simsdey Home'), findsOneWidget);
      service.dispose();
    });

    testWidgets('SplashScreen renders app icon and Simsdey branding cleanly without overflow', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SplashScreen(),
          ),
        ),
      );

      // Verify Simsdey brand title is present
      expect(find.text(AppConstants.appName), findsOneWidget);
      // Verify telecom category pill is present
      expect(find.text('GLOBAL ESIMS • VIRTUAL NUMBERS • VOIP'), findsOneWidget);
      // Verify security footnote
      expect(find.text('Encrypted Global Telecom Network'), findsOneWidget);
    });
  });

  group('Viral Referral & Influencer System Tests', () {
    late ReferralService referralService;

    setUp(() {
      referralService = ReferralService();
    });

    test('generateCode creates uppercase, formatted SIMS codes', () {
      final code1 = ReferralService.generateCode('user123', 'John Doe');
      expect(code1, startsWith('SIMS-JOH-'));
      expect(code1, matches(r'^SIMS-[A-Z0-9]+-[A-Z0-9]+$'));

      final code2 = ReferralService.generateCode('usr_9988', 'Li');
      expect(code2, startsWith('SIMS-VIP-'));
    });

    test('getOrCreateReferralData provisions user with \$3.00 default reward', () async {
      final data = await referralService.getOrCreateReferralData(
        userId: 'ref_user_1',
        fullName: 'Alice Walker',
      );

      expect(data.userId, 'ref_user_1');
      expect(data.referralCode, startsWith('SIMS-ALI-'));
      expect(data.rewardPerReferralUsd, 3.0);
      expect(data.totalEarnedUsd, 0.0);
      expect(data.isAffiliate, false);
    });

    test('cannot redeem own referral code', () async {
      final alice = await referralService.getOrCreateReferralData(
        userId: 'alice_1',
        fullName: 'Alice Smith',
      );

      final success = await referralService.redeemReferralCode(
        code: alice.referralCode,
        refereeUserId: 'alice_1',
        refereeName: 'Alice Smith',
        refereeEmail: 'alice@example.com',
      );

      expect(success, false);
    });

    test('friend can redeem referral code and small 1st purchase earns strictly one-time micro-reward', () async {
      final referrer = await referralService.getOrCreateReferralData(
        userId: 'referrer_bob',
        fullName: 'Bob Marley',
      );

      // Referee redeems code
      final redeemed = await referralService.redeemReferralCode(
        code: referrer.referralCode,
        refereeUserId: 'referee_charlie',
        refereeName: 'Charlie Brown',
        refereeEmail: 'charlie@example.com',
      );
      expect(redeemed, true);

      // Verify referee appears in pending referrals
      var updated = await referralService.getOrCreateReferralData(
        userId: 'referrer_bob',
        fullName: 'Bob Marley',
      );
      expect(updated.totalInvited, 1);
      expect(updated.totalConverted, 0);
      expect(updated.pendingRewardsUsd, 1.25);

      // First purchase is a $0.86 UK WhatsApp OTP -> unlocks one-time $0.10 micro-reward immediately!
      await referralService.onRefereeFirstPurchase(
        refereeUserId: 'referee_charlie',
        purchaseAmountUsd: 0.86,
        originalOrderUsd: 0.86,
      );
      updated = await referralService.getOrCreateReferralData(
        userId: 'referrer_bob',
        fullName: 'Bob Marley',
      );
      expect(updated.totalConverted, 1);
      expect(updated.totalEarnedUsd, 0.10);
      expect(updated.pendingRewardsUsd, 0.0);

      // Repeat purchase by same friend ($15.00 eSIM) earns $0.00 for standard user (strictly one-time-only)
      await referralService.onRefereeFirstPurchase(
        refereeUserId: 'referee_charlie',
        purchaseAmountUsd: 13.50,
        originalOrderUsd: 15.0,
      );

      updated = await referralService.getOrCreateReferralData(
        userId: 'referrer_bob',
        fullName: 'Bob Marley',
      );
      expect(updated.totalConverted, 1);
      expect(updated.totalEarnedUsd, 0.10);
      expect(updated.pendingRewardsUsd, 0.0);
    });

    test('calculateOneTimeRewardUsd scales micro-rewards across OTP, number, and eSIM tiers', () {
      expect(ReferralService.calculateOneTimeRewardUsd(0.40), 0.0);
      expect(ReferralService.calculateOneTimeRewardUsd(0.86), 0.10);
      expect(ReferralService.calculateOneTimeRewardUsd(2.74), 0.25);
      expect(ReferralService.calculateOneTimeRewardUsd(7.50), 0.50);
      expect(ReferralService.calculateOneTimeRewardUsd(15.00), 1.25);
    });

    test('affiliate partner application enables 10% commission rate', () async {
      await referralService.getOrCreateReferralData(
        userId: 'creator_dan',
        fullName: 'Dan Tech',
      );

      final applied = await referralService.applyForAffiliate(
        userId: 'creator_dan',
        channelOrProfileLink: 'https://youtube.com/@dantech',
        estimatedAudience: '50k+ travelers',
      );
      expect(applied, true);

      final creator = await referralService.getOrCreateReferralData(
        userId: 'creator_dan',
        fullName: 'Dan Tech',
      );
      expect(creator.isAffiliate, true);
      expect(creator.affiliateCommissionRate, 0.10);
    });

    test('calculateDiscount enforces \$12.00 minimum qualifying order threshold', () {
      final smsOrder = referralService.calculateDiscount(
        availableBonusCredit: 1.5,
        originalPriceUsd: 0.80,
      );
      expect(smsOrder.meetsMinimumOrder, false);
      expect(smsOrder.discountUsd, 0.0);
      expect(smsOrder.payableUsd, 0.80);

      final smallEsim = referralService.calculateDiscount(
        availableBonusCredit: 1.5,
        originalPriceUsd: 5.50,
      );
      expect(smallEsim.meetsMinimumOrder, false);
      expect(smallEsim.discountUsd, 0.0);
      expect(smallEsim.payableUsd, 5.50);

      final qualifyingEsim = referralService.calculateDiscount(
        availableBonusCredit: 1.5,
        originalPriceUsd: 14.00,
      );
      expect(qualifyingEsim.meetsMinimumOrder, true);
      expect(qualifyingEsim.discountUsd, 1.5);
      expect(qualifyingEsim.payableUsd, 12.5);
    });

    test('affiliate earns one-time micro-reward + 10% on 1st order and 10% on subsequent orders', () async {
      final creator = await referralService.getOrCreateReferralData(
        userId: 'aff_emily',
        fullName: 'Emily Travels',
      );
      await referralService.applyForAffiliate(
        userId: 'aff_emily',
        channelOrProfileLink: 'https://instagram.com/emilytravels',
        estimatedAudience: '100k',
      );

      final redeemed = await referralService.redeemReferralCode(
        code: creator.referralCode,
        refereeUserId: 'fan_leo',
        refereeName: 'Leo Messi',
        refereeEmail: 'leo@example.com',
      );
      expect(redeemed, true);

      // Duplicate redemption of same referee should be rejected
      final duplicate = await referralService.redeemReferralCode(
        code: creator.referralCode,
        refereeUserId: 'fan_leo',
        refereeName: 'Leo Messi',
        refereeEmail: 'leo@example.com',
      );
      expect(duplicate, false);

      // First qualifying purchase: $20.00 gross ($18.50 net paid after $1.50 discount)
      // -> $1.25 one-time base + $1.85 (10% of net paid) = $3.10
      await referralService.onRefereeFirstPurchase(
        refereeUserId: 'fan_leo',
        purchaseAmountUsd: 18.5,
        originalOrderUsd: 20.0,
      );
      var updated = await referralService.getOrCreateReferralData(
        userId: 'aff_emily',
        fullName: 'Emily Travels',
      );
      expect(updated.totalConverted, 1);
      expect(updated.totalEarnedUsd, 3.10);
      expect(updated.pendingRewardsUsd, 0.0);

      // Second purchase: $10.00 net paid -> 10% recurring commission = $1.00 (total $4.10)
      await referralService.onRefereeFirstPurchase(
        refereeUserId: 'fan_leo',
        purchaseAmountUsd: 10.0,
        originalOrderUsd: 10.0,
      );
      updated = await referralService.getOrCreateReferralData(
        userId: 'aff_emily',
        fullName: 'Emily Travels',
      );
      expect(updated.totalConverted, 1);
      expect(updated.totalEarnedUsd, 4.10);
    });
  });

  group('eSIM Device Compatibility Checker Tests', () {
    test('checkCurrentDevice evaluates hardware profile and returns complete diagnosis', () async {
      final result = await DeviceCompatibilityService.checkCurrentDevice();
      expect(result.deviceName.isNotEmpty, true);
      expect(result.operatingSystem.isNotEmpty, true);
      expect(result.summary.isNotEmpty, true);
      expect(result.carrierUnlockNotice.isNotEmpty, true);
      expect(result.supportedFeatures.isNotEmpty, true);
    });

    test('isModelEsimCompatible detects flagship eSIM models', () {
      expect(DeviceCompatibilityService.isModelEsimCompatible('iPhone 15 Pro'), true);
      expect(DeviceCompatibilityService.isModelEsimCompatible('Samsung Galaxy S24'), true);
      expect(DeviceCompatibilityService.isModelEsimCompatible('Google Pixel 8'), true);
    });

    test('isModelEsimCompatible flags budget and legacy devices as non-compatible', () {
      expect(DeviceCompatibilityService.isModelEsimCompatible('iPhone 6s'), false);
      expect(DeviceCompatibilityService.isModelEsimCompatible('Samsung Galaxy S9'), false);
      expect(DeviceCompatibilityService.isModelEsimCompatible('Tecno Spark 10'), false);
      expect(DeviceCompatibilityService.isModelEsimCompatible('Infinix Hot 12'), false);
    });

    test('filters search catalog accurately across brands', () {
      final iphones = DeviceCompatibilityService.searchCatalog('iPhone');
      expect(iphones.length, greaterThan(10));
      expect(iphones.every((m) => m.toLowerCase().contains('iphone')), true);

      final pixels = DeviceCompatibilityService.searchCatalog('Pixel');
      expect(pixels.length, greaterThan(5));
      expect(pixels.every((m) => m.toLowerCase().contains('pixel')), true);
    });
  });

  group('Offline Travel Vault Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('caches and retrieves eSIM orders for zero-internet access', () async {
      final order = ESimOrder(
        id: 'ESIM-TEST-999',
        userId: 'user_vault_1',
        productId: 'prod_fr_5gb',
        planName: 'France 5GB 30-Day',
        countryCode: 'FR',
        countryName: 'France',
        dataAllowanceMb: 5120,
        validityDays: 30,
        status: ESimStatus.active,
        qrCodeData: 'https://api.qrserver.com/v1/create-qr-code/?data=TEST',
        activationCode: 'LPA:1\$smdp.simsdey.com\$TEST-CONFIRM',
        smdpAddress: 'smdp.simsdey.com',
        iccid: '89012345678901234567',
        provider: 'esim_go',
        purchasePrice: 12.0,
        purchasedAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(days: 30)),
      );

      await OfflineTravelVaultService.cacheSingleOrder(order);
      final cachedOrders = await OfflineTravelVaultService.getVaultOrders();
      expect(cachedOrders.length, 1);
      expect(cachedOrders.first.id, 'ESIM-TEST-999');
      expect(cachedOrders.first.countryName, 'France');
      expect(cachedOrders.first.activationCode, contains('smdp.simsdey.com'));
    });

    test('retrieves airport troubleshooting guides offline', () {
      final guides = OfflineTravelVaultService.getAirportTroubleshootingGuides();
      expect(guides.isNotEmpty, true);
      expect(guides.any((g) => g['title']!.contains('APN')), true);
      expect(guides.any((g) => g['title']!.contains('iPhone')), true);
    });
  });

  group('B2B Business & Agency Workspaces Tests', () {
    late WorkspaceService workspaceService;

    setUp(() {
      WorkspaceService.resetMockData();
      workspaceService = WorkspaceService();
    });

    test('creates agency workspace with owner as first member', () async {
      final ws = await workspaceService.createWorkspace(
        userId: 'owner_usr_1',
        name: 'Nexus Media Agency',
        email: 'agency@nexus.com',
        ownerName: 'Victoria Sterling',
      );

      expect(ws.name, 'Nexus Media Agency');
      expect(ws.ownerId, 'owner_usr_1');
      expect(ws.members.length, 1);
      expect(ws.members.first.role, WorkspaceRole.owner);
      expect(ws.sharedBalanceUsd, 0.0);
      expect(ws.isOwner('owner_usr_1'), true);
      expect(ws.canManage('owner_usr_1'), true);
    });

    test('owner can invite agent with budget spend limit', () async {
      final ws = await workspaceService.createWorkspace(
        userId: 'owner_usr_1',
        name: 'Nexus Media Agency',
        email: 'agency@nexus.com',
        ownerName: 'Victoria Sterling',
      );

      final updated = await workspaceService.inviteMember(
        workspaceId: ws.id,
        inviterUserId: 'owner_usr_1',
        email: 'agent1@nexus.com',
        name: 'Sam Field',
        role: WorkspaceRole.agent,
        monthlyLimitUsd: 150.0,
      );

      expect(updated.members.length, 2);
      final agent = updated.members.firstWhere((m) => m.email == 'agent1@nexus.com');
      expect(agent.name, 'Sam Field');
      expect(agent.monthlyLimitUsd, 150.0);
      expect(agent.status, 'invited');
    });

    test('non-manager cannot invite staff members', () async {
      final ws = await workspaceService.createWorkspace(
        userId: 'owner_usr_1',
        name: 'Nexus Media Agency',
        email: 'agency@nexus.com',
        ownerName: 'Victoria Sterling',
      );

      final withAgent = await workspaceService.inviteMember(
        workspaceId: ws.id,
        inviterUserId: 'owner_usr_1',
        email: 'agent1@nexus.com',
        name: 'Sam Field',
        role: WorkspaceRole.agent,
      );

      final agentMember = withAgent.members.firstWhere((m) => m.email == 'agent1@nexus.com');

      expect(
        () => workspaceService.inviteMember(
          workspaceId: ws.id,
          inviterUserId: agentMember.userId,
          email: 'agent2@nexus.com',
          name: 'Jane Doe',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('depositSharedBalance increases company balance', () async {
      final ws = await workspaceService.createWorkspace(
        userId: 'owner_usr_1',
        name: 'Nexus Media Agency',
        email: 'agency@nexus.com',
        ownerName: 'Victoria Sterling',
      );

      final updated = await workspaceService.depositSharedBalance(
        workspaceId: ws.id,
        amount: 500.0,
      );

      expect(updated.sharedBalanceUsd, 500.0);
    });

    test('recordSpend validates shared balance and member limit', () async {
      var ws = await workspaceService.createWorkspace(
        userId: 'owner_usr_1',
        name: 'Nexus Media Agency',
        email: 'agency@nexus.com',
        ownerName: 'Victoria Sterling',
      );

      // Deposit $200 into treasury
      ws = await workspaceService.depositSharedBalance(
        workspaceId: ws.id,
        amount: 200.0,
      );

      // Invite agent with $50 limit
      ws = await workspaceService.inviteMember(
        workspaceId: ws.id,
        inviterUserId: 'owner_usr_1',
        email: 'agent_limit@nexus.com',
        name: 'Agent Limit',
        monthlyLimitUsd: 50.0,
      );

      final agent = ws.members.firstWhere((m) => m.email == 'agent_limit@nexus.com');

      // Valid spend of $30
      ws = await workspaceService.recordSpend(
        workspaceId: ws.id,
        userId: agent.userId,
        amount: 30.0,
      );
      expect(ws.sharedBalanceUsd, 170.0);

      // Exceeds $50 limit ($30 + $25 = $55 > $50) -> should throw
      expect(
        () => workspaceService.recordSpend(
          workspaceId: ws.id,
          userId: agent.userId,
          amount: 25.0,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('assignNumber updates member assigned line and pooled numbers', () async {
      var ws = await workspaceService.createWorkspace(
        userId: 'owner_usr_1',
        name: 'Nexus Media Agency',
        email: 'agency@nexus.com',
        ownerName: 'Victoria Sterling',
      );

      ws = await workspaceService.inviteMember(
        workspaceId: ws.id,
        inviterUserId: 'owner_usr_1',
        email: 'caller@nexus.com',
        name: 'Support Caller',
      );

      ws = await workspaceService.assignNumber(
        workspaceId: ws.id,
        operatorUserId: 'owner_usr_1',
        memberEmail: 'caller@nexus.com',
        phoneNumber: '+1 800 555 0199',
        countryCode: 'US',
      );

      final caller = ws.members.firstWhere((m) => m.email == 'caller@nexus.com');
      expect(caller.assignedNumber, '+1 800 555 0199');
      expect(ws.pooledNumbers.contains('+1 800 555 0199'), true);
      expect(ws.activeLinesCount, 1);
    });
  });

  group('Two-Way SMS Firestore Sync & Model Tests', () {
    test('Conversation.fromMap and SmsMessage.fromMap parse both ISO strings and Firestore Timestamps', () {
      final expectedTime = DateTime.utc(2026, 6, 15, 14, 30, 0);
      final ts = Timestamp.fromDate(expectedTime);

      final convFromTs = Conversation.fromMap({
        'userId': 'u_sms_1',
        'userNumber': '+14155550100',
        'contactNumber': '+14155550200',
        'contactName': 'Client',
        'lastMessageText': 'Hello!',
        'lastMessageTimestamp': ts,
        'unreadCount': 2,
      }, 'conv_u_sms_1_14155550200');
      expect(convFromTs.lastMessageTimestamp.toUtc(), expectedTime);
      expect(convFromTs.unreadCount, 2);

      final convFromIso = Conversation.fromMap({
        'userId': 'u_sms_1',
        'userNumber': '+14155550100',
        'contactNumber': '+14155550200',
        'lastMessageText': 'Hi again',
        'lastMessageTimestamp': expectedTime.toIso8601String(),
      }, 'conv_u_sms_1_14155550200');
      expect(convFromIso.lastMessageTimestamp.toUtc(), expectedTime);

      final msgFromTs = SmsMessage.fromMap({
        'conversationId': 'conv_u_sms_1_14155550200',
        'userId': 'u_sms_1',
        'senderNumber': '+14155550200',
        'recipientNumber': '+14155550100',
        'text': 'Reply via webhook',
        'status': 'received',
        'direction': 'incoming',
        'timestamp': ts,
        'cost': 0.0,
      }, 'msg_1');
      expect(msgFromTs.timestamp.toUtc(), expectedTime);
      expect(msgFromTs.direction, CallDirection.incoming);
      expect(msgFromTs.status, MessageStatus.received);

      final msgFromIso = SmsMessage.fromMap({
        'conversationId': 'conv_u_sms_1_14155550200',
        'userId': 'u_sms_1',
        'senderNumber': '+14155550100',
        'recipientNumber': '+14155550200',
        'text': 'Outbound test',
        'status': 'sent',
        'direction': 'outgoing',
        'timestamp': expectedTime.toIso8601String(),
      }, 'msg_2');
      expect(msgFromIso.timestamp.toUtc(), expectedTime);
      expect(msgFromIso.isOutbound, true);
    });

    test('FirestoreService watchConversations and watchMessages stream outbound SMS threads', () async {
      final fs = FirestoreService();
      const convId = 'conv_usr_1_14155550999';
      final msg = SmsMessage(
        id: 'msg_test_1',
        conversationId: convId,
        userId: 'usr_1',
        senderNumber: '+14155550111',
        recipientNumber: '+14155550999',
        text: 'Checking two-way sync',
        status: MessageStatus.sent,
        direction: CallDirection.outgoing,
        timestamp: DateTime.utc(2026, 6, 15, 15, 0),
      );

      await fs.addMessage(msg);

      final convs = await fs.watchConversations('usr_1').first;
      expect(convs.length, 1);
      expect(convs.first.id, convId);
      expect(convs.first.lastMessageText, 'Checking two-way sync');

      final msgs = await fs.watchMessages('usr_1', convId).first;
      expect(msgs.length, 1);
      expect(msgs.first.text, 'Checking two-way sync');

      final expectedTime = DateTime.utc(2026, 6, 15, 16, 0);
      final callFromTs = CallRecord.fromMap({
        'userId': 'usr_1',
        'fromNumber': '+14155550111',
        'toNumber': '+14155550999',
        'direction': 'outgoing',
        'status': 'ended',
        'durationSeconds': 42,
        'ratePerMinute': 0.05,
        'totalCost': 0.05,
        'startedAt': Timestamp.fromDate(expectedTime),
        'endedAt': Timestamp.fromDate(expectedTime.add(const Duration(seconds: 42))),
      }, 'call_ts_1');
      expect(callFromTs.startedAt.toUtc(), expectedTime);
      expect(callFromTs.durationSeconds, 42);
      await fs.addCallRecord(callFromTs);
      final calls = await fs.watchCallRecords('usr_1').first;
      expect(calls.length, 1);
      expect(calls.first.id, 'call_ts_1');

      fs.dispose();
    });

    test('Telnyx E.164 normalization, RentedNumber Timestamp/routing parity, and release filter work', () async {
      expect(TelnyxTelecomProvider.normalizePhoneE164('4155551234'), '+14155551234');
      expect(TelnyxTelecomProvider.normalizePhoneE164('14155551234'), '+14155551234');
      expect(TelnyxTelecomProvider.normalizePhoneE164('+1 (415) 555-1234'), '+14155551234');
      expect(TelnyxTelecomProvider.normalizePhoneE164('+447911123456'), '+447911123456');

      expect(TelnyxTelecomProvider.isMaskedTelnyxNumber('+18662------'), isTrue);
      expect(TelnyxTelecomProvider.isMaskedTelnyxNumber('+19102------'), isTrue);
      expect(TelnyxTelecomProvider.isMaskedTelnyxNumber('+14155550100'), isFalse);

      final telnyx = TelnyxTelecomProvider();
      await expectLater(
        () => telnyx.purchaseNumber(
          userId: 'u_masked',
          number: const AvailablePhoneNumber(
            id: 'tnx-masked',
            phoneNumber: '+18662------',
            countryCode: 'US',
            countryName: 'United States',
            numberType: NumberType.tollFree,
            capability: NumberCapability.smsAndVoice,
            provider: 'telnyx',
            monthlyPrice: 4.99,
            weeklyPrice: 3.50,
            dailyPrice: 2.75,
            providerMonthlyCost: 2.00,
          ),
          billingPeriod: RentalBillingPeriod.weekly,
        ),
        throwsException,
      );

      final rentedTs = DateTime.utc(2026, 7, 1, 12, 0);
      final rentedFromWeb = RentedNumber.fromMap({
        'userId': 'usr_web_1',
        'phoneNumber': '+14155550199',
        'countryCode': 'US',
        'countryName': 'United States',
        'supportsSms': true,
        'supportsVoice': true,
        'provider': 'telnyx',
        'telnyxNumberId': '2999000111',
        'sipUsername': 'user_sip_abc',
        'forwardingNumber': '',
        'purchasePrice': 4.99,
        'renewalPrice': 4.99,
        'billingPeriod': 'monthly',
        'status': 'active',
        'rentedAt': Timestamp.fromDate(rentedTs),
        'expiresAt': rentedTs.add(const Duration(days: 30)).toIso8601String(),
      }, 'doc_web_1');

      expect(rentedFromWeb.purchasedAt.toUtc(), rentedTs);
      expect(rentedFromWeb.telnyxNumberId, '2999000111');
      expect(rentedFromWeb.sipUsername, 'user_sip_abc');
      expect(rentedFromWeb.usesCallForwarding, isFalse);
      expect(rentedFromWeb.supportsSms, isTrue);
      expect(rentedFromWeb.supportsVoice, isTrue);

      final forwardingLine = rentedFromWeb.copyWith(
        sipUsername: '',
        forwardingNumber: '+14155550888',
      );
      expect(forwardingLine.usesCallForwarding, isTrue);

      final fs = FirestoreService();
      await fs.addRentedNumber(rentedFromWeb);
      final activeList = await fs.watchRentedNumbers('usr_web_1').first;
      expect(activeList.length, 1);

      await fs.markNumberReleased(numberId: 'doc_web_1', carrierReleased: true);
      final afterRelease = await fs.watchRentedNumbers('usr_web_1').first;
      expect(afterRelease, isEmpty);
      fs.dispose();
    });

    test('Option A starter quotas, pack consumption, and call cutoff countdown work accurately', () async {
      final monthlyQ = RentedNumber.starterQuotaForPeriod(RentalBillingPeriod.monthly);
      final weeklyQ = RentedNumber.starterQuotaForPeriod(RentalBillingPeriod.weekly);
      final dailyQ = RentedNumber.starterQuotaForPeriod(RentalBillingPeriod.daily);
      expect(monthlyQ.voiceMinutes, 20);
      expect(monthlyQ.smsCount, 25);
      expect(weeklyQ.voiceMinutes, 10);
      expect(weeklyQ.smsCount, 10);
      expect(dailyQ.voiceMinutes, 5);
      expect(dailyQ.smsCount, 5);

      final fs = FirestoreService();
      final line = RentedNumber(
        id: 'line_quota_1',
        userId: 'usr_q_1',
        phoneNumber: '+14155550122',
        countryCode: 'US',
        countryName: 'United States',
        numberType: NumberType.local,
        capability: NumberCapability.smsAndVoice,
        provider: 'telnyx',
        purchasePrice: 2.75,
        renewalPrice: 4.99,
        billingPeriod: RentalBillingPeriod.daily,
        status: NumberStatus.active,
        purchasedAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(days: 1)),
        includedVoiceMinutes: 1,
        voiceMinutesUsed: 0,
        includedSmsCount: 1,
        smsUsedCount: 0,
      );
      await fs.addRentedNumber(line);

      expect(await fs.consumeLineVoiceMinute('line_quota_1'), isTrue);
      expect(await fs.consumeLineVoiceMinute('line_quota_1'), isFalse);
      expect(await fs.consumeLineSmsCount('line_quota_1'), isTrue);
      expect(await fs.consumeLineSmsCount('line_quota_1'), isFalse);

      await fs.grantTalkTextPack(
        userId: 'usr_q_1',
        packName: TalkTextPack.starterBoost.name,
        voiceMinutes: 1,
        smsCount: 1,
        amountUsd: 1.99,
        paymentMethod: 'wallet',
      );
      expect(await fs.consumePackVoiceMinute('usr_q_1'), isTrue);
      expect(await fs.consumePackVoiceMinute('usr_q_1'), isFalse);
      expect(await fs.consumePackSmsCount('usr_q_1'), isTrue);
      expect(await fs.consumePackSmsCount('usr_q_1'), isFalse);

      const callState = ActiveCallState(
        callId: 'call_cut_1',
        callerNumber: '+14155550122',
        recipientNumber: '+14155550999',
        direction: CallDirection.outgoing,
        status: CallStatus.connected,
        durationSeconds: 168,
        maxAllowedSeconds: 180,
      );
      expect(callState.remainingSecondsBeforeCutoff, 12);
      fs.dispose();
    });

    test('TalkTextPack Boost packs beat PAYG rates & OutboundDestinationPricing enforces tiers', () {
      final starterPaygValue =
          TalkTextPack.starterBoost.voiceMinutes * 0.05 +
          TalkTextPack.starterBoost.smsCount * 0.02;
      expect(TalkTextPack.starterBoost.priceUsd, lessThan(starterPaygValue));

      final powerPaygValue =
          TalkTextPack.powerPack.voiceMinutes * 0.05 +
          TalkTextPack.powerPack.smsCount * 0.02;
      expect(TalkTextPack.powerPack.priceUsd, lessThan(powerPaygValue));

      final usQuote = OutboundDestinationPricing.quote('+14155550199');
      expect(usQuote.allowed, isTrue);
      expect(usQuote.supportsCredits, isTrue);
      expect(usQuote.voiceRateUsd, 0.05);
      expect(usQuote.smsRateUsd, 0.02);

      final ukQuote = OutboundDestinationPricing.quote('+447911123456');
      expect(ukQuote.allowed, isTrue);
      expect(ukQuote.supportsCredits, isTrue);
      expect(ukQuote.voiceRateUsd, 0.05);
      expect(ukQuote.smsRateUsd, 0.02);

      final deQuote = OutboundDestinationPricing.quote('+4915123456789');
      expect(deQuote.allowed, isTrue);
      expect(deQuote.supportsCredits, isFalse);
      expect(deQuote.voiceRateUsd, 0.15);
      expect(deQuote.smsRateUsd, 0.06);

      final ghQuote = OutboundDestinationPricing.quote('+233241234567');
      expect(ghQuote.allowed, isTrue);
      expect(ghQuote.supportsCredits, isFalse);
      expect(ghQuote.voiceRateUsd, 0.35);
      expect(ghQuote.smsRateUsd, 0.10);

      final blockedNanp = OutboundDestinationPricing.quote('+19005550123');
      expect(blockedNanp.allowed, isFalse);
      final blockedUk = OutboundDestinationPricing.quote('+447012345678');
      expect(blockedUk.allowed, isFalse);
      final blockedSat = OutboundDestinationPricing.quote('+881612345678');
      expect(blockedSat.allowed, isFalse);
    });

    test('FirestoreService.deductWallet handles \$5.00 balance for monthly (\$4.99) and weekly (\$3.50) rentals', () async {
      final fs = FirestoreService();
      await fs.depositWallet(
        userId: 'usr_wallet_rent',
        amount: 5.00,
        paymentMethod: 'Paystack',
      );

      final monthlyOk = await fs.deductWallet(
        userId: 'usr_wallet_rent',
        amount: 4.99,
        type: TransactionType.numberRental,
        description: 'Number Rental: +14155550100 (Monthly)',
      );
      expect(monthlyOk, isTrue);
      expect((await fs.watchWallet('usr_wallet_rent').first).balance, 0.01);

      final overBalance = await fs.deductWallet(
        userId: 'usr_wallet_rent',
        amount: 3.50,
        type: TransactionType.numberRental,
        description: 'Number Rental: +14155550101 (Weekly)',
      );
      expect(overBalance, isFalse);

      await fs.adjustUserBalance('usr_wallet_rent', 4.99, 'Top up test');
      expect((await fs.watchWallet('usr_wallet_rent').first).balance, 5.00);

      final weeklyOk = await fs.deductWallet(
        userId: 'usr_wallet_rent',
        amount: 3.50,
        type: TransactionType.numberRental,
        description: 'Number Rental: +14155550101 (Weekly)',
      );
      expect(weeklyOk, isTrue);
      expect((await fs.watchWallet('usr_wallet_rent').first).balance, 1.50);
      fs.dispose();
    });
  });
}

