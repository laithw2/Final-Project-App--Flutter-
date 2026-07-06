import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../cubit/alerts_notifier.dart';
import '../data/alert_model.dart';
import 'officer/incident_detail_view.dart';

/// Displays unconfirmed (active) alerts for the logged-in worker.
/// Driven by [AlertsNotifier]; receives [token] to call the confirm API.
class WorkerAlertsView extends StatelessWidget {
  const WorkerAlertsView({
    super.key,
    required this.notifier,
    required this.token,
  });

  final AlertsNotifier notifier;
  final String token;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: notifier,
      builder: (_, _) => _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final status = notifier.status;

    // ── Loading ──────────────────────────────────────────────────────────────
    if (status == AlertsStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF005EA4)),
      );
    }

    // ── Error ────────────────────────────────────────────────────────────────
    if (status == AlertsStatus.error) {
      return _buildError(context);
    }

    final alerts = notifier.activeAlerts;

    // Lazy list: alert cards are built on demand via SliverChildBuilderDelegate
    // instead of eagerly with `...alerts.map(...)` in a SingleChildScrollView.
    // Header, empty state, and footer ride along as separate slivers. Perf 2.5.
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          sliver: SliverToBoxAdapter(child: _buildHeader(alerts.length)),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 28)),

        // ── Empty state ─────────────────────────────────────────────────────
        if (alerts.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _buildEmptyState(),
            ),
          )
        else
          // ── Alert cards (lazy) ────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildAlertCard(context, alerts[index]),
                childCount: alerts.length,
              ),
            ),
          ),

        // ── Footer ──────────────────────────────────────────────────────────
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Center(
              child: Text(
                'محطة الامتثال الصناعي — الإصدار 4.02',
                style: GoogleFonts.cairo(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFB0B7C0),
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────────

  Widget _buildHeader(int count) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'إدارة السلامة',
              style: GoogleFonts.cairo(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: const Color(0xFF48626E),
              ),
            ),
            Text(
              'سجل التنبيهات',
              style: GoogleFonts.notoKufiArabic(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF191C1E),
                height: 1.2,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: count == 0
                  ? const Color(0xFFD3E4FF)
                  : const Color(0xFFFFDAD6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              count == 0 ? 'الكل آمن' : '$count تنبيه نشط',
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: count == 0
                    ? const Color(0xFF004881)
                    : const Color(0xFF93000A),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Alert card ─────────────────────────────────────────────────────────────

  Widget _buildAlertCard(BuildContext context, AlertModel alert) {
    final isConfirming = notifier.confirmingIds.contains(alert.alertId);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: () => _openDetail(context, alert),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Icon ──────────────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: alert.typeBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(alert.typeIcon, size: 28, color: alert.typeColor),
              ),
              const SizedBox(width: 16),

              // ── Content ───────────────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badge + time row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: alert.typeBgColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            alert.typeArabic,
                            style: GoogleFonts.cairo(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: alert.typeColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              alert.formattedTime,
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF48626E),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Unread dot
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF005EA4),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Title
                    Text(
                      alert.typeArabic,
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF191C1E),
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Message body
                    Text(
                      alert.message,
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF48626E),
                        height: 1.6,
                      ),
                    ),

                    // Extra details (PPE / ZONE / FALL)
                    if (alert.type == AlertType.ppe &&
                        alert.missingItem != null &&
                        alert.missingItem!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _buildDetailChip(Icons.label_outline, alert.missingItem!),
                    ],
                    if (alert.type == AlertType.zone &&
                        alert.zoneId != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailChip(
                        Icons.location_on_outlined,
                        'المنطقة ${alert.zoneId}',
                      ),
                    ],
                    if (alert.type == AlertType.fall &&
                        alert.severity != null) ...[
                      const SizedBox(height: 6),
                      _buildDetailChip(
                        Icons.warning_outlined,
                        alert.severityArabic,
                      ),
                    ],

                    const SizedBox(height: 16),

                    // ── Acknowledge button ──────────────────────────────────
                    GestureDetector(
                      onTap: isConfirming
                          ? null
                          : () => _onConfirm(context, alert.alertId),
                      child: isConfirming
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF005EA4),
                              ),
                            )
                          : Text(
                              'تأكيد المعرفة',
                              style: GoogleFonts.cairo(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF005EA4),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, AlertModel alert) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IncidentDetailView(
          alert: alert,
          token: token,
          showOfficerActions: false,
        ),
      ),
    );
  }

  Widget _buildDetailChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: const Color(0xFF717880)),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF717880),
          ),
        ),
      ],
    );
  }

  // ── Confirm action ─────────────────────────────────────────────────────────

  Future<void> _onConfirm(BuildContext context, String alertId) async {
    final success = await notifier.confirmAlert(token: token, alertId: alertId);

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'تم تأكيد التنبيه بنجاح'
              : 'فشل تأكيد التنبيه. حاول مجدداً.',
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
          textDirection: TextDirection.rtl,
        ),
        backgroundColor: success
            ? const Color(0xFF005EA4)
            : const Color(0xFFBA1A1A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ── Empty state ────────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: Color(0xFFD3E4FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                size: 40,
                color: Color(0xFF005EA4),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'لا توجد تنبيهات نشطة',
              style: GoogleFonts.notoKufiArabic(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF191C1E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'أنت ملتزم بجميع بروتوكولات السلامة. أحسنت!',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: const Color(0xFF717880),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Error state ─────────────────────────────────────────────────────────────

  Widget _buildError(BuildContext context) {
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
            const SizedBox(height: 20),
            // No retry here since we don't have token/username context —
            // pull-to-refresh / retry is handled by the parent screen.
          ],
        ),
      ),
    );
  }
}
