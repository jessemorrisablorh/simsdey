import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/ga4_report_service.dart';
import '../../../core/services/provider_balance_service.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../wallet/models/withdrawal_method_model.dart';
import '../models/pricing_rule_model.dart';
import '../models/provider_config_model.dart';
import '../models/fraud_alert_model.dart';
import '../models/admin_models.dart';
import '../models/admin_profit_model.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';

final adminUsersStreamProvider = StreamProvider<List<UserModel>>((ref) {
  return ref.watch(firestoreServiceProvider).watchAllUsers();
});

final adminPricingRulesProvider = StreamProvider<List<PricingRule>>((ref) {
  return ref.watch(firestoreServiceProvider).watchPricingRules();
});

final adminProviderConfigsProvider = appProviderConfigsStreamProvider;

final adminFraudAlertsProvider = StreamProvider<List<FraudAlertModel>>((ref) {
  return ref.watch(firestoreServiceProvider).watchFraudAlerts();
});

final adminVerificationsProvider = StreamProvider<List<VerificationRequest>>((ref) {
  return ref.watch(firestoreServiceProvider).watchVerificationRequests();
});

final adminAnalyticsProvider = Provider<AdminAnalyticsSummary>((ref) {
  return ref.watch(firestoreServiceProvider).getAnalyticsSummary();
});

final adminProfitStreamProvider = StreamProvider<AdminProfitModel>((ref) {
  return ref.watch(firestoreServiceProvider).watchAdminProfit();
});

final providerBalancesStreamProvider = FutureProvider<List<ProviderAccountBalance>>((ref) async {
  final configs = ref.watch(adminProviderConfigsProvider).value ?? const [];
  return ProviderBalanceService.checkAllBalances(configs);
});

final adminGa4ReportProvider = FutureProvider<Ga4ReportData>((ref) async {
  return Ga4ReportService.fetchReport();
});

final phoneWithdrawalCountriesProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(firestoreServiceProvider).watchPhoneWithdrawalCountries();
});

final authorizedWithdrawalAdminsProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(firestoreServiceProvider).watchAuthorizedWithdrawalAdmins();
});

final adminBroadcastsStreamProvider = StreamProvider<List<BroadcastNotificationModel>>((ref) {
  return ref.watch(firestoreServiceProvider).watchBroadcastNotifications();
});

class AdminController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<void> updatePricing(PricingRule rule) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).updatePricingRule(rule);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateUsdToGhsRate(double rate) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).saveUsdToGhsRate(rate);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateProvider(ProviderConfigModel config) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).updateProviderConfig(config);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updatePhoneWithdrawalCountries(List<String> countries) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).updatePhoneWithdrawalCountries(countries);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateAuthorizedWithdrawalAdmins(List<String> emails) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).saveAuthorizedWithdrawalAdmins(emails);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> reviewVerification(String requestId, bool approve, String notes) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).updateVerificationStatus(
            requestId,
            approve ? VerificationStatus.approved : VerificationStatus.rejected,
            notes,
          );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> resolveFraud(String alertId, String action) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).resolveFraudAlert(alertId, action);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> blockUser(String userId, {String? reason}) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).updateUserAccountStatus(
            userId,
            AccountStatus.banned,
            reason: reason ?? 'Account suspended by administrative compliance team',
          );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> unblockUser(String userId) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).updateUserAccountStatus(
            userId,
            AccountStatus.active,
          );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> toggleUserStatus(UserModel user, {String? reason}) async {
    state = const AsyncValue.loading();
    try {
      final nextStatus = user.isBlocked
          ? AccountStatus.active
          : AccountStatus.banned;
      await ref.read(firestoreServiceProvider).updateUserAccountStatus(
            user.id,
            nextStatus,
            reason: nextStatus == AccountStatus.banned
                ? (reason ?? 'Administrative compliance block')
                : null,
          );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> adjustUserBalance({
    required String userId,
    required double amount,
    required String reason,
  }) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).adjustUserBalance(userId, amount, reason);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> withdrawProfit({
    required double amountUsd,
    required WithdrawalMethodModel method,
    String? adminEmail,
  }) async {
    state = const AsyncValue.loading();
    try {
      final success = await ref.read(firestoreServiceProvider).withdrawAdminProfit(
            amountUsd: amountUsd,
            method: method,
            adminEmail: adminEmail,
          );
      state = const AsyncValue.data(null);
      return success;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<void> updateProviderBudgetThreshold(String providerId, double threshold) async {
    await ProviderBalanceService.saveThresholdForProvider(providerId, threshold);
    ref.invalidate(providerBalancesStreamProvider);
  }

  void refreshBalances() {
    ref.invalidate(providerBalancesStreamProvider);
  }

  Future<int> sendBroadcastNotification({
    required String title,
    required String body,
    required String targetRole,
    String type = 'general',
    String? actionRoute,
  }) async {
    final currentUser = ref.read(currentUserProvider);
    final adminId = currentUser?.id ?? 'admin';
    final adminEmail = currentUser?.email ?? 'admin@simsdey.com';

    state = const AsyncValue.loading();
    try {
      final count = await ref.read(firestoreServiceProvider).sendBroadcastNotification(
            title: title,
            body: body,
            targetRole: targetRole,
            type: type,
            actionRoute: actionRoute,
            senderAdminId: adminId,
            senderAdminEmail: adminEmail,
          );
      state = const AsyncValue.data(null);
      return count;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final adminControllerProvider = NotifierProvider<AdminController, AsyncValue<void>>(AdminController.new);
