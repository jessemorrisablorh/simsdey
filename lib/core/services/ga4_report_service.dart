import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class Ga4PeriodSummary {
  final int activeUsers;
  final int sessions;
  final int screenPageViews;
  final int eventCount;
  final int conversions;

  const Ga4PeriodSummary({
    this.activeUsers = 0,
    this.sessions = 0,
    this.screenPageViews = 0,
    this.eventCount = 0,
    this.conversions = 0,
  });

  factory Ga4PeriodSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const Ga4PeriodSummary();
    return Ga4PeriodSummary(
      activeUsers: (json['activeUsers'] as num?)?.toInt() ?? 0,
      sessions: (json['sessions'] as num?)?.toInt() ?? 0,
      screenPageViews: (json['screenPageViews'] as num?)?.toInt() ?? 0,
      eventCount: (json['eventCount'] as num?)?.toInt() ?? 0,
      conversions: (json['conversions'] as num?)?.toInt() ?? 0,
    );
  }
}

class Ga4DimensionRow {
  final String name;
  final int primaryCount;
  final int secondaryCount;

  const Ga4DimensionRow({
    required this.name,
    required this.primaryCount,
    required this.secondaryCount,
  });
}

class Ga4ReportData {
  final bool status;
  final bool configured;
  final bool permissionPending;
  final String propertyId;
  final String message;
  final int realtimeActiveUsers;
  final Ga4PeriodSummary summary7d;
  final Ga4PeriodSummary summary30d;
  final List<Ga4DimensionRow> topPages;
  final List<Ga4DimensionRow> topCountries;
  final List<Ga4DimensionRow> platforms;

  const Ga4ReportData({
    required this.status,
    required this.configured,
    required this.permissionPending,
    required this.propertyId,
    this.message = '',
    this.realtimeActiveUsers = 0,
    this.summary7d = const Ga4PeriodSummary(),
    this.summary30d = const Ga4PeriodSummary(),
    this.topPages = const [],
    this.topCountries = const [],
    this.platforms = const [],
  });

  factory Ga4ReportData.fromJson(Map<String, dynamic> json) {
    List<Ga4DimensionRow> parseRows(dynamic raw, String k1, String k2) {
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().map((item) {
        return Ga4DimensionRow(
          name: (item['name'] as String?) ?? '(not set)',
          primaryCount: (item[k1] as num?)?.toInt() ?? 0,
          secondaryCount: (item[k2] as num?)?.toInt() ?? 0,
        );
      }).toList();
    }

    return Ga4ReportData(
      status: json['status'] == true,
      configured: json['configured'] == true,
      permissionPending: json['permissionPending'] == true,
      propertyId: (json['propertyId'] as String?) ?? '571571755',
      message: (json['message'] as String?) ?? '',
      realtimeActiveUsers: (json['realtimeActiveUsers'] as num?)?.toInt() ?? 0,
      summary7d: Ga4PeriodSummary.fromJson(json['summary7d'] as Map<String, dynamic>?),
      summary30d: Ga4PeriodSummary.fromJson(json['summary30d'] as Map<String, dynamic>?),
      topPages: parseRows(json['topPages'], 'views', 'users'),
      topCountries: parseRows(json['topCountries'], 'users', 'sessions'),
      platforms: parseRows(json['platforms'], 'users', 'sessions'),
    );
  }
}

/// Fetches GA4 Data API telemetry from the authenticated Simsdey admin proxy.
class Ga4ReportService {
  static const String _endpoint = 'https://simsdey.com/api/proxy.php?action=ga4_report';

  static Future<Ga4ReportData> fetchReport({bool refresh = false}) async {
    if (kIsWeb || Firebase.apps.isEmpty) {
      return const Ga4ReportData(
        status: false,
        configured: false,
        permissionPending: false,
        propertyId: '571571755',
        message: 'Live GA4 reporting requires a signed-in mobile admin session.',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Ga4ReportData(
        status: false,
        configured: false,
        permissionPending: false,
        propertyId: '571571755',
        message: 'Sign in as an administrator to view GA4 reports.',
      );
    }

    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      return const Ga4ReportData(
        status: false,
        configured: false,
        permissionPending: false,
        propertyId: '571571755',
        message: 'Unable to obtain Firebase auth token.',
      );
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final url = refresh ? '$_endpoint&refresh=1' : _endpoint;
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('Authorization', 'Bearer $token');
      req.headers.set('Accept', 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 15));
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return Ga4ReportData.fromJson(decoded);
      }
      return Ga4ReportData(
        status: false,
        configured: false,
        permissionPending: false,
        propertyId: '571571755',
        message: 'Unexpected response (HTTP ${res.statusCode}).',
      );
    } catch (e) {
      return Ga4ReportData(
        status: false,
        configured: false,
        permissionPending: false,
        propertyId: '571571755',
        message: 'Unable to reach GA4 proxy: $e',
      );
    } finally {
      client.close(force: true);
    }
  }
}
