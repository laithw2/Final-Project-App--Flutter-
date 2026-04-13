import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Alert type enum
// ─────────────────────────────────────────────────────────────────────────────

enum AlertType { ppe, zone, fall, unknown }

AlertType _parseAlertType(String? raw) {
  switch (raw?.toUpperCase()) {
    case 'PPE':
      return AlertType.ppe;
    case 'ZONE':
      return AlertType.zone;
    case 'FALL':
      return AlertType.fall;
    default:
      return AlertType.unknown;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  AlertModel
// ─────────────────────────────────────────────────────────────────────────────

class AlertModel {
  final String alertId;
  final AlertType type;
  final String rawType; // original string from API
  final String name;
  final DateTime timestamp;
  final bool conf;
  final String? missingItem; // PPE only
  final String? severity;   // FALL only ('high' | 'low')
  final int? zoneId;         // ZONE only
  final String? imgImage;    // base64 or URL — currently always null from API
  final String message;
  /// Worker assigned to this alert (null = unknown worker — officer flow).
  final String? workerId;

  const AlertModel({
    required this.alertId,
    required this.type,
    required this.rawType,
    required this.name,
    required this.timestamp,
    required this.conf,
    this.missingItem,
    this.severity,
    this.zoneId,
    this.imgImage,
    required this.message,
    this.workerId,
  });

  factory AlertModel.fromJson(Map<String, dynamic> json) {
    final rawType = json['type'] as String? ?? '';
    return AlertModel(
      alertId:     json['alertId']     as String?  ?? '',
      type:        _parseAlertType(rawType),
      rawType:     rawType,
      name:        json['name']        as String?  ?? '',
      timestamp:   DateTime.tryParse(
                       json['timestamp'] as String? ?? '',
                     ) ??
                   DateTime.now(),
      conf:        json['conf']        as bool?    ?? false,
      missingItem: json['missingItem'] as String?,
      severity:    json['severity']    as String?,
      zoneId:      json['zoneId']      as int?,
      imgImage:    json['imgImage']    as String?,
      message:     json['message']     as String?  ?? '',
      workerId:    json['workerId']    as String?,
    );
  }

  // ── Mocked properties (getters backed by deterministic logic) ────────────

  /// Mocked AI confidence score (0–100). Will be real API field in a future sprint.
  int get confidenceScore => 87;

  /// Mocked previous offenses count. Will be real API field in a future sprint.
  int get previousOffenses => 2;

  // ── Arabic helpers ───────────────────────────────────────────────────────

  String get typeArabic => switch (type) {
        AlertType.ppe     => 'معدات الوقاية',
        AlertType.zone    => 'منطقة محظورة',
        AlertType.fall    => 'سقوط',
        AlertType.unknown => 'تنبيه',
      };

  String get severityArabic {
    if (severity == null) return '';
    return severity!.toLowerCase() == 'high' ? 'خطر شديد' : 'خطر منخفض';
  }

  Color get typeColor => switch (type) {
        AlertType.ppe     => const Color(0xFFBA1A1A),
        AlertType.zone    => const Color(0xFFD97706),
        AlertType.fall    => const Color(0xFF7F5300),
        AlertType.unknown => const Color(0xFF48626E),
      };

  Color get typeBgColor => switch (type) {
        AlertType.ppe     => const Color(0xFFFFDAD6),
        AlertType.zone    => const Color(0xFFFFE0B2),
        AlertType.fall    => const Color(0xFFFFDDB3),
        AlertType.unknown => const Color(0xFFECEEF0),
      };

  IconData get typeIcon => switch (type) {
        AlertType.ppe     => Icons.engineering_rounded,
        AlertType.zone    => Icons.warning_amber_rounded,
        AlertType.fall    => Icons.personal_injury_outlined,
        AlertType.unknown => Icons.notifications_outlined,
      };

  /// e.g.  "08:42 ص"
  String get formattedTime {
    final local = timestamp.toLocal();
    final h     = local.hour;
    final m     = local.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'م' : 'ص';
    final h12   = h > 12 ? h - 12 : (h == 0 ? 12 : h);
    return '$h12:$m $period';
  }

  /// For history view — badge label based on type + conf status
  String get statusBadge => conf ? 'مؤكد' : 'غير مؤكد';

  /// Whether this alert has an unknown/unassigned worker.
  bool get hasUnknownWorker =>
      workerId == null || workerId!.isEmpty || name.isEmpty;

  // ── Copy helpers ─────────────────────────────────────────────────────────

  /// Returns a copy with [conf] set to true (used after successful confirm API call)
  AlertModel copyWithConfirmed() => AlertModel(
        alertId:     alertId,
        type:        type,
        rawType:     rawType,
        name:        name,
        timestamp:   timestamp,
        conf:        true,
        missingItem: missingItem,
        severity:    severity,
        zoneId:      zoneId,
        imgImage:    imgImage,
        message:     message,
        workerId:    workerId,
      );

  /// Returns a copy with an assigned [workerId] and display [name].
  AlertModel copyWithWorker({
    required String workerId,
    required String workerName,
  }) =>
      AlertModel(
        alertId:     alertId,
        type:        type,
        rawType:     rawType,
        name:        workerName,
        timestamp:   timestamp,
        conf:        conf,
        missingItem: missingItem,
        severity:    severity,
        zoneId:      zoneId,
        imgImage:    imgImage,
        message:     message,
        workerId:    workerId,
      );
}
