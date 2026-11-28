import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/notification_model.dart';

final userNotificationsProvider = StreamProvider<List<NotificationModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<NotificationModel>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchNotifications(userId);
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifications = ref.watch(userNotificationsProvider).value ?? [];
  return notifications.where((n) => !n.isRead).length;
});

class NotificationController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<void> markAsRead(String notificationId) async {
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) return;

    try {
      await ref
          .read(firestoreServiceProvider)
          .markNotificationAsRead(user.id, notificationId);
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) return;

    state = const AsyncValue.loading();
    try {
      await ref
          .read(firestoreServiceProvider)
          .markAllNotificationsAsRead(user.id);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> delete(String notificationId) async {
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) return;

    try {
      await ref
          .read(firestoreServiceProvider)
          .deleteNotification(user.id, notificationId);
    } catch (_) {}
  }
}

final notificationControllerProvider =
    NotifierProvider<NotificationController, AsyncValue<void>>(
  NotificationController.new,
);

