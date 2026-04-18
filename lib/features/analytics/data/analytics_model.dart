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

/// Full payload returned by GET /api/dashboard/officer.
class OfficerDashboardStats {
  final int totalFalls;
  final int totalPPE;
  final int totalZone;
  final String topAlertUser;
  final String busiestDay;
  final String mostFrequentType;
  final List<UserAlertSummary> userAlertsSummary;

  const OfficerDashboardStats({
    required this.totalFalls,
    required this.totalPPE,
    required this.totalZone,
    required this.topAlertUser,
    required this.busiestDay,
    required this.mostFrequentType,
    required this.userAlertsSummary,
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

    return OfficerDashboardStats(
      totalFalls:        falls,
      totalPPE:          ppe,
      totalZone:         zone,
      topAlertUser:      json['topAlertUser']      as String? ?? '—',
      busiestDay:        json['busiestDay']         as String? ?? '—',
      mostFrequentType:  json['mostFrequentType']   as String? ?? '—',
      userAlertsSummary: summary,
    );
  }
}
