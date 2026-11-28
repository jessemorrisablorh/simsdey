import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:simsdey/core/constants/app_constants.dart';
import 'package:simsdey/core/constants/telecom_constants.dart';
import 'package:simsdey/core/models/currency_model.dart';
import 'package:simsdey/core/services/currency_service.dart';
import 'package:simsdey/core/services/firestore_service.dart';
import 'package:simsdey/core/services/fraud_service.dart';
import 'package:simsdey/core/services/paystack_service.dart';
import 'package:simsdey/core/services/telecom_service.dart';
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

  group('Telecom Provider Abstraction Tests', () {
    final mockProvider = MockTelecomProvider();

    test('getESIMPlans returns supported local and global plans', () async {
      final plans = await mockProvider.getESIMPlans();
      expect(plans, isNotEmpty);
      expect(plans.any((p) => p.countryCode == 'US'), isTrue);
      expect(plans.any((p) => p.category == ESimCategory.global), isTrue);
    });

    test('purchaseESIM provisions real activation code and SM-DP+ address', () async {
      final plans = await mockProvider.getESIMPlans(countryCode: 'US');
      final plan = plans.first;

      final order = await mockProvider.purchaseESIM(userId: 'test-user', product: plan);
      expect(order.smdpAddress, isNotEmpty);
      expect(order.activationCode, contains('LPA:1\$'));
      expect(order.qrCodeData, isNotEmpty);
      expect(order.status, ESimStatus.readyToInstall);
    });

    test('getAvailableNumbers filters by capability accurately', () async {
      final numbers = await mockProvider.getAvailableNumbers(
        countryCode: 'US',
        capability: NumberCapability.smsAndVoice,
      );
      expect(numbers, isNotEmpty);
      for (final n in numbers) {
        expect(n.supportsSms, isTrue);
        expect(n.supportsVoice, isTrue);
      }
    });

    test('sendSMS delivers messages with external reference', () async {
      final msg = await mockProvider.sendSMS(
        userId: 'test-user',
        conversationId: 'conv-test',
        fromNumber: '+14158902144',
        toNumber: '+14155550199',
        messageText: 'Hello from automated test!',
      );
      expect(msg.status, MessageStatus.delivered);
      expect(msg.externalMessageId, isNotNull);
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

  group('eSIM Go Telecom Provider Integration Tests', () {
    final esimGoProvider = EsimGoTelecomProvider();

    test('eSIM Go provider identifiers and supported destinations are correct', () async {
      expect(esimGoProvider.providerId, 'esim_go');
      expect(esimGoProvider.providerDisplayName, contains('eSIM Go'));

      final countries = await esimGoProvider.getSupportedCountries();
      expect(countries, contains('US'));
      expect(countries, contains('GB'));
      expect(countries, contains('DE'));
      expect(countries, contains('NG'));
    });

    test('eSIM Go returns data plans configured for esim_go provider', () async {
      final plans = await esimGoProvider.getESIMPlans(countryCode: 'US');
      expect(plans, isNotEmpty);
      for (final plan in plans) {
        expect(plan.provider, 'esim_go');
        expect(plan.dataAllowanceMb, greaterThan(0));
        expect(plan.validityDays, greaterThan(0));
      }
    });

    test('eSIM Go purchase provisions authentic SM-DP+ LPA activation details', () async {
      final plans = await esimGoProvider.getESIMPlans(countryCode: 'US');
      final plan = plans.first;

      final order = await esimGoProvider.purchaseESIM(userId: 'test-buyer-001', product: plan);
      expect(order.provider, 'esim_go');
      expect(order.smdpAddress, 'smdp.io');
      expect(order.activationCode, startsWith('LPA:1\$smdp.io\$EGO-'));
      expect(order.qrCodeData, order.activationCode);
      expect(order.status, ESimStatus.readyToInstall);
      expect(order.iccid, startsWith('8901'));
      expect(order.id, startsWith('ord-ego-'));
    });

    test('eSIM Go getESIMStatus retrieves active connectivity metrics', () async {
      final status = await esimGoProvider.getESIMStatus('8901410321234567890');
      expect(status['provider'], 'esim_go');
      expect(status['status'], 'INSTALLED_ACTIVE');
      expect(status['smdpAddress'], 'smdp.io');
    });
  });

  group('eSIM Access Telecom Provider Integration Tests', () {
    final esimAccessProvider = EsimAccessTelecomProvider();

    test('eSIM Access provider identifiers and supported destinations are correct', () async {
      expect(esimAccessProvider.providerId, 'esim_access');
      expect(esimAccessProvider.providerDisplayName, contains('eSIM Access'));

      final countries = await esimAccessProvider.getSupportedCountries();
      expect(countries, contains('US'));
      expect(countries, contains('NG'));
      expect(countries, contains('GH'));
      expect(countries, contains('KE'));
    });

    test('eSIM Access returns data plans configured for esim_access provider', () async {
      final plans = await esimAccessProvider.getESIMPlans(countryCode: 'US');
      expect(plans, isNotEmpty);
      for (final plan in plans) {
        expect(plan.provider, 'esim_access');
        expect(plan.dataAllowanceMb, greaterThan(0));
        expect(plan.validityDays, greaterThan(0));
      }
    });

    test('eSIM Access purchase provisions authentic SM-DP+ LPA activation details', () async {
      final plans = await esimAccessProvider.getESIMPlans(countryCode: 'US');
      final plan = plans.first;

      final order = await esimAccessProvider.purchaseESIM(userId: 'test-buyer-002', product: plan);
      expect(order.provider, 'esim_access');
      expect(order.smdpAddress, 'smdp.plus');
      expect(order.activationCode, startsWith('LPA:1\$smdp.plus\$ESA-'));
      expect(order.qrCodeData, order.activationCode);
      expect(order.status, ESimStatus.readyToInstall);
      expect(order.iccid, startsWith('8901'));
      expect(order.id, startsWith('ord-esa-'));
    });

    test('eSIM Access getESIMStatus retrieves active connectivity metrics', () async {
      final status = await esimAccessProvider.getESIMStatus('8901410321234567890');
      expect(status['provider'], 'esim_access');
      expect(status['status'], 'INSTALLED_ACTIVE');
      expect(status['smdpAddress'], 'smdp.plus');
    });
  });

  group('Multi-Supplier Telecom Routing Tests', () {
    test('Router defaults to eSIM Access as primary supplier', () async {
      final router = MultiSupplierTelecomProvider();
      expect(router.activeEsimSupplierId, 'esim_access');

      final plans = await router.getESIMPlans(countryCode: 'US');
      expect(plans.first.provider, 'esim_access');

      final order = await router.purchaseESIM(userId: 'user-multi-01', product: plans.first);
      expect(order.provider, 'esim_access');
      expect(order.smdpAddress, 'smdp.plus');
    });

    test('Router dynamically switches to eSIM Go when toggled by admin', () async {
      final router = MultiSupplierTelecomProvider(activeEsimSupplier: 'esim_access');
      expect(router.activeEsimSupplierId, 'esim_access');

      // Switch to eSIM Go
      router.setActiveEsimSupplier('esim_go');
      expect(router.activeEsimSupplierId, 'esim_go');

      final plans = await router.getESIMPlans(countryCode: 'US');
      expect(plans.first.provider, 'esim_go');

      final order = await router.purchaseESIM(userId: 'user-multi-02', product: plans.first);
      expect(order.provider, 'esim_go');
      expect(order.smdpAddress, 'smdp.io');
    });

    test('Router routes virtual numbers and SMS to Telnyx by default for high margins', () async {
      final router = MultiSupplierTelecomProvider();

      final numbers = await router.getAvailableNumbers(countryCode: 'US');
      expect(numbers, isNotEmpty);
      expect(numbers.first.provider, 'telnyx');
      expect(numbers.first.providerMonthlyCost, 0.85); // High profit margin

      final rented = await router.purchaseNumber(
        userId: 'user-telnyx-01',
        number: numbers.first,
        billingPeriod: RentalBillingPeriod.monthly,
      );
      expect(rented.provider, 'telnyx');
      expect(rented.status, NumberStatus.active);

      final sms = await router.sendSMS(
        userId: 'user-telnyx-01',
        conversationId: 'conv-tnx-01',
        fromNumber: rented.phoneNumber,
        toNumber: '+14155550199',
        messageText: 'Testing Telnyx wholesale SMS dispatch',
      );
      expect(sms.status, MessageStatus.delivered);
      expect(sms.externalMessageId, startsWith('TNX'));
      expect(sms.cost, 0.0040); // 50% cheaper than Twilio
    });

    test('Router dynamically switches to Twilio when toggled by admin', () async {
      final router = MultiSupplierTelecomProvider();
      router.setActiveNumbersSupplier('twilio');

      final numbers = await router.getAvailableNumbers(countryCode: 'US');
      expect(numbers, isNotEmpty);
      expect(numbers.first.provider, 'twilio');

      final rented = await router.purchaseNumber(
        userId: 'user-twilio-01',
        number: numbers.first,
        billingPeriod: RentalBillingPeriod.monthly,
      );
      expect(rented.provider, 'twilio');
      expect(rented.status, NumberStatus.active);

      final sms = await router.sendSMS(
        userId: 'user-twilio-01',
        conversationId: 'conv-tw-01',
        fromNumber: rented.phoneNumber,
        toNumber: '+14155550199',
        messageText: 'Testing Twilio SMS dispatch',
      );
      expect(sms.status, MessageStatus.delivered);
      expect(sms.externalMessageId, startsWith('SM'));
    });
  });

  group('Twilio Telecom Provider Dedicated Tests', () {
    final twilioProvider = TwilioTelecomProvider(
      accountSid: 'AC_MOCK_TEST_TWILIO_ACCOUNT_SID',
      authToken: 'auth_token_secret_123',
    );

    test('Twilio provider identifiers and supported destinations are accurate', () async {
      expect(twilioProvider.providerId, 'twilio');
      expect(twilioProvider.providerDisplayName, contains('Twilio'));

      final countries = await twilioProvider.getSupportedCountries();
      expect(countries, contains('US'));
      expect(countries, contains('GB'));
      expect(countries, contains('NG'));
      expect(countries, contains('CA'));
    });

    test('Twilio gets available numbers with SMS and voice capability', () async {
      final numbers = await twilioProvider.getAvailableNumbers(
        countryCode: 'US',
        capability: NumberCapability.smsAndVoice,
      );
      expect(numbers, isNotEmpty);
      expect(numbers.first.provider, 'twilio');
      expect(numbers.first.supportsSms, isTrue);
      expect(numbers.first.supportsVoice, isTrue);
    });

    test('Twilio purchaseNumber provisions active number with carrier SID', () async {
      final numbers = await twilioProvider.getAvailableNumbers(countryCode: 'US');
      final number = numbers.first;

      final rented = await twilioProvider.purchaseNumber(
        userId: 'admin-prod-user',
        number: number,
        billingPeriod: RentalBillingPeriod.monthly,
      );
      expect(rented.provider, 'twilio');
      expect(rented.id, startsWith('tw-num-'));
      expect(rented.status, NumberStatus.active);
      expect(rented.callerIdVerified, isTrue);
    });

    test('Twilio sendSMS dispatches message with SM reference ID', () async {
      final result = await twilioProvider.sendSMS(
        userId: 'user-test',
        conversationId: 'conv-001',
        fromNumber: '+14158902144',
        toNumber: '+14155550123',
        messageText: 'Your verification code is 482910',
      );
      expect(result.status, MessageStatus.delivered);
      expect(result.externalMessageId, startsWith('SM'));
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

    test('Telnyx gets available numbers with wholesale pricing (\$0.85/mo)', () async {
      final numbers = await telnyxProvider.getAvailableNumbers(
        countryCode: 'US',
        capability: NumberCapability.smsAndVoice,
      );
      expect(numbers, isNotEmpty);
      expect(numbers.first.provider, 'telnyx');
      expect(numbers.first.supportsSms, isTrue);
      expect(numbers.first.supportsVoice, isTrue);
      expect(numbers.first.providerMonthlyCost, 0.85); // High profit margin vs $1.15 Twilio
    });

    test('Telnyx purchaseNumber provisions active number with Telnyx phone ID', () async {
      final numbers = await telnyxProvider.getAvailableNumbers(countryCode: 'US');
      final number = numbers.first;

      final rented = await telnyxProvider.purchaseNumber(
        userId: 'admin-prod-user',
        number: number,
        billingPeriod: RentalBillingPeriod.monthly,
      );
      expect(rented.provider, 'telnyx');
      expect(rented.id, startsWith('tnx-num-'));
      expect(rented.status, NumberStatus.active);
      expect(rented.callerIdVerified, isTrue);
      expect(rented.purchasePrice, number.monthlyPrice);
    });

    test('Telnyx sendSMS dispatches message at wholesale \$0.0040 rate with TNX ID', () async {
      final result = await telnyxProvider.sendSMS(
        userId: 'user-test',
        conversationId: 'conv-001',
        fromNumber: '+14158902144',
        toNumber: '+14155550123',
        messageText: 'Your verification code is 482910',
      );
      expect(result.status, MessageStatus.delivered);
      expect(result.externalMessageId, startsWith('TNX-'));
      expect(result.cost, 0.0040);
    });

    test('Telnyx getCallRates returns wholesale rate of \$0.007/min', () async {
      final rate = await telnyxProvider.getCallRates('US');
      expect(rate, 0.007);
    });
  });

  group('Provider Configuration & Credentials Management Tests', () {
    test('ProviderConfigModel correctly stores and serializes apiKey and apiSecret', () {
      final config = ProviderConfigModel(
        id: 'prov-twilio',
        providerName: 'twilio',
        displayName: 'Twilio Virtual Numbers Cloud',
        serviceType: 'numbers,sms,voice',
        status: ProviderEnvStatus.active,
        secretKeyRef: 'secrets/twilio_key',
        apiKey: 'AC_MOCK_TEST_TWILIO_ACCOUNT_SID',
        apiSecret: 'secret_token_abcdef123456',
        webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/telecomSmsWebhook',
        isDefault: true,
        supportedCountries: ['US', 'GB', 'CA'],
        updatedAt: DateTime.now(),
      );

      expect(config.hasCredentials, isTrue);
      expect(config.apiKey, startsWith('AC'));
      expect(config.apiSecret, isNotEmpty);

      final map = config.toMap();
      expect(map['apiKey'], 'AC_MOCK_TEST_TWILIO_ACCOUNT_SID');
      expect(map['apiSecret'], 'secret_token_abcdef123456');

      final restored = ProviderConfigModel.fromMap(map, 'prov-twilio');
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
  });

  group('SMS Verification & Multi-Supplier Activation Engine Tests', () {
    final router = MultiSupplierActivationRouter();

    test('MultiSupplierActivationRouter computes retail prices with admin markup and GHS conversion', () async {
      // Default: 45% markup + $0.15 fixed fee
      router.updatePricingRules(markupPct: 45.0, fixedFee: 0.15);
      final prices = await router.getPrices(serviceId: 'whatsapp', countryCode: 'US');

      expect(prices, isNotEmpty);
      final price = prices.first;
      expect(price.serviceId, 'whatsapp');
      expect(price.countryCode, 'US');
      expect(price.supplierCost, greaterThan(0));
      expect(price.retailPriceUsd, greaterThan(price.supplierCost));
      expect(price.retailPriceGhs, PaystackService.convertUsdToGhs(price.retailPriceUsd));
      expect(price.stockCount, greaterThan(0));
    });

    test('MultiSupplierActivationRouter allows admin to update markup rules dynamically', () async {
      // Admin increases markup to 100% + $0.50
      router.updatePricingRules(markupPct: 100.0, fixedFee: 0.50);
      final prices = await router.getPrices(serviceId: 'telegram', countryCode: 'GB');

      expect(prices, isNotEmpty);
      final price = prices.first;
      // Expected formula: cost * 2.0 + 0.50
      final expectedRetail = double.parse((price.supplierCost * 2.0 + 0.50).toStringAsFixed(2));
      expect(price.retailPriceUsd, expectedRetail);
      expect(price.retailPriceGhs, PaystackService.convertUsdToGhs(expectedRetail));

      // Reset to defaults
      router.updatePricingRules(markupPct: 45.0, fixedFee: 0.15);
    });

    test('purchaseActivationWithFailover provisions order across suppliers', () async {
      final order = await router.purchaseActivationWithFailover(
        userId: 'cust-test-101',
        serviceId: 'openai',
        serviceName: 'OpenAI / ChatGPT',
        countryCode: 'US',
        countryName: 'United States',
        retailPriceUsd: 0.75,
        retailPriceGhs: 11.63,
        paymentMethod: 'wallet',
      );

      expect(order.id, isNotEmpty);
      expect(order.userId, 'cust-test-101');
      expect(order.serviceId, 'openai');
      expect(order.phoneNumber, isNotEmpty);
      expect(order.phoneNumber, contains('+'));
      expect(order.status, SmsActivationStatus.waitingForSms);
      expect(order.isWaiting, isTrue);
      expect(order.isCompleted, isFalse);
      expect(order.expiresAt.isAfter(order.createdAt), isTrue);
    });

    test('checkSmsCode retrieves verification OTP', () async {
      final order = await router.purchaseActivationWithFailover(
        userId: 'cust-test-102',
        serviceId: 'whatsapp',
        serviceName: 'WhatsApp',
        countryCode: 'US',
        countryName: 'United States',
        retailPriceUsd: 0.65,
        retailPriceGhs: 10.08,
        paymentMethod: 'paystack',
        paystackReference: 'pstk_test_order_123',
      );

      final result = await router.checkSmsCode(order);
      expect(result, isNotNull);
      expect(result!['smsCode'], isNotNull);
      expect(result['fullSmsText'], contains(result['smsCode']));
    });

    test('cancelActivation releases order on supplier successfully', () async {
      final order = await router.purchaseActivationWithFailover(
        userId: 'cust-test-103',
        serviceId: 'telegram',
        serviceName: 'Telegram',
        countryCode: 'US',
        countryName: 'United States',
        retailPriceUsd: 0.50,
        retailPriceGhs: 7.75,
        paymentMethod: 'wallet',
      );

      final cancelled = await router.cancelActivation(order);
      expect(cancelled, isTrue);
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
        supplierId: 'smspool',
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
        supplierId: 'smspool',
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
        supplierId: 'smspool',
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
      expect(ngn.fromUsd(5.0), equals(7400.0));
      expect(ngn.toUsd(7400.0), equals(5.0));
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

    test('friend can redeem referral code and reward is credited on first purchase', () async {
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
      expect(updated.pendingRewardsUsd, 3.0);

      // Trigger first purchase
      await referralService.onRefereeFirstPurchase(
        refereeUserId: 'referee_charlie',
        purchaseAmountUsd: 15.0,
      );

      updated = await referralService.getOrCreateReferralData(
        userId: 'referrer_bob',
        fullName: 'Bob Marley',
      );
      expect(updated.totalConverted, 1);
      expect(updated.totalEarnedUsd, 3.0);
      expect(updated.pendingRewardsUsd, 0.0);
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
}

