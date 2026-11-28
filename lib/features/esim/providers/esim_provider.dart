import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/models/transaction_model.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../notifications/models/notification_model.dart';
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
  final telecomService = ref.watch(telecomServiceProvider);
  final category = ref.watch(esimCategoryFilterProvider);
  final countryCode = ref.watch(esimCountryFilterProvider);
  final searchQuery = ref.watch(esimSearchFilterProvider).trim().toLowerCase();

  final products = await telecomService.getESIMPlans(
    countryCode: countryCode,
    category: category,
  );

  if (searchQuery.isEmpty) return products;

  return products.where((p) {
    return p.name.toLowerCase().contains(searchQuery) ||
        p.countryName.toLowerCase().contains(searchQuery) ||
        p.countryCode.toLowerCase().contains(searchQuery) ||
        p.region.toLowerCase().contains(searchQuery);
  }).toList();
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

      // 1. Deduct from wallet securely
      deducted = await ref.read(walletControllerProvider.notifier).deduct(
            amount: product.price,
            type: TransactionType.esimPurchase,
            description: 'eSIM: ${product.name} (${product.countryName})',
            referenceId: product.id,
          );

      if (!deducted) {
        state = AsyncValue.error('Insufficient wallet balance. Please add funds.', StackTrace.current);
        return null;
      }

      // 2. Call Telecom Provider Provisioning API
      final telecomService = ref.read(telecomServiceProvider);
      final order = await telecomService.purchaseESIM(
        userId: userId,
        product: product,
      );

      // 3. Save order to Firestore
      await ref.read(firestoreServiceProvider).addESimOrder(order);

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

      state = const AsyncValue.data(null);
      return order;
    } catch (e, st) {
      if (deducted) {
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: product.price,
                  paymentMethod: 'Refund (eSIM Provision Failed)',
                );
          }
        } catch (_) {}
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
  }) async {
    state = const AsyncValue.loading();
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

      // 1. Call Telecom Provider Provisioning API (eSIM Access)
      final telecomService = ref.read(telecomServiceProvider);
      final order = await telecomService.purchaseESIM(
        userId: userId,
        product: product,
      );

      // 2. Save order to Firestore
      await ref.read(firestoreServiceProvider).addESimOrder(order);

      // 3. Record transaction in Firestore with Paystack Reference & Cedis amount
      final tx = TransactionModel(
        id: 'tx_pstk_${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        type: TransactionType.esimPurchase,
        amount: product.price,
        description: 'eSIM: ${product.name} (Paystack: GH₵ ${amountInGhs.toStringAsFixed(2)} • $channel)',
        status: 'completed',
        referenceId: paystackReference,
        createdAt: DateTime.now(),
      );
      await ref.read(firestoreServiceProvider).addTransaction(tx);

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

      state = const AsyncValue.data(null);
      return order;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final esimControllerProvider = NotifierProvider<ESimController, AsyncValue<void>>(ESimController.new);
