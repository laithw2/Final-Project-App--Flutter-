import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/api_constants.dart';
import 'report_model.dart';

/// HTTP service for the Report export / download endpoints.
class ReportsService {
  ReportsService._();

  /// GET /Export/export-filtering?from={from}&to={to}
  ///
  /// Returns a list of [ReportModel]s for the given date range.
  static Future<List<ReportModel>> fetchReports({
    required String token,
    required String from,
    required String to,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.exportFilteringPath}'
      '?from=$from&to=$to',
    );

    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── fetchReports RESPONSE ─────────────────────────────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint(
      '  Body   : ${response.body.substring(0, response.body.length.clamp(0, 300))}...',
    );
    debugPrint('──────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final body = response.body.trim();
      if (body.isEmpty || body == 'null' || body == '[]') return [];

      final decoded = jsonDecode(body);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .map((e) => ReportModel.fromJson(e))
            .toList();
      }
      return [];
    }

    throw Exception(
      'Failed to load reports (${response.statusCode}): ${response.body}',
    );
  }

  /// GET /Export/download/{reportId}
  ///
  /// Downloads the PDF binary content and saves it to a temporary file.
  /// Returns the absolute file path.
  static Future<String> downloadReport({
    required String token,
    required String reportId,
  }) async {
    final uri = Uri.parse(
      '${ApiConstants.baseUrl}${ApiConstants.exportDownloadPath}/$reportId',
    );

    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    debugPrint('── downloadReport RESPONSE ───────────────────────────────');
    debugPrint('  Status : ${response.statusCode}');
    debugPrint('  Bytes  : ${response.bodyBytes.length}');
    debugPrint('──────────────────────────────────────────────────────────');

    if (response.statusCode == 200) {
      final dir = await getTemporaryDirectory();
      final filePath = '${dir.path}/report_$reportId.pdf';
      final file = File(filePath);
      await file.writeAsBytes(response.bodyBytes);
      return filePath;
    }

    throw Exception(
      'Failed to download report (${response.statusCode})',
    );
  }
}
