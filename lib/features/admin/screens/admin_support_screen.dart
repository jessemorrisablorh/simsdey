import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/sound_service.dart';
import '../../support/models/support_message_model.dart';
import '../../support/providers/support_provider.dart';

class AdminSupportScreen extends ConsumerStatefulWidget {
  const AdminSupportScreen({super.key});

  @override
  ConsumerState<AdminSupportScreen> createState() => _AdminSupportScreenState();
}

class _AdminSupportScreenState extends ConsumerState<AdminSupportScreen> {
  String? _selectedUserId;
  String? _selectedUserName;
  final _replyController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isSending = false;

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _handleSendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _selectedUserId == null || _isSending) return;

    _replyController.clear();
    setState(() => _isSending = true);

    try {
      await ref
          .read(supportControllerProvider.notifier)
          .sendAdminReply(_selectedUserId!, text);
      Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatsAsync = ref.watch(adminSupportChatsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isWide = MediaQuery.of(context).size.width >= 800;

    return chatsAsync.when(
      data: (sessions) {
        if (sessions.isEmpty) {
          return const Center(
            child: Text('No active customer support tickets.'),
          );
        }

        if (isWide) {
          // Master-detail view for wider screens
          return Row(
            children: [
              SizedBox(
                width: 320,
                child: _buildSessionList(sessions, isDark),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: _selectedUserId == null
                    ? const Center(
                        child: Text('Select a customer conversation to respond.'),
                      )
                    : _buildChatThread(isDark),
              ),
            ],
          );
        }

        // Mobile list or thread view
        if (_selectedUserId != null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _selectedUserId = null),
              ),
              title: Text(
                _selectedUserName ?? 'Customer Chat',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            body: _buildChatThread(isDark),
          );
        }

        return _buildSessionList(sessions, isDark);
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error loading support tickets: $e')),
    );
  }

  Widget _buildSessionList(List<SupportChatSession> sessions, bool isDark) {
    return ListView.separated(
      itemCount: sessions.length,
      separatorBuilder: (_, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final session = sessions[index];
        final isSelected = session.userId == _selectedUserId;
        final timeStr = DateFormat('MMM d, h:mm a').format(session.lastMessageAt);

        return ListTile(
          selected: isSelected,
          selectedTileColor: AppColors.primary.withAlpha(20),
          leading: CircleAvatar(
            backgroundColor: AppColors.primary.withAlpha(30),
            child: Text(
              session.userName.isNotEmpty ? session.userName[0].toUpperCase() : 'U',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          title: Text(
            session.userName,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            session.lastMessage,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                timeStr,
                style: const TextStyle(fontSize: 10, color: AppColors.lightTextTertiary),
              ),
              if (session.unreadCount > 0) ...[
                const SizedBox(height: 4),
                Badge.count(
                  count: session.unreadCount,
                  backgroundColor: AppColors.primary,
                ),
              ],
            ],
          ),
          onTap: () {
            SoundService.stopRinger();
            setState(() {
              _selectedUserId = session.userId;
              _selectedUserName = session.userName;
            });
          },
        );
      },
    );
  }

  Widget _buildChatThread(bool isDark) {
    final messagesAsync =
        ref.watch(adminUserSupportMessagesProvider(_selectedUserId!));

    return Column(
      children: [
        Expanded(
          child: messagesAsync.when(
            data: (messages) {
              if (messages.isEmpty) {
                return const Center(child: Text('No messages in this chat.'));
              }

              return ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final msg = messages[index];
                  final isAgent = msg.isFromAdmin;

                  return Align(
                    alignment:
                        isAgent ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.70,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isAgent
                            ? AppColors.primary
                            : (isDark
                                ? AppColors.darkCard
                                : AppColors.lightSurface),
                        borderRadius: BorderRadius.circular(16),
                        border: isAgent
                            ? null
                            : Border.all(
                                color: isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorder,
                              ),
                      ),
                      child: Column(
                        crossAxisAlignment: isAgent
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.senderName,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isAgent
                                  ? AppColors.onPrimary
                                  : AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            msg.text,
                            style: TextStyle(
                              fontSize: 13,
                              color: isAgent
                                  ? AppColors.onPrimary
                                  : (isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
        ),
        // Admin Reply Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightSurface,
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replyController,
                  decoration: const InputDecoration(
                    hintText: 'Type reply as Support Agent...',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onSubmitted: (_) => _handleSendReply(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _handleSendReply,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                ),
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

