import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/models/user_model.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../../safety_alerts/cubit/officer_alerts_cubit.dart';
import '../../safety_alerts/presentation/officer/officer_alerts_view.dart';
import '../../analytics/presentation/analytics_view.dart';
import '../../profile/presentation/profile_view.dart';

class OfficerHomeScreen extends StatefulWidget {
  const OfficerHomeScreen({super.key});

  @override
  State<OfficerHomeScreen> createState() => _OfficerHomeScreenState();
}

class _OfficerHomeScreenState extends State<OfficerHomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _isGridLayout = false;
  AppUser? _currentUser;
  bool _cubitInitialised = false;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  /// Cubit owned at the dashboard level so the WebSocket stays alive
  /// across ALL tabs — not just the alerts tab.
  late final OfficerAlertsCubit _alertsCubit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _alertsCubit = OfficerAlertsCubit();

    // Pulse animation for the "Live Monitoring Active" dot
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cubitInitialised) {
      _cubitInitialised = true;
      _currentUser = ModalRoute.of(context)?.settings.arguments as AppUser?;

      final token  = _currentUser?.token  ?? '';
      final userId = _currentUser?.userId ?? '';

      // Load alerts and connect WebSocket ONCE at dashboard level
      _alertsCubit.loadAlerts(token: token);
      if (userId.isNotEmpty) {
        _alertsCubit.connectWebSocket(userId: userId);
      }

      // Notification tap → switch to alerts tab
      _alertsCubit.onNotificationTap = () {
        setState(() => _selectedIndex = 1);
        InAppNotificationService.instance.markAlertsScreenActive();
      };
    }
  }

  /// Manage WebSocket lifecycle on app foreground/background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    final userId = _currentUser?.userId ?? '';
    if (userId.isEmpty) return;

    switch (state) {
      case AppLifecycleState.resumed:
        debugPrint('🔵 App resumed → reconnecting Officer WebSocket');
        _alertsCubit.connectWebSocket(userId: userId);
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        debugPrint('🟡 App backgrounded → disconnecting Officer WebSocket');
        _alertsCubit.disconnectWebSocket();
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    InAppNotificationService.instance.markAlertsScreenInactive();
    _pulseController.dispose();
    _alertsCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: Column(
          children: [
            _buildTopAppBar(),
            Expanded(child: _buildBody()),
          ],
        ),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  // ════════════════════════════════════════
  //  APP BAR (Custom)
  // ════════════════════════════════════════
  Widget _buildTopAppBar() {
    final initials =
        _currentUser?.displayName.substring(0, 2).toUpperCase() ?? 'SO';

    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        bottom: 16,
        left: 24,
        right: 24,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F9FB),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.1), Colors.transparent],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(
                Icons.security_rounded,
                color: Color(0xFF005EA4), // Primary
                size: 32,
              ),
              const SizedBox(width: 8),
              Text(
                'سلامتك',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF005EA4),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Color(0xFFD3E4FF), // primary_container (approximated)
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  initials,
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF001C38),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                icon: const Icon(
                  Icons.logout_rounded,
                  color: Color(0xFF717880),
                ),
                onPressed: () {
                  Navigator.pushReplacementNamed(context, '/login');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  //  BODY ROUTING
  // ════════════════════════════════════════
  Widget _buildBody() {
    final token  = _currentUser?.token  ?? '';
    final userId = _currentUser?.userId ?? '';

    switch (_selectedIndex) {
      case 0:
        return _buildOfficerHomeView();
      case 1:
        // Officer Alerts — uses the dashboard-owned cubit (WebSocket persists)
        return BlocProvider.value(
          value: _alertsCubit,
          child: OfficerAlertsView(
            token: token,
            cubit: _alertsCubit,
          ),
        );
      case 3:
        // Officer Analytics — dual-source dashboard
        return AnalyticsView(token: token, userId: userId);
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

  // ════════════════════════════════════════
  //  HOME VIEW (Index 0)
  // ════════════════════════════════════════
  Widget _buildOfficerHomeView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Stats & Title
          _buildLiveMonitoringHeader(),
          const SizedBox(height: 32),

          // Feeds Layout
          _buildFeedsList(),

          const SizedBox(height: 32),

          // System Summary (Requested specific 3 cards)
          _buildSystemSummary(),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildFeedsList() {
    final feed1 = _buildCCTVFeed(
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCXTv60PzC8pPBvw-Zzl76XKBHqxfSXjVXFdrs_Hot-45YJIDLOdNRSOLEHQLlnRdV1k9Oj_RRG6-2760R0Qa5yDmbsDZlsu1wnd89bFcdwM6cK8HasgNPsV-1IpvvF6ehm7HH0rV_qLY3wNITHh9jrDIE6Gij2lscJFbmvDh82P8IjbauZtKdzkEQ2AhZY0OK5khd6a1IonNws196AV6YC1ullrmZLQ3EQNwityR8LRoLDN8asE-WF_4BkFTfWn23s2JIvsZljFXM',
      lensName: 'ورشة العمل الرئيسية',
      cameraId: 'CAM_01_NW',
      statusChild: _buildBoundingBox(
        color: const Color(0xFF005EA4),
        topLabel: 'عامل #042',
        bottomLabel: 'تم التحقق من السلامة',
        isSafe: true,
      ),
    );

    final feed2 = _buildCCTVFeed(
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuB2GmtYYsa9gMzrSl7MwV3mJIVtcHgYK9Ygm651EkenZwirJBsi2ewof-Q2FOEqJcqa3P6tADDwStkXAuoT2lTyKsEBZGij1owDSybLuLqOpKPY8eQUPq8Hw1Ec4WOr55Lg9Mn4UEC_i2FE1cqH49_HbV4_Q89AEOVW-iW-jfgd9ZDqr2VBQ3_IQ8ADxfKdo6nMmrNri8DXVBthRkYptSNpE-w1v9FowakwGDFIRCMRHs6rIZELjSG5d-slt0G32DljUuLYcU91DZc',
      lensName: 'منطقة المواد الكيميائية',
      cameraId: 'CAM_04_CH',
      statusChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildBoundingBox(
            color: const Color(0xFFBA1A1A),
            topLabel: 'تم اكتشاف خلل',
            bottomLabel: 'لا يوجد قناع تنفس',
            isSafe: false,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.bottomLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFBA1A1A),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'تنبيه حرج',
                style: GoogleFonts.notoKufiArabic(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (_isGridLayout) {
      return GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.0, // Taller boxes in grid
        children: [feed1, feed2],
      );
    } else {
      return Column(children: [feed1, const SizedBox(height: 20), feed2]);
    }
  }

  Widget _buildSystemSummary() {
    return Column(
      children: [
        _buildSummaryCard(
          title: 'التنبيهات النشطة',
          value: '01',
          valueColor: const Color(0xFFBA1A1A),
        ),
        const SizedBox(height: 16),
        _buildSummaryCard(
          title: 'امتثال معدات السلامة',
          value: '98.4%',
          valueColor: const Color(0xFF005EA4),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFC0C7D0).withValues(alpha: 0.2),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF191C1E).withValues(alpha: 0.05),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'حالة النظام',
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF48626E),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF005EA4),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'طبيعي', // Nominal
                    style: GoogleFonts.notoKufiArabic(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF191C1E),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFC0C7D0).withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF48626E),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.notoKufiArabic(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  //  UI COMPONENTS
  // ════════════════════════════════════════

  Widget _buildLiveMonitoringHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AnimatedBuilder(
                  animation: _pulseAnimation,
                  builder: (context, child) {
                    return Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFFBA1A1A,
                        ).withValues(alpha: _pulseAnimation.value),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFBA1A1A,
                            ).withValues(alpha: _pulseAnimation.value * 0.5),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),
                Text(
                  'المراقبة المباشرة نشطة',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                    color: const Color(0xFF48626E),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'الضابط - الرئيسية',
              style: GoogleFonts.notoKufiArabic(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: const Color(0xFF191C1E),
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        // Layout Button
        InkWell(
          onTap: () {
            setState(() {
              _isGridLayout = !_isGridLayout;
            });
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: _isGridLayout
                  ? const Color(0xFFD3E4FF)
                  : const Color(0xFFFFFFFF),
              border: Border.all(
                color: const Color(0xFFC0C7D0).withValues(alpha: 0.3),
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF191C1E).withValues(alpha: 0.04),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  _isGridLayout
                      ? Icons.view_agenda_rounded
                      : Icons.grid_view_rounded,
                  size: 20,
                  color: const Color(0xFF005EA4),
                ),
                const SizedBox(width: 8),
                Text(
                  'التخطيط',
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF005EA4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCCTVFeed({
    required String imageUrl,
    required String lensName,
    required String cameraId,
    required Widget statusChild,
  }) {
    return AspectRatio(
      aspectRatio: _isGridLayout ? 1.0 : 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: const Color(0xFF191C1E).withValues(alpha: 0.05),
          border: Border.all(
            color: const Color(0xFFC0C7D0).withValues(alpha: 0.2),
          ),
          image: DecorationImage(
            image: NetworkImage(imageUrl),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            // Safe Area Overlays
            Padding(
              padding: EdgeInsets.all(_isGridLayout ? 10 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isGridLayout)
                    // Stacked for narrow grid
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildGlassLensName(lensName, small: true),
                        const SizedBox(height: 4),
                        _buildCameraIdBadge(cameraId, small: true),
                      ],
                    )
                  else
                    // Side-by-side for linear list
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildGlassLensName(lensName)),
                        const SizedBox(width: 8),
                        _buildCameraIdBadge(cameraId),
                      ],
                    ),
                  const Spacer(),
                ],
              ),
            ),
            // Custom Status Overlays (Bounding Boxes)
            Positioned(
              left: _isGridLayout ? 10 : 20,
              bottom: _isGridLayout ? 10 : 20,
              child: statusChild,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassLensName(String lensName, {bool small = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 12,
        vertical: small ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.videocam_rounded,
            size: small ? 14 : 16,
            color: const Color(0xFF005EA4),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              lensName,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.notoKufiArabic(
                fontSize: small ? 10 : 12,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF191C1E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraIdBadge(String cameraId, {bool small = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 8 : 10,
        vertical: small ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF191C1E).withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        cameraId,
        textDirection: TextDirection.ltr,
        style: GoogleFonts.inter(
          fontSize: small ? 9 : 10,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildBoundingBox({
    required Color color,
    required String topLabel,
    required String bottomLabel,
    required bool isSafe,
  }) {
    return Container(
      width: 120,
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              topLabel,
              style: GoogleFonts.notoKufiArabic(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: isSafe ? const Color(0xFFD3E4FF) : const Color(0xFFFFDAD6),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              bottomLabel,
              style: GoogleFonts.cairo(
                color: isSafe
                    ? const Color(0xFF004881)
                    : const Color(0xFF93000A),
                fontSize: 9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════
  //  BOTTOM NAVIGATION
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
                icon: Icons.sensors_outlined,
                activeIcon: Icons.sensors_rounded,
                label: 'البث المباشر',
                index: 0,
              ),
              _buildNavItem(
                icon: Icons.warning_amber_rounded,
                activeIcon: Icons.warning_rounded,
                label: 'التنبيهات',
                index: 1,
              ),
              _buildNavItem(
                icon: Icons.map_outlined,
                activeIcon: Icons.map_rounded,
                label: 'المناطق',
                index: 2,
              ),
              _buildNavItem(
                icon: Icons.leaderboard_outlined,
                activeIcon: Icons.leaderboard_rounded,
                label: 'التحليلات',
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
    final isSelected = _selectedIndex == index;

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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFD3E4FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected
                  ? const Color(0xFF004881)
                  : const Color(0xFF48626E),
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? const Color(0xFF004881)
                    : const Color(0xFF48626E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
