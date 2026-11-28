import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/admin/providers/admin_provider.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/wallet/models/withdrawal_method_model.dart';
import '../providers/currency_provider.dart';

/// Service for detecting and caching the device's real-time current country.
///
/// This resolves the user's active physical location dynamically via IP geolocation
/// and account context (active currency, user profile), while preserving the user's
/// registered account country in Firestore for analytics and record-keeping.
class CurrentCountryService {
  static const String cacheKey = 'simsdey_detected_current_country';
  static String? _inMemoryCountry;

  /// Fast synchronous lookup of the initial country without blocking app launch.
  static String getInitialCountry({
    String? userCountry,
    String? currencyCode,
  }) {
    if (_inMemoryCountry != null && _inMemoryCountry!.isNotEmpty) {
      return _inMemoryCountry!;
    }

    // 1. If active currency is Ghana Cedis (GHS), initialize directly as GH
    if (currencyCode != null && currencyCode.trim().toUpperCase() == 'GHS') {
      _inMemoryCountry = 'GH';
      return 'GH';
    }

    // 2. If user registered country is Ghana, initialize as GH
    if (userCountry != null &&
        (userCountry.trim().toUpperCase() == 'GH' ||
            userCountry.trim().toUpperCase() == 'GHANA')) {
      _inMemoryCountry = 'GH';
      return 'GH';
    }

    // 3. User country from account profile if non-US
    if (userCountry != null &&
        userCountry.trim().isNotEmpty &&
        userCountry.trim().toUpperCase() != 'US') {
      final code = userCountry.trim().toUpperCase();
      _inMemoryCountry = code;
      return code;
    }

    // 4. Device platform locale
    final localeCountry = PlatformDispatcher.instance.locale.countryCode;
    if (localeCountry != null &&
        localeCountry.isNotEmpty &&
        localeCountry.toUpperCase() != 'US') {
      return localeCountry.toUpperCase();
    }

    // 5. Default fallback to GH if GMT timezone and GHS currency, else US
    final tzName = DateTime.now().timeZoneName.toUpperCase();
    if (tzName == 'GMT') {
      return 'GH';
    }

    return 'US';
  }

  /// Detects real-world country:
  /// 1. In-memory check (if not forcing refresh)
  /// 2. Fast live IP Geolocation (http://ip-api.com/json / https://ipwho.is/)
  /// 3. Account currency (GHS -> GH)
  /// 4. SharedPreferences cached value
  /// 5. Account registration country
  /// 6. Platform locale / GMT timezone fallback
  static Future<String> detectCountry({
    String? userAccountCountry,
    String? currencyCode,
    bool forceRefresh = false,
  }) async {
    // 1. In-memory check
    if (!forceRefresh &&
        _inMemoryCountry != null &&
        _inMemoryCountry!.isNotEmpty) {
      return _inMemoryCountry!;
    }

    // 2. Fast live IP-based geo detection (using verified, non-rate-limited endpoints)
    if (!kIsWeb) {
      try {
        final detected = await _fetchCountryFromIp();
        if (detected != null && detected.length == 2) {
          final code = detected.toUpperCase();
          _inMemoryCountry = code;
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(cacheKey, code);
          } catch (_) {}
          return code;
        }
      } catch (e) {
        debugPrint('[CurrentCountryService] IP geo detection notice: $e');
      }
    }

    // 3. Currency hint: if user is on GHS, they are in Ghana
    if (currencyCode != null && currencyCode.trim().toUpperCase() == 'GHS') {
      _inMemoryCountry = 'GH';
      return 'GH';
    }

    // 4. User profile country hint
    if (userAccountCountry != null &&
        (userAccountCountry.trim().toUpperCase() == 'GH' ||
            userAccountCountry.trim().toUpperCase() == 'GHANA')) {
      _inMemoryCountry = 'GH';
      return 'GH';
    }

    // 5. Try SharedPreferences cache
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(cacheKey);
      if (cached != null && cached.trim().isNotEmpty) {
        _inMemoryCountry = cached.trim().toUpperCase();
        return _inMemoryCountry!;
      }
    } catch (_) {}

    // 6. Fallback to cached memory if previously resolved
    if (_inMemoryCountry != null && _inMemoryCountry!.isNotEmpty) {
      return _inMemoryCountry!;
    }

    // 7. Fallback to user account registration country
    if (userAccountCountry != null && userAccountCountry.trim().isNotEmpty) {
      final code = userAccountCountry.trim().toUpperCase();
      _inMemoryCountry = code;
      return code;
    }

    // 8. Device platform locale
    final localeCountry = PlatformDispatcher.instance.locale.countryCode;
    if (localeCountry != null && localeCountry.isNotEmpty) {
      final code = localeCountry.toUpperCase();
      _inMemoryCountry = code;
      return code;
    }

    // 9. Timezone fallback: GMT timezone without DST strongly suggests Ghana
    final tzName = DateTime.now().timeZoneName.toUpperCase();
    if (tzName == 'GMT') {
      _inMemoryCountry = 'GH';
      return 'GH';
    }

    _inMemoryCountry = 'US';
    return 'US';
  }

  static Future<String?> _fetchCountryFromIp() async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 4);

    // Endpoint 1: http://ip-api.com/json (fast, accurate for African carriers)
    try {
      final request = await client.getUrl(Uri.parse('http://ip-api.com/json'));
      request.headers.set(
        'User-Agent',
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) SimsdeyApp/1.0',
      );
      final response =
          await request.close().timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body) as Map<String, dynamic>;
        final code = data['countryCode'] ?? data['country_code'];
        if (code is String && code.trim().length == 2) {
          return code.trim().toUpperCase();
        }
      }
    } catch (e) {
      debugPrint('[CurrentCountryService] ip-api notice: $e');
    }

    // Endpoint 2: https://ipwho.is/ (reliable HTTPS fallback)
    try {
      final request = await client.getUrl(Uri.parse('https://ipwho.is/'));
      request.headers.set(
        'User-Agent',
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) SimsdeyApp/1.0',
      );
      final response =
          await request.close().timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body) as Map<String, dynamic>;
        final code = data['country_code'] ?? data['countryCode'];
        if (code is String && code.trim().length == 2) {
          return code.trim().toUpperCase();
        }
      }
    } catch (e) {
      debugPrint('[CurrentCountryService] ipwhois notice: $e');
    } finally {
      client.close(force: true);
    }

    return null;
  }

  /// Helper for unit testing and manual location overrides.
  static void setMockCountry(String? code) {
    _inMemoryCountry = code?.toUpperCase();
  }

  /// Clears in-memory and disk cache for fresh detection.
  static Future<void> clearCache() async {
    _inMemoryCountry = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(cacheKey);
    } catch (_) {}
  }
}

/// State notifier managing the active device country code.
class CurrentCountryNotifier extends Notifier<String> {
  @override
  String build() {
    final user = ref.watch(currentUserProvider);
    final currency = ref.watch(activeCurrencyProvider);

    final initial = CurrentCountryService.getInitialCountry(
      userCountry: user?.country,
      currencyCode: currency.code,
    );

    // Microtask triggers live asynchronous detection
    Future.microtask(() => _detect());
    return initial;
  }

  Future<void> _detect() async {
    final user = ref.read(currentUserProvider);
    final currency = ref.read(activeCurrencyProvider);
    final country = await CurrentCountryService.detectCountry(
      userAccountCountry: user?.country,
      currencyCode: currency.code,
      forceRefresh: true,
    );
    if (!ref.mounted) return;
    if (state != country) {
      state = country;
    }
  }

  Future<void> setCountry(String code) async {
    final upper = code.trim().toUpperCase();
    CurrentCountryService.setMockCountry(upper);
    if (ref.mounted) {
      state = upper;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(CurrentCountryService.cacheKey, upper);
    } catch (_) {}
  }

  Future<void> refresh() async {
    final user = ref.read(currentUserProvider);
    final currency = ref.read(activeCurrencyProvider);
    final country = await CurrentCountryService.detectCountry(
      userAccountCountry: user?.country,
      currencyCode: currency.code,
      forceRefresh: true,
    );
    if (ref.mounted) {
      state = country;
    }
  }
}

/// The currently detected real-world country for this device session.
final currentCountryProvider =
    NotifierProvider<CurrentCountryNotifier, String>(CurrentCountryNotifier.new);

/// Evaluates whether the device's CURRENT physical country is eligible
/// for Mobile Money withdrawals based on the admin's Firestore configuration.
final isCurrentCountryPhoneWithdrawalAllowedProvider = Provider<bool>((ref) {
  final currentCountry = ref.watch(currentCountryProvider);
  final allowedCountries =
      ref.watch(phoneWithdrawalCountriesProvider).value ?? const ['GH'];
  return isPhoneWithdrawalAllowed(currentCountry, allowedCountries);
});
