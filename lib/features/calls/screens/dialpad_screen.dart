import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/call_provider.dart';
import '../../numbers/providers/numbers_provider.dart';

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

  @override
  void initState() {
    super.initState();
    _numberController = TextEditingController(text: widget.initialToNumber ?? '');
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

  void _makeCall() async {
    final toNumber = _numberController.text.trim();
    if (toNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a phone number to call.')),
      );
      return;
    }

    final fromNumber = _selectedFromNumber ??
        ref.read(userNumbersStreamProvider).value?.firstOrNull?.phoneNumber ??
        '+1 (415) 890-2144';

    await ref.read(activeCallProvider.notifier).startOutgoingCall(
          fromNumber: fromNumber,
          toNumber: toNumber,
          contactName: widget.initialContactName ?? '',
        );

    if (mounted) {
      context.push('/active-call');
    }
  }

  @override
  Widget build(BuildContext context) {
    final numbersAsync = ref.watch(userNumbersStreamProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final numbers = numbersAsync.value?.where((n) => n.supportsVoice).toList() ?? [];
    if (_selectedFromNumber == null && numbers.isNotEmpty) {
      _selectedFromNumber = numbers.first.phoneNumber;
    }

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

                // Rate Indicator
                FadeInDown(
                  delay: const Duration(milliseconds: 150),
                  duration: const Duration(milliseconds: 350),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shield_outlined, size: 13, color: AppColors.secondary),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Rate: \$0.02 - \$0.04 / min • HD WebRTC',
                          style: TextStyle(fontSize: 11, color: AppColors.secondary, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                            icon: const Icon(Icons.phone, color: AppColors.onPrimary, size: 30),
                            onPressed: _makeCall,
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
