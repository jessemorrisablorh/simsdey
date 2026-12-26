import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/telecom_service.dart';
import '../../../core/services/telnyx_voip_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/country_flag_avatar.dart';
import '../../../shared/widgets/empty_state_view.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/phone_number_model.dart';
import '../providers/numbers_provider.dart';
import '../widgets/talk_text_pack_sheet.dart';

class MyNumbersScreen extends ConsumerWidget {
  const MyNumbersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numbersAsync = ref.watch(userNumbersStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasPurchasedNumber = numbersAsync.value?.isNotEmpty ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Numbers'),
        leading: Navigator.of(context).canPop()
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              )
            : null,
        actions: [
          TextButton.icon(
            onPressed: () => TalkTextPackSheet.show(context),
            icon: const Icon(Icons.bolt_rounded, size: 18),
            label: const Text('Boost', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          TextButton.icon(
            onPressed: () => context.push('/number-store'),
            icon: const Icon(Icons.add_call, size: 18),
            label: const Text('Rent Line', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: hasPurchasedNumber
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/number-store'),
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              icon: const Icon(Icons.add_call),
              label: const Text(
                'Rent Number',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      body: SafeArea(
        child: numbersAsync.when(
          data: (numbers) {
            if (numbers.isEmpty) {
              return EmptyStateView(
                icon: Icons.phone_disabled_rounded,
                title: 'No virtual numbers rented yet',
                message:
                    'Rent a private second phone number for SMS verification, business calls, and messaging.',
                actionLabel: 'Rent a Number',
                onAction: () => context.push('/number-store'),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: numbers.length,
              separatorBuilder: (_, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final num = numbers[index];
                return _buildNumberCard(context, ref, num, isDark);
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error loading numbers: $e')),
        ),
      ),
    );
  }

  Widget _buildNumberCard(
    BuildContext context,
    WidgetRef ref,
    RentedNumber number,
    bool isDark,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CountryFlagAvatar(countryCode: number.countryCode, size: 42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        number.phoneNumber,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${number.countryName} • ${number.numberType.displayName}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                StatusBadge.fromStatus(number.status.displayName),
              ],
            ),
            const SizedBox(height: 14),

            // Capabilities Checklist
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                StatusBadge(
                  label: number.supportsSms ? 'SMS Supported' : 'No SMS',
                  color: number.supportsSms
                      ? AppColors.success
                      : AppColors.error,
                  showDot: false,
                ),
                StatusBadge(
                  label: number.supportsVoice
                      ? (number.usesCallForwarding
                          ? 'Forwarding: ${number.forwardingNumber}'
                          : 'Voice Ready (In-App)')
                      : 'No Voice',
                  color: number.supportsVoice ? AppColors.success : AppColors.error,
                  showDot: false,
                ),
                StatusBadge(
                  label:
                      '${ref.watch(activeCurrencyProvider).format(number.renewalPrice, isUsd: true)} / ${number.billingPeriod.displayName}',
                  color: AppColors.info,
                  showDot: false,
                ),
                if (number.includedVoiceMinutes > 0 || number.includedSmsCount > 0)
                  StatusBadge(
                    label: '${number.remainingVoiceMinutes}m Call • ${number.remainingSmsCount} SMS Free',
                    color: AppColors.primary,
                    showDot: false,
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Expiry info & Auto-renewal toggle
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 14,
                        color: AppColors.lightTextSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Expires ${Formatters.formatDate(number.expiresAt)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    const Text(
                      'Auto-Renew',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Switch(
                      value: number.autoRenew,
                      activeTrackColor: AppColors.primary,
                      onChanged: (val) {
                        ref
                            .read(numbersControllerProvider.notifier)
                            .toggleAutoRenew(number.id, val);
                      },
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 20),

            // Communication Shortcuts
            Row(
              children: [
                if (number.supportsSms)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => context.go('/sms'),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Messages', overflow: TextOverflow.ellipsis),
                    ),
                  ),
                if (number.supportsSms && number.supportsVoice)
                  const SizedBox(width: 10),
                if (number.supportsVoice)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        context.push(
                          '/dialpad?fromNumber=${Uri.encodeComponent(number.phoneNumber)}',
                        );
                      },
                      icon: const Icon(Icons.call_rounded, size: 18),
                      label: const Text('Call', overflow: TextOverflow.ellipsis),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: () => _showRoutingSheet(context, ref, number),
                    icon: const Icon(Icons.alt_route_rounded, size: 16),
                    label: const Text('Call Routing', overflow: TextOverflow.ellipsis),
                  ),
                ),
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    onPressed: () => _confirmRelease(context, ref, number),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: const Text('Release Line', overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRoutingSheet(
    BuildContext context,
    WidgetRef ref,
    RentedNumber number,
  ) async {
    final fwdController = TextEditingController(text: number.forwardingNumber ?? '');
    bool useInAppVoip = !number.usesCallForwarding;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Inbound Call Routing (${number.phoneNumber})',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    RadioGroup<bool>(
                      groupValue: useInAppVoip,
                      onChanged: (v) {
                        if (v != null) setSheetState(() => useInAppVoip = v);
                      },
                      child: const Column(
                        children: [
                          RadioListTile<bool>(
                            value: true,
                            title: Text('Answer Inside Simsdey App (VoIP)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            subtitle: Text('Rings directly inside this app over Wi-Fi or mobile data.', style: TextStyle(fontSize: 12)),
                          ),
                          RadioListTile<bool>(
                            value: false,
                            title: Text('Forward to Phone Number', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            subtitle: Text('Forwards incoming calls directly to another phone number (US/CA supported).', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                    if (!useInAppVoip) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: fwdController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Forwarding Number (E.164)',
                          hintText: '+14155551234',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () async {
                        final rawFwd = fwdController.text.trim();
                        final cleanFwd = (!useInAppVoip && rawFwd.isNotEmpty)
                            ? TelnyxTelecomProvider.normalizePhoneE164(rawFwd)
                            : '';
                        if (!useInAppVoip && cleanFwd.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter a valid forwarding number.')),
                          );
                          return;
                        }
                        final user = ref.read(currentUserProvider);
                        final sipUser = useInAppVoip
                            ? (TelnyxVoipService.instance.sipUsername ??
                                number.sipUsername ??
                                user?.id ??
                                '')
                            : '';
                        await ref.read(numbersControllerProvider.notifier).updateNumberRouting(
                              numberId: number.id,
                              sipUsername: useInAppVoip ? sipUser : '',
                              forwardingNumber: cleanFwd,
                            );
                        if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.success,
                              content: Text(
                                useInAppVoip
                                    ? 'Inbound calls will ring inside the Simsdey App.'
                                    : 'Inbound calls forwarded to $cleanFwd.',
                              ),
                            ),
                          );
                        }
                      },
                      child: const Text('Save Routing'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    fwdController.dispose();
  }

  Future<void> _confirmRelease(
    BuildContext context,
    WidgetRef ref,
    RentedNumber number,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Release Virtual Number?'),
        content: SingleChildScrollView(
          child: Text(
            'Release ${number.phoneNumber}? Auto-renewal will stop and this line will be deactivated immediately.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Release'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await ref.read(numbersControllerProvider.notifier).releaseNumber(number);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ok ? AppColors.success : AppColors.error,
          content: Text(
            ok
                ? '${number.phoneNumber} has been released.'
                : 'Unable to release ${number.phoneNumber}. Please try again.',
          ),
        ),
      );
    }
  }
}
