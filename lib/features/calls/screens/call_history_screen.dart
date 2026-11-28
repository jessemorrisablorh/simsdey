import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../models/call_model.dart';
import '../providers/call_provider.dart';

class CallHistoryScreen extends ConsumerWidget {
  const CallHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callsAsync = ref.watch(callRecordsStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Call History'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Open Dialer',
            icon: const Icon(Icons.dialpad_rounded, color: AppColors.primary),
            onPressed: () => context.push('/dialpad'),
          ),
        ],
      ),
      body: SafeArea(
        child: callsAsync.when(
          data: (calls) {
            if (calls.isEmpty) {
              return EmptyStateView(
                icon: Icons.phone_missed_rounded,
                title: 'No call records yet',
                message: 'Your incoming, outgoing, and missed call history will appear here.',
                actionLabel: 'Open Dialer',
                onAction: () => context.push('/dialpad'),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: calls.length,
              separatorBuilder: (_, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final call = calls[index];
                return _buildCallTile(context, call, isDark);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
        ),
      ),
    );
  }

  Widget _buildCallTile(BuildContext context, CallRecord call, bool isDark) {
    final isMissed = call.isMissed;
    final isOutgoing = call.isOutgoing;

    IconData directionIcon;
    Color directionColor;

    if (isMissed) {
      directionIcon = Icons.call_missed_rounded;
      directionColor = AppColors.error;
    } else if (isOutgoing) {
      directionIcon = Icons.call_made_rounded;
      directionColor = AppColors.primary;
    } else {
      directionIcon = Icons.call_received_rounded;
      directionColor = AppColors.secondary;
    }

    final targetNumber = isOutgoing ? call.toNumber : call.fromNumber;
    final title = call.contactName.isNotEmpty ? call.contactName : targetNumber;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: directionColor.withAlpha(25),
            shape: BoxShape.circle,
          ),
          child: Icon(directionIcon, color: directionColor, size: 20),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: isMissed ? AppColors.error : null,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              targetNumber,
              style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Flexible(
                  child: Text(
                    Formatters.formatDateTime(call.startedAt),
                    style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isMissed && call.durationSeconds > 0) ...[
                  const Text(' • ', style: TextStyle(color: AppColors.lightTextSecondary)),
                  Text(
                    Formatters.formatDuration(call.durationSeconds),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (call.totalCost > 0)
              Text(
                Formatters.formatCurrency(call.totalCost),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.primary),
              ),
            IconButton(
              icon: const Icon(Icons.call, size: 20, color: AppColors.primary),
              onPressed: () {
                context.push(
                  '/dialpad?toNumber=${Uri.encodeComponent(targetNumber)}&name=${Uri.encodeComponent(call.contactName)}',
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
