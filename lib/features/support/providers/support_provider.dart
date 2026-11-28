import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/services/app_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/support_message_model.dart';

final userSupportMessagesProvider = StreamProvider<List<SupportMessage>>((ref) {
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? '';
  if (userId.isEmpty) {
    return Stream.value(<SupportMessage>[]);
  }
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchSupportMessages(userId);
});

final adminSupportChatsProvider = StreamProvider<List<SupportChatSession>>((ref) {
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchAllSupportChats();
});

final adminUserSupportMessagesProvider =
    StreamProvider.family<List<SupportMessage>, String>((ref, userId) {
  final firestore = ref.watch(firestoreServiceProvider);
  return firestore.watchSupportMessages(userId);
});

class SupportController extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  Future<void> sendUserMessage(String text) async {
    if (text.trim().isEmpty) return;
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) {
      state = AsyncValue.error('User not authenticated.', StackTrace.current);
      return;
    }
    final userId = user.id;
    final userName = user.fullName.isNotEmpty ? user.fullName : 'Valued Customer';

    final message = SupportMessage(
      id: 'sup-msg-${const Uuid().v4()}',
      userId: userId,
      senderId: userId,
      senderName: userName,
      senderRole: 'user',
      text: text.trim(),
      timestamp: DateTime.now(),
      isRead: false,
    );

    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).sendSupportMessage(message);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> sendAdminReply(String userId, String text) async {
    if (text.trim().isEmpty) return;
    final currentUser = ref.read(currentUserProvider);
    final adminName = currentUser?.fullName ?? 'Support Admin';

    final message = SupportMessage(
      id: 'sup-msg-${const Uuid().v4()}',
      userId: userId,
      senderId: currentUser?.id ?? 'admin-001',
      senderName: adminName,
      senderRole: 'admin',
      text: text.trim(),
      timestamp: DateTime.now(),
      isRead: false,
    );

    state = const AsyncValue.loading();
    try {
      await ref.read(firestoreServiceProvider).sendSupportMessage(message);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final supportControllerProvider =
    NotifierProvider<SupportController, AsyncValue<void>>(SupportController.new);

