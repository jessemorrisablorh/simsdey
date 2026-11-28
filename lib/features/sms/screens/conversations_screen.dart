import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../providers/sms_provider.dart';
import '../../numbers/providers/numbers_provider.dart';

class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({super.key});

  void _showNewMessageDialog(BuildContext context, WidgetRef ref) {
    final numbers = ref.read(userNumbersStreamProvider).value ?? [];
    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please rent a phone number first before sending SMS.')),
      );
      return;
    }

    final toController = TextEditingController();
    final msgController = TextEditingController();
    String selectedFrom = numbers.first.phoneNumber;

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
                      items: numbers
                          .where((n) => n.supportsSms)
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
                    final to = toController.text.trim();
                    final body = msgController.text.trim();
                    if (to.isEmpty || body.isEmpty) return;

                    Navigator.of(ctx).pop();
                    final convId = 'conv-${to.replaceAll(RegExp(r'\D'), '')}';
                    await ref.read(smsControllerProvider.notifier).sendSms(
                          conversationId: convId,
                          fromNumber: selectedFrom,
                          toNumber: to,
                          text: body,
                        );
                    if (context.mounted) {
                      context.push('/chat/$convId?contactNumber=$to&fromNumber=$selectedFrom');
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
  Widget build(BuildContext context, WidgetRef ref) {
    final convsAsync = ref.watch(conversationsStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Messages'),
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
