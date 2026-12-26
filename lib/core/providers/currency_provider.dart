import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/currency_model.dart';
import '../services/currency_service.dart';
import '../services/app_providers.dart';
import '../../features/auth/providers/auth_provider.dart';

class CurrencyNotifier extends Notifier<CurrencyModel> {
  @override
  CurrencyModel build() {
    ref.watch(usdToGhsRateProvider);
    final user = ref.watch(currentUserProvider);
    if (user != null && user.currency.isNotEmpty) {
      return CurrencyService.getCurrency(user.currency);
    }
    return CurrencyService.usd;
  }

  Future<void> setCurrency(String currencyCode) async {
    final newCurrency = CurrencyService.getCurrency(currencyCode);
    state = newCurrency;
    await ref.read(authServiceProvider).updateCurrency(newCurrency.code);
  }
}

final activeCurrencyProvider =
    NotifierProvider<CurrencyNotifier, CurrencyModel>(CurrencyNotifier.new);
