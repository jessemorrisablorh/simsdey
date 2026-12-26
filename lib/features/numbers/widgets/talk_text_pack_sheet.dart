import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/currency_provider.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/email_verification_dialog.dart';
import '../../auth/providers/auth_provider.dart';
import '../../calls/providers/call_provider.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../models/phone_number_model.dart';
import '../providers/numbers_provider.dart';

class TalkTextPackSheet extends ConsumerStatefulWidget {
  final String? fromNumber;

  const TalkTextPackSheet({super.key, this.fromNumber});

  static Future<void> show(BuildContext context, {String? fromNumber}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => TalkTextPackSheet(fromNumber: fromNumber),
    );
  }

  @override
  ConsumerState<TalkTextPackSheet> createState() => _TalkTextPackSheetState();
}

class _TalkTextPackSheetState extends ConsumerState<TalkTextPackSheet> {
  TalkTextPack _selected = TalkTextPack.starterBoost;
  bool _isBusy = false;

  Future<void> _buyPack() async {
    if (_isBusy) return;
    final user = ref.read(currentUserProvider);
    if (user == null || user.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in first.')),
      );
      return;
    }
    if (!user.isEmailVerified) {
      EmailVerificationRequiredDialog.show(context, user.email);
      return;
    }

    setState(() => _isBusy = true);
    try {
      final walletBal = ref.read(walletStreamProvider).value?.balance ?? 0.0;
      final currency = ref.read(activeCurrencyProvider);

      if (walletBal >= _selected.priceUsd) {
        final ok = await ref.read(numbersControllerProvider.notifier).purchaseTalkTextPack(
              pack: _selected,
              paymentMethod: 'wallet',
            );
        if (!mounted) return;
        setState(() => _isBusy = false);
        if (ok) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.success,
              content: Text(
                '${_selected.name} activated (+${_selected.voiceMinutes} mins, +${_selected.smsCount} SMS)!',
              ),
            ),
          );
        } else {
          final err = ref.read(numbersControllerProvider).error?.toString() ?? 'Could not activate pack.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(backgroundColor: AppColors.error, content: Text(err)),
          );
        }
        return;
      }

      final amountGhs = PaystackService.convertUsdToGhs(_selected.priceUsd);
      final initResult = await PaystackService.initializeTransaction(
        email: user.email,
        amountUsd: _selected.priceUsd,
        amountGhs: amountGhs,
        planName: _selected.name,
        countryCode: user.country,
        metadata: {
          'order_type': 'talk_pack',
          'pack_id': _selected.id,
        },
      );
      if (!mounted) return;
      setState(() => _isBusy = false);

      if (initResult.success && initResult.authorizationUrl != null) {
        Navigator.of(context).pop();
        context.push('/wallet/paystack-checkout', extra: {
          'initResult': initResult,
          'usdAmount': _selected.priceUsd,
          'localAmount': currency.fromUsd(_selected.priceUsd),
          'currency': currency,
          'orderType': 'talk_pack',
          'orderMetadata': {
            'pack': _selected,
          },
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(initResult.errorMessage ?? 'Payment initialization failed.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isBusy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppColors.error, content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(activeCurrencyProvider);
    final walletBal = ref.watch(walletStreamProvider).value?.balance ?? 0.0;
    final cap = ref.read(activeCallProvider.notifier).computeTalkCapacity(fromNumber: widget.fromNumber);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasWallet = walletBal >= _selected.priceUsd;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt_rounded, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Talk & Text Boost Packs',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Current capacity: ${cap.totalVoiceMinutes} call mins • ${cap.totalSmsCount} SMS (Starter + Packs + Wallet)',
              style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
            ),
            const SizedBox(height: 14),
            ...TalkTextPack.catalog.map((pack) {
              final selected = pack.id == _selected.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  onTap: () => setState(() => _selected = pack),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primary.withAlpha(isDark ? 35 : 22)
                          : (isDark ? AppColors.darkCard : AppColors.lightSurface),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? AppColors.primary
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                        width: selected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pack.name,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '+${pack.voiceMinutes} Call Mins • +${pack.smsCount} Outbound SMS',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                pack.subtitle,
                                style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          currency.format(pack.priceUsd, isUsd: true),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            CustomButton(
              label: hasWallet
                  ? 'Buy with Wallet (${currency.format(_selected.priceUsd, isUsd: true)})'
                  : 'Pay with Paystack (${currency.format(_selected.priceUsd, isUsd: true)})',
              isLoading: _isBusy,
              onPressed: _buyPack,
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                context.push('/wallet/add-funds');
              },
              child: const Text('Or Deposit Funds to Wallet'),
            ),
          ],
        ),
      ),
    );
  }
}
