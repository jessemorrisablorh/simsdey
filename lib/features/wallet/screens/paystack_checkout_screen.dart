import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/models/currency_model.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../esim/models/esim_model.dart';
import '../../esim/providers/esim_provider.dart';
import '../../numbers/models/phone_number_model.dart';
import '../../numbers/models/sms_activation_model.dart';
import '../../numbers/providers/numbers_provider.dart';
import '../../numbers/providers/sms_activation_provider.dart';
import '../providers/wallet_provider.dart';

class PaystackCheckoutScreen extends ConsumerStatefulWidget {
  final PaystackInitializeResult initResult;
  final double usdAmount;
  final double localAmount;
  final CurrencyModel currency;
  final String orderType; // 'deposit' | 'esim' | 'number' | 'sms' | 'talk_pack'
  final Map<String, dynamic>? orderMetadata;

  const PaystackCheckoutScreen({
    super.key,
    required this.initResult,
    required this.usdAmount,
    required this.localAmount,
    required this.currency,
    this.orderType = 'deposit',
    this.orderMetadata,
  });

  @override
  ConsumerState<PaystackCheckoutScreen> createState() =>
      _PaystackCheckoutScreenState();
}

class _PaystackCheckoutScreenState
    extends ConsumerState<PaystackCheckoutScreen> {
  WebViewController? _webViewController;
  bool _isNativeWebViewSupported = false;
  bool _isLoading = true;
  double _loadingProgress = 0.0;
  String _currentUrl = '';
  bool _isVerifying = false;
  bool _paymentSuccess = false;
  String? _verificationError;

  @override
  void initState() {
    super.initState();
    _currentUrl = _authUrl;
    _initInAppBrowser();
  }

  String get _authUrl =>
      widget.initResult.authorizationUrl ??
      'https://checkout.paystack.com/${widget.initResult.reference}';

  void _initInAppBrowser() {
    // webview_flutter natively supports Android & iOS
    final isMobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    if (isMobile) {
      try {
        final controller = WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(Colors.white)
          ..setNavigationDelegate(
            NavigationDelegate(
              onProgress: (int progress) {
                if (mounted) {
                  setState(() {
                    _loadingProgress = progress / 100.0;
                    _isLoading = progress < 100;
                  });
                }
              },
              onPageStarted: (String url) {
                if (mounted) {
                  setState(() {
                    _isLoading = true;
                    _currentUrl = url;
                  });
                }
                _checkUrlForAutoVerification(url);
              },
              onPageFinished: (String url) {
                if (mounted) {
                  setState(() {
                    _isLoading = false;
                    _currentUrl = url;
                  });
                }
                _checkUrlForAutoVerification(url);
              },
              onWebResourceError: (WebResourceError error) {
                debugPrint(
                  '[InAppBrowser] Resource error: ${error.description}',
                );
              },
              onNavigationRequest: (NavigationRequest request) {
                final url = request.url.toLowerCase();
                // 1. Paystack standard close redirect
                if (request.url.startsWith(
                      'https://standard.paystack.co/close',
                    ) ||
                    url.contains('status=success') ||
                    url.contains('trxref=') ||
                    url.contains('callback') ||
                    url.contains('simsdey.com/payment/callback')) {
                  _verifyAndFulfillPayment();
                  return NavigationDecision.prevent;
                }
                return NavigationDecision.navigate;
              },
            ),
          );

        // Always load the official Paystack payment gateway URL generated via API
        controller.loadRequest(Uri.parse(_authUrl)).catchError((e) {
          debugPrint('[InAppBrowser] loadRequest exception: $e');
        });

        _webViewController = controller;
        _isNativeWebViewSupported = true;
      } catch (e) {
        debugPrint(
          '[InAppBrowser] WebViewController initialization exception: $e',
        );
        _isNativeWebViewSupported = false;
        _isLoading = false;
      }
    } else {
      // Desktop / unsupported platforms fallback: auto-open official gateway in browser
      _isNativeWebViewSupported = false;
      _isLoading = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openExternalBrowser();
      });
    }
  }

  void _checkUrlForAutoVerification(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('status=success') ||
        lower.contains('trxref=') ||
        lower.contains('callback') ||
        lower.contains('/close') ||
        lower.contains('simsdey.com')) {
      _verifyAndFulfillPayment();
    }
  }

  Future<void> _openExternalBrowser() async {
    try {
      final uri = Uri.parse(_authUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not open browser: $e')));
      }
    }
  }

  Future<void> _verifyAndFulfillPayment() async {
    if (_isVerifying || _paymentSuccess) return;

    setState(() {
      _isVerifying = true;
      _verificationError = null;
    });

    try {
      // 1. Verify transaction status via Paystack API
      final verified = await PaystackService.verifyTransaction(
        reference: widget.initResult.reference,
      );

      if (!verified) {
        throw Exception(
          'Payment authorization has not been confirmed yet. Please complete payment and try again.',
        );
      }

      if (!mounted) return;

      // 2. Fulfill order according to orderType
      if (widget.orderType == 'esim') {
        final plan = widget.orderMetadata?['plan'] as ESimProduct?;
        final bonusUsed =
            (widget.orderMetadata?['referral_discount_used'] as num?)?.toDouble() ?? 0.0;
        if (plan != null) {
          final esimOrder = await ref
              .read(esimControllerProvider.notifier)
              .purchaseEsimWithPaystack(
                product: plan,
                paystackReference: widget.initResult.reference,
                amountInGhs: widget.initResult.amountGhs,
                channel: 'Paystack In-App Checkout',
                referralDiscountUsed: bonusUsed,
              );
          if (esimOrder == null) {
            throw Exception('eSIM provisioning did not complete.');
          }
        }
      } else if (widget.orderType == 'number') {
        final number = widget.orderMetadata?['number'] as AvailablePhoneNumber?;
        final period =
            widget.orderMetadata?['period'] as RentalBillingPeriod? ??
            RentalBillingPeriod.monthly;
        final bonusUsed =
            (widget.orderMetadata?['referral_discount_used'] as num?)?.toDouble() ?? 0.0;
        if (number != null) {
          final rentedNumber = await ref.read(numbersControllerProvider.notifier).rentNumber(
                number: number,
                billingPeriod: period,
                paymentMethod: 'paystack',
                paystackReference: widget.initResult.reference,
                amountInGhs: widget.initResult.amountGhs,
                referralDiscountUsed: bonusUsed,
              );
          if (rentedNumber == null) {
            throw Exception('Number provisioning did not complete.');
          }
        }
      } else if (widget.orderType == 'sms') {
        final serviceId =
            widget.orderMetadata?['service_id'] as String? ?? 'whatsapp';
        final serviceName =
            widget.orderMetadata?['service_name'] as String? ?? 'Service';
        final countryCode =
            widget.orderMetadata?['country_code'] as String? ?? 'US';
        final countryName =
            widget.orderMetadata?['country_name'] as String? ?? 'United States';
        final originalUsdAmount =
            (widget.orderMetadata?['original_usd_amount'] as num?)?.toDouble() ??
            widget.usdAmount;
        final bonusUsed =
            (widget.orderMetadata?['referral_discount_used'] as num?)?.toDouble() ?? 0.0;
        final serviceOption = SmsServiceOption(
          id: serviceId,
          name: serviceName,
          category: 'Verification',
          icon: Icons.sms_outlined,
          basePriceUsd: originalUsdAmount,
          popularityRank: 1,
        );
        final smsOrder = await ref
            .read(smsActivationControllerProvider.notifier)
            .orderActivation(
              service: serviceOption,
              countryCode: countryCode,
              countryName: countryName,
              retailPriceUsd: originalUsdAmount,
              retailPriceGhs: widget.initResult.amountGhs,
              paymentMethod: 'paystack',
              paystackReference: widget.initResult.reference,
              referralDiscountUsed: bonusUsed,
            );
        if (smsOrder == null) {
          throw Exception('SMS activation provisioning did not complete.');
        }
      } else if (widget.orderType == 'talk_pack') {
        final pack = widget.orderMetadata?['pack'] as TalkTextPack? ?? TalkTextPack.starterBoost;
        final ok = await ref
            .read(numbersControllerProvider.notifier)
            .purchaseTalkTextPack(
              pack: pack,
              paymentMethod: 'paystack',
              paystackReference: widget.initResult.reference,
              amountInGhs: widget.initResult.amountGhs,
            );
        if (!ok) {
          throw Exception('Talk & Text pack activation did not complete.');
        }
      } else {
        // Default: Simsdey Wallet Deposit
        final depositOk = await ref
            .read(walletControllerProvider.notifier)
            .deposit(
              amount: widget.usdAmount,
              paymentMethod: 'Paystack (${widget.initResult.reference})',
            );
        if (!depositOk) {
          throw Exception(
            'Unable to update wallet balance. Please contact support.',
          );
        }
      }

      HapticFeedback.heavyImpact();
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _paymentSuccess = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isVerifying = false;
          _verificationError = e.toString().replaceAll('Exception: ', '');
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(_verificationError ?? 'Verification error occurred.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (_paymentSuccess) {
      return _buildSuccessScreen(isDark);
    }

    if (!widget.initResult.success) {
      return Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
        appBar: AppBar(
          title: const Text('Payment Initialization Failed'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.error.withAlpha(25),
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    size: 48,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Unable to Connect to Paystack',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  widget.initResult.errorMessage ??
                      'Payment gateway initialization was rejected. Please verify your Paystack Secret Key in Admin > Providers & APIs.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Return & Try Again', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      appBar: AppBar(
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () {
            if (_isVerifying) return;
            _confirmExit();
          },
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paystack Secure Checkout',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              children: [
                const Icon(
                  Icons.lock_rounded,
                  size: 11,
                  color: AppColors.success,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _currentUrl.isNotEmpty
                        ? Uri.tryParse(_currentUrl)?.host ??
                            'checkout.paystack.com'
                        : 'checkout.paystack.com',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.lightTextSecondary,
                      fontFamily: 'monospace',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (_isVerifying)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0BA4DB)),
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Verify Status',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _verifyAndFulfillPayment,
            ),
        ],
        bottom: _isLoading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3.0),
                child: LinearProgressIndicator(
                  value: _loadingProgress > 0 ? _loadingProgress : null,
                  backgroundColor: Colors.transparent,
                  color: AppColors.primary,
                  minHeight: 3.0,
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_isVerifying)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: const Color(0xFF0BA4DB).withAlpha(25),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF0BA4DB)),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Confirming payment with Paystack...',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF0BA4DB),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_verificationError != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: AppColors.error.withAlpha(25),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: AppColors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _verificationError!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _buildBrowserContent(isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrowserContent(bool isDark) {
    if (_isNativeWebViewSupported && _webViewController != null) {
      return Builder(
        builder: (ctx) {
          try {
            return WebViewWidget(controller: _webViewController!);
          } catch (e) {
            debugPrint('[InAppBrowser] WebViewWidget build error: $e');
            return _buildFallbackBrowserView(isDark);
          }
        },
      );
    }
    return _buildFallbackBrowserView(isDark);
  }

  Widget _buildFallbackBrowserView(bool isDark) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0BA4DB).withAlpha(30),
              ),
              child: const Icon(
                Icons.language_rounded,
                size: 42,
                color: Color(0xFF0BA4DB),
              ),
            ),
            const SizedBox(height: 20),

            Text(
              'Paystack Payment Gateway',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.darkBg,
              ),
            ),
            const SizedBox(height: 8),

            Text(
              'Tap below to open the official Paystack gateway page and complete your payment securely.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.white70 : Colors.black87,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),

            // Official Gateway Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Amount Payable',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            PaystackService.formatGhs(widget.initResult.amountGhs),
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0BA4DB),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black26 : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.lock,
                          size: 14,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _authUrl,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Open in In-App Browser Button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _openExternalBrowser,
                icon: const Icon(Icons.open_in_browser_rounded, size: 20),
                label: const Text(
                  'Open Paystack Payment Page',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0BA4DB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmExit() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Payment?'),
        content: const SingleChildScrollView(
          child: Text(
            'Are you sure you want to exit the payment gateway? Your transaction will not be completed.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Stay on Page'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Exit', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessScreen(bool isDark) {
    String successTitle = 'Payment Successful!';
    String successMessage =
        'Your deposit of ${widget.currency.format(widget.localAmount)} (≈ \$${widget.usdAmount.toStringAsFixed(2)} USD) has been credited to your Simsdey wallet.';

    if (widget.orderType == 'esim') {
      successTitle = 'eSIM Order Activated!';
      successMessage =
          'Your payment of ${widget.currency.format(widget.localAmount)} was successful. Your high-speed eSIM plan is activated and ready for installation.';
    } else if (widget.orderType == 'number') {
      successTitle = 'Virtual Number Activated!';
      successMessage =
          'Your payment of ${widget.currency.format(widget.localAmount)} was received. Your virtual number has been successfully assigned to your account.';
    } else if (widget.orderType == 'sms') {
      successTitle = 'Verification Number Assigned!';
      successMessage =
          'Payment received. Your temporary SMS verification number is live and waiting for OTP incoming codes.';
    } else if (widget.orderType == 'talk_pack') {
      final pack = widget.orderMetadata?['pack'] as TalkTextPack? ?? TalkTextPack.starterBoost;
      successTitle = 'Talk & Text Credits Added!';
      successMessage =
          '+${pack.voiceMinutes} call minutes and +${pack.smsCount} SMS credits have been added to your account.';
    }

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.success.withAlpha(30),
                    border: Border.all(color: AppColors.success, width: 2),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 50,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  successTitle,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : AppColors.darkBg,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  successMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        'Payment Reference',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.initResult.reference,
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      if (widget.orderType == 'esim') {
                        context.go('/home');
                        context.push('/my-esims');
                      } else if (widget.orderType == 'number') {
                        context.go('/numbers');
                      } else {
                        context.pop();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      widget.orderType == 'deposit'
                          ? 'Return to Wallet'
                          : 'Continue to Dashboard',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
