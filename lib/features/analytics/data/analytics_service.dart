import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';
import 'analytics_model.dart';

/// HTTP service for the Officer Analytics dashboard endpoint.
class AnalyticsService {
  AnalyticsService._();

  /// GET /api/dashboard/officerDashboard
  ///
  /// Returns [OfficerDashboardStats] parsed from the JSON response.
  static Future<OfficerDashboardStats> fetchDashboardStats({
    required String token,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.officerDashboardPath}',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchDashboardStats RESPONSE ──────────────────────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 300))}...',
    );
    debugPrint('──────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') {
        return const OfficerDashboardStats(
          totalFalls: 0,
          totalPPE: 0,
          totalZone: 0,
          topAlertUser: '—',
          busiestDay: '—',
          mostFrequentType: '—',
          userAlertsSummary: [],
          dailyStats: [],
          weeklyStats: [],
          monthlyStats: [],
        );
      }
      final json = jsonDecode(body) as Map<String, dynamic>;
      return OfficerDashboardStats.fromJson(json);
    }

    throw Exception(
      'Failed to load dashboard stats (${response.statusCode}): ${response.body}',
    );
  }
}
