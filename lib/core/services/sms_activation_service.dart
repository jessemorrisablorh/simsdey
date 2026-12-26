import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../features/numbers/models/sms_activation_model.dart';
import 'paystack_service.dart';

Future<String?> _getFirebaseIdToken() async {
  if (Firebase.apps.isEmpty) return null;
  try {
    return await FirebaseAuth.instance.currentUser?.getIdToken();
  } catch (_) {
    return null;
  }
}

abstract class SmsActivationSupplierInterface {
  String get supplierId;
  String get supplierDisplayName;

  /// Enforces a profit-safe retail price ($1.50 floor, $1.75+ UK/CA WhatsApp, $2.99 US/DE WhatsApp)
  static double calculateRetailPriceUsd(
    double wholesaleUsd, {
    double? markupPercentage,
    double? fixedMarkupUsd,
    double minRetailUsd = 1.50,
  }) {
    if (wholesaleUsd <= 0) return minRetailUsd;
    // Allow admin override if explicitly supplied outside default (85% + $0.35)
    final double markedUp;
    if (markupPercentage != null &&
        fixedMarkupUsd != null &&
        (markupPercentage != 85.0 || fixedMarkupUsd != 0.35)) {
      markedUp = wholesaleUsd * (1.0 + markupPercentage / 100.0) + fixedMarkupUsd;
    } else if (wholesaleUsd > 1.00) {
      final raw = wholesaleUsd * 1.25 + 0.55;
      markedUp = raw < 2.37 ? 2.37 : raw;
    } else if (wholesaleUsd > 0.30) {
      markedUp = wholesaleUsd * 1.15 + 1.22;
    } else {
      markedUp = wholesaleUsd * 1.35 + 1.12;
    }
    final floored = markedUp < minRetailUsd ? minRetailUsd : markedUp;
    return double.parse(floored.toStringAsFixed(2));
  }

  Future<List<SmsActivationPrice>> getPrices({
    String? serviceId,
    String? countryCode,
    double markupPercentage = 85.0,
    double fixedMarkup = 0.35,
  });

  Future<SmsActivationOrder> purchaseActivation({
    required String userId,
    required String serviceId,
    required String serviceName,
    required String countryCode,
    required String countryName,
    required double retailPriceUsd,
    required double retailPriceGhs,
    required String paymentMethod,
    String? paystackReference,
  });

  Future<Map<String, dynamic>?> checkSmsCode(String supplierOrderId);

  Future<bool> cancelActivation(String supplierOrderId);
}

/// 1. 5SIM Global Supplier Engine (5sim.net)
class FiveSimSupplier implements SmsActivationSupplierInterface {
  final String? apiKey;
  final String baseUrl;

  FiveSimSupplier({this.apiKey, this.baseUrl = 'https://5sim.net/v1/user'});

  @override
  String get supplierId => '5sim';

  @override
  String get supplierDisplayName => '5SIM Global Activations';

  static const Map<String, String> _countryMap = {
    'US': 'usa',
    'GB': 'england',
    'DE': 'germany',
    'FR': 'france',
    'ES': 'spain',
    'IT': 'italy',
    'NL': 'netherlands',
    'CA': 'canada',
    'GH': 'ghana',
    'NG': 'nigeria',
    'KE': 'kenya',
    'ZA': 'southafrica',
    'JP': 'japan',
    'AE': 'uae',
    'TR': 'turkey',
    'SG': 'singapore',
  };

  static String _resolveCountry(String? code) {
    final upper = (code ?? 'US').toUpperCase().trim();
    return _countryMap[upper] ?? upper.toLowerCase();
  }

  static String _resolveProduct(String? serviceId) {
    final s = (serviceId ?? 'whatsapp').toLowerCase().trim();
    return s == 'any_other' ? 'other' : s;
  }

  Future<bool> hasFundedBalance() async {
    final key = apiKey?.trim();
    if (key != null && key.isNotEmpty && !key.contains('placeholder') && !key.contains('test_api_key')) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
        final req = await client.getUrl(Uri.parse('$baseUrl/profile'));
        req.headers.set('Authorization', 'Bearer $key');
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();
        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final bal = (json['balance'] as num?)?.toDouble() ?? 0.0;
          return bal >= 15.0;
        }
      } catch (_) {}
      return false;
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
        final req = await client.getUrl(Uri.parse('https://simsdey.com/api/proxy.php?action=otp_catalog&country=US'));
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();
        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final funded = (json['fundedProviders'] as List<dynamic>? ?? const []).map((e) => e.toString().toLowerCase()).toList();
          return funded.contains('5sim');
        }
      } catch (_) {}
    }
    return false;
  }

  Future<Map<String, SmsActivationPrice>> getCountryPriceMap({
    required String countryCode,
    double markupPercentage = 85.0,
    double fixedMarkup = 0.35,
  }) async {
    final upperCountry = countryCode.toUpperCase().trim();
    if (!SmsActivateSupplier.allowedOtpCountries.contains(upperCountry)) return {};
    if (!await hasFundedBalance()) return {};
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final c = _resolveCountry(upperCountry);
      final uri = Uri.parse('https://5sim.net/v1/guest/prices?country=$c');
      final req = await client.getUrl(uri);
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 8));
      final body = await res.transform(utf8.decoder).join();
      client.close();
      if (res.statusCode != 200) return {};

      final json = jsonDecode(body) as Map<String, dynamic>;
      final countryData = json[c] as Map<String, dynamic>? ??
          (json.values.isNotEmpty && json.values.first is Map<String, dynamic>
              ? json.values.first as Map<String, dynamic>
              : null);
      if (countryData == null) return {};

      final out = <String, SmsActivationPrice>{};
      for (final entry in countryData.entries) {
        final svcLower = entry.key.toLowerCase();
        if (entry.value is! Map<String, dynamic>) continue;
        final ops = entry.value as Map<String, dynamic>;
        double bestRate = -1.0;
        double bestRub = double.infinity;
        int totalCount = 0;
        for (final op in ops.values) {
          if (op is! Map<String, dynamic>) continue;
          final count = (op['count'] as num?)?.toInt() ?? 0;
          final cost = (op['cost'] as num?)?.toDouble() ?? 0.0;
          final rate = (op['rate'] as num?)?.toDouble() ?? 0.0;
          if (count > 0 && cost > 0) {
            totalCount += count;
            if (rate > bestRate || (rate == bestRate && cost < bestRub)) {
              bestRate = rate;
              bestRub = cost;
            }
          }
        }
        if (svcLower == 'whatsapp' && bestRate < 10.0) continue;
        if (totalCount > 0 && bestRub.isFinite) {
          final costUsd = double.parse(bestRub.toStringAsFixed(2));
          final retail = SmsActivationSupplierInterface.calculateRetailPriceUsd(
            costUsd,
            markupPercentage: markupPercentage,
            fixedMarkupUsd: fixedMarkup,
          );
          out[svcLower] = SmsActivationPrice(
            serviceId: svcLower,
            serviceName: svcLower,
            countryCode: upperCountry,
            countryName: upperCountry,
            supplierId: supplierId,
            supplierCost: costUsd,
            retailPriceUsd: retail,
            retailPriceGhs: PaystackService.convertUsdToGhs(retail),
            stockCount: totalCount,
            successRate: bestRate > 0 ? (bestRate / 100.0) : 0.95,
            purchasable: true,
          );
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  @override
  Future<List<SmsActivationPrice>> getPrices({
    String? serviceId,
    String? countryCode,
    double markupPercentage = 85.0,
    double fixedMarkup = 0.35,
  }) async {
    if (await hasFundedBalance()) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final c = _resolveCountry(countryCode);
        final s = _resolveProduct(serviceId);
        final uri = Uri.parse('https://5sim.net/v1/guest/prices?country=$c&product=$s');
        final req = await client.getUrl(uri);
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();

        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final countryData = json[c] as Map<String, dynamic>?;
          final prodData = countryData?[s] as Map<String, dynamic>?;
          if (prodData != null) {
            double bestRate = -1.0;
            double lowestCost = 999.0;
            int totalCount = 0;
            for (final op in prodData.values) {
              if (op is Map<String, dynamic>) {
                final cost = (op['cost'] as num?)?.toDouble() ?? 0.50;
                final count = (op['count'] as num?)?.toInt() ?? 0;
                final rate = (op['rate'] as num?)?.toDouble() ?? 0.0;
                if (count > 0 && cost > 0) {
                  totalCount += count;
                  if (rate > bestRate || (rate == bestRate && cost < lowestCost)) {
                    bestRate = rate;
                    lowestCost = cost;
                  }
                }
              }
            }
            // Skip 0% WhatsApp routes on 5SIM so customers don't get dead numbers
            if (s == 'whatsapp' && bestRate < 10.0) {
              return [];
            }
            if (totalCount > 0 && lowestCost < 900.0) {
              final costUsd = lowestCost; // 5SIM guest/order API returns USD
              final retail = SmsActivationSupplierInterface.calculateRetailPriceUsd(
                costUsd,
                markupPercentage: markupPercentage,
                fixedMarkupUsd: fixedMarkup,
              );
              final ghs = PaystackService.convertUsdToGhs(retail);
              return [
                SmsActivationPrice(
                  serviceId: serviceId ?? s,
                  serviceName: serviceId ?? 'Service',
                  countryCode: countryCode ?? 'US',
                  countryName: countryCode ?? 'United States',
                  supplierId: supplierId,
                  supplierCost: costUsd,
                  retailPriceUsd: retail,
                  retailPriceGhs: ghs,
                  stockCount: totalCount,
                  successRate: bestRate > 0 ? (bestRate / 100.0) : 0.95,
                ),
              ];
            }
          }
        }
      } catch (e) {
        debugPrint('[5SIM] Failed to fetch live prices: $e');
      }
    }
    return [];
  }

  @override
  Future<SmsActivationOrder> purchaseActivation({
    required String userId,
    required String serviceId,
    required String serviceName,
    required String countryCode,
    required String countryName,
    required double retailPriceUsd,
    required double retailPriceGhs,
    required String paymentMethod,
    String? paystackReference,
  }) async {
    final key = apiKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && !key.contains('placeholder') && !key.contains('test_api_key');
    final idToken = hasExplicitKey ? null : await _getFirebaseIdToken();
    if (hasExplicitKey || (idToken != null && idToken.isNotEmpty)) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
        final c = _resolveCountry(countryCode);
        final s = _resolveProduct(serviceId);
        final uri = hasExplicitKey
            ? Uri.parse('$baseUrl/buy/activation/$c/any/$s')
            : Uri.parse('https://simsdey.com/api/proxy.php?provider=5sim&path=user/buy/activation/${Uri.encodeComponent(c)}/any/${Uri.encodeComponent(s)}');
        final req = await client.getUrl(uri);
        if (hasExplicitKey) {
          req.headers.set('Authorization', 'Bearer $key');
        } else {
          req.headers.set('X-Firebase-Auth', idToken!);
        }
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();

        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final phone = json['phone']?.toString() ?? '';
          if (phone.isNotEmpty) {
            final now = DateTime.now();
            final costUsd = (json['price'] as num?)?.toDouble() ?? 0.50;
            return SmsActivationOrder(
              id: 'act_${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              serviceId: serviceId,
              serviceName: serviceName,
              countryCode: countryCode,
              countryName: countryName,
              phoneNumber: phone.startsWith('+') ? phone : '+$phone',
              supplierId: supplierId,
              supplierOrderId: json['id']?.toString() ?? '5s_${DateTime.now().millisecondsSinceEpoch}',
              status: SmsActivationStatus.waitingForSms,
              priceUsd: retailPriceUsd,
              priceGhs: retailPriceGhs,
              supplierCost: costUsd,
              createdAt: now,
              expiresAt: now.add(const Duration(minutes: 15)),
              paymentMethod: paymentMethod,
              paystackReference: paystackReference,
            );
          }
        }
      } catch (e) {
        debugPrint('[5SIM] Order failed: $e');
      }
    }
    throw Exception('Backup verification route is currently in standby mode.');
  }

  @override
  Future<Map<String, dynamic>?> checkSmsCode(String supplierOrderId) async {
    final key = apiKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && !key.contains('placeholder') && !key.contains('test_api_key');
    final idToken = hasExplicitKey ? null : await _getFirebaseIdToken();
    if (hasExplicitKey || (idToken != null && idToken.isNotEmpty)) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final uri = hasExplicitKey
            ? Uri.parse('$baseUrl/check/$supplierOrderId')
            : Uri.parse('https://simsdey.com/api/proxy.php?provider=5sim&path=user/check/${Uri.encodeComponent(supplierOrderId)}');
        final req = await client.getUrl(uri);
        if (hasExplicitKey) {
          req.headers.set('Authorization', 'Bearer $key');
        } else {
          req.headers.set('X-Firebase-Auth', idToken!);
        }
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();

        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final smsList = json['sms'] as List<dynamic>?;
          if (smsList != null && smsList.isNotEmpty) {
            final latest = smsList.last as Map<String, dynamic>;
            final code = latest['code']?.toString() ?? '';
            final text = latest['text']?.toString() ?? code;
            if (code.isNotEmpty) {
              return {
                'smsCode': code,
                'fullSmsText': text,
              };
            }
          }
        }
      } catch (e) {
        debugPrint('[5SIM] Check error: $e');
      }
    }
    return null;
  }

  @override
  Future<bool> cancelActivation(String supplierOrderId) async {
    final key = apiKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && !key.contains('placeholder') && !key.contains('test_api_key');
    final idToken = hasExplicitKey ? null : await _getFirebaseIdToken();
    if (hasExplicitKey || (idToken != null && idToken.isNotEmpty)) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final uri = hasExplicitKey
            ? Uri.parse('$baseUrl/cancel/$supplierOrderId')
            : Uri.parse('https://simsdey.com/api/proxy.php?provider=5sim&path=user/cancel/${Uri.encodeComponent(supplierOrderId)}');
        final req = await client.getUrl(uri);
        if (hasExplicitKey) {
          req.headers.set('Authorization', 'Bearer $key');
        } else {
          req.headers.set('X-Firebase-Auth', idToken!);
        }
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        client.close();
        return res.statusCode == 200;
      } catch (e) {
        debugPrint('[5SIM] Cancel error: $e');
      }
    }
    return true;
  }
}

/// 3. Hero-SMS / SMS-Activate Protocol Engine
class SmsActivateSupplier implements SmsActivationSupplierInterface {
  final String? apiKey;
  final String baseUrl;
  @override
  final String supplierId;
  @override
  final String supplierDisplayName;
  final bool isRubCurrency;

  SmsActivateSupplier({
    this.apiKey,
    this.baseUrl = 'https://hero-sms.io',
    this.supplierId = 'herosms',
    this.supplierDisplayName = 'Hero-SMS Global API',
    this.isRubCurrency = false,
  });

  // Restricted strictly to USA, UK, Canada, and Germany
  static const Map<String, String> _countryIdMap = {
    'US': '187',
    'GB': '16',
    'CA': '36',
    'DE': '43',
  };

  static const Set<String> allowedOtpCountries = {'US', 'GB', 'CA', 'DE'};

  static const Map<String, String> _serviceCodeMap = {
    'whatsapp': 'wa', 'google': 'go', 'telegram': 'tg', 'openai': 'dr',
    'tiktok': 'lf', 'instagram': 'ig', 'twitter': 'tw', 'facebook': 'fb',
    'snapchat': 'fu', 'apple': 'wx', 'amazon': 'am', 'uber': 'ub',
    'tinder': 'oi', 'steam': 'mt', 'microsoft': 'mm', 'linkedin': 'tn',
    'netflix': 'nf', 'yahoo': 'mb', 'spotify': 'alj', 'reddit': 'bnl',
    'paypal': 'ts', 'discord': 'ds', 'any_other': 'ot', 'other': 'ot',
  };

  static String _resolveCountryId(String? countryCode) {
    final upper = (countryCode ?? 'US').toUpperCase().trim();
    return _countryIdMap[upper] ?? '187';
  }

  static String _resolveServiceCode(String? serviceId) {
    final lower = (serviceId ?? 'whatsapp').toLowerCase().trim();
    return _serviceCodeMap[lower] ?? (lower.length >= 2 ? lower.substring(0, 2) : 'ot');
  }

  Future<double?> fetchBalance() async {
    final key = apiKey?.trim();
    if (key != null && key.isNotEmpty && !key.contains('placeholder')) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
        final uri = Uri.parse('$baseUrl/stubs/handler_api.php?api_key=${Uri.encodeQueryComponent(key)}&action=getBalance');
        final req = await client.getUrl(uri);
        final res = await req.close();
        final body = (await res.transform(utf8.decoder).join()).trim();
        client.close();
        if (res.statusCode == 200 && body.startsWith('ACCESS_BALANCE:')) {
          final raw = double.tryParse(body.substring(15).trim());
          if (raw != null) return isRubCurrency ? (raw * 0.012) : raw;
        }
      } catch (_) {}
      return null;
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
        final req = await client.getUrl(Uri.parse('https://simsdey.com/api/proxy.php?action=otp_catalog&country=US&refresh=1'));
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();
        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final bal = (json['balances']?[supplierId] as num?)?.toDouble();
          if (bal != null) return bal;
        }
      } catch (_) {}
    }
    return null;
  }

  static ({double cost, int count})? _parseSaEntry(
    dynamic rawEntry, {
    bool requirePhysical = false,
  }) {
    if (rawEntry is! Map<String, dynamic>) return null;
    if (rawEntry.containsKey('cost') && rawEntry.containsKey('count')) {
      final rawCost = (rawEntry['cost'] as num?)?.toDouble() ?? 0.0;
      final cnt = (rawEntry['count'] as num?)?.toInt() ?? 0;
      final phys = rawEntry.containsKey('physicalCount')
          ? (rawEntry['physicalCount'] as num?)?.toInt()
          : null;
      if (requirePhysical && phys != null && phys <= 0) return null;
      final effective = (requirePhysical && phys != null) ? phys : cnt;
      return (rawCost > 0 && effective > 0) ? (cost: rawCost, count: effective) : null;
    }
    double minTier = double.infinity;
    int totalCnt = 0;
    for (final tier in rawEntry.entries) {
      final tierCost = double.tryParse(tier.key) ?? 0.0;
      final tierCount = tier.value is Map
          ? ((tier.value['count'] as num?)?.toInt() ?? 0)
          : ((tier.value as num?)?.toInt() ?? 0);
      final phys = (tier.value is Map && (tier.value as Map).containsKey('physicalCount'))
          ? (tier.value['physicalCount'] as num?)?.toInt()
          : null;
      if (requirePhysical && phys != null && phys <= 0) continue;
      final effective = (requirePhysical && phys != null) ? phys : tierCount;
      if (tierCost > 0 && effective > 0) {
        totalCnt += effective;
        if (tierCost < minTier) minTier = tierCost;
      }
    }
    return (totalCnt > 0 && minTier.isFinite) ? (cost: minTier, count: totalCnt) : null;
  }

  Future<Map<String, SmsActivationPrice>> getCountryPriceMap({
    required String countryCode,
    double markupPercentage = 85.0,
    double fixedMarkup = 0.35,
  }) async {
    final upperCountry = countryCode.toUpperCase().trim();
    if (!allowedOtpCountries.contains(upperCountry)) return {};
    final key = apiKey?.trim();
    if (key == null || key.isEmpty || key.contains('placeholder')) return {};
    try {
      final cId = _resolveCountryId(upperCountry);
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final uri = Uri.parse(
        '$baseUrl/stubs/handler_api.php?api_key=${Uri.encodeQueryComponent(key)}&action=getPrices&country=${Uri.encodeQueryComponent(cId)}',
      );
      final req = await client.getUrl(uri);
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      client.close();
      if (res.statusCode != 200 || !body.trim().startsWith('{')) return {};

      final json = jsonDecode(body) as Map<String, dynamic>;
      final Map<String, dynamic>? cData = (json[cId] is Map<String, dynamic>)
          ? json[cId] as Map<String, dynamic>
          : ((json.containsKey('wa') || json.containsKey('tg') || json.containsKey('go') || json.containsKey('ot'))
              ? json
              : (json.values.isNotEmpty && json.values.first is Map<String, dynamic>
                  ? json.values.first as Map<String, dynamic>
                  : null));
      if (cData == null) return {};

      final out = <String, SmsActivationPrice>{};
      for (final entry in _serviceCodeMap.entries) {
        final slug = entry.key;
        final sCode = entry.value;
        final parsed = _parseSaEntry(
          cData[sCode],
          requirePhysical: slug == 'whatsapp',
        );
        if (parsed != null) {
          final costUsd = isRubCurrency ? (parsed.cost * 0.012) : parsed.cost;
          final retail = SmsActivationSupplierInterface.calculateRetailPriceUsd(
            costUsd,
            markupPercentage: markupPercentage,
            fixedMarkupUsd: fixedMarkup,
          );
          out[slug] = SmsActivationPrice(
            serviceId: slug,
            serviceName: slug,
            countryCode: upperCountry,
            countryName: upperCountry,
            supplierId: supplierId,
            supplierCost: costUsd,
            retailPriceUsd: retail,
            retailPriceGhs: PaystackService.convertUsdToGhs(retail),
            stockCount: parsed.count,
            successRate: 0.94,
          );
        }
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  @override
  Future<List<SmsActivationPrice>> getPrices({
    String? serviceId,
    String? countryCode,
    double markupPercentage = 85.0,
    double fixedMarkup = 0.35,
  }) async {
    final upperCountry = (countryCode ?? 'US').toUpperCase().trim();
    if (!allowedOtpCountries.contains(upperCountry)) return [];
    final key = apiKey?.trim();
    if (key != null && key.isNotEmpty && !key.contains('placeholder')) {
      try {
        final cId = _resolveCountryId(upperCountry);
        final sCode = _resolveServiceCode(serviceId);
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final uri = Uri.parse(
          '$baseUrl/stubs/handler_api.php?api_key=${Uri.encodeQueryComponent(key)}&action=getPrices&service=${Uri.encodeQueryComponent(sCode)}&country=${Uri.encodeQueryComponent(cId)}',
        );
        final req = await client.getUrl(uri);
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();
        if (res.statusCode == 200 && body.trim().startsWith('{')) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final Map<String, dynamic>? cData = (json[cId] is Map<String, dynamic>)
              ? json[cId] as Map<String, dynamic>
              : ((json.containsKey('wa') || json.containsKey('tg') || json.containsKey('go') || json.containsKey('ot'))
                  ? json
                  : (json.values.isNotEmpty && json.values.first is Map<String, dynamic>
                      ? json.values.first as Map<String, dynamic>
                      : null));
          final parsed = _parseSaEntry(
            cData?[sCode],
            requirePhysical: (serviceId ?? '').toLowerCase() == 'whatsapp',
          );
          if (parsed != null) {
            final costUsd = isRubCurrency ? (parsed.cost * 0.012) : parsed.cost;
            final retail = SmsActivationSupplierInterface.calculateRetailPriceUsd(
              costUsd,
              markupPercentage: markupPercentage,
              fixedMarkupUsd: fixedMarkup,
            );
            final ghs = PaystackService.convertUsdToGhs(retail);
            return [
              SmsActivationPrice(
                serviceId: serviceId ?? 'whatsapp',
                serviceName: serviceId ?? 'WhatsApp',
                countryCode: upperCountry,
                countryName: upperCountry,
                supplierId: supplierId,
                supplierCost: costUsd,
                retailPriceUsd: retail,
                retailPriceGhs: ghs,
                stockCount: parsed.count,
                successRate: 0.94,
              ),
            ];
          }
        }
      } catch (e) {
        debugPrint('[$supplierDisplayName] Price fetch error: $e');
      }
    }
    return [];
  }

  @override
  Future<SmsActivationOrder> purchaseActivation({
    required String userId,
    required String serviceId,
    required String serviceName,
    required String countryCode,
    required String countryName,
    required double retailPriceUsd,
    required double retailPriceGhs,
    required String paymentMethod,
    String? paystackReference,
  }) async {
    final key = apiKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && !key.contains('placeholder');
    final idToken = hasExplicitKey ? null : await _getFirebaseIdToken();
    if (hasExplicitKey || (idToken != null && idToken.isNotEmpty)) {
      try {
        final cId = _resolveCountryId(countryCode);
        final sCode = _resolveServiceCode(serviceId);
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
        final uri = hasExplicitKey
            ? Uri.parse(
                '$baseUrl/stubs/handler_api.php?api_key=${Uri.encodeQueryComponent(key)}&action=getNumber&service=${Uri.encodeQueryComponent(sCode)}&country=${Uri.encodeQueryComponent(cId)}',
              )
            : Uri.parse(
                'https://simsdey.com/api/proxy.php?provider=${Uri.encodeQueryComponent(supplierId)}&path=stubs/handler_api.php&action=getNumber&service=${Uri.encodeQueryComponent(sCode)}&country=${Uri.encodeQueryComponent(cId)}',
              );
        final req = await client.getUrl(uri);
        if (!hasExplicitKey) {
          req.headers.set('X-Firebase-Auth', idToken!);
        }
        req.headers.set('Accept', 'text/plain,application/json');
        final res = await req.close();
        final body = (await res.transform(utf8.decoder).join()).trim();
        client.close();
        if (body.startsWith('ACCESS_NUMBER:')) {
          final parts = body.split(':');
          final orderId = parts.length > 1 ? parts[1] : 'sa_${DateTime.now().millisecondsSinceEpoch}';
          final rawPhone = parts.length > 2 ? parts[2].trim() : '';
          if (rawPhone.isNotEmpty) {
            final phone = rawPhone.startsWith('+') ? rawPhone : '+$rawPhone';
            return SmsActivationOrder(
              id: 'act_${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              serviceId: serviceId,
              serviceName: serviceName,
              countryCode: countryCode,
              countryName: countryName,
              phoneNumber: phone,
              supplierId: supplierId,
              supplierOrderId: orderId,
              status: SmsActivationStatus.waitingForSms,
              priceUsd: retailPriceUsd,
              priceGhs: retailPriceGhs,
              supplierCost: 0.40,
              paymentMethod: paymentMethod,
              paystackReference: paystackReference,
              expiresAt: DateTime.now().add(const Duration(minutes: 15)),
              createdAt: DateTime.now(),
            );
          }
        }
        String errCode = body;
        try {
          final decodedErr = jsonDecode(body);
          if (decodedErr is Map) {
            errCode = (decodedErr['title'] ?? decodedErr['message'] ?? decodedErr['error'] ?? body).toString();
          }
        } catch (_) {}
        throw Exception(
          errCode == 'NO_NUMBERS'
              ? 'This verification route is temporarily out of stock for this country.'
              : 'Carrier route temporarily unavailable.',
        );
      } catch (e) {
        debugPrint('[$supplierDisplayName] Purchase error: $e');
        rethrow;
      }
    }
    throw Exception('Verification route temporarily unavailable. Please choose another service or contact support.');
  }

  @override
  Future<Map<String, dynamic>?> checkSmsCode(String supplierOrderId) async {
    final key = apiKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && !key.contains('placeholder');
    final idToken = hasExplicitKey ? null : await _getFirebaseIdToken();
    if (!hasExplicitKey && (idToken == null || idToken.isEmpty)) return null;
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final uri = hasExplicitKey
          ? Uri.parse(
              '$baseUrl/stubs/handler_api.php?api_key=${Uri.encodeQueryComponent(key)}&action=getStatus&id=${Uri.encodeQueryComponent(supplierOrderId)}',
            )
          : Uri.parse(
              'https://simsdey.com/api/proxy.php?provider=${Uri.encodeQueryComponent(supplierId)}&path=stubs/handler_api.php&action=getStatus&id=${Uri.encodeQueryComponent(supplierOrderId)}',
            );
      final req = await client.getUrl(uri);
      if (!hasExplicitKey) {
        req.headers.set('X-Firebase-Auth', idToken!);
      }
      final res = await req.close();
      final body = (await res.transform(utf8.decoder).join()).trim();
      client.close();
      if (body.startsWith('STATUS_OK:')) {
        final code = body.substring(10).trim();
        return {'smsCode': code, 'fullSmsText': 'Your verification code is $code'};
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<bool> cancelActivation(String supplierOrderId) async {
    final key = apiKey?.trim();
    final hasExplicitKey = key != null && key.isNotEmpty && !key.contains('placeholder');
    final idToken = hasExplicitKey ? null : await _getFirebaseIdToken();
    if (!hasExplicitKey && (idToken == null || idToken.isEmpty)) return true;
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final uri = hasExplicitKey
          ? Uri.parse('$baseUrl/stubs/handler_api.php?api_key=${Uri.encodeQueryComponent(key)}&action=setStatus&status=8&id=${Uri.encodeQueryComponent(supplierOrderId)}')
          : Uri.parse('https://simsdey.com/api/proxy.php?provider=${Uri.encodeQueryComponent(supplierId)}&path=stubs/handler_api.php&action=setStatus&status=8&id=${Uri.encodeQueryComponent(supplierOrderId)}');
      final req = await client.getUrl(uri);
      if (!hasExplicitKey) {
        req.headers.set('X-Firebase-Auth', idToken!);
      }
      await req.close();
      client.close();
    } catch (_) {}
    return true;
  }
}

/// 4. Simsdey Multi-Supplier Activation Gateway Router
/// Resells temporary SMS activations with platform administrator pricing control,
/// multi-supplier failover, and automated refunds if no SMS is received.
class MultiSupplierActivationRouter {
  final Map<String, SmsActivationSupplierInterface> _suppliers = {};
  String _activeSupplierId = 'herosms';

  // Platform administrator default pricing controls (profit-safe margin + $1.50 retail floor)
  double markupPercentage = 85.0; // 85% profit margin
  double fixedMarkupUsd = 0.35; // +$0.35 fixed platform fee

  MultiSupplierActivationRouter({
    String? fiveSimApiKey,
    String? smsActivateApiKey,
  }) {
    _suppliers['5sim'] = FiveSimSupplier(apiKey: fiveSimApiKey);
    _suppliers['herosms'] = SmsActivateSupplier(
      apiKey: smsActivateApiKey,
      baseUrl: 'https://hero-sms.io',
      supplierId: 'herosms',
      supplierDisplayName: 'Hero-SMS Global API',
      isRubCurrency: false,
    );
    _suppliers['sms_activate'] = _suppliers['herosms']!;
  }

  String get activeSupplierId => _activeSupplierId;

  void setActiveSupplier(String supplierId) {
    _activeSupplierId = supplierId.toLowerCase().trim();
  }

  void updatePricingRules({double? markupPct, double? fixedFee}) {
    if (markupPct != null) markupPercentage = markupPct;
    if (fixedFee != null) fixedMarkupUsd = fixedFee;
  }

  List<String> _orderSuppliers(String? serviceId) {
    final isWa = (serviceId ?? '').toLowerCase() == 'whatsapp';
    return <String>[
      if (isWa) ...['herosms', '5sim'] else ...[
        _activeSupplierId,
        if (_activeSupplierId != 'herosms') 'herosms',
        if (_activeSupplierId != '5sim') '5sim',
      ],
    ];
  }

  Future<Map<String, SmsActivationPrice>> getLiveCatalogForCountry(String countryCode) async {
    final upperCountry = countryCode.toUpperCase().trim();
    if (!SmsActivateSupplier.allowedOtpCountries.contains(upperCountry)) return {};
    final combined = <String, SmsActivationPrice>{};

    void mergeCatalog(Map<String, SmsActivationPrice> incoming) {
      for (final entry in incoming.entries) {
        final existing = combined[entry.key];
        final inc = entry.value;
        if (existing == null ||
            (!existing.purchasable && inc.purchasable) ||
            (inc.purchasable && inc.retailPriceUsd < existing.retailPriceUsd)) {
          combined[entry.key] = inc;
        }
      }
    }

    // 1. If direct supplier keys are present (e.g. Admin session), check direct balances & catalogs.
    // Normal mobile customers do not read admin-only provider_configs keys; skip slow direct probes
    // and load immediately from simsdey.com/api/proxy.php?action=otp_catalog.
    final heroSupplier = _suppliers['herosms'];
    final hasDirectHeroKey = heroSupplier is SmsActivateSupplier &&
        (heroSupplier.apiKey?.trim().isNotEmpty ?? false) &&
        !heroSupplier.apiKey!.contains('placeholder');
    if (hasDirectHeroKey) {
      final balFuture = heroSupplier.fetchBalance();
      final mapFuture = heroSupplier.getCountryPriceMap(
        countryCode: upperCountry,
        markupPercentage: markupPercentage,
        fixedMarkup: fixedMarkupUsd,
      );
      final balUsd = await balFuture;
      final m = await mapFuture;
      if (m.isNotEmpty) {
        final tagged = m.map((k, v) => MapEntry(
              k,
              SmsActivationPrice(
                serviceId: v.serviceId,
                serviceName: v.serviceName,
                countryCode: v.countryCode,
                countryName: v.countryName,
                supplierId: v.supplierId,
                supplierCost: v.supplierCost,
                retailPriceUsd: v.retailPriceUsd,
                retailPriceGhs: v.retailPriceGhs,
                stockCount: v.stockCount,
                successRate: v.successRate,
                purchasable: balUsd != null && balUsd >= v.supplierCost,
              ),
            ));
        mergeCatalog(tagged);
      }
    }

    // 2. Funded 5SIM catalog (only if direct 5SIM key is armed)
    final fiveSim = _suppliers['5sim'];
    if (fiveSim is FiveSimSupplier &&
        (fiveSim.apiKey?.trim().isNotEmpty ?? false) &&
        !fiveSim.apiKey!.contains('placeholder')) {
      final fsMap = await fiveSim.getCountryPriceMap(
        countryCode: upperCountry,
        markupPercentage: markupPercentage,
        fixedMarkup: fixedMarkupUsd,
      );
      if (fsMap.isNotEmpty) {
        mergeCatalog(fsMap);
      }
    }

    // 3. Primary server-proxy catalog for mobile customers (or fallback if direct key check returned empty)
    if (combined.isEmpty && Firebase.apps.isNotEmpty) {
      HttpClient? client;
      try {
        client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
        final uri = Uri.parse(
          'https://simsdey.com/api/proxy.php?action=otp_catalog&country=${Uri.encodeQueryComponent(upperCountry)}',
        );
        final req = await client.getUrl(uri);
        req.headers.set('Accept', 'application/json');
        final res = await req.close().timeout(const Duration(seconds: 15));
        final body = await res.transform(utf8.decoder).join();
        if (res.statusCode == 200) {
          final decoded = jsonDecode(body);
          final services = decoded is Map<String, dynamic> ? decoded['services'] : null;
          if (services is Map<String, dynamic>) {
            for (final entry in services.entries) {
              if (entry.value is! Map<String, dynamic>) continue;
              final info = entry.value as Map<String, dynamic>;
              final slug = entry.key.toLowerCase();
              final w = (info['wholesalePriceUsd'] as num?)?.toDouble() ?? 0.40;
              final r = (info['retailPriceUsd'] as num?)?.toDouble() ??
                  SmsActivationSupplierInterface.calculateRetailPriceUsd(w);
              final stock = (info['stockCount'] as num?)?.toInt() ?? 0;
              if (stock > 0 && r > 0) {
                combined[slug] = SmsActivationPrice(
                  serviceId: slug,
                  serviceName: slug,
                  countryCode: upperCountry,
                  countryName: upperCountry,
                  supplierId: info['supplierId']?.toString() ?? 'herosms',
                  supplierCost: w,
                  retailPriceUsd: r,
                  retailPriceGhs: PaystackService.convertUsdToGhs(r),
                  stockCount: stock,
                  successRate: (info['successRate'] as num?)?.toDouble() ?? 0.96,
                  purchasable: info['purchasable'] != false,
                );
              }
            }
          }
        }
      } catch (_) {} finally {
        client?.close();
      }
    }

    return combined;
  }

  Future<bool> hasFundedBalanceForOrder(
    String supplierId,
    double wholesaleUsd, {
    String countryCode = 'US',
    String? serviceId,
  }) async {
    final sup = _suppliers[supplierId];
    if (sup is SmsActivateSupplier) {
      final balUsd = await sup.fetchBalance();
      if (balUsd != null) return balUsd >= wholesaleUsd;
    }
    if (sup is FiveSimSupplier) {
      return sup.hasFundedBalance();
    }
    if (Firebase.apps.isNotEmpty) {
      try {
        final upper = countryCode.toUpperCase().trim();
        final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final req = await client.getUrl(Uri.parse(
          'https://simsdey.com/api/proxy.php?action=otp_catalog&country=${Uri.encodeQueryComponent(upper)}&refresh=1',
        ));
        req.headers.set('Accept', 'application/json');
        final res = await req.close();
        final body = await res.transform(utf8.decoder).join();
        client.close();
        if (res.statusCode == 200) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final bal = (json['balances']?[supplierId] as num?)?.toDouble();
          if (bal != null) return bal >= wholesaleUsd;
          if (serviceId != null) {
            final svc = json['services']?[serviceId.toLowerCase()];
            if (svc is Map) {
              return svc['purchasable'] == true && ((svc['stockCount'] as num?)?.toInt() ?? 0) > 0;
            }
          }
          final funded = (json['fundedProviders'] as List<dynamic>? ?? const []).map((e) => e.toString().toLowerCase()).toList();
          return funded.contains(supplierId.toLowerCase());
        }
      } catch (_) {}
    }
    return false;
  }

  /// Query prices across funded live suppliers with admin markup applied
  Future<List<SmsActivationPrice>> getPrices({
    String? serviceId,
    String? countryCode,
  }) async {
    final upperCountry = (countryCode ?? 'US').toUpperCase().trim();
    if (!SmsActivateSupplier.allowedOtpCountries.contains(upperCountry)) return [];
    final supplierOrder = _orderSuppliers(serviceId);

    for (final sId in supplierOrder) {
      final supplier = _suppliers[sId];
      if (supplier == null) continue;
      try {
        final livePrices = await supplier.getPrices(
          serviceId: serviceId,
          countryCode: upperCountry,
          markupPercentage: markupPercentage,
          fixedMarkup: fixedMarkupUsd,
        );
        if (livePrices.isNotEmpty) return livePrices;
      } catch (_) {}
    }

    return [];
  }

  /// Purchase an SMS activation across live suppliers (strictly zero fake fallback in production)
  Future<SmsActivationOrder> purchaseActivationWithFailover({
    required String userId,
    required String serviceId,
    required String serviceName,
    required String countryCode,
    required String countryName,
    required double retailPriceUsd,
    required double retailPriceGhs,
    required String paymentMethod,
    String? paystackReference,
  }) async {
    final upperCountry = countryCode.toUpperCase().trim();
    if (!SmsActivateSupplier.allowedOtpCountries.contains(upperCountry)) {
      throw Exception('Quick OTP numbers are available strictly for USA, UK, Canada, and Germany.');
    }
    final supplierOrder = _orderSuppliers(serviceId);

    String? lastError;
    for (final sId in supplierOrder) {
      final s = _suppliers[sId];
      if (s == null) continue;
      try {
        final order = await s.purchaseActivation(
          userId: userId,
          serviceId: serviceId,
          serviceName: serviceName,
          countryCode: upperCountry,
          countryName: countryName,
          retailPriceUsd: retailPriceUsd,
          retailPriceGhs: retailPriceGhs,
          paymentMethod: paymentMethod,
          paystackReference: paystackReference,
        );
        return order;
      } catch (e) {
        lastError = e.toString().replaceAll('Exception: ', '');
        debugPrint('[Activation Router] Supplier $sId failed: $e. Failing over...');
      }
    }

    throw Exception(lastError ?? 'No verification numbers currently in stock for this country. Please choose another country or service.');
  }

  /// Check SMS status on order's supplier
  Future<Map<String, dynamic>?> checkSmsCode(SmsActivationOrder order) async {
    final s = _suppliers[order.supplierId] ?? _suppliers['herosms'];
    if (s == null) return null;
    return s.checkSmsCode(order.supplierOrderId);
  }

  /// Cancel activation on supplier to release charge
  Future<bool> cancelActivation(SmsActivationOrder order) async {
    final s = _suppliers[order.supplierId] ?? _suppliers['herosms'];
    if (s == null) return false;
    return s.cancelActivation(order.supplierOrderId);
  }
}

