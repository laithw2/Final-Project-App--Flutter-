import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/user_model.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../../safety_alerts/cubit/alerts_notifier.dart';
import '../../safety_alerts/presentation/worker_alerts_view.dart';
import '../../worker_history/presentation/worker_history_view.dart';
import '../../zone_access/cubit/zone_access_notifier.dart';
import '../../zone_access/presentation/worker_zone_access_view.dart';
import '../../profile/presentation/profile_view.dart';

class WorkerHomeScreen extends StatefulWidget {
  const WorkerHomeScreen({super.key});

  @override
  State<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends State<WorkerHomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _alertsLoaded = false;
  late final AlertsNotifier _notifier;
  late final ZoneAccessNotifier _zoneNotifier;
  AppUser? _currentUser;

  late AnimationController _statusPulseController;
  late Animation<double> _statusPulseAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _notifier = AlertsNotifier();
    _zoneNotifier = ZoneAccessNotifier();

    // Pulse animation for the status dot
    _statusPulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _statusPulseAnimation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _statusPulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_alertsLoaded) {
      _alertsLoaded = true;
      _currentUser = ModalRoute.of(context)?.settings.arguments as AppUser?;
      final token = _currentUser?.token ?? '';
      final username = _currentUser?.username ?? '';
      final userId = _currentUser?.userId ?? '';

      // Connect to WebSocket for real-time alerts
      if (userId.isNotEmpty) {
        _notifier.connectWebSocket(userId: userId);
      }

      // Set up the notification tap callback → switch to alerts tab
      _notifier.onNotificationTap = () {
        setState(() => _selectedIndex = 1);
        InAppNotificationService.instance.markAlertsScreenActive();
      };

      // Load last alert for the home status card
      _notifier.loadLastAlert(token: token);
      // Load all alerts (splits into active/history)
      _notifier.loadAlerts(token: token, username: username);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final userId = _currentUser?.userId ?? '';
    if (userId.isEmpty) return;

    switch (state) {
      case AppLifecycleState.resumed:
        debugPrint('🔵 App resumed → reconnecting Worker WebSocket');
        _notifier.connectWebSocket(userId: userId);
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        debugPrint('🟡 App backgrounded → disconnecting Worker WebSocket');
        _notifier.disconnectWebSocket();
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    InAppNotificationService.instance.markAlertsScreenInactive();
    _statusPulseController.dispose();
    _notifier.dispose();
    _zoneNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final workerName = _currentUser?.displayName ?? 'أحمد العمري';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: Column(
          children: [
            // ── Header ──────────────────────────────
            _buildHeader(workerName),

            // ── Body ──────────────────────────────
            Expanded(child: _buildBody()),
          ],
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  // ════════════════════════════════════════
  //  HEADER (unified with Admin)
  // ════════════════════════════════════════
  Widget _buildHeader(String workerName) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 24, 12),
        child: Row(
          children: [
            Image.asset('images/logo.png', width: 32, height: 32),
            const SizedBox(width: 8),
            Text(
              'سلامتك',
              style: GoogleFonts.notoKufiArabic(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF005EA4),
              ),
            ),
            const Spacer(),
            // Notification bell
            Stack(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.notifications_outlined,
                    color: Color(0xFF717880),
                    size: 24,
                  ),
                  onPressed: () {},
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFBA1A1A),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: Color(0xFF717880)),
              onPressed: () {
                Navigator.pushReplacementNamed(context, '/login');
              },
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════
  //  BODY STATE
  // ════════════════════════════════════════
  Widget _buildBody() {
    final token = _currentUser?.token ?? '';
    switch (_selectedIndex) {
      case 0:
        return AnimatedBuilder(
          animation: _notifier,
          builder: (_, _) => _buildHomeView(),
        );
      case 1:
        return WorkerAlertsView(notifier: _notifier, token: token);
      case 2:
        return WorkerHistoryView(notifier: _notifier);
      case 3:
        return WorkerZoneAccessView(notifier: _zoneNotifier, token: token);
      case 4:
        return ProfileView(token: token);
      default:
        return Center(
          child: Text(
            'قريباً',
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF717880),
            ),
          ),
        );
    }
  }

  Widget _buildHomeView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          _buildStatusCard(),
          const SizedBox(height: 20),
          _buildSafeHoursCard(),
          const SizedBox(height: 20),
          _buildSafetyAwarenessSection(),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  //  STATUS CARD (matches Stitch design)
  // ════════════════════════════════════════
  Widget _buildStatusCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF4F7FB), Color(0xFFEDF2F8)],
          stops: [0.0, 0.5, 1.0],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
          width: 1,
        ),
        boxShadow: [
          // Ambient soft shadow
          BoxShadow(
            color: const Color(0xFF005EA4).withValues(alpha: 0.04),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 0),
          ),
          // Directional shadow
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          // Bottom glow
          BoxShadow(
            color: const Color(0xFF005EA4).withValues(alpha: 0.03),
            blurRadius: 40,
            spreadRadius: -4,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          // LIVE MONITORING ACTIVE badge
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedBuilder(
                animation: _statusPulseAnimation,
                builder: (_, _) {
                  return Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(
                        0xFF22C55E,
                      ).withValues(alpha: _statusPulseAnimation.value),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF22C55E).withValues(
                            alpha: 0.4 * _statusPulseAnimation.value,
                          ),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              Text(
                'المراقبة المباشرة نشطة',
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF48626E),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Status: Compliant
          Text(
            'الحالة:',
            style: GoogleFonts.notoKufiArabic(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF191C1E),
              height: 1.2,
            ),
          ),
          Text(
            _notifier.isCompliant ? 'ملتزم' : 'غير ملتزم',
            style: GoogleFonts.notoKufiArabic(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: _notifier.isCompliant
                  ? const Color(0xFF005EA4)
                  : const Color(0xFFBA1A1A),
              height: 1.1,
            ),
          ),
          const SizedBox(height: 12),

          // Description
          Text(
            'بروتوكولات السلامة الخاصة بك متوافقة حاليًا مع متطلبات الموقع.\nاستمر في العمل الرائع.',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF48626E),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),

          // Checkmark icon with ring
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer ring
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFDDE3EA),
                      width: 3,
                    ),
                  ),
                ),
                // Inner blue circle with checkmark
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF005EA4),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF005EA4).withValues(alpha: 0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                // Small shield badge (top-right)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF191C1E).withValues(alpha: 0.1),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      size: 13,
                      color: Color(0xFF7F5300),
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

  // ════════════════════════════════════════
  //  SAFE-HOURS COUNTER (matches Stitch design)
  // ════════════════════════════════════════
  Widget _buildSafeHoursCard() {
    // Read live value from the notifier (computed from lastAlert.timestamp)
    final formattedHours = _formatNumber(_notifier.safetyHours);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF4F7FB), Color(0xFFEDF2F8)],
          stops: [0.0, 0.5, 1.0],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
          width: 1,
        ),
        boxShadow: [
          // Ambient soft shadow
          BoxShadow(
            color: const Color(0xFF005EA4).withValues(alpha: 0.04),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 0),
          ),
          // Directional shadow
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
          // Bottom glow
          BoxShadow(
            color: const Color(0xFF005EA4).withValues(alpha: 0.03),
            blurRadius: 40,
            spreadRadius: -4,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: title + icon
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'عداد ساعات\nالأمان',
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF191C1E),
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'عمليات متواصلة بدون حوادث سلامة',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF005EA4),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFD3E4FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.timer_outlined,
                  size: 22,
                  color: Color(0xFF005EA4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Large counter number
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formattedHours,
                style: GoogleFonts.manrope(
                  fontSize: 52,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF005EA4),
                  letterSpacing: -2,
                  height: 1,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'ساعة',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0D1B2A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Stats row
          Row(
            children: [
              // Alerts Today
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تنبيهات اليوم',
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF717880),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '0',
                      style: GoogleFonts.manrope(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                  ],
                ),
              ),
              // Last Incident
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'آخر حادثة',
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF717880),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'لا يوجد',
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Zone Status
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'حالة المنطقة',
                style: GoogleFonts.cairo(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF717880),
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'آمنة',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF191C1E),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Format number with comma separators (e.g., 1248 → 1,248)
  String _formatNumber(int number) {
    final str = number.toString();
    final result = StringBuffer();
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) result.write(',');
      result.write(str[i]);
    }
    return result.toString();
  }

  // ════════════════════════════════════════
  //  SAFETY AWARENESS SECTION
  // ════════════════════════════════════════
  Widget _buildSafetyAwarenessSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD3E4FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.health_and_safety_outlined,
                    size: 18,
                    color: Color(0xFF005EA4),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'الوعي بالسلامة',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () {},
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF005EA4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
              child: Text(
                'عرض الدليل',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF005EA4),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Tip of the Day
        _buildTipCard(
          icon: Icons.lightbulb_outline_rounded,
          iconColor: const Color(0xFF7F5300),
          iconBg: const Color(0xFFFFDDB3),
          tag: 'نصيحة اليوم',
          tagColor: const Color(0xFF7F5300),
          tagBg: const Color(0xFFFFF3E0),
          title: 'نصيحة السلامة',
          body:
              'تأكد من أن سترتك العاكسة نظيفة ومرئية من مسافة 100 متر على الأقل في الإضاءة المنخفضة.',
        ),
        const SizedBox(height: 14),

        // Zone Alert
        _buildTipCard(
          icon: Icons.warning_amber_rounded,
          iconColor: const Color(0xFFBA1A1A),
          iconBg: const Color(0xFFFFDAD6),
          tag: 'تنبيه المنطقة',
          tagColor: const Color(0xFFBA1A1A),
          tagBg: const Color(0xFFFFDAD6),
          title: 'صيانة منطقة B4',
          body:
              'صيانة مجدولة في المنطقة B4 من 14:00 إلى 16:00. يلزم ارتداء واقيات الأذن.',
          hasAction: true,
          actionLabel: 'عرض التفاصيل',
        ),
      ],
    );
  }

  Widget _buildTipCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String tag,
    required Color tagColor,
    required Color tagBg,
    required String title,
    required String body,
    bool hasAction = false,
    String actionLabel = '',
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  tag,
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: tagColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.notoKufiArabic(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF191C1E),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF48626E),
              height: 1.6,
            ),
          ),
          if (hasAction) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () {},
              child: Text(
                actionLabel,
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF005EA4),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  //  BOTTOM NAVIGATION (unified with Admin)
  // ════════════════════════════════════════
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                icon: Icons.home_outlined,
                activeIcon: Icons.home_rounded,
                label: 'الرئيسية',
                index: 0,
              ),
              _buildNavItem(
                icon: Icons.notifications_outlined,
                activeIcon: Icons.notifications_rounded,
                label: 'التنبيهات',
                index: 1,
              ),
              _buildNavItem(
                icon: Icons.history_outlined,
                activeIcon: Icons.history_rounded,
                label: 'السجل',
                index: 2,
              ),
              _buildNavItem(
                icon: Icons.location_on_outlined,
                activeIcon: Icons.location_on_rounded,
                label: 'المناطق',
                index: 3,
              ),
              _buildNavItem(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'الملف',
                index: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
  }) {
    final isActive = _selectedIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedIndex = index);
        // Track when user is on the alerts tab
        if (index == 1) {
          InAppNotificationService.instance.markAlertsScreenActive();
        } else {
          InAppNotificationService.instance.markAlertsScreenInactive();
        }
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? const Color(0xFF005EA4).withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isActive ? activeIcon : icon,
              color: isActive
                  ? const Color(0xFF005EA4)
                  : const Color(0xFF717880),
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive
                    ? const Color(0xFF005EA4)
                    : const Color(0xFF717880),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
