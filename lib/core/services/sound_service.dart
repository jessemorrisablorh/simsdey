import 'dart:async';
import 'package:flutter/services.dart';

class SoundService {
  static Timer? _ringerTimer;
  static int _ringCounter = 0;

  /// Plays a single high-priority alert sound and haptic vibration.
  static Future<void> playAlertSound() async {
    try {
      await SystemSound.play(SystemSoundType.alert);
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  /// Plays a gentle message chime / click.
  static Future<void> playMessageChime() async {
    try {
      await SystemSound.play(SystemSoundType.click);
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  /// Rings with repeated audible pulses (e.g. for incoming customer support message on admin's device).
  static void startIncomingSupportRinger({int maxRings = 4}) {
    stopRinger();
    _ringCounter = 0;

    // Immediate first ring
    playAlertSound();
    _ringCounter++;

    // Subsequent periodic rings every 1.5 seconds
    _ringerTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      if (_ringCounter >= maxRings) {
        stopRinger();
        return;
      }
      playAlertSound();
      _ringCounter++;
    });
  }

  /// Stops any active ringing alert.
  static void stopRinger() {
    _ringerTimer?.cancel();
    _ringerTimer = null;
    _ringCounter = 0;
  }
}

