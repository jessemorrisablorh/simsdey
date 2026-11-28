import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/workspace_model.dart';
import '../services/workspace_service.dart';

final workspaceServiceProvider = Provider<WorkspaceService>((ref) {
  return WorkspaceService();
});

final workspaceDataProvider = FutureProvider<WorkspaceModel?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final service = ref.watch(workspaceServiceProvider);
  return service.getWorkspace(user.id);
});

class WorkspaceController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<bool> createWorkspace(String name) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;

    state = const AsyncValue.loading();
    try {
      await ref.read(workspaceServiceProvider).createWorkspace(
            userId: user.id,
            name: name,
            email: user.email,
            ownerName: user.fullName,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(workspaceDataProvider);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> inviteMember({
    required String workspaceId,
    required String email,
    required String name,
    WorkspaceRole role = WorkspaceRole.agent,
    double monthlyLimitUsd = 100.0,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;

    state = const AsyncValue.loading();
    try {
      await ref.read(workspaceServiceProvider).inviteMember(
            workspaceId: workspaceId,
            inviterUserId: user.id,
            email: email,
            name: name,
            role: role,
            monthlyLimitUsd: monthlyLimitUsd,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(workspaceDataProvider);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> removeMember({
    required String workspaceId,
    required String memberEmail,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;

    state = const AsyncValue.loading();
    try {
      await ref.read(workspaceServiceProvider).removeMember(
            workspaceId: workspaceId,
            operatorUserId: user.id,
            memberEmail: memberEmail,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(workspaceDataProvider);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> assignNumber({
    required String workspaceId,
    required String memberEmail,
    required String phoneNumber,
    String? countryCode,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return false;

    state = const AsyncValue.loading();
    try {
      await ref.read(workspaceServiceProvider).assignNumber(
            workspaceId: workspaceId,
            operatorUserId: user.id,
            memberEmail: memberEmail,
            phoneNumber: phoneNumber,
            countryCode: countryCode,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(workspaceDataProvider);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> depositSharedBalance({
    required String workspaceId,
    required double amount,
  }) async {
    state = const AsyncValue.loading();
    try {
      await ref.read(workspaceServiceProvider).depositSharedBalance(
            workspaceId: workspaceId,
            amount: amount,
          );
      state = const AsyncValue.data(null);
      ref.invalidate(workspaceDataProvider);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final workspaceControllerProvider =
    NotifierProvider<WorkspaceController, AsyncValue<void>>(WorkspaceController.new);
