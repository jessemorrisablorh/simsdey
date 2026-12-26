import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../constants/telecom_constants.dart';
import '../constants/countries.dart';
import '../../features/esim/models/esim_model.dart';
import '../../features/numbers/models/phone_number_model.dart';
import '../../features/sms/models/message_model.dart';
import '../../features/calls/models/call_model.dart';

/// Destination-based outbound calling & SMS rate quote.
/// Starter/Boost pack credits cover Tier-1 (US, Canada & UK standard);
/// Tier-2/3 international destinations use Wallet PAYG at sustainable rates,
/// while premium-rate & satellite/high-fraud prefixes are blocked.
class OutboundDestinationQuote {
  final bool allowed;
  final String? blockReason;
  final String tier;
  final String label;
  final bool supportsCredits;
  final double voiceRateUsd;
  final double smsRateUsd;

  const OutboundDestinationQuote({
    required this.allowed,
    this.blockReason,
    required this.tier,
    required this.label,
    required this.supportsCredits,
    required this.voiceRateUsd,
    required this.smsRateUsd,
  });
}

class OutboundDestinationPricing {
  static const List<String> _blockedPrefixes = [
    '+1900', '+1976', '+1809', '+1829', '+1849', '+1876',
    '+1242', '+1246', '+1264', '+1268', '+1284', '+1345',
    '+1441', '+1473', '+1649', '+1664', '+1721', '+1758',
    '+1767', '+1784', '+1868', '+1869',
    '+4470', '+4484', '+4487', '+449',
    '+881', '+882', '+883', '+53', '+850',
  ];

  static const List<String> _tier2Prefixes = [
    '+31', '+33', '+34', '+39', '+49', '+61', '+91',
  ];

  static OutboundDestinationQuote quote(String rawDestination) {
    final e164 = TelnyxTelecomProvider.normalizePhoneE164(rawDestination);
    if (e164.isEmpty || e164.length < 7) {
      return const OutboundDestinationQuote(
        allowed: false,
        blockReason: 'Enter a valid destination phone number.',
        tier: 'invalid',
        label: 'Invalid',
        supportsCredits: false,
        voiceRateUsd: 0.05,
        smsRateUsd: 0.02,
      );
    }

    for (final prefix in _blockedPrefixes) {
      if (e164.startsWith(prefix)) {
        return const OutboundDestinationQuote(
          allowed: false,
          blockReason: 'Calls and SMS to premium-rate, satellite, or restricted prefixes are not supported.',
          tier: 'blocked',
          label: 'Restricted',
          supportsCredits: false,
          voiceRateUsd: 0.0,
          smsRateUsd: 0.0,
        );
      }
    }

    if (e164.startsWith('+1')) {
      return const OutboundDestinationQuote(
        allowed: true,
        tier: 'tier1',
        label: 'US / Canada',
        supportsCredits: true,
        voiceRateUsd: 0.05,
        smsRateUsd: 0.02,
      );
    }

    if (e164.startsWith('+44')) {
      return const OutboundDestinationQuote(
        allowed: true,
        tier: 'tier1',
        label: 'United Kingdom',
        supportsCredits: true,
        voiceRateUsd: 0.05,
        smsRateUsd: 0.02,
      );
    }

    for (final prefix in _tier2Prefixes) {
      if (e164.startsWith(prefix)) {
        return const OutboundDestinationQuote(
          allowed: true,
          tier: 'tier2',
          label: 'EU / AU / IN',
          supportsCredits: false,
          voiceRateUsd: 0.15,
          smsRateUsd: 0.06,
        );
      }
    }

    return const OutboundDestinationQuote(
      allowed: true,
      tier: 'tier3',
      label: 'International',
      supportsCredits: false,
      voiceRateUsd: 0.35,
      smsRateUsd: 0.10,
    );
  }
}

/// Telecom Provider Abstraction Layer
/// All telecom provider implementations adhere to this interface
abstract class TelecomProviderInterface {
  String get providerId;
  String get providerDisplayName;

  Future<List<String>> getSupportedCountries();
  Future<List<ESimProduct>> getESIMPlans({String? countryCode, ESimCategory? category});
  Future<void> precheckEsimPurchase(ESimProduct product);
  Future<ESimOrder> purchaseESIM({
    required String userId,
    required ESimProduct product,
  });
  Future<Map<String, dynamic>> getESIMStatus(String iccid);

  Future<List<AvailablePhoneNumber>> getAvailableNumbers({
    required String countryCode,
    NumberType? type,
    NumberCapability? capability,
  });
  Future<RentedNumber> purchaseNumber({
    required String userId,
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
  });
  Future<bool> releaseNumber(String numberId);

  Future<SmsMessage> sendSMS({
    required String userId,
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String messageText,
  });

  Future<CallRecord> initiateCall({
    required String userId,
    required String fromNumber,
    required String toNumber,
    required String contactName,
  });

  Future<void> precheckNumberPurchase(AvailablePhoneNumber number) async {}

  Future<void> hangupCall(String callControlId) async {}

  Future<Map<String, String>> fetchWebRtcSession() async {
    throw UnsupportedError('WebRTC session is provisioned via Telnyx provider.');
  }

  Future<double> getCallRates(String countryCode);
}

/// Production Telecom Provider Client
/// Talks to Firebase Cloud Functions backend where Telnyx credentials reside.
class ProductionTelecomClient implements TelecomProviderInterface {
  final String backendUrl;
  final String? Function() getAuthToken;

  ProductionTelecomClient({
    required this.backendUrl,
    required this.getAuthToken,
  });

  @override
  String get providerId => 'production_gateway';

  @override
  String get providerDisplayName => 'Simsdey Secure Telecom Gateway';

  @override
  Future<List<String>> getSupportedCountries() async {
    // Calls Cloud Function httpsCallable('getSupportedCountries')
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<List<ESimProduct>> getESIMPlans({String? countryCode, ESimCategory? category}) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<void> precheckEsimPurchase(ESimProduct product) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<ESimOrder> purchaseESIM({required String userId, required ESimProduct product}) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<Map<String, dynamic>> getESIMStatus(String iccid) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<List<AvailablePhoneNumber>> getAvailableNumbers({
    required String countryCode,
    NumberType? type,
    NumberCapability? capability,
  }) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<RentedNumber> purchaseNumber({
    required String userId,
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
  }) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<bool> releaseNumber(String numberId) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<SmsMessage> sendSMS({
    required String userId,
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String messageText,
  }) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<CallRecord> initiateCall({
    required String userId,
    required String fromNumber,
    required String toNumber,
    required String contactName,
  }) async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<void> precheckNumberPurchase(AvailablePhoneNumber number) async {}

  @override
  Future<void> hangupCall(String callControlId) async {}

  @override
  Future<Map<String, String>> fetchWebRtcSession() async {
    throw UnimplementedError('Live production backend required');
  }

  @override
  Future<double> getCallRates(String countryCode) async {
    throw UnimplementedError('Live production backend required');
  }
}

/// eSIM Go Dedicated Client & Engine
/// Focuses purely on digital connectivity eSIM bundles and provisioning
class EsimGoTelecomProvider implements TelecomProviderInterface {
  final String? apiKey;

  EsimGoTelecomProvider({this.apiKey});

  @override
  String get providerId => 'esim_go';

  @override
  String get providerDisplayName => 'eSIM Go Digital Connectivity API';

  @override
  Future<List<String>> getSupportedCountries() async {
    return [
      'US', 'GB', 'CA', 'DE', 'FR', 'ES', 'IT', 'JP', 'AU', 'BR',
      'MX', 'ZA', 'CH', 'TR', 'AE', 'SG', 'TH', 'IN', 'KR', 'NG'
    ];
  }

  @override
  Future<List<ESimProduct>> getESIMPlans({String? countryCode, ESimCategory? category}) async {
    return const [];
  }

  @override
  Future<void> precheckEsimPurchase(ESimProduct product) async {
    final key = apiKey?.trim();
    if (key == null || key.isEmpty) {
      throw Exception('Live eSIM Go API credentials are not configured.');
    }
  }

  @override
  Future<ESimOrder> purchaseESIM({
    required String userId,
    required ESimProduct product,
  }) async {
    throw UnsupportedError('eSIM Go requires live carrier provisioning via eSIM Access.');
  }

  @override
  Future<Map<String, dynamic>> getESIMStatus(String iccid) async {
    throw UnsupportedError('Live eSIM Go status requires configured eSIM Go API credentials.');
  }

  // eSIM Go specializes in eSIM Data only. Numbers & Voice are handled via Telnyx.
  @override
  Future<List<AvailablePhoneNumber>> getAvailableNumbers({
    required String countryCode,
    NumberType? type,
    NumberCapability? capability,
  }) async {
    return const [];
  }

  @override
  Future<RentedNumber> purchaseNumber({
    required String userId,
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
  }) async {
    throw UnsupportedError('Phone numbers are provisioned via Telnyx provider.');
  }

  @override
  Future<bool> releaseNumber(String numberId) async {
    return false;
  }

  @override
  Future<SmsMessage> sendSMS({
    required String userId,
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String messageText,
  }) async {
    throw UnsupportedError('SMS messaging is provisioned via Telnyx provider.');
  }

  @override
  Future<CallRecord> initiateCall({
    required String userId,
    required String fromNumber,
    required String toNumber,
    required String contactName,
  }) async {
    throw UnsupportedError('Voice calling is provisioned via Telnyx provider.');
  }

  @override
  Future<void> precheckNumberPurchase(AvailablePhoneNumber number) async {}

  @override
  Future<void> hangupCall(String callControlId) async {}

  @override
  Future<Map<String, String>> fetchWebRtcSession() async {
    throw UnsupportedError('WebRTC session is provisioned via Telnyx provider.');
  }

  @override
  Future<double> getCallRates(String countryCode) async {
    return 0.05;
  }
}

/// eSIM Access Dedicated Client & Engine
/// Low-deposit, developer-friendly global eSIM supplier
class EsimAccessTelecomProvider implements TelecomProviderInterface {
  static final Map<String, ({DateTime fetchedAt, List<ESimProduct> plans})> _plansCache = {};
  final String? accessCode;

  EsimAccessTelecomProvider({this.accessCode});

  @override
  String get providerId => 'esim_access';

  @override
  String get providerDisplayName => 'eSIM Access Global API';

  Future<Map<String, dynamic>?> _sendPostUri(
    Uri uri,
    Map<String, dynamic> body, {
    String? accessCodeHeader,
    String? firebaseAuthHeader,
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
      final request = await client.postUrl(uri);
      if (accessCodeHeader != null && accessCodeHeader.isNotEmpty) {
        request.headers.set('RT-AccessCode', accessCodeHeader);
      }
      if (firebaseAuthHeader != null && firebaseAuthHeader.isNotEmpty) {
        request.headers.set('X-Firebase-Auth', firebaseAuthHeader);
      }
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');
      request.add(utf8.encode(jsonEncode(body)));
      final response = await request.close().timeout(const Duration(seconds: 45));
      final responseBody = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      // Fall through so caller can retry via simsdey.com proxy
    } finally {
      client?.close();
    }
    return null;
  }

  Future<Map<String, dynamic>?> _postJson(String endpoint, Map<String, dynamic> body) async {
    final code = accessCode?.trim();
    final hasExplicitCode = code != null && code.isNotEmpty && !code.contains('placeholder');
    final cleanPath = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final canUseProxy = Firebase.apps.isNotEmpty;
    if (!hasExplicitCode && !canUseProxy) return null;

    if (hasExplicitCode) {
      final directRes = await _sendPostUri(
        Uri.parse('https://api.esimaccess.com/api/v1$endpoint'),
        body,
        accessCodeHeader: code,
      );
      if (directRes != null) return directRes;
    }

    if (canUseProxy) {
      String? idToken;
      if (cleanPath != 'open/package/list') {
        try {
          idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
        } catch (_) {}
        if (idToken == null || idToken.isEmpty) {
          return null;
        }
      }
      return _sendPostUri(
        Uri.parse(
          'https://simsdey.com/api/proxy.php?provider=esimaccess&path=${Uri.encodeQueryComponent(cleanPath)}',
        ),
        body,
        accessCodeHeader: hasExplicitCode ? code : null,
        firebaseAuthHeader: idToken,
      );
    }

    return null;
  }

  @override
  Future<List<String>> getSupportedCountries() async {
    return [
      'US', 'GB', 'CA', 'DE', 'FR', 'ES', 'IT', 'JP', 'AU', 'BR',
      'MX', 'ZA', 'CH', 'TR', 'AE', 'SG', 'TH', 'IN', 'KR', 'NG',
      'GH', 'KE', 'EG', 'PH', 'VN', 'ID', 'MY', 'SA', 'NZ', 'AR'
    ];
  }

  @override
  Future<List<ESimProduct>> getESIMPlans({String? countryCode, ESimCategory? category}) async {
    final code = accessCode?.trim();
    final hasLiveChannel = (code != null && code.isNotEmpty) || Firebase.apps.isNotEmpty;
    if (!hasLiveChannel) return const [];

    final upperCountry = countryCode?.toUpperCase().trim();
    final cacheKey = (upperCountry == null || upperCountry.isEmpty) ? 'ALL' : upperCountry;
    final cached = _plansCache[cacheKey];
    if (cached != null && DateTime.now().difference(cached.fetchedAt).inMinutes < 5 && cached.plans.isNotEmpty) {
      if (category == null) return cached.plans;
      return cached.plans.where((p) => p.category == category).toList();
    }

    // When browsing all destinations on the mobile eSIM Store tab (countryCode == null),
    // query key popular corridors + '!RG' regional/global catalog in parallel so the request
    // never hangs or times out trying to download the entire multi-megabyte global dump at once.
    if (upperCountry == null || upperCountry.isEmpty) {
      final results = await Future.wait([
        getESIMPlans(countryCode: 'US'),
        getESIMPlans(countryCode: 'GB'),
        getESIMPlans(countryCode: 'CA'),
        getESIMPlans(countryCode: 'GLOBAL'),
        getESIMPlans(countryCode: 'EU'),
      ]);
      final combined = <ESimProduct>[
        for (final list in results) ...list,
      ];
      if (combined.isNotEmpty) {
        _plansCache['ALL'] = (fetchedAt: DateTime.now(), plans: combined);
        if (category == null) return combined;
        return combined.where((p) => p.category == category).toList();
      }
      return const [];
    }

    try {
      final isMultiRegion = upperCountry == 'EU' || upperCountry == 'GLOBAL' || upperCountry == 'GL';
      final body = <String, dynamic>{
        'locationCode': isMultiRegion ? '!RG' : upperCountry,
        'type': 'BASE',
      };
      final data = await _postJson('/open/package/list', body);
        if (data != null && data['success'] != false && data['obj'] != null) {
          final rawList = data['obj']['packageList'] as List<dynamic>?;
          if (rawList != null && rawList.isNotEmpty) {
            final livePlans = <ESimProduct>[];
            for (final item in rawList) {
              final map = item as Map<String, dynamic>;
              final pkgCode = (map['packageCode'] ?? map['slug'] ?? '').toString();
              final name = (map['name'] ?? pkgCode).toString();
              final locCode = (map['locationCode'] ?? countryCode ?? 'US').toString().toUpperCase();
              final locStr = map['location']?.toString() ?? '';
              final locCount = locStr.split(',').where((s) => s.trim().isNotEmpty).length;
              final isGlobal = locCode.startsWith('GL-') ||
                  locCode == 'GL' ||
                  name.toLowerCase().contains('global') ||
                  locCount >= 60 ||
                  upperCountry == 'GLOBAL';
              final isMulti = !isGlobal &&
                  (locCode.contains('-') || locCount > 1 || upperCountry == 'EU');
              if (upperCountry == 'EU' &&
                  !locCode.startsWith('EU-') &&
                  !name.toLowerCase().contains('europe')) {
                continue;
              }
              if ((upperCountry == 'GLOBAL' || upperCountry == 'GL') &&
                  !locCode.startsWith('GL-') &&
                  !name.toLowerCase().contains('global') &&
                  locCount < 60) {
                continue;
              }
              final volumeBytes = (map['volume'] as num?)?.toInt() ?? 1073741824;
              final volumeMb = (volumeBytes / (1024 * 1024)).round();
              final duration = (map['duration'] as num?)?.toInt() ?? 30;

              // Price in eSIM Access is in 1/10,000 USD (>= 100 scaled by 10,000, matching web)
              final rawPrice = (map['price'] as num?)?.toDouble() ?? 20000.0;
              final wholesale = double.parse(
                (rawPrice >= 100 ? rawPrice / 10000.0 : rawPrice).toStringAsFixed(4),
              );

              final rawRetail = (map['retailPrice'] as num?)?.toDouble();
              final convertedRetail = rawRetail != null && rawRetail > 0
                  ? (rawRetail >= 100 ? rawRetail / 10000.0 : rawRetail)
                  : (wholesale * 1.65 + 0.50);
              final markupFloor = wholesale * 1.65 + 0.50;
              final combined = convertedRetail > markupFloor ? convertedRetail : markupFloor;
              final flooredRetail = combined < 4.50 ? 4.50 : combined;
              final retail = double.parse(flooredRetail.toStringAsFixed(2));

              // Extract real carrier networks
              final carriers = <String>[];
              final netList = map['locationNetworkList'] as List<dynamic>?;
              if (netList != null) {
                for (final loc in netList) {
                  final opList = (loc as Map<String, dynamic>)['operatorList'] as List<dynamic>?;
                  if (opList != null) {
                    for (final op in opList) {
                      final opMap = op as Map<String, dynamic>;
                      final opName = opMap['operatorName'];
                      final netType = opMap['networkType'] ?? '5G';
                      if (opName != null && !carriers.contains('$opName ($netType)')) {
                        carriers.add('$opName ($netType)');
                      }
                    }
                  }
                }
              }
              if (carriers.isEmpty && map['netWork'] != null) {
                carriers.addAll(map['netWork'].toString().split(',').map((s) => s.trim()));
              }
              if (carriers.isEmpty) {
                carriers.add('Tier-1 High-Speed Partner');
              }

              // Determine display country name and category
              final codeToLookup = countryCode ?? locCode;
              final match = CountryData.allCountries.firstWhere(
                (c) => c.code.toUpperCase() == codeToLookup.toUpperCase(),
                orElse: () => CountryData(
                  code: codeToLookup,
                  name: map['location']?.toString() ?? codeToLookup,
                  flag: '🌐',
                ),
              );
              final countryDisplayName = match.name;

              // Automatic category classification
              ESimCategory detectedCategory = category ?? ESimCategory.local;
              if (category == null) {
                if (isGlobal) {
                  detectedCategory = ESimCategory.global;
                } else if (isMulti) {
                  detectedCategory = ESimCategory.regional;
                } else {
                  detectedCategory = ESimCategory.local;
                }
              }

              livePlans.add(
                ESimProduct(
                  id: pkgCode,
                  name: name,
                  countryCode: countryCode ?? locCode,
                  countryName: countryDisplayName,
                  region: isGlobal ? 'Global' : isMulti ? 'Regional' : 'International',
                  category: detectedCategory,
                  dataAllowanceMb: volumeMb,
                  validityDays: duration,
                  networkCoverage: (map['speed'] ?? '4G LTE / 5G High-Speed').toString(),
                  supportedNetworks: carriers,
                  price: retail,
                  providerCost: wholesale,
                  provider: 'esim_access',
                  instructions: 'Scan the QR code or enter LPA details in Settings > Cellular > Add eSIM.',
                ),
              );
            }

            if (livePlans.isNotEmpty) {
              // Deduplicate per dataAllowanceMb and validityDays, picking best price
              final uniquePlans = <String, ESimProduct>{};
              for (final plan in livePlans) {
                final key = countryCode != null
                    ? '${plan.dataAllowanceMb}_${plan.validityDays}'
                    : '${plan.countryCode}_${plan.dataAllowanceMb}_${plan.validityDays}';
                if (!uniquePlans.containsKey(key) || plan.price < uniquePlans[key]!.price) {
                  uniquePlans[key] = plan;
                }
              }
              final sorted = uniquePlans.values.toList()
                ..sort((a, b) {
                  if (countryCode != null) {
                    return a.dataAllowanceMb.compareTo(b.dataAllowanceMb);
                  }
                  final countryCmp = a.countryName.compareTo(b.countryName);
                  if (countryCmp != 0) return countryCmp;
                  return a.dataAllowanceMb.compareTo(b.dataAllowanceMb);
                });
              _plansCache[cacheKey] = (fetchedAt: DateTime.now(), plans: sorted);
              if (category == null) return sorted;
              return sorted.where((p) => p.category == category).toList();
            }
          }
        }
      } catch (e) {
        debugPrint('[eSIM Access] Failed fetching plans for $countryCode: $e');
      }

    // Never serve fake plans when carrier is unavailable or unconfigured
    return const [];
  }

  @override
  Future<void> precheckEsimPurchase(ESimProduct product) async {
    final code = accessCode?.trim();
    final hasExplicitCode = code != null && code.isNotEmpty && !code.contains('placeholder');
    if (!hasExplicitCode && Firebase.apps.isEmpty) {
      return;
    }
    final data = await _postJson('/open/balance/query', {});
    if (data == null || data['success'] == false || data['obj'] == null) {
      throw Exception('Unable to verify live eSIM inventory right now. Please try again shortly.');
    }
    final rawBal = (data['obj']['balance'] as num?)?.toDouble() ?? 0.0;
    final balanceUsd = double.parse((rawBal / 10000.0).toStringAsFixed(2));
    final needed = product.providerCost > 0 ? product.providerCost : 0.50;
    if (balanceUsd < needed) {
      debugPrint('[Admin Balance Needed] eSIM carrier balance (\$$balanceUsd) below cost (\$$needed).');
      throw Exception('eSIM inventory credits are currently recharging. Please try again shortly or contact support.');
    }
  }

  @override
  Future<ESimOrder> purchaseESIM({
    required String userId,
    required ESimProduct product,
  }) async {
    final code = accessCode?.trim();
    final hasExplicitCode = code != null && code.isNotEmpty && !code.contains('placeholder');
    final hasLiveChannel = hasExplicitCode || Firebase.apps.isNotEmpty;
    if (hasLiveChannel) {
      final txId = 'tx_sim_${DateTime.now().millisecondsSinceEpoch}_${userId.length > 6 ? userId.substring(0, 6) : userId}';
      final orderBody = {
        'transactionId': txId,
        'validateOnly': false,
        'packageInfoList': [
          {
            'packageCode': product.id,
            'count': 1,
            'price': (product.providerCost * 10000).round(),
          }
        ],
      };
      final data = await _postJson('/open/esim/order', orderBody);
      if (data == null || data['success'] == false || data['obj'] == null) {
        final errorMsg = data?['errorMsg'] ?? data?['message'] ?? 'Unable to reach carrier network.';
        throw Exception('eSIM Carrier: $errorMsg');
      }

      final obj = data['obj'] as Map<String, dynamic>;
      final esimList = obj['esimList'] as List<dynamic>?;
      Map<String, dynamic> esim = (esimList != null && esimList.isNotEmpty)
          ? esimList.first as Map<String, dynamic>
          : obj;

      final orderNo = (obj['orderNo'] ?? 'ord_esa_${DateTime.now().millisecondsSinceEpoch}').toString();
      String activationCode = (esim['ac'] ?? esim['qrCodeUrl'] ?? '').toString();

      // Poll /open/esim/query when eSIM Access allocates the LPA profile asynchronously
      if (activationCode.isEmpty && obj['orderNo'] != null) {
        for (var attempt = 0; attempt < 6; attempt++) {
          await Future.delayed(const Duration(milliseconds: 1500));
          final qData = await _postJson('/open/esim/query', {
            'orderNo': obj['orderNo'],
            'pager': {'pageNum': 1, 'pageSize': 10},
          });
          final qList = qData?['obj']?['esimList'] as List<dynamic>?;
          if (qList != null && qList.isNotEmpty) {
            esim = qList.first as Map<String, dynamic>;
            activationCode = (esim['ac'] ?? esim['qrCodeUrl'] ?? '').toString();
            if (activationCode.isNotEmpty) break;
          }
        }
      }

      if (activationCode.isEmpty) {
        throw Exception('eSIM Carrier: Order $orderNo is still allocating. Please contact support.');
      }

      final iccid = (esim['iccid'] ?? '').toString();
      final lpaParts = activationCode.split('\$');
      final smdpAddress = (esim['smdpAddress'] ?? (lpaParts.length >= 2 && lpaParts[1].isNotEmpty ? lpaParts[1] : 'smdp.plus')).toString();
      final now = DateTime.now();

      return ESimOrder(
        id: orderNo,
        userId: userId,
        productId: product.id,
        planName: product.name,
        countryCode: product.countryCode,
        countryName: product.countryName,
        dataAllowanceMb: product.dataAllowanceMb,
        dataUsedMb: 0,
        validityDays: product.validityDays,
        status: ESimStatus.readyToInstall,
        qrCodeData: activationCode,
        activationCode: activationCode,
        smdpAddress: smdpAddress,
        iccid: iccid,
        provider: 'esim_access',
        purchasePrice: product.price,
        purchasedAt: now,
        expiresAt: now.add(Duration(days: product.validityDays)),
      );
    }

    throw Exception('eSIM Carrier: Live carrier credentials are required.');
  }

  @override
  Future<Map<String, dynamic>> getESIMStatus(String iccid) async {
    final code = accessCode?.trim();
    final hasLiveChannel = (code != null && code.isNotEmpty && !code.contains('placeholder')) || Firebase.apps.isNotEmpty;
    if (hasLiveChannel) {
      final data = await _postJson('/open/esim/query', {'iccid': iccid});
      if (data != null && data['success'] != false && data['obj'] != null) {
        return data['obj'] as Map<String, dynamic>;
      }
    }
    throw Exception('eSIM Carrier: Unable to retrieve live eSIM status.');
  }

  @override
  Future<List<AvailablePhoneNumber>> getAvailableNumbers({
    required String countryCode,
    NumberType? type,
    NumberCapability? capability,
  }) async {
    return const [];
  }

  @override
  Future<RentedNumber> purchaseNumber({
    required String userId,
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
  }) async {
    throw UnsupportedError('Phone numbers are provisioned via Telnyx provider.');
  }

  @override
  Future<bool> releaseNumber(String numberId) async {
    return false;
  }

  @override
  Future<SmsMessage> sendSMS({
    required String userId,
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String messageText,
  }) async {
    throw UnsupportedError('SMS messaging is provisioned via Telnyx provider.');
  }

  @override
  Future<CallRecord> initiateCall({
    required String userId,
    required String fromNumber,
    required String toNumber,
    required String contactName,
  }) async {
    throw UnsupportedError('Voice calling is provisioned via Telnyx provider.');
  }

  @override
  Future<void> precheckNumberPurchase(AvailablePhoneNumber number) async {}

  @override
  Future<void> hangupCall(String callControlId) async {}

  @override
  Future<Map<String, String>> fetchWebRtcSession() async {
    throw UnsupportedError('WebRTC session is provisioned via Telnyx provider.');
  }

  @override
  Future<double> getCallRates(String countryCode) async {
    return 0.05;
  }
}

/// Multi-Supplier Telecom Provider
/// Routes eSIM provisioning dynamically across eSIM Access and eSIM Go,
/// while delegating DID phone numbers, SMS, and calls to Telnyx Global API.
class MultiSupplierTelecomProvider implements TelecomProviderInterface {
  String _activeEsimSupplierId;
  String _activeNumbersSupplierId;
  final EsimAccessTelecomProvider _esimAccess;
  final EsimGoTelecomProvider _esimGo;
  final TelnyxTelecomProvider _telnyx;

  MultiSupplierTelecomProvider({
    String activeEsimSupplier = 'esim_access',
    String activeNumbersSupplier = 'telnyx',
    String? esimAccessCode,
    String? esimGoApiKey,
    String? telnyxApiKey,
  })  : _activeEsimSupplierId = activeEsimSupplier,
        _activeNumbersSupplierId = activeNumbersSupplier,
        _esimAccess = EsimAccessTelecomProvider(accessCode: esimAccessCode),
        _esimGo = EsimGoTelecomProvider(apiKey: esimGoApiKey),
        _telnyx = TelnyxTelecomProvider(apiKey: telnyxApiKey);

  String get activeEsimSupplierId => _activeEsimSupplierId;
  String get activeNumbersSupplierId => _activeNumbersSupplierId;

  void setActiveEsimSupplier(String supplierId) {
    _activeEsimSupplierId = supplierId.toLowerCase().trim();
  }

  void setActiveNumbersSupplier(String supplierId) {
    _activeNumbersSupplierId = supplierId.toLowerCase().trim();
  }

  TelecomProviderInterface get _activeEsimProvider {
    if (_activeEsimSupplierId == 'esim_go' || _activeEsimSupplierId == 'esimgo') {
      return _esimGo;
    }
    return _esimAccess;
  }

  TelecomProviderInterface get _activeNumbersProvider => _telnyx;

  @override
  String get providerId => 'multi_supplier_gateway';

  @override
  String get providerDisplayName =>
      'Simsdey Multi-Supplier Telecom Hub (${_activeEsimProvider.providerDisplayName} + ${_activeNumbersProvider.providerDisplayName})';

  @override
  Future<List<String>> getSupportedCountries() => _activeEsimProvider.getSupportedCountries();

  @override
  Future<List<ESimProduct>> getESIMPlans({String? countryCode, ESimCategory? category}) =>
      _activeEsimProvider.getESIMPlans(countryCode: countryCode, category: category);

  @override
  Future<void> precheckEsimPurchase(ESimProduct product) =>
      _activeEsimProvider.precheckEsimPurchase(product);

  @override
  Future<ESimOrder> purchaseESIM({required String userId, required ESimProduct product}) =>
      _activeEsimProvider.purchaseESIM(userId: userId, product: product);

  @override
  Future<Map<String, dynamic>> getESIMStatus(String iccid) =>
      _activeEsimProvider.getESIMStatus(iccid);

  // Phone numbers, SMS, and WebRTC calls route through Telnyx
  @override
  Future<List<AvailablePhoneNumber>> getAvailableNumbers({
    required String countryCode,
    NumberType? type,
    NumberCapability? capability,
  }) =>
      _telnyx.getAvailableNumbers(
        countryCode: countryCode,
        type: type,
        capability: capability,
      );

  @override
  Future<RentedNumber> purchaseNumber({
    required String userId,
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
  }) =>
      _telnyx.purchaseNumber(userId: userId, number: number, billingPeriod: billingPeriod);

  @override
  Future<bool> releaseNumber(String numberId) => _telnyx.releaseNumber(numberId);

  @override
  Future<SmsMessage> sendSMS({
    required String userId,
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String messageText,
  }) =>
      _telnyx.sendSMS(
        userId: userId,
        conversationId: conversationId,
        fromNumber: fromNumber,
        toNumber: toNumber,
        messageText: messageText,
      );

  @override
  Future<CallRecord> initiateCall({
    required String userId,
    required String fromNumber,
    required String toNumber,
    required String contactName,
    String? callbackPhone,
  }) =>
      _telnyx.initiateCall(
        userId: userId,
        fromNumber: fromNumber,
        toNumber: toNumber,
        contactName: contactName,
        callbackPhone: callbackPhone,
      );

  @override
  Future<void> precheckNumberPurchase(AvailablePhoneNumber number) =>
      _telnyx.precheckNumberPurchase(number);

  @override
  Future<void> hangupCall(String callControlId) =>
      _telnyx.hangupCall(callControlId);

  @override
  Future<Map<String, String>> fetchWebRtcSession() =>
      _telnyx.fetchWebRtcSession();

  @override
  Future<double> getCallRates(String countryCode) => _telnyx.getCallRates(countryCode);
}

/// Telnyx High-Margin Wholesale Telecom Engine (Numbers, SMS & Voice)
class TelnyxTelecomProvider implements TelecomProviderInterface {
  static const String _messagingProfileId = '4001a201-265b-4f1a-a710-801be0852bd9';
  static const String _voiceConnectionId = '3098500431794406958';
  static const String _credentialConnectionId = '3095003420138931458';
  static const String _proxyBaseUrl = 'https://simsdey.com/api/proxy.php';

  final String? apiKey;

  TelnyxTelecomProvider({this.apiKey});

  bool get _hasExplicitKey {
    final raw = apiKey?.trim() ?? '';
    return raw.isNotEmpty &&
        !raw.contains('placeholder') &&
        !raw.contains('test_api_key');
  }

  Future<String?> _getFirebaseIdToken() async {
    if (Firebase.apps.isEmpty) return null;
    try {
      return await FirebaseAuth.instance.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  Uri _telnyxUri(
    String cleanPath, {
    required bool useProxy,
    Map<String, String>? queryParams,
  }) {
    if (useProxy) {
      return Uri.parse(_proxyBaseUrl).replace(
        queryParameters: {
          'provider': 'telnyx',
          'path': cleanPath,
          ...?queryParams,
        },
      );
    }
    return Uri.parse('https://api.telnyx.com/v2/$cleanPath').replace(
      queryParameters: queryParams,
    );
  }

  Future<Map<String, String>> _buildAuthHeaders({required bool useProxy, bool jsonBody = false}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (jsonBody) 'Content-Type': 'application/json',
    };
    if (_hasExplicitKey) {
      headers['Authorization'] = 'Bearer ${apiKey!.trim()}';
    }
    if (useProxy) {
      final token = await _getFirebaseIdToken();
      if (token == null || token.isEmpty) {
        throw Exception('Please sign in to complete this transaction.');
      }
      headers['X-Firebase-Auth'] = token;
    }
    return headers;
  }

  Future<({int statusCode, String body, bool serverBilled, double? billedUsd})> _sendTelnyxRequest(
    String method,
    String cleanPath, {
    Map<String, String>? queryParams,
    Object? jsonPayload,
    bool allowPublicCatalog = false,
  }) async {
    final useProxy = !_hasExplicitKey && Firebase.apps.isNotEmpty;
    if (!_hasExplicitKey && !useProxy) {
      throw Exception('Carrier Error: Live virtual number credentials are required.');
    }

    final headers = allowPublicCatalog && !_hasExplicitKey
        ? <String, String>{'Accept': 'application/json'}
        : await _buildAuthHeaders(useProxy: useProxy, jsonBody: jsonPayload != null);

    final uri = _telnyxUri(cleanPath, useProxy: useProxy, queryParams: queryParams);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.openUrl(method, uri);
      headers.forEach(req.headers.set);
      if (jsonPayload != null) {
        req.add(utf8.encode(jsonEncode(jsonPayload)));
      }
      final res = await req.close().timeout(const Duration(seconds: 12));
      final body = await res.transform(utf8.decoder).join();
      final serverBilled = res.headers.value('x-simsdey-server-billed') == '1';
      final billedUsd = double.tryParse(res.headers.value('x-simsdey-billed-usd') ?? '');
      return (statusCode: res.statusCode, body: body, serverBilled: serverBilled, billedUsd: billedUsd);
    } finally {
      client.close(force: true);
    }
  }

  static bool isMaskedTelnyxNumber(String rawNumber) {
    final trimmed = rawNumber.trim();
    return trimmed.isEmpty ||
        trimmed.contains('-') ||
        trimmed.contains('*') ||
        !RegExp(r'^\+\d{7,}$').hasMatch(trimmed);
  }

  static String normalizePhoneE164(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final cleaned = trimmed.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.startsWith('+')) return cleaned;
    // Assume NANP (+1) for 10-digit numbers or 11-digit starting with 1
    if (RegExp(r'^\d{10}$').hasMatch(cleaned)) return '+1$cleaned';
    if (RegExp(r'^1\d{10}$').hasMatch(cleaned)) return '+$cleaned';
    return '+$cleaned';
  }

  String _cleanCarrierError(String body, int statusCode, String fallback) {
    try {
      final errJson = jsonDecode(body) as Map<String, dynamic>?;
      final detail = errJson?['errors']?[0]?['detail']?.toString() ??
          errJson?['message']?.toString() ??
          fallback;
      return detail.replaceAll(RegExp(r'telnyx', caseSensitive: false), 'carrier');
    } catch (_) {
      return '$fallback (HTTP $statusCode).';
    }
  }

  @override
  String get providerId => 'telnyx';

  @override
  String get providerDisplayName => 'Telnyx Wholesale Telecom';

  @override
  Future<List<String>> getSupportedCountries() async {
    return [
      'US', 'GB', 'CA', 'DE', 'FR', 'ES', 'IT', 'AU', 'NL', 'SG',
      'NG', 'MX', 'BR', 'IE', 'SE', 'CH', 'ZA', 'NZ', 'BE', 'PL',
    ];
  }

  @override
  Future<List<ESimProduct>> getESIMPlans({String? countryCode, ESimCategory? category}) async {
    return const [];
  }

  @override
  Future<ESimOrder> purchaseESIM({required String userId, required ESimProduct product}) {
    throw UnsupportedError('eSIM provisioning is routed to eSIM Access / eSIM Go.');
  }

  @override
  Future<Map<String, dynamic>> getESIMStatus(String iccid) async {
    return {'status': 'UNSUPPORTED', 'provider': 'telnyx'};
  }

  @override
  Future<void> precheckEsimPurchase(ESimProduct product) async {}

  @override
  Future<List<AvailablePhoneNumber>> getAvailableNumbers({
    required String countryCode,
    NumberType? type,
    NumberCapability? capability,
  }) async {
    final cCode = countryCode.toUpperCase();

    final rawKey = apiKey?.trim() ?? '';
    final hasExplicitKey = rawKey.isNotEmpty &&
        !rawKey.contains('placeholder') &&
        !rawKey.contains('test_api_key');
    final useServerProxy = !hasExplicitKey && Firebase.apps.isNotEmpty;

    // 1. Live Telnyx API Query (direct with API key, or simsdey.com read-only catalog proxy)
    if (hasExplicitKey || useServerProxy) {
      HttpClient? client;
      try {
        client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
        final uri = useServerProxy
            ? Uri.parse(
                'https://simsdey.com/api/proxy.php?provider=telnyx&path=available_phone_numbers&filter%5Bcountry_code%5D=$cCode&filter%5Blimit%5D=12',
              )
            : Uri.parse(
                'https://api.telnyx.com/v2/available_phone_numbers?filter[country_code]=$cCode&filter[limit]=12',
              );
        final req = await client.getUrl(uri);
        if (hasExplicitKey) {
          req.headers.set('Authorization', 'Bearer $rawKey');
        }
        req.headers.set('Accept', 'application/json');
        final res = await req.close().timeout(const Duration(seconds: 18));
        final body = await res.transform(utf8.decoder).join();
        client.close();

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final data = json['data'] as List<dynamic>?;
          if (data != null && data.isNotEmpty) {
            final validItems = data.where((item) {
              if (item is! Map) return false;
              if (item['reservable'] == false) return false;
              final reqs = item['regulatory_requirements'];
              if (reqs is List && reqs.isNotEmpty) return false;
              final rawNumber = item['phone_number']?.toString() ?? '';
              if (isMaskedTelnyxNumber(rawNumber)) return false;
              return true;
            }).toList();

            if (validItems.isEmpty &&
                data.any((item) => item is Map && isMaskedTelnyxNumber(item['phone_number']?.toString() ?? ''))) {
              throw Exception(
                'Virtual number inventory is currently masked by the carrier. Complete Level 2 / account verification in Telnyx Mission Control to unlock purchasable numbers.',
              );
            }

            return validItems.map((item) {
              final rawNumber = item['phone_number']?.toString() ?? '';
              final id = item['id']?.toString() ?? 'tnx-${rawNumber.replaceAll(RegExp(r'\D'), '')}';
              final costVal = (item['cost_information']?['monthly_cost'] is num)
                  ? (item['cost_information']['monthly_cost'] as num).toDouble()
                  : double.tryParse(item['cost_information']?['monthly_cost']?.toString() ?? '') ?? 1.00;
              final upfrontVal = (item['cost_information']?['upfront_cost'] is num)
                  ? (item['cost_information']['upfront_cost'] as num).toDouble()
                  : double.tryParse(item['cost_information']?['upfront_cost']?.toString() ?? '') ?? 1.00;
              final costMonthly = costVal > 0 ? costVal : 1.00;
              final costUpfront = upfrontVal >= 0 ? upfrontVal : 1.00;
              final firstMonthCost = double.parse((costUpfront + costMonthly).toStringAsFixed(2));

              final features = (item['features'] as List<dynamic>?) ?? [];
              final hasSms = features.any((f) => (f is Map && f['name'] == 'sms') || f == 'sms');
              final hasVoice = features.any((f) => (f is Map && f['name'] == 'voice') || f == 'voice');
              final actualCap = (hasSms && hasVoice)
                  ? NumberCapability.smsAndVoice
                  : hasSms
                      ? NumberCapability.smsOnly
                      : NumberCapability.voiceOnly;

              final rawType = item['phone_number_type']?.toString().toLowerCase();
              final actualType = rawType == 'mobile'
                  ? NumberType.mobile
                  : rawType == 'toll_free'
                      ? NumberType.tollFree
                      : NumberType.local;

              final regions = (item['region_information'] as List<dynamic>?) ?? [];
              String loc = '';
              for (final r in regions) {
                if (r is Map && (r['region_type'] == 'rate_center' || r['region_type'] == 'location')) {
                  final candidate = r['region_name']?.toString().trim() ?? '';
                  if (candidate.isNotEmpty && !RegExp(r'^[-–—]+$').hasMatch(candidate)) {
                    loc = candidate;
                    break;
                  }
                }
              }
              final cName = loc.isNotEmpty
                  ? (cCode == 'US' ? 'United States ($loc)' : '$cCode ($loc)')
                  : (cCode == 'US' ? 'United States' : cCode);

              final dynamicMonthly = double.parse(
                ((costUpfront + costMonthly * 2.2 + 1.50).clamp(4.99, double.infinity)).toStringAsFixed(2),
              );
              final weeklyFloor = (firstMonthCost * 1.45 + 0.60).clamp(3.50, double.infinity);
              final dynamicWeekly = double.parse(
                ((dynamicMonthly * 0.60).clamp(weeklyFloor, double.infinity)).toStringAsFixed(2),
              );
              final dynamicDaily = double.parse(
                ((firstMonthCost * 1.25 + 0.25).clamp(2.75, double.infinity)).toStringAsFixed(2),
              );

              return AvailablePhoneNumber(
                id: id,
                phoneNumber: rawNumber,
                countryCode: cCode,
                countryName: cName,
                numberType: type ?? actualType,
                capability: capability ?? actualCap,
                provider: 'telnyx',
                monthlyPrice: dynamicMonthly,
                weeklyPrice: dynamicWeekly,
                dailyPrice: dynamicDaily,
                providerMonthlyCost: firstMonthCost,
              );
            }).toList();
          }
        }
      } catch (e) {
        if (e.toString().contains('masked by the carrier')) {
          rethrow;
        }
        debugPrint('[TelnyxTelecomProvider] Live query error: $e');
      }
      return const [];
    }

    return const [];
  }

  @override
  Future<void> precheckNumberPurchase(AvailablePhoneNumber number) async {
    if (isMaskedTelnyxNumber(number.phoneNumber)) {
      throw Exception(
        'Carrier Error: Number ${number.phoneNumber} is masked and cannot be ordered until Telnyx account verification is completed in Mission Control.',
      );
    }
    final useProxy = !_hasExplicitKey && Firebase.apps.isNotEmpty;
    if (!_hasExplicitKey && !useProxy) {
      throw Exception('Carrier Error: Live virtual number credentials are required.');
    }

    final balRes = await _sendTelnyxRequest('GET', 'balance');
    if (balRes.statusCode < 200 || balRes.statusCode >= 300) {
      throw Exception(
        _cleanCarrierError(balRes.body, balRes.statusCode, 'Unable to verify virtual number carrier balance right now'),
      );
    }
    final balJson = jsonDecode(balRes.body) as Map<String, dynamic>?;
    final balData = balJson?['data'] as Map<String, dynamic>?;
    final availCredit = double.tryParse(
          (balData?['available_credit'] ?? balData?['balance'] ?? '0').toString(),
        ) ??
        0.0;
    final needed = number.providerMonthlyCost > 0 ? number.providerMonthlyCost : 2.00;
    if (availCredit < needed) {
      throw Exception('Virtual line credits are currently recharging. Please try again shortly.');
    }

    final checkRes = await _sendTelnyxRequest(
      'GET',
      'available_phone_numbers',
      queryParams: {'filter[phone_number]': number.phoneNumber},
      allowPublicCatalog: true,
    );
    if (checkRes.statusCode >= 200 && checkRes.statusCode < 300) {
      final checkJson = jsonDecode(checkRes.body) as Map<String, dynamic>?;
      final list = checkJson?['data'] as List<dynamic>?;
      final first = (list != null && list.isNotEmpty) ? list.first as Map<String, dynamic>? : null;
      if (first == null || first['reservable'] == false) {
        throw Exception('Number ${number.phoneNumber} was just reserved by another user. Please choose another line.');
      }
    }
  }

  @override
  Future<RentedNumber> purchaseNumber({
    required String userId,
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
  }) async {
    if (isMaskedTelnyxNumber(number.phoneNumber)) {
      throw Exception(
        'Carrier Error: Number ${number.phoneNumber} is masked and cannot be ordered until Telnyx account verification is completed in Mission Control.',
      );
    }
    String provId = 'tnx-num-${DateTime.now().millisecondsSinceEpoch}';
    String? telnyxOrderId;
    String? telnyxNumberId;
    final selectedPrice = billingPeriod == RentalBillingPeriod.daily
        ? number.dailyPrice
        : billingPeriod == RentalBillingPeriod.weekly
            ? number.weeklyPrice
            : number.monthlyPrice;
    final days = billingPeriod == RentalBillingPeriod.daily
        ? 1
        : billingPeriod == RentalBillingPeriod.weekly
            ? 7
            : billingPeriod == RentalBillingPeriod.annual
                ? 365
                : 30;

    try {
      final res = await _sendTelnyxRequest(
        'POST',
        'number_orders',
        jsonPayload: {
          'phone_numbers': [{'phone_number': number.phoneNumber}],
          'messaging_profile_id': _messagingProfileId,
          'connection_id': _voiceConnectionId,
        },
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        telnyxOrderId = json['data']?['id']?.toString();
        final orderedNums = json['data']?['phone_numbers'] as List<dynamic>?;
        final firstItem = (orderedNums != null && orderedNums.isNotEmpty)
            ? orderedNums.first
            : null;
        telnyxNumberId =
            firstItem is Map ? firstItem['id']?.toString() : null;
        provId = (telnyxNumberId != null && telnyxNumberId.isNotEmpty)
            ? telnyxNumberId
            : (telnyxOrderId ?? provId);

        // Best-effort lookup of the actual phone_numbers resource ID for clean future release
        try {
          final lookupRes = await _sendTelnyxRequest(
            'GET',
            'phone_numbers',
            queryParams: {'filter[phone_number]': number.phoneNumber},
          );
          if (lookupRes.statusCode >= 200 && lookupRes.statusCode < 300) {
            final lJson = jsonDecode(lookupRes.body) as Map<String, dynamic>;
            final lData = lJson['data'] as List<dynamic>?;
            final realId = (lData != null && lData.isNotEmpty && lData.first is Map)
                ? lData.first['id']?.toString()
                : null;
            if (realId != null && realId.isNotEmpty) {
              telnyxNumberId = realId;
            }
          }
        } catch (_) {}
      } else {
        throw Exception(
          'Carrier Error: ${_cleanCarrierError(res.body, res.statusCode, 'Carrier rejected number order')}',
        );
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('Carrier Error:')) {
        rethrow;
      }
      if (e is Exception && e.toString().contains('Please sign in')) {
        rethrow;
      }
      throw Exception('Carrier Error: Unable to reserve ${number.phoneNumber}.');
    }

    String? userSipUsername;
    String? userForwardingNumber;
    if (Firebase.apps.isNotEmpty && userId.isNotEmpty) {
      try {
        final uSnap = await FirebaseFirestore.instance.collection('users').doc(userId).get();
        if (uSnap.exists) {
          final uData = uSnap.data();
          final rawSip = uData?['telnyxSipUsername']?.toString().trim() ?? '';
          final rawFwd = uData?['forwardingNumber']?.toString().trim() ?? '';
          if (rawSip.isNotEmpty) userSipUsername = rawSip;
          if (rawFwd.isNotEmpty) userForwardingNumber = rawFwd;
        }
      } catch (_) {}
    }

    final starter = RentedNumber.starterQuotaForPeriod(billingPeriod);
    final now = DateTime.now();
    return RentedNumber(
      id: provId,
      userId: userId,
      phoneNumber: number.phoneNumber,
      countryCode: number.countryCode,
      countryName: number.countryName,
      numberType: number.numberType,
      capability: number.capability,
      provider: 'telnyx',
      telnyxNumberId: telnyxNumberId,
      telnyxOrderId: telnyxOrderId,
      externalRef: telnyxNumberId ?? number.phoneNumber,
      sipUsername: userSipUsername,
      forwardingNumber: userForwardingNumber,
      purchasePrice: selectedPrice,
      renewalPrice: number.monthlyPrice,
      billingPeriod: billingPeriod,
      status: NumberStatus.active,
      autoRenew: true,
      purchasedAt: now,
      expiresAt: now.add(Duration(days: days)),
      callerIdVerified: true,
      includedVoiceMinutes: starter.voiceMinutes,
      voiceMinutesUsed: 0,
      includedSmsCount: starter.smsCount,
      smsUsedCount: 0,
    );
  }

  @override
  Future<bool> releaseNumber(String numberId) async {
    final ref = numberId.trim();
    if (ref.isEmpty) return false;

    try {
      Future<int> deleteById(String telnyxNumId) async {
        final res = await _sendTelnyxRequest(
          'DELETE',
          'phone_numbers/${Uri.encodeComponent(telnyxNumId)}',
        );
        return res.statusCode;
      }

      Future<bool> deleteByPhoneLookup(String phoneRef) async {
        final e164 = normalizePhoneE164(phoneRef);
        final res = await _sendTelnyxRequest(
          'GET',
          'phone_numbers',
          queryParams: {'filter[phone_number]': e164},
        );
        if (res.statusCode < 200 || res.statusCode >= 300) return false;
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final dataList = (json['data'] as List<dynamic>?) ?? [];
        if (dataList.isEmpty) return true;
        bool allReleased = true;
        for (final item in dataList) {
          final id = (item as Map<String, dynamic>?)?['id']?.toString().trim() ?? '';
          if (id.isNotEmpty) {
            final code = await deleteById(id);
            if (!((code >= 200 && code < 300) || code == 404)) {
              allReleased = false;
            }
          }
        }
        return allReleased;
      }

      final isPhoneLike = ref.startsWith('+') || RegExp(r'^\+?[\d\s()-]{7,20}$').hasMatch(ref);
      if (isPhoneLike) {
        return await deleteByPhoneLookup(ref);
      }

      if (ref.startsWith('tnx-') || ref.startsWith('telnyx_')) {
        return false;
      }

      final code = await deleteById(ref);
      return (code >= 200 && code < 300) || code == 404;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<SmsMessage> sendSMS({
    required String userId,
    required String conversationId,
    required String fromNumber,
    required String toNumber,
    required String messageText,
  }) async {
    final cleanFrom = normalizePhoneE164(fromNumber);
    final cleanTo = normalizePhoneE164(toNumber);
    if (cleanFrom.isEmpty || cleanTo.isEmpty) {
      throw Exception('SMS Carrier: Sender and recipient numbers are required.');
    }

    final quote = OutboundDestinationPricing.quote(cleanTo);
    if (!quote.allowed) {
      throw Exception('SMS Carrier: ${quote.blockReason ?? 'Destination not permitted.'}');
    }

    String msgId = 'TNX-MSG-${DateTime.now().millisecondsSinceEpoch}';
    bool serverBilled = false;
    double billedCost = quote.smsRateUsd;
    try {
      final res = await _sendTelnyxRequest(
        'POST',
        'messages',
        jsonPayload: {
          'from': cleanFrom,
          'to': cleanTo,
          'text': messageText,
        },
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        msgId = json['data']?['id']?.toString() ?? msgId;
        serverBilled = res.serverBilled;
        if (res.billedUsd != null) {
          billedCost = res.billedUsd!;
        }
      } else {
        throw Exception(
          'SMS Carrier: ${_cleanCarrierError(res.body, res.statusCode, 'Carrier rejected outbound SMS')}',
        );
      }
    } catch (e) {
      if (e is Exception && (e.toString().contains('SMS Carrier:') || e.toString().contains('Please sign in'))) {
        rethrow;
      }
      throw Exception('SMS Carrier: Unable to send message right now.');
    }

    return SmsMessage(
      id: msgId,
      conversationId: conversationId,
      userId: userId,
      senderNumber: cleanFrom,
      recipientNumber: cleanTo,
      text: messageText,
      status: MessageStatus.delivered,
      direction: CallDirection.outgoing,
      timestamp: DateTime.now(),
      externalMessageId: msgId,
      cost: billedCost,
      serverBilled: serverBilled,
    );
  }

  @override
  Future<CallRecord> initiateCall({
    required String userId,
    required String fromNumber,
    required String toNumber,
    required String contactName,
    String? callbackPhone,
  }) async {
    final cleanTo = normalizePhoneE164(toNumber);
    final cleanFrom = normalizePhoneE164(fromNumber);
    final cleanCallback = callbackPhone != null && callbackPhone.trim().isNotEmpty
        ? normalizePhoneE164(callbackPhone)
        : '';
    if (cleanFrom.isEmpty || cleanTo.isEmpty) {
      throw Exception('Voice Carrier: Caller ID and destination number are required.');
    }
    final quote = OutboundDestinationPricing.quote(cleanTo);
    if (!quote.allowed) {
      throw Exception('Voice Carrier: ${quote.blockReason ?? 'Destination not permitted.'}');
    }

    final callDocId = 'call_${DateTime.now().millisecondsSinceEpoch}';
    final targetLegA = cleanCallback.isNotEmpty ? cleanCallback : cleanTo;
    final bodyMap = <String, dynamic>{
      'connection_id': _voiceConnectionId,
      'from': cleanFrom,
      'to': targetLegA,
    };
    if (cleanCallback.isNotEmpty) {
      bodyMap['client_state'] = base64Encode(
        utf8.encode(
          jsonEncode({
            'action': 'bridge_outbound',
            'userId': userId,
            'toNumber': cleanTo,
            'callerNumber': cleanFrom,
            'callDocId': callDocId,
          }),
        ),
      );
    }

    try {
      final res = await _sendTelnyxRequest('POST', 'calls', jsonPayload: bodyMap);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          'Voice Carrier: ${_cleanCarrierError(res.body, res.statusCode, 'Carrier rejected outbound call')}',
        );
      }
      final json = jsonDecode(res.body) as Map<String, dynamic>?;
      final controlId = json?['data']?['call_control_id']?.toString();

      return CallRecord(
        id: callDocId,
        userId: userId,
        fromNumber: cleanFrom,
        toNumber: cleanTo,
        contactName: contactName.isNotEmpty ? contactName : cleanTo,
        direction: CallDirection.outgoing,
        status: CallStatus.ringing,
        startedAt: DateTime.now(),
        ratePerMinute: quote.voiceRateUsd,
        provider: controlId != null && controlId.isNotEmpty ? 'telnyx:$controlId' : 'telnyx',
      );
    } catch (e) {
      if (e is Exception && (e.toString().contains('Voice Carrier:') || e.toString().contains('Please sign in'))) {
        rethrow;
      }
      throw Exception('Voice Carrier: Unable to place call right now.');
    }
  }

  @override
  Future<void> hangupCall(String callControlId) async {
    final cleanId = callControlId.replaceFirst('telnyx:', '').trim();
    if (cleanId.isEmpty || cleanId == 'telnyx') return;
    try {
      await _sendTelnyxRequest(
        'POST',
        'calls/${Uri.encodeComponent(cleanId)}/actions/hangup',
        jsonPayload: <String, dynamic>{},
      );
    } catch (_) {}
  }

  @override
  Future<Map<String, String>> fetchWebRtcSession() async {
    final uid = Firebase.apps.isNotEmpty ? (FirebaseAuth.instance.currentUser?.uid ?? '') : '';
    if (uid.isEmpty) {
      throw Exception('Please sign in before connecting voice calling.');
    }

    // Primary: Simsdey authenticated proxy mints/reuses per-user Telnyx credential + 24h JWT
    if (Firebase.apps.isNotEmpty) {
      final fbToken = await _getFirebaseIdToken();
      if (fbToken != null && fbToken.isNotEmpty) {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
        try {
          final uri = Uri.parse('$_proxyBaseUrl?action=telnyx_webrtc_session');
          final req = await client.postUrl(uri);
          req.headers.set('Accept', 'application/json');
          req.headers.set('Content-Type', 'application/json');
          req.headers.set('X-Firebase-Auth', fbToken);
          req.add(utf8.encode('{}'));
          final res = await req.close().timeout(const Duration(seconds: 12));
          final body = await res.transform(utf8.decoder).join();
          if (res.statusCode >= 200 && res.statusCode < 300) {
            final json = jsonDecode(body) as Map<String, dynamic>?;
            final token = json?['token']?.toString().trim() ?? '';
            final sipUsername = json?['sipUsername']?.toString().trim() ?? '';
            final credentialId = json?['credentialId']?.toString().trim() ?? '';
            if (token.isNotEmpty) {
              return {
                'token': token,
                'sipUsername': sipUsername,
                'credentialId': credentialId,
              };
            }
          } else if (!_hasExplicitKey) {
            throw Exception(
              'Voice Carrier: ${_cleanCarrierError(body, res.statusCode, 'Unable to initialize VoIP session')}',
            );
          }
        } finally {
          client.close(force: true);
        }
      }
    }

    // Admin direct fallback when apiKey is explicitly loaded in-session
    if (_hasExplicitKey) {
      String credId = '';
      String sipUsername = '';
      try {
        final uSnap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        credId = uSnap.data()?['telnyxCredentialId']?.toString().trim() ?? '';
        sipUsername = uSnap.data()?['telnyxSipUsername']?.toString().trim() ?? '';
      } catch (_) {}

      if (credId.isNotEmpty) {
        final gRes = await _sendTelnyxRequest('GET', 'telephony_credentials/$credId');
        if (gRes.statusCode >= 200 && gRes.statusCode < 300) {
          final gJson = jsonDecode(gRes.body) as Map<String, dynamic>?;
          sipUsername = gJson?['data']?['sip_username']?.toString().trim() ?? sipUsername;
        } else {
          credId = '';
        }
      }
      if (credId.isEmpty) {
        final cRes = await _sendTelnyxRequest(
          'POST',
          'telephony_credentials',
          jsonPayload: {
            'connection_id': _credentialConnectionId,
            'name': 'simsdey_${uid.substring(0, uid.length > 24 ? 24 : uid.length)}',
          },
        );
        if (cRes.statusCode < 200 || cRes.statusCode >= 300) {
          throw Exception(
            'Voice Carrier: ${_cleanCarrierError(cRes.body, cRes.statusCode, 'Unable to create VoIP credential')}',
          );
        }
        final cJson = jsonDecode(cRes.body) as Map<String, dynamic>?;
        credId = cJson?['data']?['id']?.toString().trim() ?? '';
        sipUsername = cJson?['data']?['sip_username']?.toString().trim() ?? '';
        if (credId.isNotEmpty && sipUsername.isNotEmpty) {
          try {
            await FirebaseFirestore.instance.collection('users').doc(uid).set({
              'telnyxCredentialId': credId,
              'telnyxSipUsername': sipUsername,
            }, SetOptions(merge: true));
          } catch (_) {}
        }
      }
      final tRes = await _sendTelnyxRequest(
        'POST',
        'telephony_credentials/$credId/token',
        jsonPayload: <String, dynamic>{},
      );
      if (tRes.statusCode >= 200 && tRes.statusCode < 300) {
        String token = tRes.body.trim();
        try {
          final decoded = jsonDecode(tRes.body);
          if (decoded is Map && decoded['data'] is String) {
            token = decoded['data'] as String;
          }
        } catch (_) {}
        if (token.isNotEmpty) {
          return {
            'token': token,
            'sipUsername': sipUsername,
            'credentialId': credId,
          };
        }
      }
    }

    throw Exception('Voice Carrier: Live voice session could not be initialized.');
  }

  @override
  Future<double> getCallRates(String countryCode) async {
    final code = countryCode.toUpperCase();
    if (code == 'US' || code == 'CA' || code == 'GB' || code == 'UK') {
      return 0.03;
    }
    return 0.08;
  }

  /// Syncs active phone number Call/SMS routing to the server proxy registry.
  Future<void> syncNumberRouting() async {
    if (Firebase.apps.isEmpty) return;
    final fbToken = await _getFirebaseIdToken();
    if (fbToken == null || fbToken.isEmpty) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse('$_proxyBaseUrl?action=sync_number_routing');
      final req = await client.postUrl(uri);
      req.headers.set('Accept', 'application/json');
      req.headers.set('Content-Type', 'application/json');
      req.headers.set('X-Firebase-Auth', fbToken);
      req.add(utf8.encode('{}'));
      final res = await req.close().timeout(const Duration(seconds: 8));
      await res.drain<void>();
    } catch (_) {
    } finally {
      client.close(force: true);
    }
  }

  /// Fetches buffered inbound SMS messages for the signed-in user from proxy.php.
  Future<List<Map<String, dynamic>>> fetchBufferedInboundSms() async {
    if (Firebase.apps.isEmpty) return const [];
    final fbToken = await _getFirebaseIdToken();
    if (fbToken == null || fbToken.isEmpty) return const [];
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.parse('$_proxyBaseUrl?action=sync_inbound_sms');
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/json');
      req.headers.set('X-Firebase-Auth', fbToken);
      final res = await req.close().timeout(const Duration(seconds: 10));
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final json = jsonDecode(body) as Map<String, dynamic>?;
        final list = json?['messages'] as List<dynamic>?;
        if (list != null) {
          return list.whereType<Map<String, dynamic>>().toList();
        }
      }
    } catch (_) {
    } finally {
      client.close(force: true);
    }
    return const [];
  }

  /// Acknowledges buffered inbound SMS IDs so they are cleared from the proxy buffer.
  Future<void> ackBufferedInboundSms(List<String> ids) async {
    if (ids.isEmpty || Firebase.apps.isEmpty) return;
    final fbToken = await _getFirebaseIdToken();
    if (fbToken == null || fbToken.isEmpty) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse('$_proxyBaseUrl?action=ack_inbound_sms');
      final req = await client.postUrl(uri);
      req.headers.set('Accept', 'application/json');
      req.headers.set('Content-Type', 'application/json');
      req.headers.set('X-Firebase-Auth', fbToken);
      req.add(utf8.encode(jsonEncode({'ids': ids})));
      final res = await req.close().timeout(const Duration(seconds: 8));
      await res.drain<void>();
    } catch (_) {
    } finally {
      client.close(force: true);
    }
  }
}

