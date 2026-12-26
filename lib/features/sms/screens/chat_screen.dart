import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/telecom_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../calls/providers/call_provider.dart';
import '../../numbers/providers/numbers_provider.dart';
import '../../numbers/widgets/talk_text_pack_sheet.dart';
import '../../wallet/providers/wallet_provider.dart';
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
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(firestoreServiceProvider).markConversationRead(widget.conversationId);
        unawaited(ref.read(smsControllerProvider.notifier).syncInboundSms());
      }
    });
    _syncTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) {
        unawaited(ref.read(smsControllerProvider.notifier).syncInboundSms());
      }
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final activeSmsNumbers =
        ref.watch(userNumbersStreamProvider).value?.where((n) => n.isActive && n.supportsSms).toList() ?? [];
    final effectiveFromNumber = widget.fromNumber.trim().isNotEmpty
        ? widget.fromNumber.trim()
        : (activeSmsNumbers.isNotEmpty ? activeSmsNumbers.first.phoneNumber : '');
    if (effectiveFromNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.error,
          content: Text('No active virtual number selected for this conversation.'),
        ),
      );
      return;
    }

    _textController.clear();
    final sent = await ref.read(smsControllerProvider.notifier).sendSms(
          conversationId: widget.conversationId,
          fromNumber: effectiveFromNumber,
          toNumber: widget.contactNumber,
          text: text,
        );

    if (!sent && mounted) {
      _textController.text = text;
      final err = ref.read(smsControllerProvider).error?.toString().replaceAll('Exception: ', '') ??
          'Unable to send SMS right now.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(err),
          action: (err.toLowerCase().contains('no sms credits') ||
                  err.toLowerCase().contains('talk & text'))
              ? SnackBarAction(
                  label: 'BOOST',
                  textColor: Colors.white,
                  onPressed: () => TalkTextPackSheet.show(
                    context,
                    fromNumber: effectiveFromNumber,
                  ),
                )
              : null,
        ),
      );
      return;
    }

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
    final messages =
        ref.watch(conversationMessagesProvider(widget.conversationId)).value ??
            ref.watch(firestoreServiceProvider).getMessagesForConversation(widget.conversationId);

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
            tooltip: 'Call $displayName',
            icon: const Icon(Icons.call_rounded, color: AppColors.primary),
            onPressed: () {
              context.push(
                '/dialpad?toNumber=${Uri.encodeComponent(widget.contactNumber)}&fromNumber=${Uri.encodeComponent(widget.fromNumber)}&name=${Uri.encodeComponent(widget.contactName)}',
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Cost & SMS Credits Notice Banner
            Builder(
              builder: (context) {
                ref.watch(walletStreamProvider);
                ref.watch(currentUserProvider);
                final cap = ref
                    .read(activeCallProvider.notifier)
                    .computeTalkCapacity(fromNumber: widget.fromNumber);
                final smsQuote = OutboundDestinationPricing.quote(widget.contactNumber);
                final bannerText = !smsQuote.allowed
                    ? 'Restricted destination • Outbound SMS disabled'
                    : (smsQuote.supportsCredits
                        ? 'SMS Credits: ${cap.totalSmsCount} (${smsQuote.label}) • \$0.02/SMS PAYG • Tap to Boost'
                        : 'Intl SMS (${smsQuote.label}): \$${smsQuote.smsRateUsd.toStringAsFixed(2)}/SMS Wallet PAYG • Tap to Boost');
                return FadeInDown(
                  duration: const Duration(milliseconds: 300),
                  child: InkWell(
                    onTap: () => TalkTextPackSheet.show(
                      context,
                      fromNumber: widget.fromNumber,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      color: AppColors.primary.withAlpha(20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.bolt_rounded, size: 14, color: AppColors.primaryDark),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              bannerText,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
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
