import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/withdrawal_method_model.dart';

const String _legacyStorageKey = 'simsdey_saved_withdrawal_methods_v1';
String _userStorageKey(String userId) => 'simsdey_saved_withdrawal_methods_user_$userId';

class WithdrawalMethodsNotifier extends Notifier<List<WithdrawalMethodModel>> {
  StreamSubscription<List<WithdrawalMethodModel>>? _sub;

  @override
  List<WithdrawalMethodModel> build() {
    ref.onDispose(() {
      _sub?.cancel();
    });

    // Wipe legacy global storage that leaked between accounts
    _purgeLegacyStorage();

    final user = ref.watch(currentUserProvider);
    final userId = user?.id;

    if (userId == null || userId.isEmpty) {
      _sub?.cancel();
      _sub = null;
      return const [];
    }

    // Subscribe to Cloud Firestore real-time stream for this specific user
    final firestore = ref.watch(firestoreServiceProvider);
    _sub?.cancel();
    _sub = firestore.watchWithdrawalMethods(userId).listen((methods) {
      state = methods;
      _cacheLocally(methods, userId);
    }, onError: (err) {
      debugPrint('[WithdrawalMethods] Firestore stream error: $err');
      _loadFromLocalCache(userId);
    });

    // Asynchronously try local cache while waiting for initial Firestore emission
    _loadFromLocalCache(userId);

    return const [];
  }

  static Future<void> _purgeLegacyStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyStorageKey);
    } catch (_) {}
  }

  Future<void> _loadFromLocalCache(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_userStorageKey(userId));
      if (raw != null && raw.isNotEmpty) {
        final List decoded = jsonDecode(raw) as List;
        final list = decoded
            .map((item) => WithdrawalMethodModel.fromMap(item as Map<String, dynamic>))
            .toList();
        if (state.isEmpty && list.isNotEmpty) {
          state = list;
        }
      }
    } catch (e) {
      debugPrint('[WithdrawalMethods] Error loading from local cache: $e');
    }
  }

  Future<void> _cacheLocally(List<WithdrawalMethodModel> list, String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(list.map((e) => e.toMap()).toList());
      await prefs.setString(_userStorageKey(userId), raw);
      await prefs.remove(_legacyStorageKey);
    } catch (e) {
      debugPrint('[WithdrawalMethods] Error caching locally: $e');
    }
  }

  Future<void> addMethod(WithdrawalMethodModel newMethod) async {
    final user = ref.read(currentUserProvider);
    final userId = (user?.id != null && user!.id.isNotEmpty)
        ? user.id
        : (newMethod.userId.isNotEmpty ? newMethod.userId : '');

    final isFirst = state.isEmpty;
    final methodToSave = newMethod.copyWith(
      userId: userId,
      isDefault: isFirst || newMethod.isDefault,
    );

    // 1. Optimistic UI update
    List<WithdrawalMethodModel> updated;
    if (methodToSave.isDefault) {
      updated = state.map((m) => m.copyWith(isDefault: false)).toList();
      updated.insert(0, methodToSave);
    } else {
      updated = [methodToSave, ...state];
    }
    state = updated;
    await _cacheLocally(updated, userId);

    // 2. Persist to Cloud Firestore globally
    final firestore = ref.read(firestoreServiceProvider);
    await firestore.saveWithdrawalMethod(methodToSave);
    if (methodToSave.isDefault) {
      await firestore.setDefaultWithdrawalMethod(userId, methodToSave.id);
    }
  }

  Future<void> removeMethod(String id) async {
    final user = ref.read(currentUserProvider);
    final userId = (user?.id != null && user!.id.isNotEmpty)
        ? user.id
        : '';

    final remaining = state.where((m) => m.id != id).toList();
    if (remaining.isNotEmpty && !remaining.any((m) => m.isDefault)) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }
    state = remaining;
    await _cacheLocally(remaining, userId);

    final firestore = ref.read(firestoreServiceProvider);
    await firestore.deleteWithdrawalMethod(userId, id);
    if (remaining.isNotEmpty && remaining[0].isDefault) {
      await firestore.setDefaultWithdrawalMethod(userId, remaining[0].id);
    }
  }

  Future<void> setDefault(String id) async {
    final user = ref.read(currentUserProvider);
    final userId = (user?.id != null && user!.id.isNotEmpty)
        ? user.id
        : '';

    final updated = state.map((m) {
      return m.copyWith(isDefault: m.id == id);
    }).toList();
    state = updated;
    await _cacheLocally(updated, userId);

    final firestore = ref.read(firestoreServiceProvider);
    await firestore.setDefaultWithdrawalMethod(userId, id);
  }
}

final withdrawalMethodsProvider =
    NotifierProvider<WithdrawalMethodsNotifier, List<WithdrawalMethodModel>>(
  WithdrawalMethodsNotifier.new,
);

final defaultWithdrawalMethodProvider = Provider<WithdrawalMethodModel?>((ref) {
  final methods = ref.watch(withdrawalMethodsProvider);
  if (methods.isEmpty) return null;
  return methods.firstWhere(
    (m) => m.isDefault,
    orElse: () => methods.first,
  );
});
