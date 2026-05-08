import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';
import 'alert_model.dart';

/// HTTP service for all Worker Alerts API calls.
class AlertsService {
  AlertsService._();

  // ─── Fetch all alerts for a specific worker ─────────────────────────────

  /// GET /api/Alerts/getByUserName?username=[username]
  ///
  /// Returns the full list; callers split on [AlertModel.conf]:
  ///   - conf == false  →  Active Alerts page
  ///   - conf == true   →  History page
  static Future<List<AlertModel>> fetchAlertsByUsername({
    required String token,
    required String username,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.alertsByUsernamePath}'
      '?username=${Uri.encodeComponent(username)}',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((e) => AlertModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    throw Exception(
      'Failed to load alerts (${response.statusCode}): ${response.body}',
    );
  }

  // ─── Confirm one or more alerts ──────────────────────────────────────────

  /// PUT /api/Alerts/confirmationAlert
  ///
  /// Body: { "alerId": ["<alertId>"] }
  /// Note: keep the misspelled key "alerId" — this matches the backend contract.
  static Future<void> confirmAlerts({
    required String token,
    required List<String> alertIds,
  }) async {
    final url = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.confirmAlertPath}',
    );
    final requestBody = jsonEncode({'alerId': alertIds});

    final response = await http.put(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: requestBody,
    );

    // Debug: print the response
    debugPrint('── confirmAlerts RESPONSE ─────────────────────────────');
    debugPrint('  Status: ${response.statusCode}');
    debugPrint('  Body  : ${response.body}');
    debugPrint('───────────────────────────────────────────────────────');

    if (response.statusCode != 200 &&
        response.statusCode != 201 &&
        response.statusCode != 204) {
      throw Exception(
        'Failed to confirm alert (${response.statusCode}): ${response.body}',
      );
    }
  }

  // ─── Last alert (for Worker Home) ────────────────────────────────────────

  /// GET /api/Alerts/lastAlert
  ///
  /// Returns the single most recent alert, or null if the response is empty/null.
  static Future<AlertModel?> fetchLastAlert({required String token}) async {
    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.lastAlertPath}'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') return null;
      final json = jsonDecode(body);
      if (json == null) return null;
      return AlertModel.fromJson(json as Map<String, dynamic>);
    }

    // 404 means no alerts yet — treat as null
    if (response.statusCode == 404) return null;

    throw Exception(
      'Failed to load last alert (${response.statusCode}): ${response.body}',
    );
  }

  /// GET /api/Alerts?limit={limit}&page={page}
  ///
  /// Returns alerts for the given page. The cubit uses this for both the
  /// initial load (page 1) and subsequent pagination requests.
  static Future<List<AlertModel>> fetchOfficerAlerts({
    required String token,
    int page = 1,
    int limit = 20,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.officerAlertsPath}'
      '?limit=$limit&page=$page',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchOfficerAlerts RESPONSE (page $page) ───────────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 200))}...',
    );
    debugPrint('────────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') return [];
      final List<dynamic> data = jsonDecode(body) as List<dynamic>;
      return data
          .map((e) => AlertModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    throw Exception(
      'Failed to load officer alerts (${response.statusCode}): ${response.body}',
    );
  }

  // ─── Fetch unknown-worker alerts (officer confirm flow) ────────────────

  /// GET /api/Alerts/getAlertsToConfirm?limit={limit}&page={page}
  ///
  /// Returns only alerts where the worker is unknown (requires manual
  /// assignment by the officer).
  static Future<List<AlertModel>> fetchUnknownWorkerAlerts({
    required String token,
    int page = 1,
    int limit = 20,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.unknownWorkerAlertsPath}'
      '?limit=$limit&page=$page',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchUnknownWorkerAlerts RESPONSE (page $page) ─────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 200))}...',
    );
    debugPrint('────────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') return [];
      final List<dynamic> data = jsonDecode(body) as List<dynamic>;
      return data
          .map((e) => AlertModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    throw Exception(
      'Failed to load unknown worker alerts (${response.statusCode}): ${response.body}',
    );
  }

  // ─── Officer confirm — assign a worker to an alert ───────────────────────

  /// POST /api/ppe-alerts/officerConfirm
  ///
  /// Body: { "alertId": ..., "username": ..., "userId": ... }
  ///
  /// Throws on any non-2xx response so the caller can handle failure.
  static Future<void> assignWorkerToAlert({
    required String token,
    required String alertId,
    required String username,
    required String userId,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.officerConfirmPath}',
    );

    final body = jsonEncode({
      'alertId': alertId,
      'username': username,
      'userId': userId,
    });

    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: body,
    );

    debugPrint('── assignWorkerToAlert RESPONSE ───────────────────────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint('  Body   : ${response.body}');
    debugPrint('───────────────────────────────────────────────────────────');

    if (response.statusCode == 200 ||
        response.statusCode == 201 ||
        response.statusCode == 204) {
      return; // success
    }

    throw Exception(
      'Failed to assign worker (${response.statusCode}): ${response.body}',
    );
  }
}
