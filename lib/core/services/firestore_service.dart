import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'paystack_service.dart';
import '../constants/telecom_constants.dart';
import '../../features/wallet/models/wallet_model.dart';
import '../../features/wallet/models/transaction_model.dart';
import '../../features/esim/models/esim_model.dart';
import '../../features/numbers/models/phone_number_model.dart';
import '../../features/numbers/models/sms_activation_model.dart';
import '../../features/sms/models/message_model.dart';
import '../../features/calls/models/call_model.dart';
import '../../features/admin/models/pricing_rule_model.dart';
import '../../features/admin/models/provider_config_model.dart';
import '../../features/admin/models/fraud_alert_model.dart';
import '../../features/admin/models/admin_models.dart';
import '../../features/admin/models/admin_profit_model.dart';
import '../../features/support/models/support_message_model.dart';
import '../../features/wallet/models/withdrawal_method_model.dart';
import '../../features/auth/models/user_model.dart';
import '../../features/notifications/models/notification_model.dart';

class FirestoreService {
  // In-memory reactive state stores for real-time responsiveness
  final Map<String, WalletModel> _wallets = {};
  final List<TransactionModel> _transactions = [];
  final List<ESimOrder> _esimOrders = [];
  final List<RentedNumber> _rentedNumbers = [];
  final List<Conversation> _conversations = [];
  final Map<String, List<SmsMessage>> _messagesByConv = {};
  final List<CallRecord> _callRecords = [];
  final Map<String, int> _packVoiceByUser = {};
  final Map<String, int> _packSmsByUser = {};

  WalletModel _getOrCreateWallet(String userId) {
    if (userId.isEmpty) {
      return WalletModel(
        id: 'wallet-empty',
        userId: '',
        balance: 0.0,
        currency: 'USD',
        isFrozen: false,
        lastUpdatedAt: DateTime.now(),
      );
    }
    return _wallets.putIfAbsent(
      userId,
      () => WalletModel(
        id: 'wallet-$userId',
        userId: userId,
        balance: 0.0,
        currency: 'USD',
        isFrozen: false,
        lastUpdatedAt: DateTime.now(),
      ),
    );
  }

  // Admin Configs & Rules
  final List<PricingRule> _pricingRules = [
    PricingRule(
      id: 'rule-esim-us',
      serviceType: 'esim',
      countryCode: 'US',
      description: 'USA eSIM Tier 1 markup',
      providerCost: 2.20,
      markupPercentage: 50.0,
      fixedMarkup: 1.50,
      finalPrice: 5.00,
      updatedAt: DateTime.now().subtract(const Duration(days: 10)),
    ),
    PricingRule(
      id: 'rule-num-gb',
      serviceType: 'number',
      countryCode: 'GB',
      description: 'UK Mobile Monthly numbers',
      providerCost: 2.20,
      markupPercentage: 60.0,
      fixedMarkup: 1.50,
      finalPrice: 5.00,
      updatedAt: DateTime.now().subtract(const Duration(days: 8)),
    ),
    PricingRule(
      id: 'rule-sms-global',
      serviceType: 'sms',
      countryCode: 'GLOBAL',
      description: 'Outbound standard SMS per message',
      providerCost: 0.0075,
      markupPercentage: 100.0,
      fixedMarkup: 0.005,
      finalPrice: 0.02,
      updatedAt: DateTime.now().subtract(const Duration(days: 15)),
    ),
    PricingRule(
      id: 'rule-call-us',
      serviceType: 'call',
      countryCode: 'US',
      description: 'Voice per minute termination (US)',
      providerCost: 0.008,
      markupPercentage: 80.0,
      fixedMarkup: 0.01,
      finalPrice: 0.03,
      updatedAt: DateTime.now().subtract(const Duration(days: 12)),
    ),
  ];

  final List<ProviderConfigModel> _providerConfigs = [
    ProviderConfigModel(
      id: 'prov-esimaccess',
      providerName: 'esim_access',
      displayName: 'eSIM Access Global API',
      serviceType: 'esim',
      status: ProviderEnvStatus.active,
      apiKey: '',
      secretKeyRef: 'projects/simsdey/secrets/esim_access_code',
      webhookEndpoint:
          'https://us-central1-simsdey.cloudfunctions.net/esimAccessWebhook',
      isDefault: true,
      supportedCountries: [
        'US',
        'GB',
        'CA',
        'DE',
        'FR',
        'ES',
        'IT',
        'JP',
        'AU',
        'BR',
        'MX',
        'ZA',
        'CH',
        'TR',
        'AE',
        'SG',
        'TH',
        'IN',
        'KR',
        'NG',
        'GH',
        'KE',
        'EG',
        'PH',
        'VN',
        'ID',
        'MY',
        'SA',
        'NZ',
        'AR',
      ],
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
    ProviderConfigModel(
      id: 'prov-esimgo',
      providerName: 'esim_go',
      displayName: 'eSIM Go Digital Connectivity API',
      serviceType: 'esim',
      status: ProviderEnvStatus.testing,
      secretKeyRef: 'projects/simsdey/secrets/esim_go_api_key',
      webhookEndpoint:
          'https://us-central1-simsdey.cloudfunctions.net/esimGoWebhook',
      isDefault: false,
      supportedCountries: [
        'US',
        'GB',
        'CA',
        'DE',
        'FR',
        'ES',
        'IT',
        'JP',
        'AU',
        'BR',
        'MX',
        'ZA',
        'CH',
        'TR',
        'AE',
        'SG',
        'TH',
        'IN',
        'KR',
        'NG',
      ],
      updatedAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    ProviderConfigModel(
      id: 'prov-telnyx',
      providerName: 'telnyx',
      displayName: 'Telnyx Global Telecommunications',
      serviceType: 'numbers,sms,voice',
      status: ProviderEnvStatus.active,
      secretKeyRef: 'projects/simsdey/secrets/telnyx_api_key',
      apiKey: '',
      apiSecret: '',
      webhookEndpoint:
          'https://simsdey-telecom.jmorris547.workers.dev/webhooks/sms',
      isDefault: true,
      supportedCountries: [
        'US',
        'GB',
        'CA',
        'DE',
        'FR',
        'ES',
        'IT',
        'AU',
        'NL',
        'SG',
        'NG',
        'MX',
        'BR',
        'IE',
        'SE',
        'CH',
        'ZA',
        'NZ',
        'BE',
        'PL',
      ],
      updatedAt: DateTime.now(),
    ),
    ProviderConfigModel(
      id: 'prov-paystack',
      providerName: 'paystack',
      displayName: 'Paystack Payment Gateway (Ghana Cedis & Cards)',
      serviceType: 'payment',
      status: ProviderEnvStatus.active,
      secretKeyRef: 'projects/simsdey/secrets/paystack_secret',
      apiKey: '',
      apiSecret: '',
      webhookEndpoint:
          'https://us-central1-simsdey.cloudfunctions.net/paystackWebhook',
      isDefault: true,
      supportedCountries: ['GH', 'NG', 'ZA', 'KE'],
      updatedAt: DateTime.now(),
    ),
    ProviderConfigModel(
      id: 'prov-5sim',
      providerName: '5sim',
      displayName: '5SIM Global Activations API',
      serviceType: 'sms_activation',
      status: ProviderEnvStatus.active,
      secretKeyRef: 'projects/simsdey/secrets/5sim_key',
      apiKey: '',
      apiSecret: '',
      webhookEndpoint:
          'https://us-central1-simsdey.cloudfunctions.net/5simWebhook',
      isDefault: false,
      supportedCountries: ['US', 'GB', 'DE', 'FR', 'NL', 'PL', 'RO'],
      updatedAt: DateTime.now(),
    ),
    ProviderConfigModel(
      id: 'prov-herosms',
      providerName: 'herosms',
      displayName: 'Hero-SMS Global API (WhatsApp & Global OTP)',
      serviceType: 'sms_activation',
      status: ProviderEnvStatus.active,
      secretKeyRef: 'projects/simsdey/secrets/herosms_key',
      apiKey: '',
      apiSecret: '',
      webhookEndpoint: '',
      isDefault: true,
      supportedCountries: ['US', 'GB', 'CA', 'DE'],
      updatedAt: DateTime.now(),
    ),
    ProviderConfigModel(
      id: 'prov-smsactivate',
      providerName: 'sms_activate',
      displayName: 'Hero-SMS / Legacy SMS-Activate Alias',
      serviceType: 'sms_activation',
      status: ProviderEnvStatus.active,
      secretKeyRef: 'projects/simsdey/secrets/sms_activate_key',
      apiKey: '',
      apiSecret: '',
      webhookEndpoint:
          'https://us-central1-simsdey.cloudfunctions.net/smsActivateWebhook',
      isDefault: false,
      supportedCountries: ['US', 'GB', 'CA', 'DE'],
      updatedAt: DateTime.now().subtract(const Duration(days: 4)),
    ),
  ];

  final List<FraudAlertModel> _fraudAlerts = [];
  final List<VerificationRequest> _verificationRequests = [];
  final List<SupportMessage> _supportMessages = [];
  final List<SupportChatSession> _supportSessions = [];
  final List<SmsActivationOrder> _smsActivations = [];
  final List<WithdrawalMethodModel> _withdrawalMethods = [];
  final List<UserModel> _users = [];
  final List<NotificationModel> _notifications = [];
  final List<BroadcastNotificationModel> _broadcasts = [];
  List<String> _phoneWithdrawalCountries = ['GH'];

  // Stream Controllers
  final _walletController = StreamController<WalletModel>.broadcast();
  final _transactionsController =
      StreamController<List<TransactionModel>>.broadcast();
  final _esimsController = StreamController<List<ESimOrder>>.broadcast();
  final _numbersController = StreamController<List<RentedNumber>>.broadcast();
  final _conversationsController =
      StreamController<List<Conversation>>.broadcast();
  final _messagesController =
      StreamController<Map<String, List<SmsMessage>>>.broadcast();
  final _callsController = StreamController<List<CallRecord>>.broadcast();
  final _smsActivationsController =
      StreamController<List<SmsActivationOrder>>.broadcast();
  final _supportMessagesController =
      StreamController<List<SupportMessage>>.broadcast();
  final _supportSessionsController =
      StreamController<List<SupportChatSession>>.broadcast();
  final _withdrawalMethodsController =
      StreamController<List<WithdrawalMethodModel>>.broadcast();
  final _phoneWithdrawalCountriesController =
      StreamController<List<String>>.broadcast();
  final _usersController = StreamController<List<UserModel>>.broadcast();
  final _notificationsController =
      StreamController<List<NotificationModel>>.broadcast();
  final _broadcastsController =
      StreamController<List<BroadcastNotificationModel>>.broadcast();

  // Admin Stream Controllers
  final _pricingRulesController =
      StreamController<List<PricingRule>>.broadcast();
  final _providerConfigsController =
      StreamController<List<ProviderConfigModel>>.broadcast();
  final _fraudAlertsController =
      StreamController<List<FraudAlertModel>>.broadcast();
  final _verificationsController =
      StreamController<List<VerificationRequest>>.broadcast();
  final _adminProfitController = StreamController<AdminProfitModel>.broadcast();
  double _adminWithdrawnProfit = 0.0;
  List<String> _authorizedWithdrawalAdmins = [];
  final _authorizedAdminsController =
      StreamController<List<String>>.broadcast();

  double _withdrawalFeePercentage = 1.5;
  final _withdrawalFeeController = StreamController<double>.broadcast();

  double _usdToGhsRate = PaystackService.defaultUsdToGhsRate;
  final _fxRateController = StreamController<double>.broadcast();

  Map<String, String> _socialLinks = {
    'instagram': 'https://instagram.com',
    'facebook': 'https://facebook.com',
    'x': 'https://x.com',
    'tiktok': 'https://tiktok.com',
    'telegram': 'https://t.me',
  };
  final _socialLinksController =
      StreamController<Map<String, String>>.broadcast();

  String _supportEmail = 'support@simsdey.com';
  final _supportEmailController = StreamController<String>.broadcast();

  FirestoreService() {
    _broadcastAll();
    _initProviderConfigsPersistence();
    _initAdminProfitPersistence();
  }

  Future<void> _initAdminProfitPersistence() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _adminWithdrawnProfit = prefs.getDouble('admin_withdrawn_profit') ?? 0.0;
      final cachedEmails = prefs.getStringList(
        'admin_authorized_withdrawal_emails',
      );
      if (cachedEmails != null && cachedEmails.isNotEmpty) {
        _authorizedWithdrawalAdmins = cachedEmails;
        _authorizedAdminsController.add(
          List.unmodifiable(_authorizedWithdrawalAdmins),
        );
      }
      _withdrawalFeePercentage =
          prefs.getDouble('admin_withdrawal_fee_pct') ?? 1.5;
      final cachedFxRate = prefs.getDouble('admin_usd_to_ghs_rate');
      if (cachedFxRate != null && cachedFxRate > 0) {
        _usdToGhsRate = cachedFxRate;
        PaystackService.setLiveUsdToGhsRate(cachedFxRate);
      }
      _supportEmail =
          prefs.getString('admin_support_email') ?? 'support@simsdey.com';
      final cachedIg = prefs.getString('admin_social_ig');
      final cachedFb = prefs.getString('admin_social_fb');
      final cachedX = prefs.getString('admin_social_x');
      final cachedTt = prefs.getString('admin_social_tt');
      final cachedTg = prefs.getString('admin_social_tg');
      if (cachedIg != null ||
          cachedFb != null ||
          cachedX != null ||
          cachedTt != null ||
          cachedTg != null) {
        _socialLinks = {
          'instagram': cachedIg ?? _socialLinks['instagram']!,
          'facebook': cachedFb ?? _socialLinks['facebook']!,
          'x': cachedX ?? _socialLinks['x']!,
          'tiktok': cachedTt ?? _socialLinks['tiktok']!,
          'telegram': cachedTg ?? _socialLinks['telegram']!,
        };
      }
      _withdrawalFeeController.add(_withdrawalFeePercentage);
      _fxRateController.add(_usdToGhsRate);
      _socialLinksController.add(Map.unmodifiable(_socialLinks));
      _supportEmailController.add(_supportEmail);
      _adminProfitController.add(getAdminProfitSummary());
    } catch (_) {}

    if (Firebase.apps.isNotEmpty) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('admin_stats')
            .doc('profit')
            .get();
        if (doc.exists && doc.data() != null) {
          final cloudWithdrawn = (doc.data()!['withdrawnProfit'] as num?)
              ?.toDouble();
          if (cloudWithdrawn != null &&
              cloudWithdrawn >= _adminWithdrawnProfit) {
            _adminWithdrawnProfit = cloudWithdrawn;
            _adminProfitController.add(getAdminProfitSummary());
          }
        }
      } catch (_) {}

      try {
        final permDoc = await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('withdrawal_permissions')
            .get();
        if (permDoc.exists && permDoc.data() != null) {
          final list = (permDoc.data()!['authorizedEmails'] as List<dynamic>?)
              ?.map((e) => e.toString().trim().toLowerCase())
              .where((e) => e.isNotEmpty)
              .toList();
          if (list != null && list.isNotEmpty) {
            _authorizedWithdrawalAdmins = list;
            _authorizedAdminsController.add(
              List.unmodifiable(_authorizedWithdrawalAdmins),
            );
          }
          final fee =
              (permDoc.data()!['withdrawalFeePercentage'] as num?)
                  ?.toDouble() ??
              (permDoc.data()!['feePercentage'] as num?)?.toDouble();
          if (fee != null && fee >= 0) {
            _withdrawalFeePercentage = fee;
            _withdrawalFeeController.add(_withdrawalFeePercentage);
          }
        }
      } catch (_) {}

      try {
        FirebaseFirestore.instance
            .collection('admin_stats')
            .doc('profit')
            .snapshots()
            .listen((snap) {
              if (snap.exists && snap.data() != null) {
                final cloudWithdrawn = (snap.data()!['withdrawnProfit'] as num?)
                    ?.toDouble();
                if (cloudWithdrawn != null &&
                    cloudWithdrawn != _adminWithdrawnProfit) {
                  _adminWithdrawnProfit = cloudWithdrawn;
                  _adminProfitController.add(getAdminProfitSummary());
                }
              }
            });
      } catch (_) {}

      try {
        final fxDoc = await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('fx_rates')
            .get();
        if (fxDoc.exists && fxDoc.data() != null) {
          final rate = (fxDoc.data()!['usdToGhsRate'] as num?)?.toDouble();
          if (rate != null && rate > 0) {
            _usdToGhsRate = rate;
            PaystackService.setLiveUsdToGhsRate(rate);
            _fxRateController.add(rate);
          }
        }
      } catch (_) {}

      try {
        FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('fx_rates')
            .snapshots()
            .listen((snap) {
              if (snap.exists && snap.data() != null) {
                final rate = (snap.data()!['usdToGhsRate'] as num?)?.toDouble();
                if (rate != null && rate > 0 && rate != _usdToGhsRate) {
                  _usdToGhsRate = rate;
                  PaystackService.setLiveUsdToGhsRate(rate);
                  _fxRateController.add(rate);
                }
              }
            });
      } catch (_) {}

      try {
        FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('withdrawal_permissions')
            .snapshots()
            .listen((snap) {
              if (snap.exists && snap.data() != null) {
                final fee =
                    (snap.data()!['withdrawalFeePercentage'] as num?)
                        ?.toDouble() ??
                    (snap.data()!['feePercentage'] as num?)?.toDouble();
                if (fee != null && fee >= 0) {
                  _withdrawalFeePercentage = fee;
                  _withdrawalFeeController.add(_withdrawalFeePercentage);
                }
              }
            });
      } catch (_) {}

      try {
        FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('app_downloads')
            .snapshots()
            .listen((snap) {
              if (snap.exists && snap.data() != null) {
                final data = snap.data()!;
                _socialLinks = {
                  'instagram':
                      data['instagramUrl']?.toString() ??
                      _socialLinks['instagram']!,
                  'facebook':
                      data['facebookUrl']?.toString() ??
                      _socialLinks['facebook']!,
                  'x': data['xUrl']?.toString() ?? _socialLinks['x']!,
                  'tiktok':
                      data['tiktokUrl']?.toString() ?? _socialLinks['tiktok']!,
                  'telegram':
                      data['telegramUrl']?.toString() ??
                      _socialLinks['telegram']!,
                };
                _socialLinksController.add(Map.unmodifiable(_socialLinks));
              }
            });
      } catch (_) {}

      try {
        FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('support_email')
            .snapshots()
            .listen((snap) {
              if (snap.exists && snap.data() != null) {
                final email =
                    snap.data()!['supportEmail']?.toString() ??
                    snap.data()!['email']?.toString();
                if (email != null &&
                    email.isNotEmpty &&
                    email != _supportEmail) {
                  _supportEmail = email.trim().toLowerCase();
                  _supportEmailController.add(_supportEmail);
                }
              }
            });
      } catch (_) {}
    }
  }

  static bool _isRetiredProvider(ProviderConfigModel p) {
    final hay =
        '${p.providerName} ${p.id} ${p.displayName}'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return hay.contains('pvadeals') ||
        hay.contains('smspool') ||
        hay.contains('grizzlysms') ||
        hay.contains('twilio');
  }

  Future<void> _initProviderConfigsPersistence() async {
    // 1. Instantly load locally cached configs from SharedPreferences for fast startup
    try {
      final prefs = await SharedPreferences.getInstance();
      for (int i = 0; i < _providerConfigs.length; i++) {
        final prov = _providerConfigs[i];
        final raw =
            prefs.getString('provider_config_${prov.id}') ??
            prefs.getString('provider_config_${prov.providerName}');
        if (raw != null && raw.isNotEmpty) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final cachedProv = ProviderConfigModel.fromMap(map, prov.id);
          // Preserve active key if local cache was empty
          if (cachedProv.apiKey.isEmpty && prov.apiKey.isNotEmpty) {
            _providerConfigs[i] = cachedProv.copyWith(
              apiKey: prov.apiKey,
              status: prov.status,
            );
          } else {
            _providerConfigs[i] = cachedProv;
          }
        }
      }
      _providerConfigsController.add(List.unmodifiable(_providerConfigs));
    } catch (e) {
      debugPrint(
        '[FirestoreService] SharedPreferences provider config init error: $e',
      );
    }

    // 2. Fetch latest live cloud configs from Cloud Firestore
    if (Firebase.apps.isNotEmpty) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('provider_configs')
            .get();
        if (snap.docs.isNotEmpty) {
          for (final doc in snap.docs) {
            final cloudProv = ProviderConfigModel.fromMap(doc.data(), doc.id);
            if (_isRetiredProvider(cloudProv)) {
              doc.reference.delete().catchError((_) {});
              continue;
            }
            final idx = _providerConfigs.indexWhere(
              (p) =>
                  p.id == cloudProv.id ||
                  p.providerName == cloudProv.providerName,
            );
            if (idx != -1) {
              // Preserve active key if cloud doc was empty
              if (cloudProv.apiKey.isEmpty &&
                  _providerConfigs[idx].apiKey.isNotEmpty) {
                _providerConfigs[idx] = cloudProv.copyWith(
                  apiKey: _providerConfigs[idx].apiKey,
                  status: _providerConfigs[idx].status,
                );
              } else {
                _providerConfigs[idx] = cloudProv;
              }
            } else {
              _providerConfigs.add(cloudProv);
            }
          }
          _providerConfigsController.add(List.unmodifiable(_providerConfigs));
        }
      } catch (e) {
        debugPrint(
          '[FirestoreService] Cloud Firestore provider configs fetch error: $e',
        );
      }
    }

    // 3. Sync Paystack keys if configured
    final paystackProv = _providerConfigs
        .cast<ProviderConfigModel?>()
        .firstWhere((p) => p?.providerName == 'paystack', orElse: () => null);
    if (paystackProv != null) {
      PaystackService.syncFromProviderConfig(paystackProv);
    }
  }

  void _broadcastAll() {
    _transactionsController.add(List.unmodifiable(_transactions));
    _esimsController.add(List.unmodifiable(_esimOrders));
    _numbersController.add(List.unmodifiable(_rentedNumbers));
    _conversationsController.add(List.unmodifiable(_conversations));
    _callsController.add(List.unmodifiable(_callRecords));
    _pricingRulesController.add(List.unmodifiable(_pricingRules));
    _providerConfigsController.add(List.unmodifiable(_providerConfigs));
    _fraudAlertsController.add(List.unmodifiable(_fraudAlerts));
    _verificationsController.add(List.unmodifiable(_verificationRequests));
    _smsActivationsController.add(List.unmodifiable(_smsActivations));
    _supportMessagesController.add(List.unmodifiable(_supportMessages));
    _supportSessionsController.add(List.unmodifiable(_supportSessions));
    _withdrawalMethodsController.add(List.unmodifiable(_withdrawalMethods));
    _phoneWithdrawalCountriesController.add(
      List.unmodifiable(_phoneWithdrawalCountries),
    );
    _usersController.add(List.unmodifiable(_users));
    _notificationsController.add(List.unmodifiable(_notifications));
  }

  // Reactive Streams (Yield immediately on listen, never hang in loading state)
  Stream<WalletModel> watchWallet(String userId) async* {
    if (userId.isEmpty) {
      yield _getOrCreateWallet('');
      return;
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('wallets')
            .doc(userId)
            .snapshots()
            .map((doc) {
              if (doc.exists && doc.data() != null) {
                final wallet = WalletModel.fromMap(doc.data()!, doc.id);
                _wallets[userId] = wallet;
                return wallet;
              }
              return _getOrCreateWallet(userId);
            });
        return;
      } catch (e) {
        debugPrint('watchWallet firestore stream: $e');
      }
    }
    yield _getOrCreateWallet(userId);
    yield* _walletController.stream.where((w) => w.userId == userId);
  }

  Stream<List<UserModel>> watchAllUsers() async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('users')
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => UserModel.fromMap(d.data(), d.id))
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('watchAllUsers firestore stream: $e');
      }
    }
    yield List.unmodifiable(_users);
    yield* _usersController.stream;
  }

  Stream<List<TransactionModel>> watchTransactions(String userId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('transactions')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((snap) {
              final list = snap.docs
                  .map((d) => TransactionModel.fromMap(d.data(), d.id))
                  .toList();
              list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
              return list;
            });
        return;
      } catch (e) {
        debugPrint('watchTransactions firestore stream: $e');
      }
    }
    yield List.unmodifiable(
      _transactions.where((t) => t.userId == userId).toList(),
    );
    yield* _transactionsController.stream.map(
      (list) => list.where((t) => t.userId == userId).toList(),
    );
  }

  Stream<List<ESimOrder>> watchESims(String userId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('esim_orders')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => ESimOrder.fromMap(d.data(), d.id))
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('watchESims firestore stream: $e');
      }
    }
    yield List.unmodifiable(
      _esimOrders.where((o) => o.userId == userId).toList(),
    );
    yield* _esimsController.stream.map(
      (list) => list.where((o) => o.userId == userId).toList(),
    );
  }

  Stream<List<RentedNumber>> watchRentedNumbers(String userId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('phone_numbers')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => RentedNumber.fromMap(d.data(), d.id))
                  .where((n) => n.status != NumberStatus.cancelled)
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('watchRentedNumbers firestore stream: $e');
      }
    }
    yield List.unmodifiable(
      _rentedNumbers
          .where((n) => n.userId == userId && n.status != NumberStatus.cancelled)
          .toList(),
    );
    yield* _numbersController.stream.map(
      (list) => list
          .where((n) => n.userId == userId && n.status != NumberStatus.cancelled)
          .toList(),
    );
  }

  Stream<List<Conversation>> watchConversations(String userId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('conversations')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((snap) {
              final list = snap.docs
                  .map((d) => Conversation.fromMap(d.data(), d.id))
                  .toList()
                ..sort(
                  (a, b) => b.lastMessageTimestamp.compareTo(
                    a.lastMessageTimestamp,
                  ),
                );
              return list;
            });
        return;
      } catch (e) {
        debugPrint('watchConversations firestore stream: $e');
      }
    }
    yield List.unmodifiable(
      _conversations.where((c) => c.userId == userId).toList(),
    );
    yield* _conversationsController.stream.map(
      (list) => list.where((c) => c.userId == userId).toList(),
    );
  }

  Stream<List<SmsMessage>> watchMessages(
    String userId,
    String conversationId,
  ) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('messages')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((snap) {
              final list = snap.docs
                  .map((d) => SmsMessage.fromMap(d.data(), d.id))
                  .where((m) => m.conversationId == conversationId)
                  .toList()
                ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
              return list;
            });
        return;
      } catch (e) {
        debugPrint('watchMessages firestore stream: $e');
      }
    }
    yield List.unmodifiable(_messagesByConv[conversationId] ?? []);
    yield* _messagesController.stream.map(
      (map) => List<SmsMessage>.unmodifiable(map[conversationId] ?? []),
    );
  }

  Stream<List<CallRecord>> watchCallRecords(String userId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('calls')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((snap) {
              final list = snap.docs
                  .map((d) => CallRecord.fromMap(d.data(), d.id))
                  .toList()
                ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
              return list;
            });
        return;
      } catch (e) {
        debugPrint('watchCallRecords firestore stream: $e');
      }
    }
    yield List.unmodifiable(
      _callRecords.where((c) => c.userId == userId).toList(),
    );
    yield* _callsController.stream.map(
      (list) => list.where((c) => c.userId == userId).toList(),
    );
  }

  Stream<CallRecord?> watchCallRecord(String callId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('calls')
            .doc(callId)
            .snapshots()
            .map(
              (snap) => snap.exists && snap.data() != null
                  ? CallRecord.fromMap(snap.data()!, snap.id)
                  : null,
            );
        return;
      } catch (e) {
        debugPrint('watchCallRecord firestore stream: $e');
      }
    }
    for (final r in _callRecords) {
      if (r.id == callId) {
        yield r;
        break;
      }
    }
  }

  Stream<List<PricingRule>> watchPricingRules() async* {
    yield List.unmodifiable(_pricingRules);
    yield* _pricingRulesController.stream;
  }

  Stream<List<ProviderConfigModel>> watchProviderConfigs() async* {
    yield List.unmodifiable(_providerConfigs);

    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('provider_configs')
            .snapshots()
            .handleError((e) {
              debugPrint('watchProviderConfigs firestore stream error: $e');
            })
            .map((snapshot) {
              final firestoreConfigs = snapshot.docs
                  .map((doc) => ProviderConfigModel.fromMap(doc.data(), doc.id))
                  .toList();

              final merged = List<ProviderConfigModel>.from(_providerConfigs);
              for (final fc in firestoreConfigs) {
                if (_isRetiredProvider(fc)) {
                  continue;
                }
                final idx = merged.indexWhere(
                  (p) => p.id == fc.id || p.providerName == fc.providerName,
                );
                if (idx != -1) {
                  if (fc.apiKey.isEmpty && merged[idx].apiKey.isNotEmpty) {
                    merged[idx] = fc.copyWith(
                      apiKey: merged[idx].apiKey,
                      status: merged[idx].status,
                    );
                  } else {
                    merged[idx] = fc;
                  }
                } else {
                  merged.add(fc);
                }
              }

              // Keep in-memory cache synchronized
              for (final item in merged) {
                final idx = _providerConfigs.indexWhere(
                  (p) => p.id == item.id || p.providerName == item.providerName,
                );
                if (idx != -1) {
                  _providerConfigs[idx] = item;
                } else {
                  _providerConfigs.add(item);
                }
              }

              // Keep PaystackService keys in sync
              final paystack = merged.cast<ProviderConfigModel?>().firstWhere(
                (p) => p?.providerName == 'paystack',
                orElse: () => null,
              );
              if (paystack != null &&
                  (paystack.apiSecret.isNotEmpty ||
                      paystack.apiKey.isNotEmpty)) {
                PaystackService.syncFromProviderConfig(paystack);
              }

              return List.unmodifiable(merged);
            });
        return;
      } catch (e) {
        debugPrint('watchProviderConfigs firestore stream error: $e');
      }
      yield List.unmodifiable(_providerConfigs);
    }

    yield* _providerConfigsController.stream;
  }

  List<ProviderConfigModel> get providerConfigs =>
      List.unmodifiable(_providerConfigs);

  Stream<List<FraudAlertModel>> watchFraudAlerts() async* {
    yield List.unmodifiable(_fraudAlerts);
    yield* _fraudAlertsController.stream;
  }

  Stream<List<VerificationRequest>> watchVerificationRequests() async* {
    yield List.unmodifiable(_verificationRequests);
    yield* _verificationsController.stream;
  }

  /// Applies an atomic wallet balance delta in Cloud Firestore so balances
  /// cannot diverge from stale in-memory state across sessions or devices.
  Future<WalletModel?> _applyFirestoreWalletDelta({
    required String userId,
    required double delta,
    required TransactionModel tx,
    bool createIfMissing = false,
    bool clampAtZero = false,
    bool ignoreFrozen = false,
  }) async {
    final db = FirebaseFirestore.instance;
    final walletRef = db.collection('wallets').doc(userId);
    final txRef = db.collection('transactions').doc(tx.id);

    if (createIfMissing) {
      final preSnap = await walletRef.get();
      if (!preSnap.exists) {
        await walletRef.set({
          'userId': userId,
          'balance': 0.0,
          'currency': 'USD',
          'isFrozen': false,
          'lastUpdatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    return db.runTransaction<WalletModel?>((transaction) async {
      final wDoc = await transaction.get(walletRef);
      if (!wDoc.exists || wDoc.data() == null) {
        return null;
      }
      final data = wDoc.data()!;
      if (!ignoreFrozen && data['isFrozen'] == true) {
        return null;
      }
      final currentBal = (data['balance'] as num?)?.toDouble() ?? 0.0;
      if (!clampAtZero && delta < 0 && currentBal + 0.0001 < -delta) {
        return null;
      }
      final rawNext = currentBal + delta;
      final nextBal = rawNext <= 0.0
          ? 0.0
          : (rawNext * 100).roundToDouble() / 100.0;

      transaction.update(walletRef, {
        'balance': nextBal,
        'lastUpdatedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(txRef, tx.toMap());

      final parsed = WalletModel.fromMap(data, wDoc.id);
      return WalletModel(
        id: parsed.id,
        userId: parsed.userId.isNotEmpty ? parsed.userId : userId,
        balance: nextBal,
        currency: parsed.currency,
        isFrozen: parsed.isFrozen,
        lastUpdatedAt: DateTime.now(),
      );
    });
  }

  // Wallet Operations (Atomic Multi-Tenant Simulation & Firestore Sync)
  Future<bool> depositWallet({
    required String userId,
    required double amount,
    required String paymentMethod,
  }) async {
    if (amount <= 0 || userId.isEmpty) return false;
    await Future.delayed(const Duration(milliseconds: 300));

    final tx = TransactionModel(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      type: TransactionType.deposit,
      amount: amount,
      status: 'completed',
      description: 'Deposit via $paymentMethod',
      createdAt: DateTime.now(),
    );

    if (Firebase.apps.isNotEmpty) {
      try {
        final updated = await _applyFirestoreWalletDelta(
          userId: userId,
          delta: amount,
          tx: tx,
          createIfMissing: true,
        );
        if (updated == null) return false;

        _wallets[userId] = updated;
        _transactions.insert(0, tx);
        _walletController.add(updated);
        _transactionsController.add(List.unmodifiable(_transactions));
      } catch (e) {
        debugPrint('depositWallet firestore sync: $e');
        return false;
      }
    } else {
      final current = _getOrCreateWallet(userId);
      if (current.isFrozen) return false;
      final newBalance = current.balance + amount;
      final updated = current.copyWith(
        balance: (newBalance * 100).roundToDouble() / 100.0,
        lastUpdatedAt: DateTime.now(),
      );
      _wallets[userId] = updated;
      _transactions.insert(0, tx);
      _walletController.add(updated);
      _transactionsController.add(List.unmodifiable(_transactions));
    }

    // Trigger global notification
    addNotification(
      NotificationModel(
        id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        title: 'Wallet Funded',
        body:
            'Successfully added \$${amount.toStringAsFixed(2)} USD via $paymentMethod.',
        type: 'deposit',
        createdAt: DateTime.now(),
        actionRoute: '/wallet',
      ),
    );

    return true;
  }

  Future<bool> deductWallet({
    required String userId,
    required double amount,
    required TransactionType type,
    required String description,
    String? referenceId,
    double fee = 0.0,
  }) async {
    if (userId.isEmpty || amount < 0) return false;

    final tx = TransactionModel(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      type: type,
      amount: amount,
      status: 'completed',
      description: description,
      referenceId: referenceId,
      createdAt: DateTime.now(),
      fee: fee,
    );

    if (Firebase.apps.isNotEmpty) {
      try {
        final updated = await _applyFirestoreWalletDelta(
          userId: userId,
          delta: -amount,
          tx: tx,
        );
        if (updated == null) return false;

        _wallets[userId] = updated;
        _transactions.insert(0, tx);
        _walletController.add(updated);
        _transactionsController.add(List.unmodifiable(_transactions));
        return true;
      } catch (e) {
        debugPrint('deductWallet firestore transaction: $e');
        return false;
      }
    }

    final current = _getOrCreateWallet(userId);
    if (current.isFrozen) return false;
    if (current.balance + 0.0001 < amount) return false;

    final newBalance = current.balance - amount;
    final clampedBalance =
        newBalance <= 0.0 ? 0.0 : (newBalance * 100).roundToDouble() / 100.0;
    final updated = current.copyWith(
      balance: clampedBalance,
      lastUpdatedAt: DateTime.now(),
    );
    _wallets[userId] = updated;
    _transactions.insert(0, tx);

    _walletController.add(updated);
    _transactionsController.add(List.unmodifiable(_transactions));
    return true;
  }

  Future<bool> withdrawWallet({
    required String userId,
    required double amount,
    required String destination,
    required String reference,
    double fee = 0.0,
  }) async {
    return deductWallet(
      userId: userId,
      amount: amount,
      type: TransactionType.withdrawal,
      description: 'Withdrawal to $destination',
      referenceId: reference,
      fee: fee,
    );
  }

  Future<void> updateUserAccountStatus(
    String userId,
    AccountStatus status, {
    String? reason,
  }) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx != -1) {
      _users[idx] = _users[idx].copyWith(
        accountStatus: status,
        complianceNotes: reason ?? _users[idx].complianceNotes,
        blockReason: reason ?? _users[idx].blockReason,
      );
      _usersController.add(List.unmodifiable(_users));
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        final updateData = <String, dynamic>{'accountStatus': status.name};
        if (reason != null && reason.isNotEmpty) {
          updateData['complianceNotes'] = reason;
          updateData['blockReason'] = reason;
          updateData['blockedAt'] = DateTime.now().toIso8601String();
        }
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .update(updateData);
      } catch (e) {
        debugPrint('updateUserAccountStatus firestore: $e');
      }
    }
  }

  Future<void> submitSupportAppeal(Map<String, dynamic> appealData) async {
    if (Firebase.apps.isNotEmpty) {
      try {
        final appealId =
            appealData['id'] as String? ??
            'appeal-${DateTime.now().millisecondsSinceEpoch}';
        await FirebaseFirestore.instance
            .collection('support_appeals')
            .doc(appealId)
            .set(appealData, SetOptions(merge: true));
      } catch (e) {
        debugPrint('submitSupportAppeal firestore: $e');
      }
    }
  }

  Future<void> adjustUserBalance(
    String userId,
    double amount,
    String reason,
  ) async {
    final tx = TransactionModel(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      userId: userId,
      type: amount >= 0 ? TransactionType.deposit : TransactionType.withdrawal,
      amount: amount.abs(),
      status: 'completed',
      description: 'Admin balance adjustment: $reason',
      createdAt: DateTime.now(),
    );

    if (Firebase.apps.isNotEmpty) {
      try {
        final updated = await _applyFirestoreWalletDelta(
          userId: userId,
          delta: amount,
          tx: tx,
          createIfMissing: amount > 0,
          clampAtZero: true,
          ignoreFrozen: true,
        );
        if (updated != null) {
          _wallets[userId] = updated;
          _transactions.insert(0, tx);
          _walletController.add(updated);
          _transactionsController.add(List.unmodifiable(_transactions));
        }
      } catch (e) {
        debugPrint('adjustUserBalance firestore: $e');
      }
    } else {
      final currentWallet = _getOrCreateWallet(userId);
      final newBalance =
          ((currentWallet.balance + amount) * 100).roundToDouble() / 100.0;
      final updated = currentWallet.copyWith(
        balance: newBalance < 0 ? 0.0 : newBalance,
        lastUpdatedAt: DateTime.now(),
      );
      _wallets[userId] = updated;
      _walletController.add(updated);
      _transactions.insert(0, tx);
      _transactionsController.add(List.unmodifiable(_transactions));
    }

    addNotification(
      NotificationModel(
        id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        title: amount >= 0
            ? 'Wallet Credited by Admin'
            : 'Wallet Adjusted by Admin',
        body:
            'Your balance was adjusted by \$${amount.abs().toStringAsFixed(2)} USD ($reason).',
        type: 'deposit',
        createdAt: DateTime.now(),
        actionRoute: '/wallet',
      ),
    );
  }

  // Withdrawal / Payout Method Operations (Stored globally in Cloud Firestore)
  Stream<List<WithdrawalMethodModel>> watchWithdrawalMethods(
    String userId,
  ) async* {
    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('withdrawal_methods')
            .orderBy('createdAt', descending: true)
            .snapshots()
            .map((snapshot) {
              return snapshot.docs.map((doc) {
                return WithdrawalMethodModel.fromMap(doc.data());
              }).toList();
            });
        return;
      } catch (e) {
        debugPrint('[FirestoreService] Error watching withdrawal methods: $e');
      }
    }
    // Fallback stream for unit tests and offline fast responsiveness
    yield List.unmodifiable(
      _withdrawalMethods.where((m) => m.userId == userId).toList(),
    );
    yield* _withdrawalMethodsController.stream.map(
      (list) => list.where((m) => m.userId == userId).toList(),
    );
  }

  Future<void> saveWithdrawalMethod(WithdrawalMethodModel method) async {
    _withdrawalMethods.removeWhere((m) => m.id == method.id);
    if (method.isDefault) {
      for (int i = 0; i < _withdrawalMethods.length; i++) {
        if (_withdrawalMethods[i].userId == method.userId) {
          _withdrawalMethods[i] = _withdrawalMethods[i].copyWith(
            isDefault: false,
          );
        }
      }
    }
    _withdrawalMethods.insert(0, method);
    _withdrawalMethodsController.add(List.unmodifiable(_withdrawalMethods));

    if (Firebase.apps.isNotEmpty && method.userId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(method.userId)
            .collection('withdrawal_methods')
            .doc(method.id)
            .set(method.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('[FirestoreService] Error saving withdrawal method: $e');
      }
    }
  }

  Future<void> deleteWithdrawalMethod(String userId, String methodId) async {
    _withdrawalMethods.removeWhere(
      (m) => m.id == methodId && m.userId == userId,
    );
    _withdrawalMethodsController.add(List.unmodifiable(_withdrawalMethods));

    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('withdrawal_methods')
            .doc(methodId)
            .delete();
      } catch (e) {
        debugPrint('[FirestoreService] Error deleting withdrawal method: $e');
      }
    }
  }

  Future<void> setDefaultWithdrawalMethod(
    String userId,
    String methodId,
  ) async {
    for (int i = 0; i < _withdrawalMethods.length; i++) {
      if (_withdrawalMethods[i].userId == userId) {
        _withdrawalMethods[i] = _withdrawalMethods[i].copyWith(
          isDefault: _withdrawalMethods[i].id == methodId,
        );
      }
    }
    _withdrawalMethodsController.add(List.unmodifiable(_withdrawalMethods));

    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        final collection = FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('withdrawal_methods');
        final allDocs = await collection.get();
        final batch = FirebaseFirestore.instance.batch();
        for (final doc in allDocs.docs) {
          batch.update(doc.reference, {'isDefault': doc.id == methodId});
        }
        await batch.commit();
      } catch (e) {
        debugPrint(
          '[FirestoreService] Error setting default withdrawal method: $e',
        );
      }
    }
  }

  // Phone Number / Mobile Money Withdrawal Allowed Countries Configuration
  List<String> get phoneWithdrawalCountries =>
      List.unmodifiable(_phoneWithdrawalCountries);

  Stream<List<String>> watchPhoneWithdrawalCountries() async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('payout_config')
            .snapshots()
            .map((snapshot) {
              if (snapshot.exists && snapshot.data() != null) {
                final list =
                    (snapshot.data()!['phone_withdrawal_countries']
                            as List<dynamic>?)
                        ?.map((e) => e.toString().toUpperCase().trim())
                        .toList();
                if (list != null && list.isNotEmpty) {
                  _phoneWithdrawalCountries = list;
                  return list;
                }
              }
              return _phoneWithdrawalCountries;
            });
        return;
      } catch (e) {
        debugPrint(
          '[FirestoreService] Error watching phone withdrawal countries: $e',
        );
      }
    }
    yield List.unmodifiable(_phoneWithdrawalCountries);
    yield* _phoneWithdrawalCountriesController.stream;
  }

  Future<void> updatePhoneWithdrawalCountries(List<String> countries) async {
    final normalized = countries
        .map((c) => c.toUpperCase().trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    if (!normalized.contains('GH')) {
      normalized.insert(0, 'GH'); // Ghana is default root
    }
    _phoneWithdrawalCountries = normalized;
    _phoneWithdrawalCountriesController.add(
      List.unmodifiable(_phoneWithdrawalCountries),
    );

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('payout_config')
            .set({
              'phone_withdrawal_countries': _phoneWithdrawalCountries,
              'updatedAt': DateTime.now().toIso8601String(),
            }, SetOptions(merge: true));
      } catch (e) {
        debugPrint(
          '[FirestoreService] Error updating phone withdrawal countries: $e',
        );
      }
    }
  }

  // Transaction Operations
  Future<void> addTransaction(TransactionModel tx) async {
    _transactions.insert(0, tx);
    _transactionsController.add(List.unmodifiable(_transactions));
    if (tx.fee > 0) {
      _adminProfitController.add(getAdminProfitSummary());
      _syncAdminProfitToCloud();
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('transactions')
            .doc(tx.id)
            .set(tx.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('addTransaction firestore sync: $e');
      }
    }
  }

  // eSIM Operations (Auto-credits profit to admin wallet)
  Future<void> addESimOrder(ESimOrder order) async {
    _esimOrders.insert(0, order);
    _esimsController.add(List.unmodifiable(_esimOrders));
    _adminProfitController.add(getAdminProfitSummary());
    _syncAdminProfitToCloud();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('esim_orders')
            .doc(order.id)
            .set(order.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('addESimOrder firestore sync: $e');
      }
    }
  }

  // Number Operations (Auto-credits monthly markup to admin wallet)
  Future<void> addRentedNumber(RentedNumber number) async {
    _rentedNumbers.insert(0, number);
    _numbersController.add(List.unmodifiable(_rentedNumbers));
    _adminProfitController.add(getAdminProfitSummary());
    _syncAdminProfitToCloud();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('phone_numbers')
            .doc(number.id)
            .set(number.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('addRentedNumber firestore sync: $e');
      }
    }
  }

  Future<void> toggleAutoRenew(String numberId, bool autoRenew) async {
    final index = _rentedNumbers.indexWhere((n) => n.id == numberId);
    if (index != -1) {
      _rentedNumbers[index] = _rentedNumbers[index].copyWith(
        autoRenew: autoRenew,
      );
      _numbersController.add(List.unmodifiable(_rentedNumbers));
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('phone_numbers')
            .doc(numberId)
            .update({'autoRenew': autoRenew});
      } catch (e) {
        debugPrint('toggleAutoRenew firestore sync: $e');
      }
    }
  }

  Future<void> updateNumberRouting({
    required String numberId,
    required String sipUsername,
    required String forwardingNumber,
  }) async {
    final index = _rentedNumbers.indexWhere((n) => n.id == numberId);
    if (index != -1) {
      _rentedNumbers[index] = _rentedNumbers[index].copyWith(
        sipUsername: sipUsername,
        forwardingNumber: forwardingNumber,
      );
      _numbersController.add(List.unmodifiable(_rentedNumbers));
    }
    if (Firebase.apps.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('phone_numbers')
          .doc(numberId)
          .update({
        'sipUsername': sipUsername,
        'forwardingNumber': forwardingNumber,
      });
    }
  }

  Future<void> syncUserSipUsername(String userId, String sipUsername) async {
    final cleanSip = sipUsername.trim();
    if (userId.isEmpty || cleanSip.isEmpty || Firebase.apps.isEmpty) return;
    try {
      final db = FirebaseFirestore.instance;
      await db.collection('users').doc(userId).set({
        'telnyxSipUsername': cleanSip,
      }, SetOptions(merge: true));

      final numsSnap = await db
          .collection('phone_numbers')
          .where('userId', isEqualTo: userId)
          .get();
      for (final doc in numsSnap.docs) {
        final data = doc.data();
        final status = (data['status']?.toString() ?? 'active').toLowerCase();
        if (status == 'cancelled' || status == 'expired') continue;
        final curSip = (data['sipUsername']?.toString() ?? '').trim();
        final curFwd = (data['forwardingNumber']?.toString() ?? '').trim();
        // Keep forwarding-only numbers untouched if user explicitly cleared sipUsername and set a forwarding number
        if (curSip.isEmpty && curFwd.isNotEmpty) continue;
        if (curSip != cleanSip) {
          await doc.reference.update({'sipUsername': cleanSip});
        }
      }
    } catch (e) {
      debugPrint('syncUserSipUsername notice: $e');
    }
  }

  Future<void> markNumberReleased({
    required String numberId,
    required bool carrierReleased,
    String reason = 'user_cancelled',
  }) async {
    _rentedNumbers.removeWhere((n) => n.id == numberId);
    _numbersController.add(List.unmodifiable(_rentedNumbers));
    if (Firebase.apps.isNotEmpty) {
      await FirebaseFirestore.instance
          .collection('phone_numbers')
          .doc(numberId)
          .update({
        'status': 'cancelled',
        'autoRenew': false,
        'carrierReleased': carrierReleased,
        'releasedAt': DateTime.now().toIso8601String(),
        'releaseReason': reason,
      });
    }
  }

  int getLocalPackVoiceMinutes(String userId) => _packVoiceByUser[userId] ?? 0;
  int getLocalPackSmsCount(String userId) => _packSmsByUser[userId] ?? 0;

  Future<bool> consumeLineVoiceMinute(String numberId) async {
    if (numberId.isEmpty) return false;
    final idx = _rentedNumbers.indexWhere((n) => n.id == numberId);
    if (Firebase.apps.isEmpty) {
      if (idx == -1) return false;
      final cur = _rentedNumbers[idx];
      if (cur.remainingVoiceMinutes < 1) return false;
      _rentedNumbers[idx] = cur.copyWith(voiceMinutesUsed: cur.voiceMinutesUsed + 1);
      _numbersController.add(List.unmodifiable(_rentedNumbers));
      return true;
    }

    try {
      final db = FirebaseFirestore.instance;
      final ok = await db.runTransaction<bool>((tx) async {
        final ref = db.collection('phone_numbers').doc(numberId);
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) return false;
        final data = snap.data()!;
        final inc = (data['includedVoiceMinutes'] as num?)?.toInt() ?? 0;
        final used = (data['voiceMinutesUsed'] as num?)?.toInt() ?? 0;
        if (inc - used < 1) return false;
        tx.update(ref, {'voiceMinutesUsed': used + 1});
        return true;
      });
      if (ok && idx != -1) {
        final cur = _rentedNumbers[idx];
        _rentedNumbers[idx] = cur.copyWith(voiceMinutesUsed: cur.voiceMinutesUsed + 1);
        _numbersController.add(List.unmodifiable(_rentedNumbers));
      }
      return ok;
    } catch (e) {
      debugPrint('consumeLineVoiceMinute notice: $e');
      return false;
    }
  }

  Future<bool> consumeLineSmsCount(String numberId) async {
    if (numberId.isEmpty) return false;
    final idx = _rentedNumbers.indexWhere((n) => n.id == numberId);
    if (Firebase.apps.isEmpty) {
      if (idx == -1) return false;
      final cur = _rentedNumbers[idx];
      if (cur.remainingSmsCount < 1) return false;
      _rentedNumbers[idx] = cur.copyWith(smsUsedCount: cur.smsUsedCount + 1);
      _numbersController.add(List.unmodifiable(_rentedNumbers));
      return true;
    }

    try {
      final db = FirebaseFirestore.instance;
      final ok = await db.runTransaction<bool>((tx) async {
        final ref = db.collection('phone_numbers').doc(numberId);
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) return false;
        final data = snap.data()!;
        final inc = (data['includedSmsCount'] as num?)?.toInt() ?? 0;
        final used = (data['smsUsedCount'] as num?)?.toInt() ?? 0;
        if (inc - used < 1) return false;
        tx.update(ref, {'smsUsedCount': used + 1});
        return true;
      });
      if (ok && idx != -1) {
        final cur = _rentedNumbers[idx];
        _rentedNumbers[idx] = cur.copyWith(smsUsedCount: cur.smsUsedCount + 1);
        _numbersController.add(List.unmodifiable(_rentedNumbers));
      }
      return ok;
    } catch (e) {
      debugPrint('consumeLineSmsCount notice: $e');
      return false;
    }
  }

  Future<bool> consumePackVoiceMinute(String userId) async {
    if (userId.isEmpty) return false;
    if (Firebase.apps.isEmpty) {
      final rem = _packVoiceByUser[userId] ?? 0;
      if (rem < 1) return false;
      _packVoiceByUser[userId] = rem - 1;
      return true;
    }

    try {
      final db = FirebaseFirestore.instance;
      return await db.runTransaction<bool>((tx) async {
        final ref = db.collection('users').doc(userId);
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) return false;
        final rem = (snap.data()!['talkVoiceMinutes'] as num?)?.toInt() ?? 0;
        if (rem < 1) return false;
        tx.update(ref, {'talkVoiceMinutes': rem - 1});
        return true;
      });
    } catch (e) {
      debugPrint('consumePackVoiceMinute notice: $e');
      return false;
    }
  }

  Future<bool> consumePackSmsCount(String userId) async {
    if (userId.isEmpty) return false;
    if (Firebase.apps.isEmpty) {
      final rem = _packSmsByUser[userId] ?? 0;
      if (rem < 1) return false;
      _packSmsByUser[userId] = rem - 1;
      return true;
    }

    try {
      final db = FirebaseFirestore.instance;
      return await db.runTransaction<bool>((tx) async {
        final ref = db.collection('users').doc(userId);
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data() == null) return false;
        final rem = (snap.data()!['talkSmsCount'] as num?)?.toInt() ?? 0;
        if (rem < 1) return false;
        tx.update(ref, {'talkSmsCount': rem - 1});
        return true;
      });
    } catch (e) {
      debugPrint('consumePackSmsCount notice: $e');
      return false;
    }
  }

  Future<void> grantTalkTextPack({
    required String userId,
    required String packName,
    required int voiceMinutes,
    required int smsCount,
    required double amountUsd,
    required String paymentMethod,
    String? referenceId,
    double? amountInGhs,
  }) async {
    if (userId.isEmpty) return;
    _packVoiceByUser[userId] = (_packVoiceByUser[userId] ?? 0) + voiceMinutes;
    _packSmsByUser[userId] = (_packSmsByUser[userId] ?? 0) + smsCount;

    if (Firebase.apps.isNotEmpty) {
      final db = FirebaseFirestore.instance;
      await db.collection('users').doc(userId).set({
        'talkVoiceMinutes': FieldValue.increment(voiceMinutes),
        'talkSmsCount': FieldValue.increment(smsCount),
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    }

    final safeTxId = referenceId != null && referenceId.isNotEmpty
        ? 'tx_pstk_${referenceId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}'
        : 'tx-pack-${DateTime.now().millisecondsSinceEpoch}';
    final desc = paymentMethod == 'paystack'
        ? '$packName (+$voiceMinutes mins, +$smsCount SMS • Paystack GH₵ ${(amountInGhs ?? 0).toStringAsFixed(2)})'
        : '$packName (+$voiceMinutes mins, +$smsCount SMS)';
    await addTransaction(
      TransactionModel(
        id: safeTxId,
        userId: userId,
        type: TransactionType.numberRenewal,
        amount: amountUsd,
        description: desc,
        status: 'completed',
        referenceId: referenceId,
        createdAt: DateTime.now(),
      ),
    );
    await addNotification(
      NotificationModel(
        id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        title: '$packName Activated',
        body: '+$voiceMinutes voice mins & +$smsCount SMS added to your account.',
        type: 'number',
        createdAt: DateTime.now(),
        actionRoute: '/dialpad',
      ),
    );
  }

  // SMS Verification Activations Operations (Auto-credits markup to admin wallet)
  Stream<List<SmsActivationOrder>> watchSmsActivations(String userId) async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('sms_activations')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .map((snap) {
              final list = snap.docs
                  .map((d) => SmsActivationOrder.fromMap(d.data(), d.id))
                  .toList();
              list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
              return list;
            });
        return;
      } catch (e) {
        debugPrint('watchSmsActivations firestore stream: $e');
      }
    }
    yield List.unmodifiable(
      _smsActivations.where((a) => a.userId == userId).toList(),
    );
    yield* _smsActivationsController.stream.map(
      (list) => list.where((a) => a.userId == userId).toList(),
    );
  }

  Future<void> addSmsActivation(SmsActivationOrder order) async {
    _smsActivations.insert(0, order);
    _smsActivationsController.add(List.unmodifiable(_smsActivations));
    _adminProfitController.add(getAdminProfitSummary());
    _syncAdminProfitToCloud();
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('sms_activations')
            .doc(order.id)
            .set(order.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('addSmsActivation firestore sync: $e');
      }
    }
  }

  Future<void> updateSmsActivation(SmsActivationOrder order) async {
    final idx = _smsActivations.indexWhere((a) => a.id == order.id);
    if (idx != -1) {
      _smsActivations[idx] = order;
      _smsActivationsController.add(List.unmodifiable(_smsActivations));
      _adminProfitController.add(getAdminProfitSummary());
      _syncAdminProfitToCloud();
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('sms_activations')
            .doc(order.id)
            .set(order.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('updateSmsActivation firestore sync: $e');
      }
    }
  }

  // SMS Operations
  List<SmsMessage> getMessagesForConversation(String convId) {
    return _messagesByConv[convId] ?? [];
  }

  Future<void> addMessage(SmsMessage msg) async {
    final list = _messagesByConv.putIfAbsent(msg.conversationId, () => []);
    list.add(msg);

    final userNum = msg.isOutbound ? msg.senderNumber : msg.recipientNumber;
    final contactNum = msg.isOutbound ? msg.recipientNumber : msg.senderNumber;

    // Update conversation last message
    final cIdx = _conversations.indexWhere((c) => c.id == msg.conversationId);
    if (cIdx != -1) {
      _conversations[cIdx] = _conversations[cIdx].copyWith(
        lastMessageText: msg.text,
        lastMessageTimestamp: msg.timestamp,
      );
    } else {
      _conversations.insert(
        0,
        Conversation(
          id: msg.conversationId,
          userId: msg.userId,
          userNumber: userNum,
          contactNumber: contactNum,
          contactName: contactNum,
          lastMessageText: msg.text,
          lastMessageTimestamp: msg.timestamp,
        ),
      );
    }

    _messagesController.add(_messagesByConv);
    _conversationsController.add(List.unmodifiable(_conversations));

    if (Firebase.apps.isNotEmpty) {
      try {
        final db = FirebaseFirestore.instance;
        final batch = db.batch();
        batch.set(
          db.collection('conversations').doc(msg.conversationId),
          {
            'userId': msg.userId,
            'userNumber': userNum,
            'contactNumber': contactNum,
            'contactName': contactNum,
            'lastMessageText': msg.text,
            'lastMessageTimestamp': FieldValue.serverTimestamp(),
            'unreadCount': msg.isOutbound ? 0 : FieldValue.increment(1),
            'isMuted': false,
          },
          SetOptions(merge: true),
        );
        batch.set(
          db.collection('messages').doc(msg.id),
          {
            ...msg.toMap(),
            'timestamp': FieldValue.serverTimestamp(),
          },
        );
        await batch.commit();
      } catch (e) {
        debugPrint('addMessage firestore sync: $e');
      }
    }
  }

  Future<void> markConversationRead(String conversationId) async {
    final cIdx = _conversations.indexWhere((c) => c.id == conversationId);
    if (cIdx != -1 && _conversations[cIdx].unreadCount > 0) {
      _conversations[cIdx] = _conversations[cIdx].copyWith(unreadCount: 0);
      _conversationsController.add(List.unmodifiable(_conversations));
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('conversations')
            .doc(conversationId)
            .update({'unreadCount': 0});
      } catch (_) {}
    }
  }

  // Call Operations
  Future<void> addCallRecord(CallRecord record) async {
    _callRecords.removeWhere((c) => c.id == record.id);
    _callRecords.insert(0, record);
    _callsController.add(List.unmodifiable(_callRecords));
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('calls')
            .doc(record.id)
            .set(record.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('addCallRecord firestore sync: $e');
      }
    }
  }

  // Admin Controls
  Future<void> updatePricingRule(PricingRule rule) async {
    final index = _pricingRules.indexWhere((r) => r.id == rule.id);
    if (index != -1) {
      _pricingRules[index] = rule;
      _pricingRulesController.add(List.unmodifiable(_pricingRules));
    }
  }

  Future<void> updateProviderConfig(ProviderConfigModel config) async {
    final index = _providerConfigs.indexWhere(
      (p) => p.id == config.id || p.providerName == config.providerName,
    );
    if (index != -1) {
      _providerConfigs[index] = config;
    } else {
      _providerConfigs.add(config);
    }
    _providerConfigsController.add(List.unmodifiable(_providerConfigs));

    // 1. Persist locally in SharedPreferences for instant restoration on app refresh
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(config.toMap());
      await prefs.setString('provider_config_${config.id}', encoded);
      await prefs.setString('provider_config_${config.providerName}', encoded);
    } catch (e) {
      debugPrint(
        '[FirestoreService] updateProviderConfig SharedPreferences error: $e',
      );
    }

    // 2. Immediately arm PaystackService if paystack config updated
    if (config.providerName == 'paystack') {
      await PaystackService.syncFromProviderConfig(config);
    }

    // 3. Persist to Cloud Firestore for global access across all devices
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('provider_configs')
            .doc(config.id)
            .set(config.toMap(), SetOptions(merge: true));
        debugPrint(
          '[FirestoreService] Successfully synced provider config ${config.id} to Cloud Firestore.',
        );
      } catch (e) {
        debugPrint(
          '[FirestoreService] updateProviderConfig Cloud Firestore error: $e',
        );
      }
    }
  }

  Future<void> updateVerificationStatus(
    String requestId,
    VerificationStatus status,
    String notes,
  ) async {
    final index = _verificationRequests.indexWhere((v) => v.id == requestId);
    if (index != -1) {
      _verificationRequests[index] = _verificationRequests[index].copyWith(
        status: status,
        reviewedBy: 'Administrator',
        reviewedAt: DateTime.now(),
        notes: notes,
      );
      _verificationsController.add(List.unmodifiable(_verificationRequests));
    }
  }

  Future<void> resolveFraudAlert(String alertId, String action) async {
    final index = _fraudAlerts.indexWhere((a) => a.id == alertId);
    if (index != -1) {
      _fraudAlerts[index] = _fraudAlerts[index].copyWith(
        status: 'resolved',
        resolvedBy: 'Admin ($action)',
      );
      _fraudAlertsController.add(List.unmodifiable(_fraudAlerts));
    }
  }

  AdminAnalyticsSummary getAnalyticsSummary() {
    double totalRev = 0;
    double todayRev = 0;
    double monthlyRev = 0;
    final now = DateTime.now();

    for (final tx in _transactions) {
      if (tx.type == TransactionType.esimPurchase ||
          tx.type == TransactionType.numberRental ||
          tx.type == TransactionType.smsCharge ||
          tx.type == TransactionType.callCharge) {
        totalRev += tx.amount;
        if (tx.createdAt.year == now.year &&
            tx.createdAt.month == now.month &&
            tx.createdAt.day == now.day) {
          todayRev += tx.amount;
        }
        if (tx.createdAt.year == now.year && tx.createdAt.month == now.month) {
          monthlyRev += tx.amount;
        }
      }
    }

    final esimCount = _esimOrders.length;
    final numCount = _rentedNumbers.length;
    final activeEsims = _esimOrders
        .where((e) => e.status == ESimStatus.active)
        .length;
    final activeNums = _rentedNumbers
        .where((n) => n.status == NumberStatus.active)
        .length;
    final provCosts = (esimCount * 7.50) + (numCount * 2.20);
    final margin = totalRev > provCosts ? (totalRev - provCosts) : 0.0;

    int totalCallSeconds = 0;
    for (final c in _callRecords) {
      totalCallSeconds += c.durationSeconds;
    }

    int totalSmsVolume = 0;
    for (final msgs in _messagesByConv.values) {
      totalSmsVolume += msgs.length;
    }

    final uniqueUsers = <String>{};
    for (final tx in _transactions) {
      uniqueUsers.add(tx.userId);
    }
    for (final o in _esimOrders) {
      uniqueUsers.add(o.userId);
    }
    for (final n in _rentedNumbers) {
      uniqueUsers.add(n.userId);
    }
    for (final u in _users) {
      uniqueUsers.add(u.id);
    }

    return AdminAnalyticsSummary(
      totalRevenue: (totalRev * 100).roundToDouble() / 100.0,
      todayRevenue: (todayRev * 100).roundToDouble() / 100.0,
      monthlyRevenue: (monthlyRev * 100).roundToDouble() / 100.0,
      totalEsimSales: esimCount,
      totalNumberSales: numCount,
      activeUsersCount: uniqueUsers.length,
      activeEsimsCount: activeEsims,
      activeNumbersCount: activeNums,
      smsVolume: totalSmsVolume,
      callMinutes: (totalCallSeconds / 60).round(),
      providerCosts: (provCosts * 100).roundToDouble() / 100.0,
      estimatedGrossMargin: (margin * 100).roundToDouble() / 100.0,
    );
  }

  /// Calculates real Admin Net Profit earned from completed purchases and fees,
  /// strictly distinguishing customer custodial escrow balances from admin profits.
  AdminProfitModel getAdminProfitSummary() {
    double esimProfit = 0.0;
    double esimWholesaleTotal = 0.0;
    double esimRevenue = 0.0;
    for (final order in _esimOrders) {
      final retail = order.purchasePrice;
      final wholesale = (retail / 1.35);
      final profit = (retail - wholesale).clamp(0.0, double.infinity);
      esimProfit += profit;
      esimWholesaleTotal += wholesale;
      esimRevenue += retail;
    }

    double smsProfit = 0.0;
    double smsWholesaleTotal = 0.0;
    double smsRevenue = 0.0;
    for (final act in _smsActivations) {
      final retail = act.priceUsd;
      final wholesale = act.supplierCost > 0
          ? act.supplierCost
          : (retail * 0.60);
      final profit = (retail - wholesale).clamp(0.0, double.infinity);
      smsProfit += profit;
      smsWholesaleTotal += wholesale;
      smsRevenue += retail;
    }

    double numberProfit = 0.0;
    double numberWholesaleTotal = 0.0;
    double numberRevenue = 0.0;
    for (final num in _rentedNumbers) {
      final retail = num.purchasePrice;
      const wholesale = 1.15; // Telnyx wholesale cost
      final profit = (retail - wholesale).clamp(0.0, double.infinity);
      numberProfit += profit;
      numberWholesaleTotal += wholesale;
      numberRevenue += retail;
    }

    double platformFees = 0.0;
    for (final tx in _transactions) {
      if (tx.fee > 0) {
        platformFees += tx.fee;
      }
    }

    // Customer escrow balance: funds currently sitting in customer wallets (NOT admin profit)
    double customerEscrow = 0.0;
    for (final entry in _wallets.entries) {
      if (!entry.key.toLowerCase().contains('admin')) {
        customerEscrow += entry.value.balance;
      }
    }

    final totalGrossRev =
        esimRevenue + smsRevenue + numberRevenue + platformFees;
    final totalWholesale =
        esimWholesaleTotal + smsWholesaleTotal + numberWholesaleTotal;
    final totalEarnedProfit =
        esimProfit + smsProfit + numberProfit + platformFees;
    final netWithdrawable = (totalEarnedProfit - _adminWithdrawnProfit).clamp(
      0.0,
      double.infinity,
    );

    return AdminProfitModel(
      netWithdrawableProfit: double.parse(netWithdrawable.toStringAsFixed(2)),
      totalEsimProfit: double.parse(esimProfit.toStringAsFixed(2)),
      totalSmsProfit: double.parse(smsProfit.toStringAsFixed(2)),
      totalNumberProfit: double.parse(numberProfit.toStringAsFixed(2)),
      totalPlatformFees: double.parse(platformFees.toStringAsFixed(2)),
      customerEscrowBalance: double.parse(customerEscrow.toStringAsFixed(2)),
      totalGrossRevenue: double.parse(totalGrossRev.toStringAsFixed(2)),
      totalSupplierCosts: double.parse(totalWholesale.toStringAsFixed(2)),
      totalWithdrawnProfit: double.parse(
        _adminWithdrawnProfit.toStringAsFixed(2),
      ),
    );
  }

  Future<void> _syncAdminProfitToCloud() async {
    final summary = getAdminProfitSummary();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('admin_net_profit', summary.netWithdrawableProfit);
      await prefs.setDouble(
        'admin_withdrawn_profit',
        summary.totalWithdrawnProfit,
      );
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('admin_stats')
            .doc('profit')
            .set({
              'netWithdrawableProfit': summary.netWithdrawableProfit,
              'totalGrossRevenue': summary.totalGrossRevenue,
              'totalSupplierCosts': summary.totalSupplierCosts,
              'totalEsimProfit': summary.totalEsimProfit,
              'totalSmsProfit': summary.totalSmsProfit,
              'totalNumberProfit': summary.totalNumberProfit,
              'totalPlatformFees': summary.totalPlatformFees,
              'customerEscrowBalance': summary.customerEscrowBalance,
              'totalWithdrawnProfit': summary.totalWithdrawnProfit,
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirestoreService] _syncAdminProfitToCloud error: $e');
    }
  }

  Stream<List<String>> watchAuthorizedWithdrawalAdmins() async* {
    yield List.unmodifiable(_authorizedWithdrawalAdmins);
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('withdrawal_permissions')
            .snapshots()
            .map((snap) {
              if (snap.exists && snap.data() != null) {
                final list =
                    (snap.data()!['authorizedEmails'] as List<dynamic>?)
                        ?.map((e) => e.toString().trim().toLowerCase())
                        .where((e) => e.isNotEmpty)
                        .toList() ??
                    [];
                _authorizedWithdrawalAdmins = list;
                return List.unmodifiable(list);
              }
              return List.unmodifiable(_authorizedWithdrawalAdmins);
            });
        return;
      } catch (e) {
        debugPrint(
          '[FirestoreService] watchAuthorizedWithdrawalAdmins error: $e',
        );
      }
    }
    yield* _authorizedAdminsController.stream;
  }

  Future<void> saveAuthorizedWithdrawalAdmins(List<String> emails) async {
    final cleanList = emails
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    _authorizedWithdrawalAdmins = cleanList;
    _authorizedAdminsController.add(
      List.unmodifiable(_authorizedWithdrawalAdmins),
    );

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'admin_authorized_withdrawal_emails',
        cleanList,
      );
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('withdrawal_permissions')
            .set({
              'authorizedEmails': cleanList,
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirestoreService] saveAuthorizedWithdrawalAdmins error: $e');
    }
  }

  bool isUserAuthorizedToWithdraw(String? email) {
    if (email == null || email.trim().isEmpty) return false;
    final normalized = email.trim().toLowerCase();
    // If no specific authorized list configured yet, any valid admin user is authorized
    if (_authorizedWithdrawalAdmins.isEmpty) {
      return true;
    }
    return _authorizedWithdrawalAdmins.contains(normalized);
  }

  double get usdToGhsRate => _usdToGhsRate;

  Stream<double> watchUsdToGhsRate() async* {
    yield _usdToGhsRate;
    yield* _fxRateController.stream;
  }

  Future<void> saveUsdToGhsRate(double rate) async {
    if (rate <= 0) return;
    final cleanRate = double.parse(rate.toStringAsFixed(2));
    _usdToGhsRate = cleanRate;
    PaystackService.setLiveUsdToGhsRate(cleanRate);
    _fxRateController.add(cleanRate);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('admin_usd_to_ghs_rate', cleanRate);
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('fx_rates')
            .set({
              'usdToGhsRate': cleanRate,
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirestoreService] saveUsdToGhsRate error: $e');
    }
  }

  double get withdrawalFeePercentage => _withdrawalFeePercentage;

  Stream<double> watchWithdrawalFeePercentage() async* {
    yield _withdrawalFeePercentage;
    yield* _withdrawalFeeController.stream;
  }

  Future<void> saveWithdrawalFeePercentage(double fee) async {
    _withdrawalFeePercentage = fee;
    _withdrawalFeeController.add(fee);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('admin_withdrawal_fee_pct', fee);
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('withdrawal_permissions')
            .set({
              'withdrawalFeePercentage': fee,
              'feePercentage': fee,
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirestoreService] saveWithdrawalFeePercentage error: $e');
    }
  }

  Map<String, String> get socialLinks => Map.unmodifiable(_socialLinks);

  Stream<Map<String, String>> watchSocialLinks() async* {
    yield Map.unmodifiable(_socialLinks);
    yield* _socialLinksController.stream;
  }

  Future<void> saveSocialLinks({
    String? instagram,
    String? facebook,
    String? x,
    String? tiktok,
    String? telegram,
  }) async {
    final updated = Map<String, String>.from(_socialLinks);
    if (instagram != null && instagram.isNotEmpty) {
      updated['instagram'] = instagram.trim();
    }
    if (facebook != null && facebook.isNotEmpty) {
      updated['facebook'] = facebook.trim();
    }
    if (x != null && x.isNotEmpty) updated['x'] = x.trim();
    if (tiktok != null && tiktok.isNotEmpty) updated['tiktok'] = tiktok.trim();
    if (telegram != null && telegram.isNotEmpty) {
      updated['telegram'] = telegram.trim();
    }
    _socialLinks = updated;
    _socialLinksController.add(Map.unmodifiable(_socialLinks));

    try {
      final prefs = await SharedPreferences.getInstance();
      if (instagram != null) {
        await prefs.setString('admin_social_ig', instagram);
      }
      if (facebook != null) await prefs.setString('admin_social_fb', facebook);
      if (x != null) await prefs.setString('admin_social_x', x);
      if (tiktok != null) await prefs.setString('admin_social_tt', tiktok);
      if (telegram != null) await prefs.setString('admin_social_tg', telegram);

      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('app_downloads')
            .set({
              if (instagram != null) 'instagramUrl': instagram.trim(),
              if (facebook != null) 'facebookUrl': facebook.trim(),
              if (x != null) 'xUrl': x.trim(),
              if (tiktok != null) 'tiktokUrl': tiktok.trim(),
              if (telegram != null) 'telegramUrl': telegram.trim(),
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirestoreService] saveSocialLinks error: $e');
    }
  }

  String get supportEmail => _supportEmail;

  Stream<String> watchSupportEmail() async* {
    yield _supportEmail;
    yield* _supportEmailController.stream;
  }

  Future<void> saveSupportEmail(String email) async {
    final clean = email.trim().toLowerCase();
    _supportEmail = clean;
    _supportEmailController.add(clean);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('admin_support_email', clean);
      if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('admin_settings')
            .doc('support_email')
            .set({
              'supportEmail': clean,
              'email': clean,
              'lastUpdated': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('[FirestoreService] saveSupportEmail error: $e');
    }
  }

  Stream<AdminProfitModel> watchAdminProfit() async* {
    yield getAdminProfitSummary();
    yield* _adminProfitController.stream;
  }

  Future<bool> withdrawAdminProfit({
    required double amountUsd,
    required WithdrawalMethodModel method,
    String? adminEmail,
  }) async {
    // 1. Authorization check across multiple admins
    if (!isUserAuthorizedToWithdraw(adminEmail)) {
      throw Exception(
        'Access Denied: Your account ($adminEmail) is not authorized to withdraw funds from the Admin Wallet. Only approved administrators saved in Withdrawal Permissions can execute payouts.',
      );
    }

    final current = getAdminProfitSummary();
    if (amountUsd <= 0 || amountUsd > current.netWithdrawableProfit + 0.01) {
      return false;
    }

    final amountGhs = PaystackService.convertUsdToGhs(amountUsd);

    // Execute Paystack Transfer API with ZERO transaction fee for admin
    final transferResult = await PaystackService.initiateTransfer(
      amountUsd: amountUsd,
      amountGhs: amountGhs,
      method: method,
      userEmail: adminEmail ?? 'admin@simsdey.com',
    );

    if (!transferResult.success) {
      throw Exception(
        transferResult.errorMessage ??
            'Payout transfer could not be completed.',
      );
    }

    _adminWithdrawnProfit += amountUsd;
    _adminProfitController.add(getAdminProfitSummary());

    // Record transaction with 0% fee
    final tx = TransactionModel(
      id: 'tx_adm_profit_${DateTime.now().millisecondsSinceEpoch}',
      userId: 'user-admin-999',
      type: TransactionType.withdrawal,
      amount: amountUsd,
      currency: 'USD',
      fee: 0.0, // 0% fee exemption for admin
      status: 'completed',
      description: 'Admin Profit Withdrawal (0% Fee) to ${method.displayTitle}',
      referenceId: transferResult.reference,
      createdAt: DateTime.now(),
    );
    _transactions.insert(0, tx);
    _transactionsController.add(List.unmodifiable(_transactions));

    // Persist to SharedPreferences and Cloud Firestore
    await _syncAdminProfitToCloud();

    return true;
  }

  // Live Support Chat Methods
  Stream<List<SupportMessage>> watchSupportMessages(String userId) async* {
    final initialList = _supportMessages
        .where((m) => m.userId == userId)
        .toList();
    yield List.unmodifiable(initialList);

    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('support_chats')
            .doc(userId)
            .collection('messages')
            .orderBy('timestamp', descending: false)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => SupportMessage.fromMap(d.data(), d.id))
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('Firestore watchSupportMessages: $e');
      }
    }

    yield* _supportMessagesController.stream.map(
      (list) => list.where((m) => m.userId == userId).toList(),
    );
  }

  Stream<List<SupportChatSession>> watchAllSupportChats() async* {
    yield List.unmodifiable(_supportSessions);

    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('support_chats')
            .orderBy('lastMessageAt', descending: true)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => SupportChatSession.fromMap(d.data(), d.id))
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('Firestore watchAllSupportChats: $e');
      }
    }

    yield* _supportSessionsController.stream;
  }

  Future<void> sendSupportMessage(SupportMessage msg) async {
    _supportMessages.add(msg);
    _supportMessagesController.add(List.unmodifiable(_supportMessages));

    // Update or insert into support chat sessions
    final sIndex = _supportSessions.indexWhere((s) => s.userId == msg.userId);
    if (sIndex != -1) {
      _supportSessions[sIndex] = _supportSessions[sIndex].copyWith(
        lastMessage: msg.text,
        lastMessageAt: msg.timestamp,
        unreadCount: msg.isFromUser
            ? _supportSessions[sIndex].unreadCount + 1
            : 0,
      );
    } else {
      _supportSessions.insert(
        0,
        SupportChatSession(
          id: msg.userId,
          userId: msg.userId,
          userName: msg.senderName,
          userEmail: '',
          lastMessage: msg.text,
          lastMessageAt: msg.timestamp,
          unreadCount: msg.isFromUser ? 1 : 0,
        ),
      );
    }
    _supportSessionsController.add(List.unmodifiable(_supportSessions));

    // Sync to Cloud Firestore when available
    if (Firebase.apps.isNotEmpty) {
      try {
        final chatRef = FirebaseFirestore.instance
            .collection('support_chats')
            .doc(msg.userId);
        await chatRef.collection('messages').doc(msg.id).set(msg.toMap());
        await chatRef.set({
          'userId': msg.userId,
          'lastMessage': msg.text,
          'lastMessageAt': msg.timestamp.toIso8601String(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Firestore sendSupportMessage error: $e');
      }
    }

    // If admin replied, automatically notify user
    if (msg.senderRole == 'admin') {
      addNotification(
        NotificationModel(
          id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
          userId: msg.userId,
          title: 'Simsdey Support Replied',
          body: msg.text.length > 90
              ? '${msg.text.substring(0, 90)}...'
              : msg.text,
          type: 'support',
          createdAt: DateTime.now(),
          actionRoute: '/support',
        ),
      );
    }
  }

  // Global Cloud Firestore Notifications
  Stream<List<NotificationModel>> watchNotifications(String userId) async* {
    if (userId.isEmpty) {
      yield <NotificationModel>[];
      return;
    }

    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .orderBy('createdAt', descending: true)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map((d) => NotificationModel.fromMap(d.data(), d.id))
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('[FirestoreService] watchNotifications error: $e');
      }
    }

    yield List.unmodifiable(
      _notifications.where((n) => n.userId == userId).toList(),
    );
    yield* _notificationsController.stream.map(
      (list) => list.where((n) => n.userId == userId).toList(),
    );
  }

  Future<void> addNotification(NotificationModel notification) async {
    _notifications.insert(0, notification);
    _notificationsController.add(List.unmodifiable(_notifications));

    if (Firebase.apps.isNotEmpty && notification.userId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(notification.userId)
            .collection('notifications')
            .doc(notification.id)
            .set(notification.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('[FirestoreService] addNotification error: $e');
      }
    }
  }

  Future<void> markNotificationAsRead(
    String userId,
    String notificationId,
  ) async {
    final idx = _notifications.indexWhere(
      (n) => n.id == notificationId && n.userId == userId,
    );
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      _notificationsController.add(List.unmodifiable(_notifications));
    }

    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .doc(notificationId)
            .update({'isRead': true});
      } catch (e) {
        debugPrint('[FirestoreService] markNotificationAsRead error: $e');
      }
    }
  }

  Future<void> markAllNotificationsAsRead(String userId) async {
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].userId == userId) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    _notificationsController.add(List.unmodifiable(_notifications));

    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        final query = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .where('isRead', isEqualTo: false)
            .get();

        final batch = FirebaseFirestore.instance.batch();
        for (final doc in query.docs) {
          batch.update(doc.reference, {'isRead': true});
        }
        await batch.commit();
      } catch (e) {
        debugPrint('[FirestoreService] markAllNotificationsAsRead error: $e');
      }
    }
  }

  Future<void> deleteNotification(String userId, String notificationId) async {
    _notifications.removeWhere(
      (n) => n.id == notificationId && n.userId == userId,
    );
    _notificationsController.add(List.unmodifiable(_notifications));

    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .doc(notificationId)
            .delete();
      } catch (e) {
        debugPrint('[FirestoreService] deleteNotification error: $e');
      }
    }
  }

  // Broadcast & Push Notifications
  Stream<List<BroadcastNotificationModel>>
  watchBroadcastNotifications() async* {
    if (Firebase.apps.isNotEmpty) {
      try {
        yield* FirebaseFirestore.instance
            .collection('broadcast_notifications')
            .orderBy('sentAt', descending: true)
            .snapshots()
            .map(
              (snap) => snap.docs
                  .map(
                    (d) => BroadcastNotificationModel.fromMap(d.data(), d.id),
                  )
                  .toList(),
            );
        return;
      } catch (e) {
        debugPrint('[FirestoreService] watchBroadcastNotifications error: $e');
      }
    }

    yield List.unmodifiable(_broadcasts);
    yield* _broadcastsController.stream;
  }

  Future<int> sendBroadcastNotification({
    required String title,
    required String body,
    required String targetRole, // 'all', 'users', 'admins'
    String type = 'general',
    String? actionRoute,
    required String senderAdminId,
    required String senderAdminEmail,
  }) async {
    // 1. Fetch recipient users
    List<UserModel> allUsers = [];
    if (Firebase.apps.isNotEmpty) {
      try {
        final querySnap = await FirebaseFirestore.instance
            .collection('users')
            .get();
        allUsers = querySnap.docs
            .map((d) => UserModel.fromMap(d.data(), d.id))
            .toList();
      } catch (e) {
        debugPrint('[Broadcast] Failed fetching users from Firestore: $e');
      }
    }
    if (allUsers.isEmpty) {
      allUsers = List.from(_users);
    }

    // 2. Filter target audience
    final target = targetRole.toLowerCase().trim();
    List<UserModel> recipients;
    if (target == 'admins') {
      recipients = allUsers.where((u) => u.isAdmin).toList();
    } else if (target == 'users') {
      recipients = allUsers.where((u) => !u.isAdmin).toList();
    } else {
      recipients = allUsers;
    }

    if (recipients.isEmpty && allUsers.isNotEmpty) {
      recipients = allUsers;
    }

    final now = DateTime.now();
    final broadcastId = 'bc-${now.millisecondsSinceEpoch}';

    // 3. Batch write notifications to users in Firestore (chunks of 400)
    for (int i = 0; i < recipients.length; i += 400) {
      final chunk = recipients.sublist(
        i,
        (i + 400 > recipients.length) ? recipients.length : i + 400,
      );
      final batch = Firebase.apps.isNotEmpty
          ? FirebaseFirestore.instance.batch()
          : null;

      for (final user in chunk) {
        final notifId = 'notif-bc-${now.millisecondsSinceEpoch}-${user.id}';
        final notif = NotificationModel(
          id: notifId,
          userId: user.id,
          title: title,
          body: body,
          type: type,
          isRead: false,
          createdAt: now,
          actionRoute: actionRoute,
          metadata: {
            'broadcast': true,
            'broadcastId': broadcastId,
            'targetRole': targetRole,
          },
        );

        if (batch != null) {
          final ref = FirebaseFirestore.instance
              .collection('users')
              .doc(user.id)
              .collection('notifications')
              .doc(notifId);
          batch.set(ref, notif.toMap(), SetOptions(merge: true));
        }

        _notifications.insert(0, notif);
      }

      if (batch != null) {
        try {
          await batch.commit();
        } catch (e) {
          debugPrint('[Broadcast] Firestore batch commit error: $e');
        }
      }
    }
    _notificationsController.add(List.unmodifiable(_notifications));

    // 4. Save broadcast audit record
    final broadcastRecord = BroadcastNotificationModel(
      id: broadcastId,
      title: title,
      body: body,
      targetRole: targetRole,
      type: type,
      actionRoute: actionRoute,
      recipientCount: recipients.length,
      sentByAdminId: senderAdminId,
      sentByAdminEmail: senderAdminEmail,
      sentAt: now,
    );

    _broadcasts.insert(0, broadcastRecord);
    _broadcastsController.add(List.unmodifiable(_broadcasts));

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('broadcast_notifications')
            .doc(broadcastId)
            .set(broadcastRecord.toMap());
      } catch (e) {
        debugPrint('[Broadcast] Failed saving broadcast record: $e');
      }
    }

    // 5. Trigger Cloudflare Edge FCM Push Dispatcher
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      final uri = Uri.parse(
        'https://simsdey-telecom.jmorris547.workers.dev/notifications/broadcast',
      );
      final req = await client.postUrl(uri);
      req.headers.set('Content-Type', 'application/json');
      req.add(
        utf8.encode(
          jsonEncode({
            'title': title,
            'body': body,
            'targetRole': targetRole,
            'type': type,
            'actionRoute': actionRoute,
            'userIds': recipients.map((u) => u.id).toList(),
          }),
        ),
      );
      final res = await req.close().timeout(const Duration(seconds: 8));
      client.close();
      debugPrint('[Broadcast] Cloud push status: ${res.statusCode}');
    } catch (e) {
      debugPrint('[Broadcast] Cloud push note: $e');
    }

    return recipients.length;
  }

  void dispose() {
    _walletController.close();
    _transactionsController.close();
    _esimsController.close();
    _numbersController.close();
    _conversationsController.close();
    _messagesController.close();
    _callsController.close();
    _smsActivationsController.close();
    _pricingRulesController.close();
    _providerConfigsController.close();
    _fraudAlertsController.close();
    _verificationsController.close();
    _supportMessagesController.close();
    _supportSessionsController.close();
    _withdrawalMethodsController.close();
    _phoneWithdrawalCountriesController.close();
    _usersController.close();
    _notificationsController.close();
    _broadcastsController.close();
  }
}
