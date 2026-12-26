import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/models/transaction_model.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../notifications/models/notification_model.dart';
import '../../referral/services/referral_service.dart';
import '../models/esim_model.dart';

class ESimCategoryFilterNotifier extends Notifier<ESimCategory?> {
  @override
  ESimCategory? build() => null;
  void setCategory(ESimCategory? val) => state = val;
}
final esimCategoryFilterProvider = NotifierProvider<ESimCategoryFilterNotifier, ESimCategory?>(ESimCategoryFilterNotifier.new);

class ESimCountryFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setCountry(String? val) => state = val;
}
final esimCountryFilterProvider = NotifierProvider<ESimCountryFilterNotifier, String?>(ESimCountryFilterNotifier.new);

class ESimSearchFilterNotifier extends Notifier<String> {
  @override
  String build() => '';
  void setSearch(String val) => state = val;
}
final esimSearchFilterProvider = NotifierProvider<ESimSearchFilterNotifier, String>(ESimSearchFilterNotifier.new);

final esimProductsProvider = FutureProvider<List<ESimProduct>>((ref) async {
  if (Firebase.apps.isNotEmpty) {
    try {
      await ref.watch(appProviderConfigsStreamProvider.future);
    } catch (_) {}
  }
  final telecomService = ref.watch(telecomServiceProvider);
  final category = ref.watch(esimCategoryFilterProvider);
  final countryCode = ref.watch(esimCountryFilterProvider);
  final searchQuery = ref.watch(esimSearchFilterProvider).trim().toLowerCase();

  final products = await telecomService.getESIMPlans(
    countryCode: countryCode,
    category: category,
  );

  final filtered = searchQuery.isEmpty
      ? products
      : products.where((p) {
          return p.name.toLowerCase().contains(searchQuery) ||
              p.countryName.toLowerCase().contains(searchQuery) ||
              p.countryCode.toLowerCase().contains(searchQuery) ||
              p.region.toLowerCase().contains(searchQuery);
        }).toList();

  return countryCode != null ? filtered : filtered.take(80).toList();
});

final countryEsimPlansProvider = FutureProvider.family<List<ESimProduct>, String>((ref, countryCode) async {
  if (Firebase.apps.isNotEmpty) {
    try {
      await ref.watch(appProviderConfigsStreamProvider.future);
    } catch (_) {}
  }
  final telecomService = ref.watch(telecomServiceProvider);
  return telecomService.getESIMPlans(countryCode: countryCode);
});

final userEsimsStreamProvider = StreamProvider<List<ESimOrder>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<ESimOrder>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchESims(userId);
});

class ESimController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<ESimOrder?> purchaseEsim(ESimProduct product) async {
    state = const AsyncValue.loading();
    bool deducted = false;
    double consumedBonus = 0.0;
    double payableUsd = product.price;
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('User not authenticated.', StackTrace.current);
        return null;
      }
      final userId = user.id;

      if (!user.canMakePurchases) {
        state = AsyncValue.error(
          'Email verification required before purchasing eSIM data plans.',
          StackTrace.current,
        );
        return null;
      }

      final referralService = ReferralService();
      final discountInfo = referralService.calculateDiscount(
        availableBonusCredit: user.referralBonusCredit,
        originalPriceUsd: product.price,
      );
      final discountUsd = discountInfo.discountUsd;
      payableUsd = discountInfo.payableUsd;

      // 1. Deduct net payable amount from wallet (after $3 welcome referral bonus if any)
      if (payableUsd > 0) {
        deducted = await ref.read(walletControllerProvider.notifier).deduct(
              amount: payableUsd,
              type: TransactionType.esimPurchase,
              description: discountUsd > 0
                  ? 'eSIM: ${product.name} (${product.countryName}) • \$${discountUsd.toStringAsFixed(2)} Referral Bonus applied'
                  : 'eSIM: ${product.name} (${product.countryName})',
              referenceId: product.id,
            );

        if (!deducted) {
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

      // 2. Call Telecom Provider Provisioning API
      final telecomService = ref.read(telecomServiceProvider);
      final order = await telecomService.purchaseESIM(
        userId: userId,
        product: product,
      );

      // 3. Save order to Firestore
      await ref.read(firestoreServiceProvider).addESimOrder(order);

      // 4. Reward referrer (first qualifying $12+ order releases $3.00 + affiliate commission)
      await referralService.onRefereeFirstPurchase(
        refereeUserId: userId,
        purchaseAmountUsd: payableUsd,
        originalOrderUsd: product.price,
      );

      await ref.read(firestoreServiceProvider).addNotification(
            NotificationModel(
              id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              title: 'eSIM Plan Activated',
              body: '${product.name} (${product.countryName}) is now live and ready to install.',
              type: 'esim',
              createdAt: DateTime.now(),
              actionRoute: '/home',
            ),
          );

      AnalyticsService.instance.logPurchase(
        transactionId: order.iccid ?? order.id,
        valueUsd: payableUsd,
        itemId: product.id,
        itemName: '${product.name} (${product.countryName})',
        itemCategory: 'esim',
        paymentMethod: 'wallet',
      );

      state = const AsyncValue.data(null);
      return order;
    } catch (e, st) {
      if (deducted && payableUsd > 0) {
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: payableUsd,
                  paymentMethod: 'Refund (eSIM Provision Failed)',
                );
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
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<ESimOrder?> purchaseEsimWithPaystack({
    required ESimProduct product,
    required String paystackReference,
    required double amountInGhs,
    required String channel,
    double referralDiscountUsed = 0.0,
  }) async {
    state = const AsyncValue.loading();
    double effectivePaidUsd = product.price;
    double consumedBonus = 0.0;
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        throw Exception('User not authenticated.');
      }
      final userId = user.id;

      if (!user.canMakePurchases) {
        throw Exception('Email verification required before purchasing eSIM data plans.');
      }

      final referralService = ReferralService();
      final eligibleDiscount = product.price >= ReferralService.minQualifyingOrderUsd
          ? referralDiscountUsed.clamp(0.0, product.price)
          : 0.0;
      effectivePaidUsd = (product.price - eligibleDiscount).clamp(0.0, product.price);

      // 1. Call Telecom Provider Provisioning API (eSIM Access)
      final telecomService = ref.read(telecomServiceProvider);
      final order = await telecomService.purchaseESIM(
        userId: userId,
        product: product,
      );

      // 2. Save order to Firestore
      await ref.read(firestoreServiceProvider).addESimOrder(order);

      // 3. Record transaction in Firestore with Paystack Reference & Cedis amount
      if (eligibleDiscount > 0) {
        consumedBonus = await referralService.consumeReferralBonusCredit(
          userId: userId,
          creditUsedUsd: eligibleDiscount,
        );
      }

      final safeTxId = 'tx_pstk_${paystackReference.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}';
      final tx = TransactionModel(
        id: safeTxId,
        userId: userId,
        type: TransactionType.esimPurchase,
        amount: effectivePaidUsd,
        description: eligibleDiscount > 0
            ? 'eSIM: ${product.name} (Paystack: GH₵ ${amountInGhs.toStringAsFixed(2)} • \$${eligibleDiscount.toStringAsFixed(2)} Bonus • $channel)'
            : 'eSIM: ${product.name} (Paystack: GH₵ ${amountInGhs.toStringAsFixed(2)} • $channel)',
        status: 'completed',
        referenceId: paystackReference,
        createdAt: DateTime.now(),
      );
      await ref.read(firestoreServiceProvider).addTransaction(tx);

      // 4. Reward referrer (first qualifying $12+ order releases $3.00 + affiliate commission)
      await referralService.onRefereeFirstPurchase(
        refereeUserId: userId,
        purchaseAmountUsd: effectivePaidUsd,
        originalOrderUsd: product.price,
      );

      await ref.read(firestoreServiceProvider).addNotification(
            NotificationModel(
              id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              title: 'eSIM Plan Activated',
              body: '${product.name} (${product.countryName}) is active via Paystack payment.',
              type: 'esim',
              createdAt: DateTime.now(),
              actionRoute: '/home',
            ),
          );

      AnalyticsService.instance.logPurchase(
        transactionId: paystackReference,
        valueUsd: effectivePaidUsd,
        itemId: product.id,
        itemName: '${product.name} (${product.countryName})',
        itemCategory: 'esim',
        paymentMethod: 'paystack',
      );

      state = const AsyncValue.data(null);
      return order;
    } catch (e, st) {
      String finalError = e.toString().replaceAll('Exception: ', '');
      try {
        final user = ref.read(currentUserProvider);
        if (user != null && user.id.isNotEmpty && effectivePaidUsd > 0) {
          await ref.read(firestoreServiceProvider).depositWallet(
                userId: user.id,
                amount: effectivePaidUsd,
                paymentMethod: 'Auto-Credit (eSIM Carrier Unavailable • Ref: $paystackReference)',
              );
          finalError =
              '$finalError. Your payment of \$${effectivePaidUsd.toStringAsFixed(2)} USD has been automatically credited to your Simsdey Wallet (Ref: $paystackReference).';
        }
        if (consumedBonus > 0 && user != null && user.id.isNotEmpty) {
          await ReferralService().restoreReferralBonusCredit(
            userId: user.id,
            creditToRestoreUsd: consumedBonus,
          );
        }
      } catch (_) {}
      state = AsyncValue.error(finalError, st);
      throw Exception(finalError);
    }
  }
}

final esimControllerProvider = NotifierProvider<ESimController, AsyncValue<void>>(ESimController.new);
