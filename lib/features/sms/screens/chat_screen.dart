import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/services/app_providers.dart';
import '../models/message_model.dart';
import '../providers/sms_provider.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String conversationId;
  final String contactNumber;
  final String fromNumber;
  final String contactName;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.contactNumber,
    required this.fromNumber,
    this.contactName = '',
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();
    await ref.read(smsControllerProvider.notifier).sendSms(
          conversationId: widget.conversationId,
          fromNumber: widget.fromNumber,
          toNumber: widget.contactNumber,
          text: text,
        );

    // Scroll to bottom after message sent
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 80,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestore = ref.watch(firestoreServiceProvider);
    // Listen to real-time conversation stream to trigger rebuild on new inbound messages
    ref.watch(conversationsStreamProvider);
    final messages = firestore.getMessagesForConversation(widget.conversationId);

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final displayName = widget.contactName.isNotEmpty
        ? widget.contactName
        : widget.contactNumber;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              displayName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'via ${widget.fromNumber}',
              style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Call Contact',
            icon: const Icon(Icons.phone_outlined, color: AppColors.primary),
            onPressed: () {
              context.push(
                '/dialpad?toNumber=${Uri.encodeComponent(widget.contactNumber)}&fromNumber=${Uri.encodeComponent(widget.fromNumber)}&name=${Uri.encodeComponent(displayName)}',
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Cost Notice Banner
            FadeInDown(
              duration: const Duration(milliseconds: 300),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                color: AppColors.primary.withAlpha(20),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 12, color: AppColors.primaryDark),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Standard SMS rate: \$0.02 / message. Real-time telecom delivery.',
                        style: TextStyle(fontSize: 11, color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Message Stream List
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Text(
                        'Say hello to $displayName!',
                        style: const TextStyle(color: AppColors.lightTextSecondary),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        return _buildMessageBubble(msg, isDark);
                      },
                    ),
            ),

            // Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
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
                      controller: _textController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Type an SMS message...',
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sendMessage,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(SmsMessage msg, bool isDark) {
    final isOutbound = msg.isOutbound;
    final bg = isOutbound
        ? AppColors.primary
        : (isDark ? AppColors.darkCard : AppColors.lightBorder.withAlpha(120));
    final fg = isOutbound ? AppColors.onPrimary : (isDark ? Colors.white : Colors.black87);

    return FadeInUp(
      duration: const Duration(milliseconds: 200),
      child: Align(
        alignment: isOutbound ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isOutbound ? 16 : 4),
              bottomRight: Radius.circular(isOutbound ? 4 : 16),
            ),
          ),
          child: Column(
            crossAxisAlignment: isOutbound ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                msg.text,
                style: GoogleFonts.poppins(color: fg, fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.formatTime(msg.timestamp),
                  style: TextStyle(
                    fontSize: 10,
                    color: isOutbound ? Colors.white70 : AppColors.lightTextSecondary,
                  ),
                ),
                if (isOutbound) ...[
                  const SizedBox(width: 4),
                  Icon(
                    msg.status == MessageStatus.delivered
                        ? Icons.done_all_rounded
                        : Icons.done_rounded,
                    size: 13,
                    color: Colors.white70,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
}
