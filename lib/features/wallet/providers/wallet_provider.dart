import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/wallet_model.dart';
import '../models/transaction_model.dart';

final walletStreamProvider = StreamProvider<WalletModel>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchWallet(userId);
});

final transactionsStreamProvider = StreamProvider<List<TransactionModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<TransactionModel>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchTransactions(userId);
});

class WalletController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> deposit({
    required double amount,
    required String paymentMethod,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('User not authenticated.', StackTrace.current);
        return false;
      }
      final userId = user.id;

      if (!user.isActive || user.isSuspended || user.isBanned) {
        state = AsyncValue.error(
          'Account is suspended or inactive. Please contact support.',
          StackTrace.current,
        );
        return false;
      }

      final success = await ref.read(firestoreServiceProvider).depositWallet(
            userId: userId,
            amount: amount,
            paymentMethod: paymentMethod,
          );
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> deduct({
    required double amount,
    required TransactionType type,
    required String description,
    String? referenceId,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('User not authenticated.', StackTrace.current);
        return false;
      }
      final userId = user.id;
      final success = await ref.read(firestoreServiceProvider).deductWallet(
            userId: userId,
            amount: amount,
            type: type,
            description: description,
            referenceId: referenceId,
          );
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> withdraw({
    required double amount,
    required String destination,
    required String reference,
    double fee = 0.0,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('User not authenticated.', StackTrace.current);
        return false;
      }
      if (!user.isActive || user.isSuspended || user.isBanned) {
        state = AsyncValue.error(
          'Account is suspended or inactive. Please contact support.',
          StackTrace.current,
        );
        return false;
      }
      final userId = user.id;
      final success = await ref.read(firestoreServiceProvider).withdrawWallet(
            userId: userId,
            amount: amount,
            destination: destination,
            reference: reference,
            fee: fee,
          );
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final walletControllerProvider = NotifierProvider<WalletController, AsyncValue<void>>(WalletController.new);
