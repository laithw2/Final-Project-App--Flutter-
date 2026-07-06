import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Alert type enum
// ─────────────────────────────────────────────────────────────────────────────

enum AlertType { ppe, zone, fall, unknown }

AlertType _parseAlertType(String? raw) {
  if (raw == null || raw.isEmpty) return AlertType.unknown;
  final normalized = raw.trim().toUpperCase().replaceAll(
    RegExp(r'[_\-\s]+'),
    '',
  );
  // Match PPE variants: "PPE", "ppe-alert", "PPE_VIOLATION", "ppeAlert", etc.
  if (normalized.contains('PPE')) return AlertType.ppe;
  // Match FALL variants: "FALL", "fall-alert", "FALL_ALERT", "fallAlert", etc.
  if (normalized.contains('FALL')) return AlertType.fall;
  // Match ZONE variants: "ZONE", "zone-alert", "ZONE_ALERT", "zoneAlert", etc.
  if (normalized.contains('ZONE')) return AlertType.zone;
  return AlertType.unknown;
}

/// Infers the [AlertType] from the API endpoint path.
/// Used as a fallback when the JSON `type` field is missing or unparseable.
AlertType _inferTypeFromPath(String path) {
  final lower = path.toLowerCase();
  if (lower.contains('ppe')) return AlertType.ppe;
  if (lower.contains('fall')) return AlertType.fall;
  if (lower.contains('zone')) return AlertType.zone;
  return AlertType.unknown;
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
  final String? severity; // FALL only ('high' | 'low')
  final int? zoneId; // ZONE only
  final String? imgImage; // base64 or URL — currently always null from API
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
      alertId: json['alertId'] as String? ?? '',
      type: _parseAlertType(rawType),
      rawType: rawType,
      name: json['name'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      conf: json['conf'] as bool? ?? false,
      missingItem: json['missingItem'] as String?,
      severity: json['severity'] as String?,
      zoneId: json['zoneId'] as int?,
      imgImage: json['imgImage'] as String?,
      message: json['message'] as String? ?? '',
      workerId: json['workerId'] as String?,
    );
  }

  /// Creates an [AlertModel] from JSON, using the endpoint [path] to infer
  /// the alert type when the JSON `type` field is missing or unrecognized.
  ///
  /// This is critical for the new per-type endpoints where the backend may
  /// not include a `type` field because the type is implicit in the URL.
  factory AlertModel.fromJsonWithPath(Map<String, dynamic> json, String path) {
    final rawType = json['type'] as String? ?? '';
    var parsedType = _parseAlertType(rawType);

    // Fallback: if JSON type is unknown, infer from the endpoint path
    if (parsedType == AlertType.unknown) {
      parsedType = _inferTypeFromPath(path);
    }

    return AlertModel(
      alertId: json['alertId'] as String? ?? '',
      type: parsedType,
      rawType: rawType.isEmpty ? parsedType.name.toUpperCase() : rawType,
      name: json['name'] as String? ?? '',
      timestamp:
          DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      conf: json['conf'] as bool? ?? false,
      missingItem: json['missingItem'] as String?,
      severity: json['severity'] as String?,
      zoneId: json['zoneId'] as int?,
      imgImage: json['imgImage'] as String?,
      message: json['message'] as String? ?? '',
      workerId: json['workerId'] as String?,
    );
  }

  // ── Arabic helpers ───────────────────────────────────────────────────────

  String get typeArabic => switch (type) {
    AlertType.ppe => 'معدات الوقاية',
    AlertType.zone => 'منطقة محظورة',
    AlertType.fall => 'سقوط',
    AlertType.unknown => 'تنبيه',
  };

  String get severityArabic {
    if (severity == null) return '';
    return severity!.toLowerCase() == 'high' ? 'خطر شديد' : 'خطر منخفض';
  }

  Color get typeColor => switch (type) {
    AlertType.ppe => const Color(0xFFBA1A1A),
    AlertType.zone => const Color(0xFFD97706),
    AlertType.fall => const Color(0xFF7F5300),
    AlertType.unknown => const Color(0xFF48626E),
  };

  Color get typeBgColor => switch (type) {
    AlertType.ppe => const Color(0xFFFFDAD6),
    AlertType.zone => const Color(0xFFFFE0B2),
    AlertType.fall => const Color(0xFFFFDDB3),
    AlertType.unknown => const Color(0xFFECEEF0),
  };

  IconData get typeIcon => switch (type) {
    AlertType.ppe => Icons.engineering_rounded,
    AlertType.zone => Icons.warning_amber_rounded,
    AlertType.fall => Icons.personal_injury_outlined,
    AlertType.unknown => Icons.notifications_outlined,
  };

  /// Gradient start colour for the in-app notification banner card.
  Color get notificationGradientStart => switch (type) {
    AlertType.ppe => const Color(0xFFFFF5F5),
    AlertType.zone => const Color(0xFFFFF8F0),
    AlertType.fall => const Color(0xFFFFF7ED),
    AlertType.unknown => const Color(0xFFF8FAFC),
  };

  /// Gradient end colour for the in-app notification banner card.
  /// Constant white across all alert types.
  Color get notificationGradientEnd => const Color(0xFFFFFFFF);

  /// e.g.  "08:42 ص"
  String get formattedTime {
    final local = timestamp.toLocal();
    final h = local.hour;
    final m = local.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'م' : 'ص';
    final h12 = h > 12 ? h - 12 : (h == 0 ? 12 : h);
    return '$h12:$m $period';
  }

  /// For history view — badge label based on type + conf status
  String get statusBadge => conf ? 'مؤكد' : 'غير مؤكد';

  /// Whether this alert has an unknown/unassigned worker.
  bool get hasUnknownWorker =>
      workerId == null || workerId!.isEmpty || name.isEmpty;

  /// True when the AI identified the worker at detection time
  /// (name is non-empty and not the literal string "Unknown" / "UnKnown").
  /// Used to decide whether to show the screenshot image.
  bool get isWorkerKnown =>
      name.trim().isNotEmpty && name.trim().toLowerCase() != 'unknown';

  // ── Copy helpers ─────────────────────────────────────────────────────────

  /// Returns a copy with [conf] set to true (used after successful confirm API call)
  AlertModel copyWithConfirmed() => AlertModel(
    alertId: alertId,
    type: type,
    rawType: rawType,
    name: name,
    timestamp: timestamp,
    conf: true,
    missingItem: missingItem,
    severity: severity,
    zoneId: zoneId,
    imgImage: imgImage,
    message: message,
    workerId: workerId,
  );

  /// Overlays a freshly-fetched [detail] payload (from the on-demand
  /// single-alert endpoint) onto this summary alert. Detail values win —
  /// most importantly the base64 [imgImage] that lists no longer carry — but
  /// where a detail field comes back empty/null we keep the value already shown
  /// from the list so nothing regresses to blank. [timestamp] is kept from the
  /// summary (reliable) and [conf] stays confirmed if either source says so
  /// (confirmation is one-way in this app).
  AlertModel mergeDetail(AlertModel detail) => AlertModel(
    alertId: alertId,
    type: detail.type != AlertType.unknown ? detail.type : type,
    rawType: detail.rawType.isNotEmpty ? detail.rawType : rawType,
    name: detail.name.isNotEmpty ? detail.name : name,
    timestamp: timestamp,
    conf: detail.conf || conf,
    missingItem: detail.missingItem ?? missingItem,
    severity: detail.severity ?? severity,
    zoneId: detail.zoneId ?? zoneId,
    imgImage: (detail.imgImage != null && detail.imgImage!.isNotEmpty)
        ? detail.imgImage
        : imgImage,
    message: detail.message.isNotEmpty ? detail.message : message,
    workerId: (detail.workerId != null && detail.workerId!.isNotEmpty)
        ? detail.workerId
        : workerId,
  );

  /// Returns a copy with an assigned [workerId] and display [name].
  AlertModel copyWithWorker({
    required String workerId,
    required String workerName,
  }) => AlertModel(
    alertId: alertId,
    type: type,
    rawType: rawType,
    name: workerName,
    timestamp: timestamp,
    conf: conf,
    missingItem: missingItem,
    severity: severity,
    zoneId: zoneId,
    imgImage: imgImage,
    message: message,
    workerId: workerId,
  );

  // ── Persistence (sqflite cache — WI-4a) ────────────────────────────────────

  /// Serializes this alert into a cache row. The DAO adds the scope columns
  /// (`feed`, `cachedAt`); this map holds only the model's own fields.
  /// [timestamp] is stored as epoch millis and [type] as its enum name.
  Map<String, Object?> toMap() => {
    'alertId': alertId,
    'type': type.name,
    'rawType': rawType,
    'name': name,
    'timestamp': timestamp.millisecondsSinceEpoch,
    'conf': conf ? 1 : 0,
    'missingItem': missingItem,
    'severity': severity,
    'zoneId': zoneId,
    'imgImage': imgImage,
    'message': message,
    'workerId': workerId,
  };

  /// Rebuilds an [AlertModel] from a cached row (see [toMap]).
  factory AlertModel.fromMap(Map<String, Object?> map) => AlertModel(
    alertId: map['alertId'] as String? ?? '',
    type: AlertType.values.firstWhere(
      (t) => t.name == map['type'],
      orElse: () => AlertType.unknown,
    ),
    rawType: map['rawType'] as String? ?? '',
    name: map['name'] as String? ?? '',
    timestamp: DateTime.fromMillisecondsSinceEpoch(
      (map['timestamp'] as int?) ?? 0,
    ),
    conf: (map['conf'] as int? ?? 0) == 1,
    missingItem: map['missingItem'] as String?,
    severity: map['severity'] as String?,
    zoneId: map['zoneId'] as int?,
    imgImage: map['imgImage'] as String?,
    message: map['message'] as String? ?? '',
    workerId: map['workerId'] as String?,
  );
}
