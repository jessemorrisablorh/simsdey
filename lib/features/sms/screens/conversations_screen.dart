import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import '../../../core/services/telecom_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../providers/sms_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../numbers/providers/numbers_provider.dart';
import '../../numbers/widgets/talk_text_pack_sheet.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(smsControllerProvider.notifier).syncInboundSms());
      }
    });
    _syncTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) {
        unawaited(ref.read(smsControllerProvider.notifier).syncInboundSms());
      }
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  void _showNewMessageDialog(BuildContext context, WidgetRef ref) {
    final numbers = ref.read(userNumbersStreamProvider).value ?? [];
    final smsNumbers = numbers.where((n) => n.isActive && n.supportsSms).toList();
    if (smsNumbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please rent an active SMS-capable phone number first before sending SMS.')),
      );
      return;
    }

    final toController = TextEditingController();
    final msgController = TextEditingController();
    String selectedFrom = smsNumbers.first.phoneNumber;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              title: const Text('New Message', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('From Number:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    DropdownButton<String>(
                      value: selectedFrom,
                      isExpanded: true,
                      items: smsNumbers
                          .map((n) => DropdownMenuItem(value: n.phoneNumber, child: Text(n.phoneNumber)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDialogState(() => selectedFrom = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: toController,
                      decoration: const InputDecoration(
                        labelText: 'To Number',
                        hintText: '+1234567890',
                        prefixIcon: Icon(Icons.person_add_outlined, size: 20),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: msgController,
                      decoration: const InputDecoration(
                        labelText: 'Message',
                        hintText: 'Type your message...',
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final rawTo = toController.text.trim();
                    final body = msgController.text.trim();
                    if (rawTo.isEmpty || body.isEmpty) return;

                    final to = TelnyxTelecomProvider.normalizePhoneE164(rawTo);
                    Navigator.of(ctx).pop();
                    final userId = ref.read(currentUserProvider)?.id ?? '';
                    final digits = to.replaceAll(RegExp(r'\D'), '');
                    final convId = userId.isNotEmpty
                        ? 'conv_${userId}_$digits'
                        : 'conv-$digits';
                    final sent = await ref.read(smsControllerProvider.notifier).sendSms(
                          conversationId: convId,
                          fromNumber: selectedFrom,
                          toNumber: to,
                          text: body,
                        );
                    if (!context.mounted) return;
                    if (sent) {
                      context.push(
                        '/chat/$convId?contactNumber=${Uri.encodeComponent(to)}&fromNumber=${Uri.encodeComponent(selectedFrom)}',
                      );
                    } else {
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
                                    fromNumber: selectedFrom,
                                  ),
                                )
                              : null,
                        ),
                      );
                    }
                  },
                  child: const Text('Send'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final convsAsync = ref.watch(conversationsStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          TextButton.icon(
            onPressed: () => TalkTextPackSheet.show(context),
            icon: const Icon(Icons.bolt_rounded, size: 18),
            label: const Text('Boost', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showNewMessageDialog(context, ref),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        child: const Icon(Icons.edit),
      ),
      body: SafeArea(
        child: convsAsync.when(
          data: (convs) {
            if (convs.isEmpty) {
              return EmptyStateView(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'No conversations yet',
                message: 'Start sending and receiving SMS globally using your dedicated virtual numbers.',
                actionLabel: 'New Message',
                onAction: () => _showNewMessageDialog(context, ref),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: convs.length,
              separatorBuilder: (_, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final conv = convs[index];
                return FadeInUp(
                  duration: const Duration(milliseconds: 300),
                  child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    onTap: () {
                      context.push(
                        '/chat/${conv.id}?contactNumber=${Uri.encodeComponent(conv.contactNumber)}&fromNumber=${Uri.encodeComponent(conv.userNumber)}&name=${Uri.encodeComponent(conv.contactName)}',
                      );
                    },
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primary.withAlpha(25),
                      child: Text(
                        conv.contactName.isNotEmpty
                            ? conv.contactName[0].toUpperCase()
                            : '#',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            conv.contactName.isNotEmpty ? conv.contactName : conv.contactNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                        ),
                        Text(
                          Formatters.formatTime(conv.lastMessageTimestamp),
                          style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              conv.lastMessageText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                          if (conv.unreadCount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${conv.unreadCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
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
    );
  }
}
