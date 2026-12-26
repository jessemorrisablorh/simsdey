import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:animate_do/animate_do.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../models/call_model.dart';
import '../providers/call_provider.dart';

class ActiveCallScreen extends ConsumerWidget {
  const ActiveCallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeCall = ref.watch(activeCallProvider);

    if (activeCall == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && Navigator.of(context).canPop()) {
          context.pop();
        }
      });
      return const Scaffold(body: SizedBox());
    }

    final isIncoming = activeCall.direction == CallDirection.incoming &&
        activeCall.status == CallStatus.ringing;

    final displayName = activeCall.contactName.isNotEmpty
        ? activeCall.contactName
        : (isIncoming ? activeCall.callerNumber : activeCall.recipientNumber);

    final displayPhone = isIncoming ? activeCall.callerNumber : activeCall.recipientNumber;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xFF090D16),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                // Top status: Encrypted Voice & Caller ID info
                FadeInDown(
                  duration: const Duration(milliseconds: 400),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(20),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock, size: 12, color: AppColors.secondaryLight),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Encrypted VoIP via ${activeCall.callerNumber}',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 36),

                      // Caller Avatar / Icon
                      Pulse(
                        duration: const Duration(milliseconds: 1200),
                        infinite: true,
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            gradient: AppColors.simGradient,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.primary, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withAlpha(90),
                                blurRadius: 28,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              displayName.isNotEmpty ? displayName[0].toUpperCase() : 'C',
                              style: const TextStyle(
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Name & Phone
                      Text(
                        displayName,
                        style: GoogleFonts.poppins(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        displayPhone,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15,
                          color: Colors.white60,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Call Status or Duration
                      if (activeCall.status == CallStatus.connected) ...[
                        Text(
                          Formatters.formatDuration(activeCall.durationSeconds),
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryLight,
                            letterSpacing: 1.5,
                          ),
                        ),
                        if (activeCall.remainingSecondsBeforeCutoff != null &&
                            activeCall.remainingSecondsBeforeCutoff! <= 15) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withAlpha(45),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              'Auto-cutoff in ${activeCall.remainingSecondsBeforeCutoff}s • Low credits',
                              style: const TextStyle(
                                color: AppColors.warning,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ] else
                        Text(
                          activeCall.status.displayName,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: AppColors.primaryLight,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),

                // Controls: Mute, Keypad, Speaker, End/Accept
                FadeInUp(
                  duration: const Duration(milliseconds: 400),
                  child: isIncoming
                      ? _buildIncomingControls(context, ref)
                      : _buildActiveCallControls(context, ref, activeCall),
                ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
  }

  void _showDtmfSheet(BuildContext context, WidgetRef ref) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '*', '0', '#'];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F172A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 20,
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 28,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'In-Call Keypad (DTMF)',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.5,
                  children: keys.map((digit) {
                    return Material(
                      color: Colors.white.withAlpha(20),
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          ref.read(activeCallProvider.notifier).sendDtmf(digit);
                        },
                        child: Center(
                          child: Text(
                            digit,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildActiveCallControls(
    BuildContext context,
    WidgetRef ref,
    ActiveCallState call,
  ) {
    return Column(
      children: [
        // Upper row: Mute, Dialpad, Speaker
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildCallOptionButton(
              icon: call.isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
              label: 'Mute',
              isActive: call.isMuted,
              onTap: () => ref.read(activeCallProvider.notifier).toggleMute(),
            ),
            _buildCallOptionButton(
              icon: Icons.dialpad_rounded,
              label: 'Keypad',
              isActive: false,
              onTap: () => _showDtmfSheet(context, ref),
            ),
            _buildCallOptionButton(
              icon: call.isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
              label: 'Speaker',
              isActive: call.isSpeakerOn,
              onTap: () => ref.read(activeCallProvider.notifier).toggleSpeaker(),
            ),
          ],
        ),
        const SizedBox(height: 48),

        // Red End Call Button
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.error,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.error.withAlpha(90),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: IconButton(
            icon: const Icon(Icons.call_end_rounded, color: Colors.white, size: 34),
            onPressed: () async {
              await ref.read(activeCallProvider.notifier).endCall();
            },
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'END CALL',
          style: TextStyle(
            color: Colors.white60,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }

  Widget _buildIncomingControls(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        // Decline
        Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.call_end, color: Colors.white, size: 32),
                onPressed: () async {
                  await ref.read(activeCallProvider.notifier).endCall();
                },
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'DECLINE',
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ],
        ),

        // Accept
        Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: const BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.call, color: Colors.white, size: 32),
                onPressed: () {
                  ref.read(activeCallProvider.notifier).acceptIncomingCall();
                },
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'ACCEPT',
              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCallOptionButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        Material(
          color: isActive ? Colors.white : Colors.white.withAlpha(25),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Icon(
                icon,
                color: isActive ? Colors.black87 : Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}

