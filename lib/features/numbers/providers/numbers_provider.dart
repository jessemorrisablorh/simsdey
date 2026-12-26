import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/telecom_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../../wallet/models/transaction_model.dart';
import '../../notifications/models/notification_model.dart';
import '../../referral/services/referral_service.dart';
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
  if (Firebase.apps.isNotEmpty) {
    try {
      await ref.watch(appProviderConfigsStreamProvider.future);
    } catch (_) {}
  }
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

  Future<void> precheckNumber(AvailablePhoneNumber number) async {
    final telecom = ref.read(telecomServiceProvider);
    await telecom.precheckNumberPurchase(number);
  }

  Future<RentedNumber?> rentNumber({
    required AvailablePhoneNumber number,
    required RentalBillingPeriod billingPeriod,
    String paymentMethod = 'wallet',
    String? paystackReference,
    double? amountInGhs,
    double referralDiscountUsed = 0.0,
  }) async {
    state = const AsyncValue.loading();
    bool deducted = false;
    double consumedBonus = 0.0;
    double payableUsd = 0.0;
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

      final referralService = ReferralService();

      if (paymentMethod == 'paystack') {
        final eligibleDiscount = price >= ReferralService.minQualifyingOrderUsd
            ? referralDiscountUsed.clamp(0.0, price)
            : 0.0;
        payableUsd = (price - eligibleDiscount).clamp(0.0, price);
        if (eligibleDiscount > 0) {
          consumedBonus = await referralService.consumeReferralBonusCredit(
            userId: userId,
            creditUsedUsd: eligibleDiscount,
          );
        }
      } else {
        final discountInfo = referralService.calculateDiscount(
          availableBonusCredit: user.referralBonusCredit,
          originalPriceUsd: price,
        );
        final discountUsd = discountInfo.discountUsd;
        payableUsd = discountInfo.payableUsd;

        // 1. Deduct net payable amount from wallet (after referral welcome bonus if any)
        if (payableUsd > 0) {
          deducted = await ref.read(walletControllerProvider.notifier).deduct(
                amount: payableUsd,
                type: TransactionType.numberRental,
                description: discountUsd > 0
                    ? 'Number Rental: ${number.phoneNumber} (${billingPeriod.displayName}) • \$${discountUsd.toStringAsFixed(2)} Referral Bonus applied'
                    : 'Number Rental: ${number.phoneNumber} (${billingPeriod.displayName})',
                referenceId: number.id,
              );

          if (!deducted) {
            state = AsyncValue.error('Insufficient wallet balance.', StackTrace.current);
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

      // 2. Call telecom provider
      final telecom = ref.read(telecomServiceProvider);
      final rented = await telecom.purchaseNumber(
        userId: userId,
        number: number,
        billingPeriod: billingPeriod,
      );

      // 3. Save to Firestore
      await ref.read(firestoreServiceProvider).addRentedNumber(rented);

      if (paymentMethod == 'paystack' && paystackReference != null) {
        final safeTxId = 'tx_pstk_${paystackReference.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}';
        final tx = TransactionModel(
          id: safeTxId,
          userId: userId,
          type: TransactionType.numberRental,
          amount: payableUsd,
          description: 'Number Rental: ${number.phoneNumber} (${billingPeriod.displayName} • Paystack GH₵ ${(amountInGhs ?? 0).toStringAsFixed(2)})',
          status: 'completed',
          referenceId: paystackReference,
          createdAt: DateTime.now(),
        );
        await ref.read(firestoreServiceProvider).addTransaction(tx);
      }

      // 4. Trigger referral reward (first qualifying $12+ order releases $3.00 + affiliate commission)
      await referralService.onRefereeFirstPurchase(
        refereeUserId: userId,
        purchaseAmountUsd: payableUsd,
        originalOrderUsd: price,
      );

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

      AnalyticsService.instance.logPurchase(
        transactionId: paystackReference ?? rented.id,
        valueUsd: payableUsd,
        itemId: number.countryCode,
        itemName: 'Virtual Number (${number.countryCode} ${billingPeriod.name})',
        itemCategory: 'virtual_number',
        paymentMethod: paymentMethod,
      );

      state = const AsyncValue.data(null);
      return rented;
    } catch (e, st) {
      String finalError = e.toString().replaceAll('Exception: ', '');
      if (deducted && payableUsd > 0) {
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: payableUsd,
                  paymentMethod: 'Refund (Number Provision Failed)',
                );
          }
        } catch (_) {}
      } else if (paymentMethod == 'paystack' && payableUsd > 0) {
        try {
          final user = ref.read(currentUserProvider);
          if (user != null && user.id.isNotEmpty) {
            await ref.read(firestoreServiceProvider).depositWallet(
                  userId: user.id,
                  amount: payableUsd,
                  paymentMethod: 'Auto-Credit (Number Carrier Unavailable • Ref: ${paystackReference ?? ''})',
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

  Future<void> toggleAutoRenew(String numberId, bool autoRenew) async {
    await ref.read(firestoreServiceProvider).toggleAutoRenew(numberId, autoRenew);
  }

  Future<bool> updateNumberRouting({
    required String numberId,
    required String sipUsername,
    required String forwardingNumber,
  }) async {
    await ref.read(firestoreServiceProvider).updateNumberRouting(
          numberId: numberId,
          sipUsername: sipUsername,
          forwardingNumber: forwardingNumber,
        );
    unawaited(TelnyxTelecomProvider().syncNumberRouting());
    return true;
  }

  Future<bool> releaseNumber(RentedNumber number) async {
    state = const AsyncValue.loading();
    try {
      final telecom = ref.read(telecomServiceProvider);
      bool released = false;
      final primaryRef = (number.telnyxNumberId ?? '').trim().isNotEmpty
          ? number.telnyxNumberId!.trim()
          : (number.externalRef ?? '').trim().isNotEmpty
              ? number.externalRef!.trim()
              : number.phoneNumber;
      released = await telecom.releaseNumber(primaryRef);
      if (!released && primaryRef != number.phoneNumber && number.phoneNumber.trim().isNotEmpty) {
        released = await telecom.releaseNumber(number.phoneNumber);
      }
      await ref.read(firestoreServiceProvider).markNumberReleased(
            numberId: number.id,
            carrierReleased: released,
          );
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> purchaseTalkTextPack({
    required TalkTextPack pack,
    String paymentMethod = 'wallet',
    String? paystackReference,
    double? amountInGhs,
  }) async {
    state = const AsyncValue.loading();
    try {
      final user = ref.read(currentUserProvider);
      if (user == null || user.id.isEmpty) {
        state = AsyncValue.error('Please sign in to purchase Talk & Text credits.', StackTrace.current);
        return false;
      }
      if (!user.canMakePurchases) {
        state = AsyncValue.error('Email verification required before buying Talk & Text credits.', StackTrace.current);
        return false;
      }

      if (paymentMethod == 'wallet') {
        final ok = await ref.read(walletControllerProvider.notifier).deduct(
              amount: pack.priceUsd,
              type: TransactionType.numberRenewal,
              description: '${pack.name} (+${pack.voiceMinutes} mins, +${pack.smsCount} SMS)',
              referenceId: pack.id,
            );
        if (!ok) {
          state = AsyncValue.error('Insufficient wallet balance.', StackTrace.current);
          return false;
        }
      }

      await ref.read(firestoreServiceProvider).grantTalkTextPack(
            userId: user.id,
            packName: pack.name,
            voiceMinutes: pack.voiceMinutes,
            smsCount: pack.smsCount,
            amountUsd: pack.priceUsd,
            paymentMethod: paymentMethod,
            referenceId: paystackReference,
            amountInGhs: amountInGhs,
          );

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      if (paymentMethod == 'paystack') rethrow;
      return false;
    }
  }
}

final numbersControllerProvider = NotifierProvider<NumbersController, AsyncValue<void>>(NumbersController.new);
