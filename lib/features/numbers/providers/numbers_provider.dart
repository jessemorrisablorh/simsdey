import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../notifications/models/notification_model.dart';
import '../models/phone_number_model.dart';

class NumberCountryFilterNotifier extends Notifier<String> {
  @override
  String build() => 'US';
  void setCountry(String val) => state = val;
}
final numberCountryFilterProvider = NotifierProvider<NumberCountryFilterNotifier, String>(NumberCountryFilterNotifier.new);

class NumberTypeFilterNotifier extends Notifier<NumberType?> {
  @override
  NumberType? build() => null;
  void setType(NumberType? val) => state = val;
}
final numberTypeFilterProvider = NotifierProvider<NumberTypeFilterNotifier, NumberType?>(NumberTypeFilterNotifier.new);

class NumberCapabilityFilterNotifier extends Notifier<NumberCapability?> {
  @override
  NumberCapability? build() => null;
  void setCapability(NumberCapability? val) => state = val;
}
final numberCapabilityFilterProvider = NotifierProvider<NumberCapabilityFilterNotifier, NumberCapability?>(NumberCapabilityFilterNotifier.new);

final availableNumbersProvider = FutureProvider<List<AvailablePhoneNumber>>((ref) async {
  final telecomService = ref.watch(telecomServiceProvider);
  final country = ref.watch(numberCountryFilterProvider);
  final type = ref.watch(numberTypeFilterProvider);
  final capability = ref.watch(numberCapabilityFilterProvider);

  return telecomService.getAvailableNumbers(
    countryCode: country,
    type: type,
    capability: capability,
  );
});

final userNumbersStreamProvider = StreamProvider<List<RentedNumber>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<RentedNumber>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchRentedNumbers(userId);
});

class NumbersController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<RentedNumber?> rentNumber({
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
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
          'Email verification required before renting virtual phone numbers.',
          StackTrace.current,
        );
        return null;
      }

      // Compliance check
      if (number.requiresIdentityVerification && !user.isVerified) {
        state = AsyncValue.error(
          'Identity verification is required by telecommunications regulations in ${number.countryName} before renting this number.',
          StackTrace.current,
        );
        return null;
      }

      final price = billingPeriod == RentalBillingPeriod.daily
          ? number.dailyPrice
          : billingPeriod == RentalBillingPeriod.weekly
              ? number.weeklyPrice
              : number.monthlyPrice;

      // 1. Deduct wallet
      final deducted = await ref.read(walletControllerProvider.notifier).deduct(
            amount: price,
            type: TransactionType.numberRental,
            description: 'Number Rental: ${number.phoneNumber} (${billingPeriod.displayName})',
            referenceId: number.id,
          );

      if (!deducted) {
        state = AsyncValue.error('Insufficient wallet balance.', StackTrace.current);
        return null;
      }

      // 2. Call telecom provider
      final telecom = ref.read(telecomServiceProvider);
      final rented = await telecom.purchaseNumber(
        userId: userId,
        number: number,
        billingPeriod: billingPeriod,
      );

      // 3. Save to Firestore
      await ref.read(firestoreServiceProvider).addRentedNumber(rented);

      await ref.read(firestoreServiceProvider).addNotification(
            NotificationModel(
              id: 'notif-${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              title: 'Virtual Line Rented',
              body: '${number.phoneNumber} (${number.countryName}) is now active on your account.',
              type: 'number',
              createdAt: DateTime.now(),
              actionRoute: '/numbers',
            ),
          );

      state = const AsyncValue.data(null);
      return rented;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  Future<void> toggleAutoRenew(String numberId, bool autoRenew) async {
    await ref.read(firestoreServiceProvider).toggleAutoRenew(numberId, autoRenew);
  }
}

final numbersControllerProvider = NotifierProvider<NumbersController, AsyncValue<void>>(NumbersController.new);
