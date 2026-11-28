import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/esim_model.dart';

class OfflineTravelVaultService {
  static const String _storageKey = 'simsdey_offline_vault_orders_v1';
  static const String _lastSyncKey = 'simsdey_offline_vault_last_sync_v1';

  /// In-memory cache for ultra-fast access
  static List<ESimOrder>? _memoryCache;

  /// Caches active and historical eSIM orders for 100% offline access
  static Future<void> cacheOrders(List<ESimOrder> orders) async {
    _memoryCache = List<ESimOrder>.from(orders);
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonList = orders.map((o) => o.toMap()..['docId'] = o.id).toList();
      await prefs.setString(_storageKey, jsonEncode(jsonList));
      await prefs.setString(_lastSyncKey, DateTime.now().toIso8601String());
    } catch (e) {
      debugPrint('[OfflineVault] Error caching orders: $e');
    }
  }

  /// Appends or updates a single eSIM order into the vault (e.g. immediately after purchase)
  static Future<void> cacheSingleOrder(ESimOrder order) async {
    final current = await getVaultOrders();
    final updated = List<ESimOrder>.from(current.where((o) => o.id != order.id))..insert(0, order);
    await cacheOrders(updated);
  }

  /// Retrieves all cached eSIM orders from local vault (works with zero internet)
  static Future<List<ESimOrder>> getVaultOrders() async {
    if (_memoryCache != null && _memoryCache!.isNotEmpty) {
      return _memoryCache!;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final orders = decoded.map((item) {
          final map = item as Map<String, dynamic>;
          final docId = map['docId']?.toString() ?? map['id']?.toString() ?? 'vault-order';
          return ESimOrder.fromMap(map, docId);
        }).toList();
        _memoryCache = orders;
        return orders;
      }
    } catch (e) {
      debugPrint('[OfflineVault] Error reading vault: $e');
    }

    // Default sample for first-time onboarding demonstration if empty
    return const [];
  }

  /// Returns timestamp of the last successful offline vault sync
  static Future<DateTime?> getLastSyncTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lastSyncKey);
      if (raw != null) return DateTime.tryParse(raw);
    } catch (_) {}
    return null;
  }

  /// Emergency Airport Step-by-Step Activation Guides (Zero Wi-Fi Required)
  static List<Map<String, String>> getAirportTroubleshootingGuides() {
    return const [
      {
        'title': 'Apple iPhone Manual Setup',
        'steps':
            '1. Go to Settings > Cellular (or Mobile Data) > Add eSIM.\n'
            '2. Select "Use QR Code", then tap "Enter Details Manually".\n'
            '3. Paste the SM-DP+ Address & Activation Code from this vault.\n'
            '4. Set Cellular Data to your new eSIM and enable Data Roaming.',
      },
      {
        'title': 'Samsung Galaxy Manual Setup',
        'steps':
            '1. Go to Settings > Connections > SIM manager > Add eSIM.\n'
            '2. Tap "Scan QR code" or "Enter activation code".\n'
            '3. Paste the LPA activation code from this vault.\n'
            '4. Turn ON "Data roaming" under Mobile networks.',
      },
      {
        'title': 'Google Pixel Manual Setup',
        'steps':
            '1. Go to Settings > Network & internet > SIMs > Add eSIM.\n'
            '2. Tap "Download a SIM instead" > Next > "Need help?".\n'
            '3. Tap "Enter it manually" and paste the code from this vault.\n'
            '4. Enable Mobile data and Roaming.',
      },
      {
        'title': 'Emergency APN Settings',
        'steps':
            'If data does not connect within 2 minutes of landing:\n'
            '• Set APN Name: globaldata (or wholesale)\n'
            '• Leave Username & Password empty\n'
            '• Toggle Airplane Mode ON for 5 seconds, then turn it OFF.',
      },
    ];
  }
}
