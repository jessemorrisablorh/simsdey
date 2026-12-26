import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/security_settings_model.dart';

class SecurityStorageService {
  static const String _legacyPrefsKey = 'simsdey_security_settings_v2';
  static const String _prefsKeyPrefix = 'simsdey_security_settings_user_';
  static const String _hashPrefix = 'sha256:';

  static String _getUserPrefsKey(String userId) => '$_prefsKeyPrefix$userId';

  /// Hash a 4-digit PIN using salted SHA-256 so plaintext PINs are never persisted.
  static String hashPin(String rawPin, String userId) {
    final salt = userId.isNotEmpty ? userId : 'simsdey_pin_salt';
    final digest = sha256.convert(utf8.encode('simsdey:$salt:$rawPin')).toString();
    return '$_hashPrefix$digest';
  }

  /// Constant-time check supporting both salted SHA-256 hashes and legacy 4-digit PINs.
  static bool verifyPinHash(String enteredPin, String storedPin, String userId) {
    if (storedPin.startsWith(_hashPrefix)) {
      final candidate = hashPin(enteredPin, userId);
      if (candidate.length != storedPin.length) return false;
      int diff = 0;
      for (int i = 0; i < candidate.length; i++) {
        diff |= candidate.codeUnitAt(i) ^ storedPin.codeUnitAt(i);
      }
      return diff == 0;
    }
    return enteredPin == storedPin;
  }

  /// Load persisted security settings for an authenticated user.
  /// Cloud Firestore is the primary global source of truth.
  /// If [userId] is null or empty, no security lock applies.
  static Future<SecuritySettings> loadSettings(String? userId) async {
    // If no user is logged in, security settings are always disabled
    if (userId == null || userId.isEmpty) {
      await _purgeLegacyStorage();
      return const SecuritySettings(
        isLockEnabled: false,
        lockType: SecurityLockType.none,
        pinCode: null,
        lockOnExit: false,
      );
    }

    // Always purge the old legacy unscoped storage so it can never contaminate accounts
    await _purgeLegacyStorage();

    // 1. Primary: Load directly from Cloud Firestore so PIN and settings apply globally
    if (Firebase.apps.isNotEmpty) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('security')
            .doc('settings')
            .get();

        if (doc.exists && doc.data() != null) {
          final settings = SecuritySettings.fromMap(doc.data()!);
          // Cache in user-scoped SharedPreferences for offline support
          await _saveToPrefs(settings, userId);
          return settings;
        } else {
          // New account or user with no security set yet: explicitly disabled
          final defaultSettings = const SecuritySettings(
            isLockEnabled: false,
            lockType: SecurityLockType.none,
            pinCode: null,
            lockOnExit: false,
          );
          await _saveToPrefs(defaultSettings, userId);
          return defaultSettings;
        }
      } catch (e) {
        debugPrint('[SecurityStorage] Error loading security from Firestore: $e');
      }
    }

    // 2. Secondary: If Firestore is offline, load from user-scoped SharedPreferences
    final userPrefsKey = _getUserPrefsKey(userId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedJson = prefs.getString(userPrefsKey);
      if (savedJson != null && savedJson.isNotEmpty) {
        final jsonMap = jsonDecode(savedJson) as Map<String, dynamic>;
        final settings = SecuritySettings.fromMap(jsonMap);
        return settings;
      }
    } catch (e) {
      debugPrint('[SecurityStorage] Error reading SharedPreferences: $e');
    }

    // Default for brand new accounts
    return const SecuritySettings(
      isLockEnabled: false,
      lockType: SecurityLockType.none,
      pinCode: null,
      lockOnExit: false,
    );
  }

  /// Save security settings to Cloud Firestore globally and user-scoped local cache
  static Future<void> saveSettings(SecuritySettings settings, String? userId) async {
    if (userId == null || userId.isEmpty) return;

    // 1. Save to Cloud Firestore as primary global source of truth
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('security')
            .doc('settings')
            .set(settings.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('[SecurityStorage] Error syncing security to Firestore: $e');
      }
    }

    // 2. Cache in user-scoped SharedPreferences (never write PINs to /tmp)
    await _saveToPrefs(settings, userId);
  }

  static Future<void> _saveToPrefs(SecuritySettings settings, String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final content = jsonEncode(settings.toMap());
      await prefs.setString(_getUserPrefsKey(userId), content);
      await prefs.remove(_legacyPrefsKey);
    } catch (e) {
      debugPrint('[SecurityStorage] Error saving to SharedPreferences: $e');
    }
  }

  /// Purge legacy unscoped storage to prevent cross-account contamination
  static Future<void> _purgeLegacyStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyPrefsKey);
    } catch (_) {}
  }

  /// Clear local device security settings (used on sign-out / new account creation)
  static Future<void> clearLocalSettings(String? userId) async {
    await _purgeLegacyStorage();

    try {
      final prefs = await SharedPreferences.getInstance();
      if (userId != null && userId.isNotEmpty) {
        await prefs.remove(_getUserPrefsKey(userId));
      }
    } catch (_) {}
  }

  /// Clear all security settings including Firestore (for account deletion or full reset)
  static Future<void> clearSettings(String? userId) async {
    await clearLocalSettings(userId);

    if (userId != null && userId.isNotEmpty && Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(userId)
            .collection('security')
            .doc('settings')
            .delete();
      } catch (_) {}
    }
  }
}
