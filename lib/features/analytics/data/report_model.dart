// ─────────────────────────────────────────────────────────────────────────────
//  Report Model — Export / PDF reports
// ─────────────────────────────────────────────────────────────────────────────

/// A single report entry returned by GET /Export/export-filtering.
class ReportModel {
  final String reportId;
  final DateTime createdAt;
  final String summary;
  final bool flagged;

  const ReportModel({
    required this.reportId,
    required this.createdAt,
    required this.summary,
    required this.flagged,
  });

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    return ReportModel(
      reportId:  json['reportId']  as String? ?? json['id'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      summary:   json['summary']   as String? ?? '',
      flagged:   json['flagged']   as bool?   ?? false,
    );
  }
}
