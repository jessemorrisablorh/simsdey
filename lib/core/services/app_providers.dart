import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/admin/models/provider_config_model.dart';
import 'auth_service.dart';
import 'firestore_service.dart';
import 'telecom_service.dart';
import 'sms_activation_service.dart';

/// Singleton Service Providers
final authServiceProvider = Provider<AuthService>((ref) {
  final service = AuthService();
  ref.onDispose(() => service.dispose());
  return service;
});

final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  final service = FirestoreService();
  ref.onDispose(() => service.dispose());
  return service;
});

/// Shared Provider Configs Stream Provider across the entire application
final appProviderConfigsStreamProvider = StreamProvider<List<ProviderConfigModel>>((ref) {
  return ref.watch(firestoreServiceProvider).watchProviderConfigs();
});

/// Dynamic Withdrawal Percentage Fee Provider (Default: 1.5%)
final withdrawalFeeRateProvider = StreamProvider<double>((ref) {
  return ref.watch(firestoreServiceProvider).watchWithdrawalFeePercentage();
});

/// Dynamic Social Media Links Provider (Instagram, Facebook, X)
final socialLinksProvider = StreamProvider<Map<String, String>>((ref) {
  return ref.watch(firestoreServiceProvider).watchSocialLinks();
});

/// Dynamic Platform Support Email Provider
final supportEmailProvider = StreamProvider<String>((ref) {
  return ref.watch(firestoreServiceProvider).watchSupportEmail();
});

/// Environment Mode Toggle (Development Mode / Mock vs Production Mode)
class DevModeNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void setMode(bool val) => state = val;
}

final devModeEnabledProvider = NotifierProvider<DevModeNotifier, bool>(DevModeNotifier.new);

/// Active eSIM Supplier Selection ('esim_access' | 'esim_go')
class ActiveEsimSupplierNotifier extends Notifier<String> {
  @override
  String build() => 'esim_access';

  void setSupplier(String supplierId) => state = supplierId;
}

final activeEsimSupplierProvider =
    NotifierProvider<ActiveEsimSupplierNotifier, String>(ActiveEsimSupplierNotifier.new);

/// Active Virtual Numbers Supplier Selection ('telnyx' | 'twilio')
class ActiveNumbersSupplierNotifier extends Notifier<String> {
  @override
  String build() => 'telnyx'; // Defaults to Telnyx for max profit margin

  void setSupplier(String supplierId) => state = supplierId;
}

final activeNumbersSupplierProvider =
    NotifierProvider<ActiveNumbersSupplierNotifier, String>(ActiveNumbersSupplierNotifier.new);

final telecomServiceProvider = Provider<TelecomProviderInterface>((ref) {
  final activeEsim = ref.watch(activeEsimSupplierProvider);
  final activeNumbers = ref.watch(activeNumbersSupplierProvider);
  final firestore = ref.watch(firestoreServiceProvider);

  final configs = ref.watch(appProviderConfigsStreamProvider).value ?? firestore.providerConfigs;
  final esimAccessConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == 'esim_access' || c.providerName == 'esimaccess',
    orElse: () => null,
  );
  final esimGoConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == 'esim_go' || c.providerName == 'esimgo',
    orElse: () => null,
  );
  final twilioConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == 'twilio',
    orElse: () => null,
  );
  final telnyxConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == 'telnyx',
    orElse: () => null,
  );

  final esimAccessKey = (esimAccessConfig?.apiKey != null && esimAccessConfig!.apiKey.isNotEmpty)
      ? esimAccessConfig.apiKey
      : null;
  final esimGoKey = (esimGoConfig?.apiKey != null && esimGoConfig!.apiKey.isNotEmpty)
      ? esimGoConfig.apiKey
      : null;
  final twilioSid = (twilioConfig?.apiKey != null && twilioConfig!.apiKey.isNotEmpty)
      ? twilioConfig.apiKey
      : null;
  final twilioToken = (twilioConfig?.apiSecret != null && twilioConfig!.apiSecret.isNotEmpty)
      ? twilioConfig.apiSecret
      : null;
  final telnyxKey = (telnyxConfig?.apiKey != null && telnyxConfig!.apiKey.isNotEmpty)
      ? telnyxConfig.apiKey
      : null;

  return MultiSupplierTelecomProvider(
    activeEsimSupplier: activeEsim,
    activeNumbersSupplier: activeNumbers,
    esimAccessCode: esimAccessKey,
    esimGoApiKey: esimGoKey,
    twilioSid: twilioSid,
    twilioToken: twilioToken,
    telnyxApiKey: telnyxKey,
  );
});

final smsActivationRouterProvider = Provider<MultiSupplierActivationRouter>((ref) {
  final firestore = ref.watch(firestoreServiceProvider);
  final configs = ref.watch(appProviderConfigsStreamProvider).value ?? firestore.providerConfigs;

  final smsPoolConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == 'smspool',
    orElse: () => null,
  );
  final fiveSimConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == '5sim',
    orElse: () => null,
  );
  final smsActivateConfig = configs.cast<dynamic>().firstWhere(
    (c) => c.providerName == 'sms_activate',
    orElse: () => null,
  );

  return MultiSupplierActivationRouter(
    smsPoolApiKey: smsPoolConfig?.apiKey,
    fiveSimApiKey: fiveSimConfig?.apiKey,
    smsActivateApiKey: smsActivateConfig?.apiKey,
  );
});
