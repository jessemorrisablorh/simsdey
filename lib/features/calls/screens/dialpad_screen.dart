import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:telnyx_webrtc/model/connection_status.dart';
import '../../../core/services/telecom_service.dart';
import '../../../core/services/telnyx_voip_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../../numbers/providers/numbers_provider.dart';
import '../../numbers/widgets/talk_text_pack_sheet.dart';
import '../../wallet/providers/wallet_provider.dart';
import '../providers/call_provider.dart';

class DialpadScreen extends ConsumerStatefulWidget {
  final String? initialToNumber;
  final String? initialFromNumber;
  final String? initialContactName;

  const DialpadScreen({
    super.key,
    this.initialToNumber,
    this.initialFromNumber,
    this.initialContactName,
  });

  @override
  ConsumerState<DialpadScreen> createState() => _DialpadScreenState();
}

class _DialpadScreenState extends ConsumerState<DialpadScreen> {
  late TextEditingController _numberController;
  String? _selectedFromNumber;
  bool _isCalling = false;

  @override
  void initState() {
    super.initState();
    _numberController = TextEditingController(text: widget.initialToNumber ?? '');
    _selectedFromNumber = widget.initialFromNumber?.trim().isNotEmpty == true
        ? widget.initialFromNumber!.trim()
        : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(activeCallProvider.notifier).ensureVoipReady(
              callerNumber: _selectedFromNumber,
            ).catchError((_) => false);
      }
    });
  }

  @override
  void dispose() {
    _numberController.dispose();
    super.dispose();
  }

  void _onKeyPressed(String key) {
    setState(() {
      _numberController.text += key;
    });
  }

  void _onBackspace() {
    final text = _numberController.text;
    if (text.isNotEmpty) {
      setState(() {
        _numberController.text = text.substring(0, text.length - 1);
      });
    }
  }

  Future<void> _makeCall() async {
    if (_isCalling) return;
    final toNum = _numberController.text.trim();
    final numbers =
        ref.read(userNumbersStreamProvider).value?.where((n) => n.isActive && n.supportsVoice).toList() ?? [];
    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please rent an active voice-enabled virtual number first.')),
      );
      return;
    }
    final fromNum = _selectedFromNumber ?? numbers.first.phoneNumber;
    if (toNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a destination number to call.')),
      );
      return;
    }

    setState(() => _isCalling = true);
    try {
      await ref.read(activeCallProvider.notifier).startOutgoingCall(
            fromNumber: fromNum,
            toNumber: toNum,
            contactName: widget.initialContactName ?? toNum,
          );
      if (mounted) {
        context.push('/active-call');
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(msg),
          ),
        );
        if (msg.toLowerCase().contains('no voice minutes') ||
            msg.toLowerCase().contains('talk & text')) {
          TalkTextPackSheet.show(context, fromNumber: fromNum);
        }
      }
    } finally {
      if (mounted) setState(() => _isCalling = false);
    }
  }

  Future<void> _showCallbackBridgeSheet() async {
    final toNum = _numberController.text.trim();
    final numbers =
        ref.read(userNumbersStreamProvider).value?.where((n) => n.isActive && n.supportsVoice).toList() ?? [];
    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please rent an active voice-enabled virtual number first.')),
      );
      return;
    }
    final fromNum = _selectedFromNumber ?? numbers.first.phoneNumber;
    if (toNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a destination number to call.')),
      );
      return;
    }

    final quoteRate = OutboundDestinationPricing.quote(toNum);

    final callbackController = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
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
                  'SIM Callback Bridge to $toNum',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Caller ID: $fromNum • \$${quoteRate.voiceRateUsd.toStringAsFixed(2)}/min',
                  style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Enter a US/CA SIM phone number to ring first, then bridge to your destination:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: callbackController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Your Ring-To Phone',
                    hintText: '+14155551234',
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  icon: const Icon(Icons.phone_forwarded_rounded),
                  label: const Text('Start Bridge Call'),
                  onPressed: () async {
                    final cb = callbackController.text.trim();
                    if (cb.isEmpty) return;
                    Navigator.of(sheetCtx).pop();
                    try {
                      await ref.read(activeCallProvider.notifier).startOutgoingCall(
                            fromNumber: fromNum,
                            toNumber: toNum,
                            callbackPhone: cb,
                            contactName: widget.initialContactName ?? toNum,
                          );
                      if (mounted) {
                        context.push('/active-call');
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.error,
                            content: Text(e.toString().replaceAll('Exception: ', '')),
                          ),
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
    callbackController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final numbersAsync = ref.watch(userNumbersStreamProvider);
    ref.watch(walletStreamProvider);
    ref.watch(currentUserProvider);
    final voipStatus = ref.watch(voipStatusStreamProvider).value ?? TelnyxVoipService.instance.status;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final numbers = numbersAsync.value?.where((n) => n.isActive && n.supportsVoice).toList() ?? [];
    if (_selectedFromNumber == null && numbers.isNotEmpty) {
      _selectedFromNumber = numbers.first.phoneNumber;
    } else if (_selectedFromNumber != null &&
        numbers.isNotEmpty &&
        !numbers.any((n) => n.phoneNumber == _selectedFromNumber)) {
      _selectedFromNumber = numbers.first.phoneNumber;
    }
    final talkCap = ref.read(activeCallProvider.notifier).computeTalkCapacity(
          fromNumber: _selectedFromNumber,
        );
    final toQuote = _numberController.text.trim().length >= 7
        ? OutboundDestinationPricing.quote(_numberController.text.trim())
        : null;
    final rateNote = toQuote == null
        ? 'US/CA/UK \$0.05/min (or Boost)'
        : (!toQuote.allowed
            ? 'Restricted prefix'
            : (toQuote.supportsCredits
                ? '${toQuote.label} • \$0.05/min (or Boost)'
                : '${toQuote.label} • \$${toQuote.voiceRateUsd.toStringAsFixed(2)}/min PAYG'));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Phone Dialer'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Call History',
            icon: const Icon(Icons.history_rounded),
            onPressed: () => context.push('/call-history'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Caller ID Selector (From Number)
                FadeInDown(
                  duration: const Duration(milliseconds: 350),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkCard : AppColors.lightSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle_outline, size: 14, color: AppColors.success),
                        const SizedBox(width: 6),
                        const Text(
                          'Caller ID: ',
                          style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                        ),
                        if (numbers.isNotEmpty)
                          Flexible(
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedFromNumber ?? numbers.first.phoneNumber,
                                isDense: true,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                                items: numbers
                                    .map((n) => DropdownMenuItem(value: n.phoneNumber, child: Text(n.phoneNumber, overflow: TextOverflow.ellipsis)))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _selectedFromNumber = v);
                                },
                              ),
                            ),
                          )
                        else
                          Flexible(
                            child: InkWell(
                              onTap: () => context.push('/number-store'),
                              child: const Text(
                                'No line rented (Tap to rent)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Dialed Number Display
                FadeInDown(
                  delay: const Duration(milliseconds: 100),
                  duration: const Duration(milliseconds: 350),
                  child: SizedBox(
                    height: 60,
                    child: Center(
                      child: Text(
                        _numberController.text.isEmpty ? 'Enter number' : _numberController.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: _numberController.text.isEmpty
                              ? AppColors.lightTextTertiary
                              : (isDark ? Colors.white : Colors.black87),
                        ),
                      ),
                    ),
                  ),
                ),

                // Voice Status & Talk Capacity Indicator
                FadeInDown(
                  delay: const Duration(milliseconds: 150),
                  duration: const Duration(milliseconds: 350),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      InkWell(
                        onTap: () {
                          final messenger = ScaffoldMessenger.of(context);
                          ref.read(activeCallProvider.notifier).ensureVoipReady(
                                callerNumber: _selectedFromNumber,
                              ).catchError((e) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
                            );
                            return false;
                          });
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              voipStatus == ConnectionStatus.clientReady
                                  ? Icons.wifi_calling_3_rounded
                                  : Icons.sync_rounded,
                              size: 13,
                              color: voipStatus == ConnectionStatus.clientReady
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              voipStatus == ConnectionStatus.clientReady
                                  ? 'Voice Ready'
                                  : 'Connect Voice',
                              style: TextStyle(
                                fontSize: 11,
                                color: voipStatus == ConnectionStatus.clientReady
                                    ? AppColors.success
                                    : AppColors.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => TalkTextPackSheet.show(
                          context,
                          fromNumber: _selectedFromNumber,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: talkCap.totalVoiceMinutes > 0
                                ? AppColors.primary.withAlpha(25)
                                : AppColors.error.withAlpha(25),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${talkCap.totalVoiceMinutes} mins left • + Boost',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: talkCap.totalVoiceMinutes > 0
                                  ? AppColors.primary
                                  : AppColors.error,
                            ),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (toQuote != null && !toQuote.allowed)
                              ? AppColors.error.withAlpha(22)
                              : (isDark ? AppColors.darkCard : AppColors.lightSurface),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: (toQuote != null && !toQuote.allowed)
                                ? AppColors.error.withAlpha(90)
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                          ),
                        ),
                        child: Text(
                          rateNote,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: (toQuote != null && !toQuote.allowed)
                                ? AppColors.error
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Dialpad Grid (1-9, *, 0, #)
                FadeInUp(
                  delay: const Duration(milliseconds: 200),
                  duration: const Duration(milliseconds: 400),
                  child: GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 3,
                    childAspectRatio: 1.35,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 16,
                    children: [
                      _buildDialKey('1', ''),
                      _buildDialKey('2', 'ABC'),
                      _buildDialKey('3', 'DEF'),
                      _buildDialKey('4', 'GHI'),
                      _buildDialKey('5', 'JKL'),
                      _buildDialKey('6', 'MNO'),
                      _buildDialKey('7', 'PQRS'),
                      _buildDialKey('8', 'TUV'),
                      _buildDialKey('9', 'WXYZ'),
                      _buildDialKey('*', ''),
                      _buildDialKey('0', '+', onLongPress: () => _onKeyPressed('+')),
                      _buildDialKey('#', ''),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Bottom Controls: Call button and Backspace
                FadeInUp(
                  delay: const Duration(milliseconds: 250),
                  duration: const Duration(milliseconds: 400),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 56), // spacer
                      // Large Lime/Green Call Button
                      ZoomIn(
                        duration: const Duration(milliseconds: 400),
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF84CC16), Color(0xFF65A30D)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withAlpha(90),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: IconButton(
                            icon: _isCalling
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: AppColors.onPrimary,
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : const Icon(Icons.phone, color: AppColors.onPrimary, size: 30),
                            onPressed: _isCalling ? null : _makeCall,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      // Backspace button
                      IconButton(
                        icon: const Icon(Icons.backspace_outlined, size: 24),
                        onPressed: _onBackspace,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _showCallbackBridgeSheet,
                  icon: const Icon(Icons.phone_forwarded_rounded, size: 15),
                  label: const Text(
                    'Call via SIM Bridge instead',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDialKey(String main, String sub, {VoidCallback? onLongPress}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: InkWell(
        onTap: () => _onKeyPressed(main),
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                main,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              if (sub.isNotEmpty)
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextSecondary,
                    letterSpacing: 1.0,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
