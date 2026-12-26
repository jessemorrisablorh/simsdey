import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/admin/models/provider_config_model.dart';
import '../../features/wallet/models/withdrawal_method_model.dart';

class PaystackInitializeResult {
  final bool success;
  final String reference;
  final String? authorizationUrl;
  final String? accessCode;
  final double amountGhs;
  final double amountUsd;
  final String? errorMessage;

  const PaystackInitializeResult({
    required this.success,
    required this.reference,
    this.authorizationUrl,
    this.accessCode,
    required this.amountGhs,
    required this.amountUsd,
    this.errorMessage,
  });
}

class PaystackTransferResult {
  final bool success;
  final String reference;
  final String? transferCode;
  final String? recipientCode;
  final double amountGhs;
  final double amountUsd;
  final String destination;
  final String? errorMessage;

  const PaystackTransferResult({
    required this.success,
    required this.reference,
    this.transferCode,
    this.recipientCode,
    required this.amountGhs,
    required this.amountUsd,
    required this.destination,
    this.errorMessage,
  });
}

/// Dedicated Paystack Mobile Money & Card Gateway Engine
/// Converts USD prices to Ghanaian Cedis (GHS / GH₵) and handles instant checkout
class PaystackService {
  /// Default USD to Ghanaian Cedi (GHS) exchange rate (1 USD = 15.50 GH₵)
  /// Dynamically overridden at runtime by Firestore `admin_settings/fx_rates`.
  static const double defaultUsdToGhsRate = 15.50;
  static double _liveUsdToGhsRate = defaultUsdToGhsRate;

  static double get currentUsdToGhsRate => _liveUsdToGhsRate;

  static void setLiveUsdToGhsRate(double rate) {
    if (rate > 0 && rate < 1000) {
      _liveUsdToGhsRate = double.parse(rate.toStringAsFixed(2));
    }
  }

  /// Default live production credentials
  static const String liveSecretKey = String.fromEnvironment('PAYSTACK_SECRET_KEY', defaultValue: '');
  static const String livePublicKey = String.fromEnvironment('PAYSTACK_PUBLIC_KEY', defaultValue: '');

  static String? _cachedSecretKey;
  static String? _cachedPublicKey;

  /// Sync live credentials directly from ProviderConfigModel
  static Future<void> syncFromProviderConfig(ProviderConfigModel config) async {
    final key1 = config.apiKey.trim();
    final key2 = config.apiSecret.trim();

    String secret = '';
    String public = '';

    if (key2.startsWith('sk_')) {
      secret = key2;
      public = key1;
    } else if (key1.startsWith('sk_')) {
      secret = key1;
      public = key2;
    } else {
      secret = key2.isNotEmpty ? key2 : key1;
      public = key1.isNotEmpty ? key1 : key2;
    }

    if (secret.isNotEmpty &&
        !secret.contains('placeholder') &&
        !secret.contains('sk_live_simsdey')) {
      _cachedSecretKey = secret;
      await saveSecretKey(secret);
    }
    if (public.isNotEmpty &&
        !public.contains('placeholder') &&
        !public.contains('pk_live_simsdey')) {
      _cachedPublicKey = public;
      await savePublicKey(public);
    }
  }

  /// Retrieve effective Paystack Secret Key (explicit parameter, memory cache, SharedPreferences, or Cloud Firestore)
  static Future<String?> getEffectiveSecretKey({String? explicitKey}) async {
    if (explicitKey != null && explicitKey.trim().isNotEmpty) {
      return explicitKey.trim();
    }
    if (_cachedSecretKey != null &&
        _cachedSecretKey!.isNotEmpty &&
        !_cachedSecretKey!.contains('placeholder') &&
        !_cachedSecretKey!.contains('sk_live_simsdey')) {
      return _cachedSecretKey;
    }
    // Check local SharedPreferences
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getString('simsdey_paystack_secret_key');
      if (key != null &&
          key.trim().isNotEmpty &&
          !key.contains('placeholder') &&
          !key.contains('sk_live_simsdey')) {
        _cachedSecretKey = key.trim();
        return _cachedSecretKey;
      }
    } catch (_) {}

    // Check Cloud Firestore for globally synced provider credentials
    if (Firebase.apps.isNotEmpty) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('provider_configs')
            .doc('prov-paystack')
            .get();
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final sec = data['apiSecret']?.toString().trim();
          final apiK = data['apiKey']?.toString().trim();

          String? foundSecret;
          if (sec != null && sec.startsWith('sk_')) {
            foundSecret = sec;
          } else if (apiK != null && apiK.startsWith('sk_')) {
            foundSecret = apiK;
          } else if (sec != null &&
              sec.isNotEmpty &&
              !sec.contains('placeholder') &&
              !sec.contains('sk_live_simsdey')) {
            foundSecret = sec;
          }

          if (foundSecret != null && foundSecret.isNotEmpty) {
            _cachedSecretKey = foundSecret;
            await saveSecretKey(foundSecret);
            return foundSecret;
          }
        }
      } catch (e) {
        debugPrint('[PaystackService] Firestore secret key read error: $e');
      }
    }

    _cachedSecretKey = liveSecretKey;
    return liveSecretKey;
  }

  /// Retrieve effective Paystack Public Key
  static Future<String?> getEffectivePublicKey({String? explicitKey}) async {
    if (explicitKey != null && explicitKey.trim().isNotEmpty) {
      return explicitKey.trim();
    }
    if (_cachedPublicKey != null && _cachedPublicKey!.isNotEmpty) {
      return _cachedPublicKey;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getString('simsdey_paystack_public_key');
      if (key != null && key.trim().isNotEmpty) {
        _cachedPublicKey = key.trim();
        return _cachedPublicKey;
      }
    } catch (_) {}
    _cachedPublicKey = livePublicKey;
    return livePublicKey;
  }

  /// Save Paystack Secret Key to persistent memory and local storage
  static Future<void> saveSecretKey(String key) async {
    _cachedSecretKey = key.trim();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('simsdey_paystack_secret_key', key.trim());
    } catch (_) {}
  }

  /// Save Paystack Public Key to persistent memory and local storage
  static Future<void> savePublicKey(String key) async {
    _cachedPublicKey = key.trim();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('simsdey_paystack_public_key', key.trim());
    } catch (_) {}
  }

  /// Test Paystack credentials directly against live Paystack API
  static Future<({bool success, String message})> testCredentials({
    required String apiKeyOrSecret,
    String? secondarySecret,
  }) async {
    String candidateSecret = '';
    if (apiKeyOrSecret.trim().startsWith('sk_')) {
      candidateSecret = apiKeyOrSecret.trim();
    } else if (secondarySecret != null && secondarySecret.trim().startsWith('sk_')) {
      candidateSecret = secondarySecret.trim();
    } else if (secondarySecret != null && secondarySecret.trim().isNotEmpty) {
      candidateSecret = secondarySecret.trim();
    } else {
      candidateSecret = apiKeyOrSecret.trim();
    }

    if (candidateSecret.isEmpty) {
      return (
        success: false,
        message: 'Paystack Secret Key is required (starts with sk_live_ or sk_test_).',
      );
    }

    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
      final uri = Uri.parse('https://api.paystack.co/balance');
      final request = await client.getUrl(uri);
      request.headers.set('Authorization', 'Bearer $candidateSecret');
      request.headers.set('Content-Type', 'application/json');

      final response = await request.close().timeout(const Duration(seconds: 10));
      final responseBody = await response.transform(utf8.decoder).join();

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final json = jsonDecode(responseBody) as Map<String, dynamic>;
        if (json['status'] == true) {
          final data = json['data'] as List<dynamic>?;
          if (data != null && data.isNotEmpty) {
            final firstBal = data.first as Map<String, dynamic>;
            final currency = firstBal['currency']?.toString() ?? 'GHS';
            final bal = ((firstBal['balance'] as num?)?.toDouble() ?? 0.0) / 100.0;
            return (
              success: true,
              message:
                  'Verified with Paystack! Connected to live merchant account ($currency ${bal.toStringAsFixed(2)} balance).',
            );
          }
          return (
            success: true,
            message: 'Paystack credentials verified! Live gateway connection active.',
          );
        }
      }

      try {
        final json = jsonDecode(responseBody) as Map<String, dynamic>;
        final msg = json['message']?.toString() ?? 'Invalid credentials (HTTP ${response.statusCode})';
        return (success: false, message: 'Paystack rejected: $msg');
      } catch (_) {
        return (
          success: false,
          message: 'Paystack API returned HTTP ${response.statusCode}',
        );
      }
    } catch (e) {
      return (
        success: false,
        message: 'Connection error while contacting Paystack: $e',
      );
    } finally {
      client?.close();
    }
  }

  /// Convert USD amount to Ghanaian Cedis using the live admin-configured FX rate
  static double convertUsdToGhs(double usdAmount, {double? rate}) {
    final effectiveRate = rate ?? _liveUsdToGhsRate;
    final converted = usdAmount * effectiveRate;
    return double.parse(converted.toStringAsFixed(2));
  }

  /// Convert GHS amount to smallest subunit (Pesewas) for Paystack API
  static int convertGhsToPesewas(double ghsAmount) {
    return (ghsAmount * 100).round();
  }

  /// Format Ghanaian Cedis currency string e.g. "GH₵ 77.50"
  static String formatGhs(double ghsAmount) {
    return 'GH₵ ${ghsAmount.toStringAsFixed(2)}';
  }

  /// Initialize a Paystack transaction via official API
  static Future<PaystackInitializeResult> initializeTransaction({
    required String email,
    required double amountUsd,
    required double amountGhs,
    required String planName,
    required String countryCode,
    String? paystackSecretKey,
    String? channel,
    Map<String, dynamic>? metadata,
  }) async {
    final reference =
        'pstk_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecond % 9000))}';
    final amountInPesewas = convertGhsToPesewas(amountGhs);

    final isTestEnv = Platform.environment.containsKey('FLUTTER_TEST');
    final key = await getEffectiveSecretKey(explicitKey: paystackSecretKey);
    final hasExplicitKey = key != null &&
        key.isNotEmpty &&
        !key.contains('placeholder') &&
        !key.contains('pk_live_simsdey');
    String? idToken;
    if (!isTestEnv && !hasExplicitKey && Firebase.apps.isNotEmpty) {
      try {
        idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      } catch (_) {}
    }
    if (!isTestEnv && (hasExplicitKey || (idToken != null && idToken.isNotEmpty))) {
      HttpClient? client;
      try {
        client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
        final uri = hasExplicitKey
            ? Uri.parse('https://api.paystack.co/transaction/initialize')
            : Uri.parse('https://simsdey.com/api/proxy.php?provider=paystack&path=transaction/initialize');
        final request = await client.postUrl(uri);
        if (hasExplicitKey) {
          request.headers.set('Authorization', 'Bearer $key');
        } else {
          request.headers.set('X-Firebase-Auth', idToken!);
        }
        request.headers.set('Content-Type', 'application/json');

        final payload = {
          'email': email,
          'amount': amountInPesewas,
          'currency': 'GHS',
          'reference': reference,
          'callback_url': 'https://standard.paystack.co/close',
          'channels': ['card', 'mobile_money', 'bank', 'ussd', 'qr'],
          'metadata': {
            'custom_fields': [
              {
                'display_name': 'Plan Name',
                'variable_name': 'plan_name',
                'value': planName,
              },
              {
                'display_name': 'Destination',
                'variable_name': 'destination',
                'value': countryCode,
              },
              {
                'display_name': 'Price (USD)',
                'variable_name': 'usd_price',
                'value': '\$${amountUsd.toStringAsFixed(2)}',
              },
              {
                'display_name': 'Price (Cedis)',
                'variable_name': 'ghs_price',
                'value': 'GH₵ ${amountGhs.toStringAsFixed(2)}',
              },
            ],
            ...?metadata,
          },
        };

        request.add(utf8.encode(jsonEncode(payload)));
        final response =
            await request.close().timeout(const Duration(seconds: 12));
        final responseBody = await response.transform(utf8.decoder).join();

        if (response.statusCode >= 200 && response.statusCode < 300) {
          final json = jsonDecode(responseBody) as Map<String, dynamic>;
          if (json['status'] == true && json['data'] != null) {
            final data = json['data'] as Map<String, dynamic>;
            final authUrl = data['authorization_url']?.toString();
            final accessCode = data['access_code']?.toString();
            return PaystackInitializeResult(
              success: true,
              reference: data['reference']?.toString() ?? reference,
              authorizationUrl:
                  authUrl ?? 'https://checkout.paystack.com/$accessCode',
              accessCode: accessCode,
              amountGhs: amountGhs,
              amountUsd: amountUsd,
            );
          }
        }

        // Handle Paystack error response
        debugPrint(
            '[Paystack Initialize API Error] ${response.statusCode}: $responseBody');
        try {
          final json = jsonDecode(responseBody) as Map<String, dynamic>;
          final errorMsg =
              json['message']?.toString() ?? 'Paystack error (${response.statusCode})';
          return PaystackInitializeResult(
            success: false,
            reference: reference,
            amountGhs: amountGhs,
            amountUsd: amountUsd,
            errorMessage: errorMsg,
          );
        } catch (_) {
          return PaystackInitializeResult(
            success: false,
            reference: reference,
            amountGhs: amountGhs,
            amountUsd: amountUsd,
            errorMessage: 'Paystack API returned HTTP ${response.statusCode}',
          );
        }
      } catch (e) {
        debugPrint('[Paystack] Exception contacting API: $e');
        return PaystackInitializeResult(
          success: false,
          reference: reference,
          amountGhs: amountGhs,
          amountUsd: amountUsd,
          errorMessage: 'Connection error contacting Paystack API: $e',
        );
      } finally {
        client?.close();
      }
    }

    // Simulation fallback is strictly limited to automated unit tests
    if (isTestEnv) {
      await Future.delayed(const Duration(milliseconds: 50));
      return PaystackInitializeResult(
        success: true,
        reference: reference,
        authorizationUrl: 'https://checkout.paystack.com/$reference',
        accessCode: reference,
        amountGhs: amountGhs,
        amountUsd: amountUsd,
      );
    }

    return PaystackInitializeResult(
      success: false,
      reference: reference,
      amountGhs: amountGhs,
      amountUsd: amountUsd,
      errorMessage: 'Paystack secret key is not configured. Configure it in Admin -> Providers.',
    );
  }

  /// Verify transaction status on Paystack (with automatic retry for pending mobile money confirmations)
  static Future<bool> verifyTransaction({
    required String reference,
    String? paystackSecretKey,
    int maxRetries = 3,
  }) async {
    final isTestEnv = Platform.environment.containsKey('FLUTTER_TEST');
    final key = await getEffectiveSecretKey(explicitKey: paystackSecretKey);
    final hasExplicitKey = key != null &&
        key.isNotEmpty &&
        !key.contains('placeholder') &&
        !key.contains('pk_live_simsdey');
    String? idToken;
    if (!isTestEnv && !hasExplicitKey && Firebase.apps.isNotEmpty) {
      try {
        idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      } catch (_) {}
    }
    if (!isTestEnv && (hasExplicitKey || (idToken != null && idToken.isNotEmpty))) {
      for (int attempt = 0; attempt < maxRetries; attempt++) {
        HttpClient? client;
        try {
          client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
          final uri = hasExplicitKey
              ? Uri.parse('https://api.paystack.co/transaction/verify/$reference')
              : Uri.parse('https://simsdey.com/api/proxy.php?provider=paystack&path=transaction/verify/${Uri.encodeComponent(reference)}');
          final request = await client.getUrl(uri);
          if (hasExplicitKey) {
            request.headers.set('Authorization', 'Bearer $key');
          } else {
            request.headers.set('X-Firebase-Auth', idToken!);
          }
          request.headers.set('Content-Type', 'application/json');

          final response =
              await request.close().timeout(const Duration(seconds: 12));
          final responseBody = await response.transform(utf8.decoder).join();

          if (response.statusCode >= 200 && response.statusCode < 300) {
            final json = jsonDecode(responseBody) as Map<String, dynamic>;
            final status =
                json['data']?['status']?.toString().toLowerCase() ?? '';
            if (json['status'] == true && status == 'success') {
              return true;
            } else if (status == 'pending' ||
                status == 'ongoing' ||
                status == 'processing') {
              if (attempt < maxRetries - 1) {
                await Future.delayed(const Duration(seconds: 2));
                continue;
              }
            } else if (status == 'failed' || status == 'abandoned') {
              return false;
            }
          }
        } catch (e) {
          debugPrint('[Paystack] Verification exception attempt $attempt: $e');
        } finally {
          client?.close();
        }

        if (attempt < maxRetries - 1) {
          await Future.delayed(const Duration(seconds: 2));
        }
      }
      return false;
    }

    // Simulation fallback is strictly limited to automated unit tests
    if (isTestEnv) {
      await Future.delayed(const Duration(milliseconds: 50));
      return true;
    }

    return false;
  }
  /// Map human-readable network/bank name to Paystack provider code
  static String resolveProviderCode(WithdrawalMethodModel method) {
    if (method.isMobileMoney) {
      final name = (method.networkName ?? '').toLowerCase();
      if (name.contains('mtn')) return 'MTN';
      if (name.contains('vodafone') || name.contains('telecel')) return 'VOD';
      if (name.contains('airtel') || name.contains('tigo') || name.contains('at')) return 'ATL';
      if (name.contains('mpesa') || name.contains('m-pesa')) return 'MPESA';
      return 'MTN';
    } else {
      final name = (method.bankName ?? '').toLowerCase();
      if (name.contains('gcb')) return '040100';
      if (name.contains('ecobank')) return '130100';
      if (name.contains('stanbic')) return '190100';
      if (name.contains('absa')) return '030100';
      if (name.contains('fidelity')) return '240100';
      if (name.contains('zenith')) return '120100';
      if (name.contains('access')) return '280100';
      if (name.contains('calbank')) return '140100';
      if (name.contains('standard')) return '020100';
      return '040100'; // Default to GCB Bank code
    }
  }

  /// Formats user-facing error message when Paystack rejects a withdrawal transfer:
  /// - If the rejection is due to an invalid Mobile Money number, invalid recipient,
  ///   or unresolvable account, surfaces the exact Paystack message to the user.
  /// - For any other reason (e.g. merchant Transfer Balance empty, OTP required,
  ///   account restrictions, or gateway communication failure), hides internal
  ///   merchant concerns and displays: "Something is wrong please try again".
  static String formatWithdrawalErrorMessage(String? rawErrorMessage) {
    if (rawErrorMessage == null || rawErrorMessage.trim().isEmpty) {
      return 'Something is wrong please try again';
    }

    final lower = rawErrorMessage.toLowerCase();

    // Merchant internal / infrastructure errors that must NEVER be surfaced to customers
    final isMerchantInternalIssue = lower.contains('balance is not sufficient') ||
        lower.contains('insufficient') ||
        lower.contains('transfer balance') ||
        lower.contains('otp') ||
        lower.contains('not enabled') ||
        lower.contains('third party') ||
        lower.contains('unauthorized') ||
        lower.contains('gateway') ||
        lower.contains('contacting') ||
        lower.contains('http') ||
        lower.contains('socketexception') ||
        lower.contains('timeout') ||
        lower.contains('connection');

    if (isMerchantInternalIssue) {
      return 'Something is wrong please try again';
    }

    // Check if error is related to user's Mobile Money or account details
    final isInvalidMoMo = lower.contains('account number') ||
        lower.contains('invalid account') ||
        lower.contains('invalid phone') ||
        lower.contains('invalid mobile') ||
        lower.contains('could not resolve') ||
        lower.contains('unable to resolve') ||
        lower.contains('resolve account') ||
        lower.contains('recipient') ||
        lower.contains('momo') ||
        lower.contains('phone number');

    if (isInvalidMoMo) {
      return rawErrorMessage.trim();
    }

    return 'Something is wrong please try again';
  }

  /// Initiate payout transfer from business account to user's Mobile Money or Bank account
  static Future<PaystackTransferResult> initiateTransfer({
    required double amountUsd,
    required double amountGhs,
    required WithdrawalMethodModel method,
    required String userEmail,
    String? paystackSecretKey,
  }) async {
    final reference = 'trf_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecond % 9000))}';
    final amountInPesewas = convertGhsToPesewas(amountGhs);
    final destination = method.displayTitle;
    final providerCode = resolveProviderCode(method);

    final isTestEnv = Platform.environment.containsKey('FLUTTER_TEST');
    final key = paystackSecretKey?.trim() ?? await getEffectiveSecretKey();
    if (!isTestEnv &&
        key != null &&
        key.isNotEmpty &&
        !key.contains('placeholder') &&
        !key.contains('pk_live_simsdey')) {
      HttpClient? client;
      try {
        client = HttpClient()..connectionTimeout = const Duration(seconds: 12);

        // Step 1: Create Transfer Recipient
        final recipientUri = Uri.parse('https://api.paystack.co/transferrecipient');
        final recipientReq = await client.postUrl(recipientUri);
        recipientReq.headers.set('Authorization', 'Bearer $key');
        recipientReq.headers.set('Content-Type', 'application/json');

        final recipientPayload = {
          'type': method.isMobileMoney ? 'mobile_money' : 'nuban',
          'name': method.accountName,
          'account_number': method.accountNumber.replaceAll(RegExp(r'\s+'), ''),
          'bank_code': providerCode,
          'currency': 'GHS',
          'description': 'Simsdey payout recipient - ${method.accountName}',
        };

        recipientReq.add(utf8.encode(jsonEncode(recipientPayload)));
        final recipientRes = await recipientReq.close().timeout(const Duration(seconds: 12));
        final recipientBody = await recipientRes.transform(utf8.decoder).join();

        String? recipientCode;
        Map<String, dynamic>? recipientJson;
        try {
          recipientJson = jsonDecode(recipientBody) as Map<String, dynamic>?;
        } catch (_) {}

        if (recipientRes.statusCode >= 200 && recipientRes.statusCode < 300) {
          if (recipientJson != null && recipientJson['status'] == true && recipientJson['data'] != null) {
            recipientCode = recipientJson['data']['recipient_code']?.toString();
          }
        }

        if (recipientCode == null || recipientCode.isEmpty) {
          final errorMsg = recipientJson?['message']?.toString() ??
              'Unable to register payout destination on Paystack (HTTP ${recipientRes.statusCode}).';
          return PaystackTransferResult(
            success: false,
            reference: reference,
            amountGhs: amountGhs,
            amountUsd: amountUsd,
            destination: destination,
            errorMessage: errorMsg,
          );
        }

        // Step 2: Initiate Transfer using business account balance
        final transferUri = Uri.parse('https://api.paystack.co/transfer');
        final transferReq = await client.postUrl(transferUri);
        transferReq.headers.set('Authorization', 'Bearer $key');
        transferReq.headers.set('Content-Type', 'application/json');

        final transferPayload = {
          'source': 'balance',
          'amount': amountInPesewas,
          'recipient': recipientCode,
          'reason': 'Simsdey Wallet Withdrawal - ${method.accountName}',
          'reference': reference,
        };

        transferReq.add(utf8.encode(jsonEncode(transferPayload)));
        final transferRes = await transferReq.close().timeout(const Duration(seconds: 12));
        final transferBody = await transferRes.transform(utf8.decoder).join();

        Map<String, dynamic>? transferJson;
        try {
          transferJson = jsonDecode(transferBody) as Map<String, dynamic>?;
        } catch (_) {}

        if (transferRes.statusCode >= 200 && transferRes.statusCode < 300 && transferJson != null) {
          if (transferJson['status'] == true && transferJson['data'] != null) {
            final data = transferJson['data'] as Map<String, dynamic>;
            return PaystackTransferResult(
              success: true,
              reference: data['reference']?.toString() ?? reference,
              transferCode: data['transfer_code']?.toString(),
              recipientCode: recipientCode,
              amountGhs: amountGhs,
              amountUsd: amountUsd,
              destination: destination,
            );
          }
        }

        final transferErrorMsg = transferJson?['message']?.toString() ??
            'Transfer rejected by Paystack (HTTP ${transferRes.statusCode}). Please ensure your Paystack Transfer Balance is funded.';
        return PaystackTransferResult(
          success: false,
          reference: reference,
          recipientCode: recipientCode,
          amountGhs: amountGhs,
          amountUsd: amountUsd,
          destination: destination,
          errorMessage: transferErrorMsg,
        );
      } catch (e) {
        debugPrint('[Paystack Transfer] Exception contacting API: $e');
        return PaystackTransferResult(
          success: false,
          reference: reference,
          amountGhs: amountGhs,
          amountUsd: amountUsd,
          destination: destination,
          errorMessage: 'Error contacting payout gateway: $e',
        );
      } finally {
        client?.close();
      }
    }

    // Simulation fallback is strictly limited to automated unit tests
    if (isTestEnv) {
      await Future.delayed(const Duration(milliseconds: 50));
      return PaystackTransferResult(
        success: true,
        reference: reference,
        transferCode: 'TRF_sim_${DateTime.now().millisecondsSinceEpoch}',
        recipientCode: 'RCP_sim_${DateTime.now().millisecondsSinceEpoch}',
        amountGhs: amountGhs,
        amountUsd: amountUsd,
        destination: destination,
      );
    }

    return PaystackTransferResult(
      success: false,
      reference: reference,
      amountGhs: amountGhs,
      amountUsd: amountUsd,
      destination: destination,
      errorMessage: 'Paystack transfer gateway is not configured. Please contact support.',
    );
  }
}

