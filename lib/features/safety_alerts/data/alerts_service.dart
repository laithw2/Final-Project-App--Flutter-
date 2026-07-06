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

/// Parses a single JSON object [msg].body into an [AlertModel]. Top-level so it
/// can run inside a background isolate via [compute] — the on-demand detail
/// payload carries a heavy base64 image, so a large decode is offloaded off the
/// UI thread just like the list parser above. The type is inferred from
/// [msg].path when the JSON omits a `type` field.
AlertModel? _parseAlertDetail(({String body, String path}) msg) {
  final decoded = jsonDecode(msg.body);
  if (decoded == null) return null;
  return AlertModel.fromJsonWithPath(decoded as Map<String, dynamic>, msg.path);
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

  // ─── On-demand single-alert detail (imgImage) ────────────────────────────

  /// Fetches the full payload for a single alert — crucially including the
  /// heavy base64 `imgImage` that the bulk list endpoints no longer return.
  ///
  ///   GET /api/ppe-alerts/{alertId}
  ///   GET /api/fall-alerts/{alertId}
  ///   GET /api/zone-alerts/{alertId}
  ///
  /// The path prefix is chosen from [type]. Returns `null` when the type is
  /// unknown (no endpoint to resolve), or when the backend responds 404 / with
  /// an empty / `"null"` body — matching the alert-endpoint "no data" quirk.
  /// A large payload is decoded on a background isolate (see [_parseAlertDetail]).
  static Future<AlertModel?> fetchAlertDetail({
    required String token,
    required String alertId,
    required AlertType type,
  }) async {
    final prefix = switch (type) {
      AlertType.ppe => ApiConstants.ppeAlertDetailPath,
      AlertType.fall => ApiConstants.fallAlertDetailPath,
      AlertType.zone => ApiConstants.zoneAlertDetailPath,
      AlertType.unknown => null,
    };
    if (prefix == null || alertId.isEmpty) return null;

    final base = Uri.parse(ApiConstants.baseUrl);
    final uri = Uri(
      scheme: base.scheme,
      host: base.host,
      port: base.port,
      path: '$prefix$alertId',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchAlertDetail RESPONSE ────────────────────────────────');
    debugPrint('  Path   : $prefix$alertId');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint('  Length : ${response.body.length} bytes');
    debugPrint('─────────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null') return null;
      final msg = (body: body, path: prefix);
      if (body.length < _kIsolateParseThreshold) {
        return _parseAlertDetail(msg);
      }
      return compute(_parseAlertDetail, msg);
    }

    // 404 = alert no longer exists → treat as no data.
    if (response.statusCode == 404) return null;

    throw Exception(
      'Failed to load alert detail from $prefix$alertId '
      '(${response.statusCode}): ${response.body}',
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
