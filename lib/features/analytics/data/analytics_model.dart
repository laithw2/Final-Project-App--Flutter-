// ─────────────────────────────────────────────────────────────────────────────
//  Analytics Models — Officer Dashboard Stats
// ─────────────────────────────────────────────────────────────────────────────

/// One row in the per-user violation leaderboard returned by the API.
class UserAlertSummary {
  final String username;
  final int count;

  const UserAlertSummary({required this.username, required this.count});

  factory UserAlertSummary.fromJson(Map<String, dynamic> json) {
    return UserAlertSummary(
      username: json['username'] as String? ?? json['name'] as String? ?? '',
      count:    (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

/// A single data point for daily / weekly / monthly stats charts.
class StatDataPoint {
  final String label;
  final int count;

  const StatDataPoint({required this.label, required this.count});

  factory StatDataPoint.fromJson(Map<String, dynamic> json) {
    return StatDataPoint(
      label: json['label'] as String? ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

/// Full payload returned by GET /api/dashboard/officerDashboard.
class OfficerDashboardStats {
  final int totalFalls;
  final int totalPPE;
  final int totalZone;
  final String topAlertUser;
  final String busiestDay;
  final String mostFrequentType;
  final List<UserAlertSummary> userAlertsSummary;
  final List<StatDataPoint> dailyStats;
  final List<StatDataPoint> weeklyStats;
  final List<StatDataPoint> monthlyStats;

  const OfficerDashboardStats({
    required this.totalFalls,
    required this.totalPPE,
    required this.totalZone,
    required this.topAlertUser,
    required this.busiestDay,
    required this.mostFrequentType,
    required this.userAlertsSummary,
    this.dailyStats = const [],
    this.weeklyStats = const [],
    this.monthlyStats = const [],
  });

  factory OfficerDashboardStats.fromJson(Map<String, dynamic> json) {
    // Parse optional "violations" or top-level counts
    final int falls = (json['totalFalls'] as num?)?.toInt() ??
        (json['falls'] as num?)?.toInt() ?? 0;
    final int ppe   = (json['totalPPE'] as num?)?.toInt() ??
        (json['ppe'] as num?)?.toInt() ?? 0;
    final int zone  = (json['totalZone'] as num?)?.toInt() ??
        (json['zone'] as num?)?.toInt() ?? 0;

    // The API returns userAlertsSummary as a Map<String, int>:
    //   { "mohammadnemer": 48, "wesam": 1, "Laith At": 8 }
    // We convert each entry to a UserAlertSummary and sort descending.
    final rawMap = json['userAlertsSummary'] as Map<String, dynamic>?
        ?? json['userSummary'] as Map<String, dynamic>?
        ?? <String, dynamic>{};
    final summary = rawMap.entries
        .map((e) => UserAlertSummary(
              username: e.key,
              count: (e.value as num?)?.toInt() ?? 0,
            ))
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count)); // highest first

    // Parse stat arrays — default to empty list if null / not a list.
    List<StatDataPoint> parseStats(dynamic raw) {
      if (raw == null || raw is! List) return [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map((e) => StatDataPoint.fromJson(e))
          .toList();
    }

    return OfficerDashboardStats(
      totalFalls:        falls,
      totalPPE:          ppe,
      totalZone:         zone,
      topAlertUser:      json['topAlertUser']      as String? ?? '—',
      busiestDay:        json['busiestDay']         as String? ?? '—',
      mostFrequentType:  json['mostFrequentType']   as String? ?? '—',
      userAlertsSummary: summary,
      dailyStats:        parseStats(json['dailyStats']),
      weeklyStats:       parseStats(json['weeklyStats']),
      monthlyStats:      parseStats(json['monthlyStats']),
    );
  }
}
