import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

/// Centralized Firebase Analytics (Google Analytics 4) wrapper for mobile apps.
///
/// All calls no-op safely when Firebase is uninitialized (e.g. in unit/widget tests).
class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  FirebaseAnalytics? get _analytics =>
      Firebase.apps.isEmpty ? null : FirebaseAnalytics.instance;

  /// Safe [NavigatorObserver] for GoRouter automatic screen_view tracking.
  late final NavigatorObserver observer = _SafeAnalyticsObserver(this);

  Future<void> setUserId(String? userId) async {
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      final cleanId = userId?.trim();
      await analytics.setUserId(id: (cleanId == null || cleanId.isEmpty) ? null : cleanId);
    } catch (e) {
      debugPrint('[AnalyticsService] setUserId notice: $e');
    }
  }

  Future<void> logScreenView(String screenName) async {
    final analytics = _analytics;
    if (analytics == null || screenName.trim().isEmpty) return;
    try {
      await analytics.logScreenView(screenName: screenName);
    } catch (e) {
      debugPrint('[AnalyticsService] logScreenView notice: $e');
    }
  }

  Future<void> logEvent(
    String name, {
    Map<String, Object>? parameters,
  }) async {
    final analytics = _analytics;
    if (analytics == null || name.trim().isEmpty) return;
    try {
      await analytics.logEvent(name: name, parameters: parameters);
    } catch (e) {
      debugPrint('[AnalyticsService] logEvent notice: $e');
    }
  }

  Future<void> logLogin({String method = 'email'}) async {
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logLogin(loginMethod: method);
    } catch (e) {
      debugPrint('[AnalyticsService] logLogin notice: $e');
    }
  }

  Future<void> logSignUp({String method = 'email', String? country}) async {
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      await analytics.logSignUp(
        signUpMethod: method,
        parameters: country != null && country.isNotEmpty
            ? {'country': country}
            : null,
      );
    } catch (e) {
      debugPrint('[AnalyticsService] logSignUp notice: $e');
    }
  }

  Future<void> logPurchase({
    required String transactionId,
    required double valueUsd,
    required String itemId,
    required String itemName,
    required String itemCategory,
    String paymentMethod = 'wallet',
  }) async {
    final analytics = _analytics;
    if (analytics == null) return;
    try {
      final roundedValue = double.parse(valueUsd.toStringAsFixed(2));
      await analytics.logPurchase(
        currency: 'USD',
        value: roundedValue,
        transactionId: transactionId,
        parameters: {'payment_type': paymentMethod},
        items: [
          AnalyticsEventItem(
            itemId: itemId,
            itemName: itemName,
            itemCategory: itemCategory,
            price: roundedValue,
            quantity: 1,
          ),
        ],
      );
    } catch (e) {
      debugPrint('[AnalyticsService] logPurchase notice: $e');
    }
  }
}

class _SafeAnalyticsObserver extends RouteObserver<ModalRoute<dynamic>> {
  _SafeAnalyticsObserver(this._service);

  final AnalyticsService _service;

  void _sendScreenView(Route<dynamic> route) {
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) {
      unawaited(_service.logScreenView(name));
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (route is PageRoute) {
      _sendScreenView(route);
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (newRoute is PageRoute) {
      _sendScreenView(newRoute);
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    if (previousRoute is PageRoute && route is PageRoute) {
      _sendScreenView(previousRoute);
    }
  }
}
