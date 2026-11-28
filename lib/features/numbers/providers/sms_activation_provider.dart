import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/models/transaction_model.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../notifications/models/notification_model.dart';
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
  final router = ref.watch(smsActivationRouterProvider);
  final serviceId = ref.watch(selectedServiceFilterProvider);
  final countryCode = ref.watch(selectedActivationCountryProvider);
  return router.getPrices(serviceId: serviceId, countryCode: countryCode);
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

  void _startPollingIfWaiting() {
    if (_pollingTimer != null && _pollingTimer!.isActive) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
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
  }) async {
    state = const AsyncValue.loading();
    bool deductedFromWallet = false;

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

      // 1. If paying with wallet, deduct upfront with refund guarantee
      if (paymentMethod == 'wallet') {
        deductedFromWallet = await ref.read(walletControllerProvider.notifier).deduct(
              amount: retailPriceUsd,
              type: TransactionType.numberRental,
              description: 'SMS Activation: ${service.name} ($countryCode)',
              referenceId: service.id,
            );
        if (!deductedFromWallet) {
          state = AsyncValue.error('Insufficient wallet balance. Please add funds.', StackTrace.current);
          return null;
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
        retailPriceUsd: retailPriceUsd,
        retailPriceGhs: retailPriceGhs,
        paymentMethod: paymentMethod,
        paystackReference: paystackReference,
      );

      // 3. Save to Firestore
      await ref.read(firestoreServiceProvider).addSmsActivation(order);

      // 4. Record Paystack transaction if paid via Paystack
      if (paymentMethod == 'paystack' && paystackReference != null) {
        final tx = TransactionModel(
          id: 'tx_pstk_${DateTime.now().millisecondsSinceEpoch}',
          userId: userId,
          type: TransactionType.numberRental,
          amount: retailPriceUsd,
          description: 'SMS Verification: ${service.name} ($countryCode • Paystack GH₵ ${retailPriceGhs.toStringAsFixed(2)})',
          status: 'completed',
          referenceId: paystackReference,
          createdAt: DateTime.now(),
        );
        await ref.read(firestoreServiceProvider).addTransaction(tx);
      }

      state = const AsyncValue.data(null);
      _startPollingIfWaiting();
      return order;
    } catch (e, st) {
      if (deductedFromWallet) {
        // Automatic refund if supplier fails to provision
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: retailPriceUsd,
                  paymentMethod: 'Refund (Activation Failed)',
                );
          }
        } catch (_) {}
      }
      state = AsyncValue.error(e, st);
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

      // 100% Refund Guarantee (SMSPool standard): money is refunded if no SMS received
      final user = ref.read(currentUserProvider);
      if (user != null && user.id.isNotEmpty) {
        await ref.read(firestoreServiceProvider).depositWallet(
              userId: user.id,
              amount: order.priceUsd,
              paymentMethod: 'Refund: SMS Activation ($reason)',
            );
      }

      final updated = order.copyWith(
        status: reason.contains('Expired') ? SmsActivationStatus.expired : SmsActivationStatus.cancelled,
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

