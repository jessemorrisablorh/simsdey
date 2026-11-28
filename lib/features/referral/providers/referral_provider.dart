import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/referral_model.dart';
import '../services/referral_service.dart';

final referralServiceProvider = Provider<ReferralService>((ref) {
  return ReferralService();
});

final referralDataProvider = FutureProvider<ReferralModel>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) {
    return const ReferralModel(userId: 'guest', referralCode: 'SIMS-VIP');
  }
  final service = ref.watch(referralServiceProvider);
  return service.getOrCreateReferralData(
    userId: user.id,
    fullName: user.fullName,
  );
});

class ReferralController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> redeemCode(String code) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;

    state = const AsyncValue.loading();
    try {
      final success = await ref.read(referralServiceProvider).redeemReferralCode(
            code: code,
            refereeUserId: user.id,
            refereeName: user.fullName,
            refereeEmail: user.email,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(referralDataProvider);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> applyForAffiliate({
    required String channelLink,
    required String audience,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;

    state = const AsyncValue.loading();
    try {
      final success = await ref.read(referralServiceProvider).applyForAffiliate(
            userId: user.id,
            channelOrProfileLink: channelLink,
            estimatedAudience: audience,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(referralDataProvider);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final referralControllerProvider =
    NotifierProvider<ReferralController, AsyncValue<void>>(ReferralController.new);
