import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/models/transaction_model.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../notifications/models/notification_model.dart';
import '../../referral/services/referral_service.dart';
import '../models/sms_activation_model.dart';

class ServiceFilterNotifier extends Notifier<String?> {
  @override
  String? build() => 'whatsapp';
  void setService(String? id) => state = id;
}
final selectedServiceFilterProvider = NotifierProvider<ServiceFilterNotifier, String?>(ServiceFilterNotifier.new);

class CountryActivationFilterNotifier extends Notifier<String> {
  @override
  String build() => 'US';
  void setCountry(String code) => state = code;
}
final selectedActivationCountryProvider = NotifierProvider<CountryActivationFilterNotifier, String>(CountryActivationFilterNotifier.new);

class ServiceSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void setSearch(String text) => state = text.trim().toLowerCase();
}
final serviceSearchQueryProvider = NotifierProvider<ServiceSearchNotifier, String>(ServiceSearchNotifier.new);

final smsActivationPricesProvider = FutureProvider<List<SmsActivationPrice>>((ref) async {
  if (Firebase.apps.isNotEmpty) {
    try {
      await ref.watch(appProviderConfigsStreamProvider.future);
    } catch (_) {}
  }
  final router = ref.watch(smsActivationRouterProvider);
  final serviceId = ref.watch(selectedServiceFilterProvider);
  final countryCode = ref.watch(selectedActivationCountryProvider);
  return router.getPrices(serviceId: serviceId, countryCode: countryCode);
});

final smsCountryCatalogProvider = FutureProvider<Map<String, SmsActivationPrice>>((ref) async {
  if (Firebase.apps.isNotEmpty) {
    try {
      await ref.watch(appProviderConfigsStreamProvider.future);
    } catch (_) {}
  }
  final router = ref.watch(smsActivationRouterProvider);
  final countryCode = ref.watch(selectedActivationCountryProvider);
  return router.getLiveCatalogForCountry(countryCode);
});

final userSmsActivationsProvider = StreamProvider<List<SmsActivationOrder>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<SmsActivationOrder>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchSmsActivations(userId);
});

final activeSmsActivationsProvider = Provider<List<SmsActivationOrder>>((ref) {
  final all = ref.watch(userSmsActivationsProvider).value ?? [];
  return all.where((a) => a.isWaiting).toList();
});

class SmsActivationController extends Notifier<AsyncValue<void>> {
  Timer? _pollingTimer;

  @override
  AsyncValue<void> build() {
    ref.onDispose(() => _pollingTimer?.cancel());
    return const AsyncValue.data(null);
  }

  void ensurePolling() {
    if (ref.read(activeSmsActivationsProvider).isNotEmpty) {
      _startPollingIfWaiting();
    }
  }

  void _startPollingIfWaiting() {
    if (_pollingTimer != null && _pollingTimer!.isActive) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      final active = ref.read(activeSmsActivationsProvider);
      if (active.isEmpty) {
        _pollingTimer?.cancel();
        return;
      }
      for (final order in active) {
        if (order.isExpired) {
          await cancelAndRefund(order, reason: 'Expired without receiving SMS');
        } else {
          await checkCode(order);
        }
      }
    });
  }

  Future<SmsActivationOrder?> orderActivation({
    required SmsServiceOption service,
    required String countryCode,
    required String countryName,
    required double retailPriceUsd,
    required double retailPriceGhs,
    required String paymentMethod,
    String? paystackReference,
    double referralDiscountUsed = 0.0,
  }) async {
    state = const AsyncValue.loading();
    bool deductedFromWallet = false;
    double consumedBonus = 0.0;
    double payableUsd = retailPriceUsd;

    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('User not authenticated.', StackTrace.current);
        return null;
      }
      final userId = user.id;

      if (!user.canMakePurchases) {
        state = AsyncValue.error(
          'Email verification required before purchasing SMS activations.',
          StackTrace.current,
        );
        return null;
      }

      final referralService = ReferralService();

      if (paymentMethod == 'paystack') {
        final eligibleDiscount = retailPriceUsd >= ReferralService.minQualifyingOrderUsd
            ? referralDiscountUsed.clamp(0.0, retailPriceUsd)
            : 0.0;
        payableUsd = (retailPriceUsd - eligibleDiscount).clamp(0.0, retailPriceUsd);
        if (eligibleDiscount > 0) {
          consumedBonus = await referralService.consumeReferralBonusCredit(
            userId: userId,
            creditUsedUsd: eligibleDiscount,
          );
        }
      } else {
        final discountInfo = referralService.calculateDiscount(
          availableBonusCredit: user.referralBonusCredit,
          originalPriceUsd: retailPriceUsd,
        );
        final discountUsd = discountInfo.discountUsd;
        payableUsd = discountInfo.payableUsd;

        // 1. If paying with wallet, deduct net payable amount upfront with refund guarantee
        if (payableUsd > 0) {
          deductedFromWallet = await ref.read(walletControllerProvider.notifier).deduct(
                amount: payableUsd,
                type: TransactionType.numberRental,
                description: discountUsd > 0
                    ? 'SMS Activation: ${service.name} ($countryCode) • \$${discountUsd.toStringAsFixed(2)} Referral Bonus applied'
                    : 'SMS Activation: ${service.name} ($countryCode)',
                referenceId: service.id,
              );
          if (!deductedFromWallet) {
            state = AsyncValue.error('Insufficient wallet balance. Please add funds.', StackTrace.current);
            return null;
          }
        }
        if (discountUsd > 0) {
          consumedBonus = await referralService.consumeReferralBonusCredit(
            userId: userId,
            creditUsedUsd: discountUsd,
          );
        }
      }

      // 2. Call Multi-Supplier Router to reserve temporary phone number
      final router = ref.read(smsActivationRouterProvider);
      final order = await router.purchaseActivationWithFailover(
        userId: userId,
        serviceId: service.id,
        serviceName: service.name,
        countryCode: countryCode,
        countryName: countryName,
        retailPriceUsd: payableUsd,
        retailPriceGhs: retailPriceGhs,
        paymentMethod: paymentMethod,
        paystackReference: paystackReference,
      );

      // 3. Save to Firestore
      await ref.read(firestoreServiceProvider).addSmsActivation(order);

      // 4. Record Paystack transaction if paid via Paystack
      if (paymentMethod == 'paystack' && paystackReference != null) {
        final safeTxId = 'tx_pstk_${paystackReference.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}';
        final tx = TransactionModel(
          id: safeTxId,
          userId: userId,
          type: TransactionType.numberRental,
          amount: payableUsd,
          description: 'SMS Verification: ${service.name} ($countryCode • Paystack GH₵ ${retailPriceGhs.toStringAsFixed(2)})',
          status: 'completed',
          referenceId: paystackReference,
          createdAt: DateTime.now(),
        );
        await ref.read(firestoreServiceProvider).addTransaction(tx);
      }

      // 5. Trigger referral reward (first qualifying $12+ order releases $3.00 + affiliate commission)
      await referralService.onRefereeFirstPurchase(
        refereeUserId: userId,
        purchaseAmountUsd: payableUsd,
        originalOrderUsd: retailPriceUsd,
      );

      AnalyticsService.instance.logPurchase(
        transactionId: paystackReference ?? order.id,
        valueUsd: payableUsd,
        itemId: service.id,
        itemName: 'OTP: ${service.name} ($countryCode)',
        itemCategory: 'quick_otp',
        paymentMethod: paymentMethod,
      );

      state = const AsyncValue.data(null);
      _startPollingIfWaiting();
      return order;
    } catch (e, st) {
      String finalError = e.toString().replaceAll('Exception: ', '');
      if (deductedFromWallet && payableUsd > 0) {
        // Automatic refund if supplier fails to provision on wallet order
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: payableUsd,
                  paymentMethod: 'Refund (Activation Failed)',
                );
          }
        } catch (_) {}
      } else if (paymentMethod == 'paystack' && payableUsd > 0) {
        // Protect Paystack customer: credit verified funds straight to Simsdey Wallet automatically
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: payableUsd,
                  paymentMethod: 'Auto-Credit (OTP Carrier Unavailable • Ref: ${paystackReference ?? ''})',
                );
            finalError =
                '$finalError. Your payment of \$${payableUsd.toStringAsFixed(2)} USD has been automatically credited to your Simsdey Wallet (Ref: ${paystackReference ?? 'Paystack'}).';
          }
        } catch (_) {}
      }
      if (consumedBonus > 0) {
        final user = ref.read(currentUserProvider);
        if (user != null && user.id.isNotEmpty) {
          await ReferralService().restoreReferralBonusCredit(
            userId: user.id,
            creditToRestoreUsd: consumedBonus,
          );
        }
      }
      state = AsyncValue.error(finalError, st);
      if (paymentMethod == 'paystack') {
        throw Exception(finalError);
      }
      return null;
    }
  }

  Future<void> checkCode(SmsActivationOrder order) async {
    try {
      final router = ref.read(smsActivationRouterProvider);
      final res = await router.checkSmsCode(order);
      if (res != null && res['smsCode'] != null) {
        final code = res['smsCode'].toString();
        final fullText = res['fullSmsText']?.toString() ?? 'Your verification code is $code';
        final updated = order.copyWith(
          smsCode: code,
          fullSmsText: fullText,
          status: SmsActivationStatus.completed,
          completedAt: DateTime.now(),
        );
        await ref.read(firestoreServiceProvider).updateSmsActivation(updated);
        await ref.read(firestoreServiceProvider).addNotification(
              NotificationModel(
                id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
                userId: order.userId,
                title: 'SMS Code Received: ${order.serviceName}',
                body: 'Your verification code is $code for ${order.phoneNumber}.',
                type: 'sms',
                createdAt: DateTime.now(),
                actionRoute: '/sms-activations',
              ),
            );
      }
    } catch (_) {}
  }

  Future<bool> cancelAndRefund(SmsActivationOrder order, {String reason = 'Cancelled by customer'}) async {
    if (!order.isWaiting) return false;
    try {
      final router = ref.read(smsActivationRouterProvider);
      await router.cancelActivation(order);

      // 100% Refund Guarantee: money is refunded if no SMS received
      final user = ref.read(currentUserProvider);
      if (user != null && user.id.isNotEmpty) {
        await ref.read(firestoreServiceProvider).depositWallet(
              userId: user.id,
              amount: order.priceUsd,
              paymentMethod: 'Refund: SMS Activation ($reason)',
            );
      }

      final updated = order.copyWith(
        status: SmsActivationStatus.refunded,
        refundedAt: DateTime.now(),
      );
      await ref.read(firestoreServiceProvider).updateSmsActivation(updated);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final smsActivationControllerProvider =
    NotifierProvider<SmsActivationController, AsyncValue<void>>(SmsActivationController.new);

