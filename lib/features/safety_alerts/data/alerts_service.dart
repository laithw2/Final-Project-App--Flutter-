import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../core/network/api_constants.dart';
import 'alert_model.dart';

/// Payload length above which JSON parsing is offloaded to a background
/// isolate via [compute]; below it, the isolate hop costs more than the parse
/// itself, so we decode inline on the main isolate. (WI-1)
const int _kIsolateParseThreshold = 50 * 1024;

/// Parses a JSON array [msg].body into [AlertModel]s. Top-level so it can run
/// inside a background isolate via [compute]. When [msg].path is non-null,
/// [AlertModel.fromJsonWithPath] is used so the alert type can be inferred
/// from the endpoint path.
List<AlertModel> _parseAlerts(({String body, String? path}) msg) {
  final decoded = jsonDecode(msg.body) as List<dynamic>;
  final path = msg.path;
  if (path == null) {
    return decoded
        .map((e) => AlertModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
  return decoded
      .map((e) => AlertModel.fromJsonWithPath(e as Map<String, dynamic>, path))
      .toList();
}

/// HTTP service for all Worker Alerts API calls.
class AlertsService {
  AlertsService._();

  /// Decodes a JSON array [body] into [AlertModel]s, offloading the work to a
  /// background isolate (via [compute]) when the payload is large enough to
  /// jank the UI thread; small payloads are parsed inline to avoid isolate
  /// overhead. Pass [path] to decode via [AlertModel.fromJsonWithPath].
  static Future<List<AlertModel>> _decodeAlerts(String body, {String? path}) {
    final msg = (body: body, path: path);
    if (body.length < _kIsolateParseThreshold) {
      return Future.value(_parseAlerts(msg));
    }
    return compute(_parseAlerts, msg);
  }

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
      // Offload parsing to a background isolate for large payloads (WI-1).
      return _decodeAlerts(response.body);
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

  // ─── Generic paginated fetch (Officer aggregator) ────────────────────────

  /// Generic paginated fetch — works with any of the 6 officer alert
  /// endpoints. Uses [Uri.http] query-parameter map to prevent duplicate
  /// query keys (e.g. `&page=10&page=1`).
  ///
  /// [path] must be a path constant from [ApiConstants], e.g.
  /// `ApiConstants.ppeKnownAlertsPath`.
  static Future<List<AlertModel>> fetchAlertsFromEndpoint({
    required String token,
    required String path,
    int page = 1,
    int limit = 20,
  }) async {
    // Build the URI safely using queryParameters map to avoid
    // duplicate or malformed query strings.
    final base = Uri.parse(ApiConstants.baseUrl);
    final uri = Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.port,
      path: path,
      queryParameters: {'limit': limit.toString(), 'page': page.toString()},
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchAlertsFromEndpoint RESPONSE ────────────────────────');
    debugPrint('  Path   : $path (page $page)');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 200))}...',
    );
    debugPrint('────────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') return [];
      return _decodeAlerts(body, path: path);
    }

    throw Exception(
      'Failed to load alerts from $path (${response.statusCode}): ${response.body}',
    );
  }

  // ─── Worker per-type fetch (userId in path) ──────────────────────────────

  /// Fetches alerts for a specific worker from a type-specific endpoint.
  ///
  /// The worker endpoints embed the userId in the URL path:
  ///   GET /api/ppe-alerts/user/{userId}
  ///   GET /api/fall-alerts/user/{userId}
  ///
  /// Returns all alerts for that worker (no server-side pagination).
  static Future<List<AlertModel>> fetchWorkerAlertsByType({
    required String token,
    required String basePath,
    required String userId,
  }) async {
    // Build the URI safely: basePath already ends with '/'
    final base = Uri.parse(ApiConstants.baseUrl);
    final uri = Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.port,
      path: '$basePath$userId',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchWorkerAlertsByType RESPONSE ─────────────────────────');
    debugPrint('  Path   : $basePath$userId');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 200))}...',
    );
    debugPrint('─────────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') return [];
      return _decodeAlerts(body, path: basePath);
    }

    // 404 = no alerts for this worker/type → treat as empty
    if (response.statusCode == 404) return [];

    throw Exception(
      'Failed to load worker alerts from $basePath$userId '
      '(${response.statusCode}): ${response.body}',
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
