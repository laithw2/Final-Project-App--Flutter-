import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:final_project/features/safety_alerts/data/alert_model.dart';

/// Mirrors the private `AlertsService._parseAlerts` top-level function so we can
/// exercise the exact WI-1 mechanism: run the parse inside a background isolate
/// via [compute] and confirm the resulting `List<AlertModel>` survives the
/// isolate round-trip (i.e. AlertModel is sendable across isolates).
List<AlertModel> parseAlertsForTest(({String body, String? path}) msg) {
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

void main() {
  const sample = '''
  [
    {"alertId":"a1","type":"PPE","name":"Ali","timestamp":"2026-01-01T08:00:00.000Z","conf":false,"missingItem":"helmet","message":"m1"},
    {"alertId":"a2","name":"","timestamp":"2026-01-02T09:30:00.000Z","conf":true,"message":"m2"}
  ]''';

  test(
    'parseAlerts decodes alerts and survives a compute() isolate round-trip',
    () async {
      // Runs the parse in a real background isolate, exactly like AlertsService.
      final result = await compute(parseAlertsForTest, (
        body: sample,
        path: '/api/fall-alerts/user/',
      ));

      expect(result, hasLength(2));

      // Type parsed from the JSON "type" field.
      expect(result[0].alertId, 'a1');
      expect(result[0].type, AlertType.ppe);
      expect(result[0].conf, isFalse);

      // Type inferred from the endpoint path when JSON "type" is absent.
      expect(result[1].alertId, 'a2');
      expect(result[1].type, AlertType.fall);
      expect(result[1].conf, isTrue);
    },
  );

  test('empty JSON array parses to an empty list', () async {
    final result = await compute(parseAlertsForTest, (body: '[]', path: null));
    expect(result, isEmpty);
  });
}
