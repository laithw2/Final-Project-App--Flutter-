import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../safety_alerts/cubit/alerts_notifier.dart';
import '../../safety_alerts/data/alert_model.dart';
import '../../safety_alerts/presentation/officer/incident_detail_view.dart';

/// Displays confirmed (history) alerts for the logged-in worker.
/// Driven by [AlertsNotifier]; supports type-based filtering.
class WorkerHistoryView extends StatelessWidget {
  const WorkerHistoryView({
    super.key,
    required this.notifier,
    required this.token,
  });

  final AlertsNotifier notifier;

  /// Threaded into the read-only incident detail so a worker can fetch the
  /// on-demand evidence image for a past violation.
  final String token;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AnimatedBuilder(
        animation: notifier,
        builder: (_, _) => _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final status = notifier.status;

    // ── Loading ──────────────────────────────────────────────────────────────
    if (status == AlertsStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF005EA4)),
      );
    }

    // ── Error ────────────────────────────────────────────────────────────────
    if (status == AlertsStatus.error) {
      return _buildError();
    }

    final filtered = notifier.filteredHistory;
    final total = notifier.confirmedHistory.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Top header ────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'سجل النشاط',
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: const Color(0xFF48626E),
                ),
              ),
              const SizedBox(height: 2),

              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'السجل التاريخي',
                    style: GoogleFonts.notoKufiArabic(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF191C1E),
                      height: 1.2,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD3E4FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$total نشاط',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF004881),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Stat strip ─────────────────────────────────────────────
              _buildStatStrip(notifier.confirmedHistory),
              const SizedBox(height: 20),

              // ── Safety Score card ──────────────────────────────────────
              _buildSafetyScoreCard(notifier.safetyScore),
              const SizedBox(height: 20),

              // ── Filter chips ───────────────────────────────────────────
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _chip(AlertHistoryFilter.all, 'الكل'),
                    const SizedBox(width: 8),
                    _chip(AlertHistoryFilter.ppe, 'معدات الوقاية'),
                    const SizedBox(width: 8),
                    _chip(AlertHistoryFilter.zone, 'منطقة'),
                    const SizedBox(width: 8),
                    _chip(AlertHistoryFilter.fall, 'سقوط'),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),

        // ── Scrollable history list ────────────────────────────────────
        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  itemCount: filtered.length,
                  itemBuilder: (context, i) => _buildTimelineEntry(
                    context,
                    filtered[i],
                    isLast: i == filtered.length - 1,
                  ),
                ),
        ),
      ],
    );
  }

  // ── Stat strip ────────────────────────────────────────────────────────────

  Widget _buildStatStrip(List<AlertModel> history) {
    final ppeCount = history.where((a) => a.type == AlertType.ppe).length;
    final zoneCount = history.where((a) => a.type == AlertType.zone).length;
    final fallCount = history.where((a) => a.type == AlertType.fall).length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _stat('الإجمالي', '${history.length}', const Color(0xFF005EA4)),
          _divider(),
          _stat('معدات', '$ppeCount', const Color(0xFFBA1A1A)),
          _divider(),
          _stat('منطقة', '$zoneCount', const Color(0xFFD97706)),
          _divider(),
          _stat('سقوط', '$fallCount', const Color(0xFF7F5300)),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: GoogleFonts.manrope(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF717880),
          ),
        ),
      ],
    ),
  );

  Widget _divider() => Container(
    width: 1,
    height: 32,
    color: const Color(0xFFC0C7D0).withValues(alpha: 0.4),
  );

  // ── Safety Score (computed from violation history) ──────────────────────

  Widget _buildSafetyScoreCard(int score) {
    // Dynamic feedback based on score tier
    final String feedbackText;
    final List<Color> gradientColors;

    if (score >= 80) {
      feedbackText = 'ممتاز — استمر في الأداء الرائع';
      gradientColors = const [Color(0xFF005EA4), Color(0xFF0077CE)];
    } else if (score >= 60) {
      feedbackText = 'جيد — حافظ على مستوى السلامة';
      gradientColors = const [Color(0xFF7F5300), Color(0xFFA96B00)];
    } else {
      feedbackText = 'يحتاج تحسين — التزم بمعايير السلامة';
      gradientColors = const [Color(0xFF93000A), Color(0xFFBA1A1A)];
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: gradientColors.first.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$score',
                style: GoogleFonts.manrope(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'درجة السلامة',
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.8),
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  feedbackText,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: score / 100,
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                    color: Colors.white,
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Filter chip ───────────────────────────────────────────────────────────

  Widget _chip(AlertHistoryFilter filter, String label) {
    return AnimatedBuilder(
      animation: notifier,
      builder: (_, _) {
        final isActive = notifier.historyFilter == filter;
        return GestureDetector(
          onTap: () => notifier.setHistoryFilter(filter),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: isActive ? const Color(0xFF005EA4) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF191C1E).withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : const Color(0xFF48626E),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── Timeline entry ────────────────────────────────────────────────────────

  Widget _buildTimelineEntry(
    BuildContext context,
    AlertModel entry, {
    required bool isLast,
  }) {
    return GestureDetector(
      onTap: () => _openDetail(context, entry),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Timeline column ────────────────────────────────────────────
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: entry.typeBgColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: entry.typeColor.withValues(alpha: 0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      entry.typeIcon,
                      size: 22,
                      color: entry.typeColor,
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              entry.typeColor.withValues(alpha: 0.3),
                              const Color(0xFFC0C7D0).withValues(alpha: 0.2),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                  if (isLast) const SizedBox(height: 8),
                ],
              ),
            ),
            const SizedBox(width: 14),

            // ── Card ───────────────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF191C1E).withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Badge + time
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: entry.typeBgColor,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              entry.typeArabic,
                              style: GoogleFonts.cairo(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: entry.typeColor,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                entry.formattedTime,
                                style: GoogleFonts.cairo(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF717880),
                                ),
                              ),
                              const SizedBox(width: 6),
                              // Confirmed check
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFD3E4FF),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 10,
                                  color: Color(0xFF005EA4),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Title
                      Text(
                        entry.typeArabic,
                        style: GoogleFonts.notoKufiArabic(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF191C1E),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Body
                      Text(
                        entry.message,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: const Color(0xFF48626E),
                          height: 1.6,
                        ),
                      ),

                      // Extra metadata
                      if (entry.type == AlertType.zone &&
                          entry.zoneId != null) ...[
                        const SizedBox(height: 6),
                        _infoRow(
                          Icons.location_on_outlined,
                          'المنطقة ${entry.zoneId}',
                        ),
                      ],
                      if (entry.type == AlertType.ppe &&
                          entry.missingItem != null) ...[
                        const SizedBox(height: 6),
                        _infoRow(Icons.label_outline, entry.missingItem!),
                      ],
                      if (entry.type == AlertType.fall &&
                          entry.severity != null) ...[
                        const SizedBox(height: 6),
                        _infoRow(Icons.warning_outlined, entry.severityArabic),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, AlertModel entry) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IncidentDetailView(
          alert: entry,
          token: token,
          showOfficerActions: false,
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 12, color: const Color(0xFF717880)),
      const SizedBox(width: 4),
      Text(
        text,
        style: GoogleFonts.cairo(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF717880),
        ),
      ),
    ],
  );

  // ── Empty state ───────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Color(0xFFD3E4FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.history_rounded,
              size: 40,
              color: Color(0xFF005EA4),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'لا توجد سجلات',
            style: GoogleFonts.notoKufiArabic(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF191C1E),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'لا توجد بيانات تطابق الفلتر المحدد.',
            style: GoogleFonts.cairo(
              fontSize: 14,
              color: const Color(0xFF717880),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFFFFDAD6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 36,
                color: Color(0xFFBA1A1A),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              notifier.errorMessage ??
                  'خطأ في الاتصال. تأكد من اتصالك بالإنترنت.',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: const Color(0xFF48626E),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
