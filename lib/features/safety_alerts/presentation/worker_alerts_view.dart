import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class WorkerAlertsView extends StatelessWidget {
  const WorkerAlertsView({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Section ──────────────────────────────────────────
          Row(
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'الكل آمن',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF48626E),
                      ),
                    ),
                    Text(
                      'الوردية 04',
                      style: GoogleFonts.cairo(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF005EA4),
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // ── Alert Card 1: Missing Helmet ────────────────────────────
          _buildAlertBox(
            badgeText: 'حرج',
            badgeBgColor: const Color(0xFFFFDAD6),
            badgeTextColor: const Color(0xFFBA1A1A),
            time: '08:42 ص',
            showUnreadDot: true,
            iconData: Icons.engineering_rounded,
            iconBgColor: const Color(0xFFFFDAD6),
            iconColor: const Color(0xFFBA1A1A),
            title: 'خوذة مفقودة',
            body:
                'تحذير: تم رصدك في المنطقة B-4 (منطقة التحميل) بدون الخوذة المطلوبة. يرجى التأكد من ارتداء جميع معدات الوقاية الشخصية.',
            showAcknowledgeButton: true,
          ),
          const SizedBox(height: 16),

          // ── Alert Card 2: Restricted Zone Approach ──────────────────
          _buildAlertBox(
            badgeText: 'تحذير',
            badgeBgColor: const Color(0xFFFFE0B2),
            badgeTextColor: const Color(0xFFD97706),
            time: '09:15 ص',
            showUnreadDot: true,
            iconData: Icons.warning_amber_rounded,
            iconBgColor: const Color(0xFFFFE0B2),
            iconColor: const Color(0xFFD97706),
            title: 'الاقتراب من منطقة محظورة',
            body:
                'تحذير: لقد اقتربت من منطقة محظورة (محطة الجهد العالي 02). يرجى الابتعاد عن هذه المنطقة لسلامتك.',
            showAcknowledgeButton: true,
          ),
          const SizedBox(height: 24),

          // ── Flat Row 3: PPE Audit ──────────────────────────────────
          _buildFlatAlertRow(
            title: 'تدقيق معدات السلامة: الطابق 3',
            body: 'تم التحقق من جميع العمال مع سترات وخوذات.',
            time: '10:02 ص',
            iconData: Icons.check_rounded,
            iconColor: const Color(0xFF005EA4),
            iconBgColor: const Color(0xFFD3E4FF),
          ),
          const SizedBox(height: 40),

          // ── Footer ──────────────────────────────────────────────────
          Center(
            child: Text(
              'محطة الامتثال الصناعي الإصدار 4.02',
              style: GoogleFonts.cairo(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFB0B7C0),
                letterSpacing: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertBox({
    required String badgeText,
    required Color badgeBgColor,
    required Color badgeTextColor,
    required String time,
    required bool showUnreadDot,
    required IconData iconData,
    required Color iconBgColor,
    required Color iconColor,
    required String title,
    required String body,
    required bool showAcknowledgeButton,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon Container
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(iconData, size: 28, color: iconColor),
          ),
          const SizedBox(width: 16),

          // Content Column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Badge & Time
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: badgeBgColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.cairo(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: badgeTextColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          time,
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF48626E),
                          ),
                        ),
                        if (showUnreadDot) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF005EA4),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Title
                Text(
                  title,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),

                // Body text
                Text(
                  body,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF48626E),
                    height: 1.6,
                  ),
                ),
                if (showAcknowledgeButton) ...[
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () {},
                    child: Text(
                      'تأكيد المعرفة',
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF005EA4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFlatAlertRow({
    required String title,
    required String body,
    required String time,
    required IconData iconData,
    required Color iconColor,
    required Color iconBgColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Circular Icon
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(iconData, size: 20, color: iconColor),
          ),
          const SizedBox(width: 16),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF48626E),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Time
          Text(
            time,
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF48626E),
            ),
          ),
        ],
      ),
    );
  }
}
