import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Global ScaffoldMessengerKey for presenting top-level persistent SnackBars
/// across route transitions throughout the entire application.
final rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class ConnectivityService {
  final Connectivity _connectivity;
  final Future<bool> Function()? _customPing;
  final StreamController<bool> _statusController =
      StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _heartbeatTimer;

  bool _lastKnownStatus = true;
  bool get isOnline => _lastKnownStatus;

  ConnectivityService({
    Connectivity? connectivity,
    Future<bool> Function()? pingChecker,
  })  : _connectivity = connectivity ?? Connectivity(),
        _customPing = pingChecker {
    _init();
  }

  void _init() {
    // 1. Initial connectivity evaluation
    checkConnectivity();

    // 2. Listen to device network interface events (WiFi, Mobile Data, Airplane mode)
    _subscription = _connectivity.onConnectivityChanged.listen((results) async {
      final online = await _evaluateConnectivity(results);
      _updateStatus(online);
    });

    // 3. Heartbeat check every 15s to detect captive portals or dropped ISP routes
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      final online = await checkConnectivity();
      _updateStatus(online);
    });
  }

  Future<bool> checkConnectivity() async {
    try {
      final results = await _connectivity.checkConnectivity();
      final online = await _evaluateConnectivity(results);
      _updateStatus(online);
      return online;
    } catch (e) {
      debugPrint('[ConnectivityService] checkConnectivity notice: $e');
      return _lastKnownStatus;
    }
  }

  Future<bool> _evaluateConnectivity(List<ConnectivityResult> results) async {
    // If no interface is active, device is offline
    if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
      return false;
    }

    // Custom ping override (for testing or isolated environments)
    if (_customPing != null) {
      return await _customPing();
    }

    if (kIsWeb) {
      return true;
    }

    // DNS lookup test to verify genuine internet access
    try {
      final addresses = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 3));
      if (addresses.isNotEmpty && addresses[0].rawAddress.isNotEmpty) {
        return true;
      }
    } catch (_) {
      try {
        final addresses = await InternetAddress.lookup('cloudflare.com')
            .timeout(const Duration(seconds: 2));
        if (addresses.isNotEmpty && addresses[0].rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  void _updateStatus(bool isConnected) {
    if (_lastKnownStatus != isConnected) {
      _lastKnownStatus = isConnected;
      _statusController.add(isConnected);
    }
  }

  /// Manually force a connection state (useful for unit testing and QA previews)
  void setMockStatus(bool isConnected) {
    _lastKnownStatus = isConnected;
    _statusController.add(isConnected);
  }

  Stream<bool> get onStatusChanged => _statusController.stream;

  void dispose() {
    _subscription?.cancel();
    _heartbeatTimer?.cancel();
    _statusController.close();
  }
}

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(() => service.dispose());
  return service;
});

final isConnectedStreamProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return service.onStatusChanged;
});
