import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/app_colors.dart';
import '../cubit/analytics_cubit.dart';
import '../cubit/reports_cubit.dart';
import '../data/analytics_model.dart';
import '../data/report_model.dart';
import '../../safety_alerts/data/alert_model.dart';
import '../../safety_alerts/presentation/officer/incident_detail_view.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Analytics View — Officer Dashboard
// ─────────────────────────────────────────────────────────────────────────────

class AnalyticsView extends StatefulWidget {
  const AnalyticsView({
    super.key,
    required this.token,
    required this.userId,
  });

  final String token;
  final String userId;

  @override
  State<AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends State<AnalyticsView> {
  late final AnalyticsCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = AnalyticsCubit()..loadAnalytics(token: widget.token);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  // Colors sourced from AppColors (core/utils/app_colors.dart).

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: BlocProvider<AnalyticsCubit>.value(
        value: _cubit,
        child: BlocBuilder<AnalyticsCubit, AnalyticsState>(
          builder: (context, state) {
            if (state is AnalyticsLoading || state is AnalyticsInitial) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              );
            }
            if (state is AnalyticsError) {
              return _buildError(state.message);
            }
            if (state is AnalyticsLoaded) {
              return _buildContent(state);
            }
            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  // ── Error State ──────────────────────────────────────────────────────────────
  Widget _buildError(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFFFDAD6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.cloud_off_rounded,
                  size: 40, color: Color(0xFFBA1A1A)),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 20),
            _gradientButton(
              label: 'إعادة المحاولة',
              icon: Icons.refresh_rounded,
              onTap: () => _cubit.loadAnalytics(token: widget.token),
            ),
          ],
        ),
      ),
    );
  }

  // ── Main Content ─────────────────────────────────────────────────────────────
  Widget _buildContent(AnalyticsLoaded state) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────────────
          _buildHeader(),
          const SizedBox(height: 24),

          // ── Section: Total Violations (bento grid) ───────────────────────────
          _sectionLabel(Icons.bar_chart_rounded, 'إجمالي المخالفات'),
          const SizedBox(height: 12),
          _buildMetricsRow(state.stats),
          const SizedBox(height: 24),

          // ── Section: Compliance Donut ─────────────────────────────────────────
          _sectionLabel(Icons.donut_large_rounded, 'نسبة الامتثال'),
          const SizedBox(height: 12),
          _buildComplianceCard(state.stats),
          const SizedBox(height: 24),

          // ── Section: Key Insights ─────────────────────────────────────────────
          _sectionLabel(Icons.lightbulb_outline_rounded, 'أبرز المؤشرات'),
          const SizedBox(height: 12),
          _buildKeyInsightsCard(state.stats),
          const SizedBox(height: 24),

          // ── Section: Alerts Trend Chart ────────────────────────────────────
          _sectionLabel(Icons.trending_up_rounded, 'إحصائيات التنبيهات'),
          const SizedBox(height: 12),
          _buildTrendChartCard(state),
          const SizedBox(height: 24),

          // ── Section: User Alerts Leaderboard ─────────────────────────────────
          _sectionLabel(Icons.leaderboard_rounded, 'ملخص مخالفات العمال'),
          const SizedBox(height: 12),
          _buildUserAlertsSummary(state.stats),
          const SizedBox(height: 24),

          // ── Section: Critical Safety Events ──────────────────────────────────
          _sectionLabel(Icons.warning_amber_rounded, 'أحداث السلامة الحرجة'),
          const SizedBox(height: 12),
          _buildCriticalEvents(state.recentEvents),
        ],
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'لوحة التحليلات',
              style: GoogleFonts.notoKufiArabic(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'ملخص بيانات السلامة الميداني',
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        // Export Report — opens the reports bottom sheet
        GestureDetector(
          onTap: () => _showReportsSheet(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.download_rounded,
                    size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  'تصدير التقرير',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Metrics Row (3 cards) ────────────────────────────────────────────────────
  Widget _buildMetricsRow(OfficerDashboardStats stats) {
    return Row(
      children: [
        Expanded(
          child: _metricCard(
            icon: Icons.personal_injury_outlined,
            label: 'السقوط',
            value: stats.totalFalls.toString(),
            iconBg: const Color(0xFFFFDDB3),
            iconColor: const Color(0xFF7F5300),
            valueColor: const Color(0xFF7F5300),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _metricCard(
            icon: Icons.engineering_rounded,
            label: 'معدات الوقاية',
            value: stats.totalPPE.toString(),
            iconBg: const Color(0xFFFFDAD6),
            iconColor: const Color(0xFFBA1A1A),
            valueColor: const Color(0xFFBA1A1A),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _metricCard(
            icon: Icons.warning_amber_rounded,
            label: 'المناطق',
            value: stats.totalZone.toString(),
            iconBg: const Color(0xFFFFE0B2),
            iconColor: const Color(0xFFD97706),
            valueColor: const Color(0xFFD97706),
          ),
        ),
      ],
    );
  }

  Widget _metricCard({
    required IconData icon,
    required String label,
    required String value,
    required Color iconBg,
    required Color iconColor,
    required Color valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: GoogleFonts.manrope(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ── Compliance Donut ─────────────────────────────────────────────────────────
  Widget _buildComplianceCard(OfficerDashboardStats stats) {
    final compliancePercent = stats.compliancePercent;

    // Dynamic badge based on compliance level
    final String badgeLabel;
    final Color badgeBg;
    final Color badgeText;
    if (compliancePercent >= 0.90) {
      badgeLabel = '✓ ممتاز';
      badgeBg = AppColors.primarySurface;
      badgeText = const Color(0xFF004881);
    } else if (compliancePercent >= 0.70) {
      badgeLabel = '⚠ جيد';
      badgeBg = const Color(0xFFFFDDB3);
      badgeText = const Color(0xFF7F5300);
    } else {
      badgeLabel = '✗ يحتاج تحسين';
      badgeBg = const Color(0xFFFFDAD6);
      badgeText = const Color(0xFFBA1A1A);
    }

    return _bentoCard(
      child: Row(
        children: [
          // Donut
          SizedBox(
            width: 90,
            height: 90,
            child: CustomPaint(
              painter: _DonutPainter(
                value: compliancePercent,
                trackColor: const Color(0xFFECEEF0),
                fillColor: AppColors.primary,
              ),
              child: Center(
                child: Text(
                  stats.compliancePercentageString,
                  style: GoogleFonts.manrope(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'نسبة الامتثال الحالية',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'معدل الامتثال لمعدات الحماية الشخصية عبر جميع المنشآت الخاضعة للمراقبة.',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textTertiary,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badgeLabel,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: badgeText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Key Insights Card ────────────────────────────────────────────────────────
  Widget _buildKeyInsightsCard(OfficerDashboardStats stats) {
    return _bentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _insightRow(
            icon: Icons.person_rounded,
            iconBg: const Color(0xFFFFDAD6),
            iconColor: const Color(0xFFBA1A1A),
            label: 'أكثر المستخدمين مخالفةً',
            value: stats.topAlertUser,
          ),
          const SizedBox(height: 16),
          _insightRow(
            icon: Icons.calendar_today_rounded,
            iconBg: AppColors.primarySurface,
            iconColor: AppColors.primary,
            label: 'أكثر الأيام ازدحاماً',
            value: stats.busiestDay,
          ),
          const SizedBox(height: 16),
          _insightRow(
            icon: Icons.category_rounded,
            iconBg: const Color(0xFFFFDDB3),
            iconColor: const Color(0xFF7F5300),
            label: 'النوع الأكثر شيوعاً',
            value: stats.mostFrequentType,
          ),
        ],
      ),
    );
  }

  Widget _insightRow({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
              Text(
                value,
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Alerts Trend Chart Card ────────────────────────────────────────────────
  Widget _buildTrendChartCard(AnalyticsLoaded state) {
    final data = state.activeChartData;

    return _bentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: title + segmented toggle
          Row(
            children: [
              Expanded(
                child: Text(
                  'اتجاه التنبيهات',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              SizedBox(
                width: 200,
                child: CupertinoSlidingSegmentedControl<ChartPeriod>(
                  groupValue: state.chartPeriod,
                  backgroundColor: const Color(0xFFECEEF0),
                  thumbColor: Colors.white,
                  padding: const EdgeInsets.all(2),
                  children: {
                    ChartPeriod.daily: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      child: Text('يومي',
                          style: GoogleFonts.cairo(
                              fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                    ChartPeriod.weekly: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      child: Text('أسبوعي',
                          style: GoogleFonts.cairo(
                              fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                    ChartPeriod.monthly: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      child: Text('شهري',
                          style: GoogleFonts.cairo(
                              fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  },
                  onValueChanged: (period) {
                    if (period != null) {
                      _cubit.setChartPeriod(period);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Chart or empty state
          if (data.isEmpty)
            SizedBox(
              height: 160,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.insert_chart_outlined_rounded,
                        size: 32, color: AppColors.textMuted.withValues(alpha: 0.5)),
                    const SizedBox(height: 8),
                    Text(
                      'لا توجد بيانات كافية',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 200,
              child: _buildBarChart(data),
            ),
        ],
      ),
    );
  }

  Widget _buildBarChart(List<StatDataPoint> data) {
    final maxY = data
        .fold<int>(0, (prev, e) => e.count > prev ? e.count : prev)
        .toDouble();
    final topY = maxY == 0 ? 5.0 : (maxY * 1.25).ceilToDouble();

    return BarChart(
      BarChartData(
        maxY: topY,
        minY: 0,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (topY / 4).clamp(1, double.infinity),
          getDrawingHorizontalLine: (value) => const FlLine(
            color: Color(0xFFECEEF0),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: (topY / 4).clamp(1, double.infinity),
              getTitlesWidget: (value, meta) {
                if (value == topY) return const SizedBox.shrink();
                return Text(
                  value.toInt().toString(),
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                );
              },
            ),
          ),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= data.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _shortLabel(data[idx].label),
                    style: GoogleFonts.inter(
                      fontSize: 9,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            tooltipRoundedRadius: 8,
            getTooltipItem: (group, groupIdx, rod, rodIdx) {
              final label =
                  groupIdx < data.length ? data[groupIdx].label : '';
              return BarTooltipItem(
                '$label\n',
                GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
                children: [
                  TextSpan(
                    text: rod.toY.toInt().toString(),
                    style: GoogleFonts.manrope(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        barGroups: List.generate(data.length, (i) {
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: data[i].count.toDouble(),
                width: data.length > 7 ? 12 : 20,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(6)),
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  static const _monthNames = {
    '01': 'January', '02': 'February', '03': 'March',
    '04': 'April',   '05': 'May',      '06': 'June',
    '07': 'July',    '08': 'August',   '09': 'September',
    '10': 'October', '11': 'November', '12': 'December',
  };

  /// Shorten a date label for chart X-axis display.
  /// "2026-04-07" → "April 07",  "2026-14" → "W14",  "2026-04" → "April"
  String _shortLabel(String label) {
    final parts = label.split('-');
    if (parts.length == 3) {
      final month = _monthNames[parts[1]] ?? parts[1];
      return '$month ${parts[2]}';
    }
    if (parts.length == 2 && parts[1].length <= 2) {
      return _monthNames[parts[1]] ?? parts[1];
    }
    if (parts.length == 2) return 'W${parts[1]}';
    return label;
  }

  // ── User Alerts Leaderboard ──────────────────────────────────────────────────
  Widget _buildUserAlertsSummary(OfficerDashboardStats stats) {
    final list = stats.userAlertsSummary;

    if (list.isEmpty) {
      return _bentoCard(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'لا توجد بيانات مستخدمين حالياً',
              style: GoogleFonts.cairo(
                fontSize: 13,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ),
      );
    }

    final maxCount = list.first.count; // list is sorted desc by model

    return _bentoCard(
      child: Column(
        children: List.generate(list.length, (index) {
          final item = list[index];
          final fraction = maxCount > 0 ? item.count / maxCount : 0.0;
          final isTop = index == 0;

          return Padding(
            padding: EdgeInsets.only(bottom: index < list.length - 1 ? 18 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Rank badge
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: isTop
                            ? const Color(0xFFFFDDB3)
                            : const Color(0xFFECEEF0),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${index + 1}',
                          style: GoogleFonts.manrope(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: isTop
                                ? const Color(0xFF7F5300)
                                : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.username,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${item.count}',
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color:
                            isTop ? const Color(0xFFBA1A1A) : AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFECEEF0),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isTop ? const Color(0xFFBA1A1A) : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // ── Critical Safety Events ───────────────────────────────────────────────────
  Widget _buildCriticalEvents(List<AlertModel> events) {
    if (events.isEmpty) {
      return _bentoCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: AppColors.primarySurface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline_rounded,
                    size: 28, color: AppColors.primary),
              ),
              const SizedBox(height: 12),
              Text(
                'لا توجد أحداث حرجة حديثة',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: events
          .map((alert) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildEventCard(alert),
              ))
          .toList(),
    );
  }

  Widget _buildEventCard(AlertModel alert) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => IncidentDetailView(
              alert: alert,
              token: widget.token,
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.textPrimary.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail
            SizedBox(
              width: 90,
              height: 90,
              child: _resolveEventImage(alert),
            ),

            // Details
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Type chip
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: alert.typeBgColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(alert.typeIcon,
                              size: 11, color: alert.typeColor),
                          const SizedBox(width: 4),
                          Text(
                            alert.rawType.toUpperCase(),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: alert.typeColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Worker name
                    Text(
                      alert.name.isEmpty ? 'عامل غير معروف' : alert.name,
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),

                    // Message excerpt
                    Text(
                      alert.message,
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        color: AppColors.textTertiary,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Time-ago
                    Row(
                      children: [
                        const Icon(Icons.access_time_rounded,
                            size: 12, color: Color(0xFF717880)),
                        const SizedBox(width: 4),
                        Text(
                          _timeAgo(alert.timestamp),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.chevron_left_rounded,
                            size: 16, color: Color(0xFF717880)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  Widget _resolveEventImage(AlertModel alert) {
    if (alert.imgImage != null && alert.imgImage!.isNotEmpty) {
      Uint8List? bytes;
      try {
        bytes = base64Decode(alert.imgImage!);
      } catch (_) {}
      if (bytes != null) {
        return Image.memory(bytes, fit: BoxFit.cover, width: 90, height: 90);
      }
    }
    // Placeholder
    return Container(
      color: const Color(0xFFECEEF0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.videocam_off_outlined,
              size: 24, color: Color(0xFF717880)),
          const SizedBox(height: 4),
          Text(
            'لا توجد\nصورة',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 9,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  /// Returns a human-readable "time ago" string in Arabic/English.
  String _timeAgo(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp.toLocal());

    if (diff.inSeconds < 60) return 'منذ لحظات';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} د';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} س';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
    return 'منذ ${(diff.inDays / 7).floor()} أسبوع';
  }

  Widget _bentoCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionLabel(IconData icon, String title) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primarySurface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: AppColors.primary),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: GoogleFonts.notoKufiArabic(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _gradientButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.primaryLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Reports Bottom Sheet ────────────────────────────────────────────────────

  void _showReportsSheet() {
    final reportsCubit = ReportsCubit()..loadReports(token: widget.token);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider<ReportsCubit>.value(
        value: reportsCubit,
        child: _ReportsSheetBody(
          token: widget.token,
          onDispose: () => reportsCubit.close(),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reports Bottom Sheet Body (extracted StatefulWidget)
// ─────────────────────────────────────────────────────────────────────────────

class _ReportsSheetBody extends StatefulWidget {
  const _ReportsSheetBody({required this.token, required this.onDispose});
  final String token;
  final VoidCallback onDispose;

  @override
  State<_ReportsSheetBody> createState() => _ReportsSheetBodyState();
}

class _ReportsSheetBodyState extends State<_ReportsSheetBody> {

  static const _monthNamesAr = {
    0:  'الكل',
    1:  'يناير',    2:  'فبراير',  3:  'مارس',
    4:  'أبريل',    5:  'مايو',    6:  'يونيو',
    7:  'يوليو',    8:  'أغسطس',  9:  'سبتمبر',
    10: 'أكتوبر',  11: 'نوفمبر',  12: 'ديسمبر',
  };

  late int _selectedYear;
  int _selectedMonth = 0; // 0 = all months

  @override
  void initState() {
    super.initState();
    _selectedYear = DateTime.now().year;
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  /// Computes from/to based on selected year+month and re-fetches.
  void _fetchFiltered() {
    String from;
    String to;

    if (_selectedMonth == 0) {
      // Full year
      from = '$_selectedYear-01-01';
      to   = '$_selectedYear-12-31';
    } else {
      // Specific month — compute last day
      final lastDay = DateTime(_selectedYear, _selectedMonth + 1, 0).day;
      final mm = _selectedMonth.toString().padLeft(2, '0');
      from = '$_selectedYear-$mm-01';
      to   = '$_selectedYear-$mm-$lastDay';
    }

    context.read<ReportsCubit>().loadReports(
      token: widget.token,
      from: from,
      to: to,
    );
  }

  String _formatDate(DateTime d) {
    final month = _monthNamesAr[d.month] ?? '';
    return '$month ${d.day}, ${d.year}';
  }
  /// Reusable styled dropdown for filters.
  Widget _filterDropdown<T>({
    required IconData icon,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE4E7EB)),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                isDense: true,
                isExpanded: true,
                icon: const Icon(Icons.keyboard_arrow_down_rounded,
                    size: 18, color: AppColors.textMuted),
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                items: items,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (ctx, scrollController) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF8F9FB),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            // ── Drag handle ──
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD0D5DD),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // ── Header ──
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.primaryLight],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.description_rounded,
                        size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'التقارير المتاحة',
                          style: GoogleFonts.notoKufiArabic(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'اختر تقريراً لتحميله',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECEEF0),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.close_rounded,
                          size: 18, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE4E7EB)),

            // ── Year & Month Filter ──
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  // Year picker
                  Expanded(
                    child: _filterDropdown<int>(
                      icon: Icons.calendar_today_rounded,
                      value: _selectedYear,
                      items: List.generate(5, (i) {
                        final y = DateTime.now().year - i;
                        return DropdownMenuItem(value: y, child: Text('$y'));
                      }),
                      onChanged: (v) {
                        if (v != null && v != _selectedYear) {
                          setState(() => _selectedYear = v);
                          _fetchFiltered();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Month picker
                  Expanded(
                    child: _filterDropdown<int>(
                      icon: Icons.date_range_rounded,
                      value: _selectedMonth,
                      items: List.generate(13, (i) {
                        return DropdownMenuItem(
                          value: i,
                          child: Text(_monthNamesAr[i] ?? ''),
                        );
                      }),
                      onChanged: (v) {
                        if (v != null && v != _selectedMonth) {
                          setState(() => _selectedMonth = v);
                          _fetchFiltered();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            // ── Body ──
            Expanded(
              child: BlocBuilder<ReportsCubit, ReportsState>(
                builder: (ctx, state) {
                  if (state is ReportsLoading) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.primary),
                    );
                  }
                  if (state is ReportsError) {
                    return _buildSheetError(ctx, state.message);
                  }

                  // Extract reports + openedIds from any loaded-family state
                  List<ReportModel> reports = [];
                  Set<String> openedIds = {};
                  String? downloadingId;

                  if (state is ReportsLoaded) {
                    reports = state.reports;
                    openedIds = state.openedIds;
                  } else if (state is DownloadingReport) {
                    reports = state.reports;
                    openedIds = state.openedIds;
                    downloadingId = state.downloadingId;
                  } else if (state is DownloadSuccess) {
                    reports = state.reports;
                    openedIds = state.openedIds;
                  }

                  if (reports.isEmpty) {
                    return _buildSheetEmpty();
                  }

                  return ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    itemCount: reports.length,
                    itemBuilder: (_, i) => _buildReportTile(
                      ctx,
                      reports[i],
                      isLatest: i == 0,
                      isNew: reports[i].flagged &&
                          !openedIds.contains(reports[i].reportId),
                      isDownloading: downloadingId == reports[i].reportId,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportTile(
    BuildContext ctx,
    ReportModel report, {
    required bool isLatest,
    required bool isNew,
    required bool isDownloading,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: isDownloading
            ? null
            : () => ctx
                .read<ReportsCubit>()
                .downloadAndOpen(token: widget.token, reportId: report.reportId),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: isLatest
                ? Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 1.5)
                : null,
            boxShadow: [
              BoxShadow(
                color: AppColors.textPrimary.withValues(alpha: 0.05),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // Icon
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isLatest
                      ? const Color(0xFFD3E4FF)
                      : const Color(0xFFECEEF0),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.picture_as_pdf_rounded,
                  size: 22,
                  color: isLatest ? AppColors.primary : AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 14),

              // Text content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badges row
                    Row(
                      children: [
                        if (isLatest)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppColors.primary, AppColors.primaryLight],
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'الأحدث',
                              style: GoogleFonts.cairo(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        if (isNew)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFDAD6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFBA1A1A),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'جديد',
                                  style: GoogleFonts.cairo(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFBA1A1A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    if (isLatest || isNew) const SizedBox(height: 6),

                    // Summary
                    Text(
                      report.summary.isNotEmpty
                          ? report.summary
                          : 'تقرير ${_formatDate(report.createdAt)}',
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),

                    // Date
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_rounded,
                            size: 12, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(report.createdAt),
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Download action
              const SizedBox(width: 8),
              if (isDownloading)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.primary,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECEEF0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.download_rounded,
                      size: 18, color: AppColors.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSheetEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFFD3E4FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.folder_open_rounded,
                  size: 32, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              'لا توجد تقارير متاحة حالياً',
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheetError(BuildContext ctx, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFDAD6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.cloud_off_rounded,
                  size: 32, color: Color(0xFFBA1A1A)),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () => ctx
                  .read<ReportsCubit>()
                  .loadReports(token: widget.token),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'إعادة المحاولة',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────────────────────
//  Donut Chart Painter
// ─────────────────────────────────────────────────────────────────────────────

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.value,
    required this.trackColor,
    required this.fillColor,
  });

  final double value; // 0.0 – 1.0
  final Color trackColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.14;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Track (full circle)
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);

    // Value arc — starts at top (−π/2)
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * value.clamp(0.0, 1.0),
      false,
      fillPaint,
    );
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.value != value ||
      old.trackColor != trackColor ||
      old.fillColor != fillColor;
}
