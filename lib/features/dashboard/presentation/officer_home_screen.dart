import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';

import '../../../core/models/user_model.dart';
import '../../../core/services/in_app_notification_service.dart';
import '../../safety_alerts/cubit/officer_alerts_cubit.dart';
import '../../safety_alerts/presentation/officer/officer_alerts_view.dart';
import '../../analytics/data/analytics_model.dart';
import '../../analytics/data/analytics_service.dart';
import '../../analytics/presentation/analytics_view.dart';
import '../../profile/presentation/profile_view.dart';
import '../../../core/widgets/salamtak_header.dart';

class OfficerHomeScreen extends StatefulWidget {
  const OfficerHomeScreen({super.key});

  @override
  State<OfficerHomeScreen> createState() => _OfficerHomeScreenState();
}

class _OfficerHomeScreenState extends State<OfficerHomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  int _selectedIndex = 0;
  AppUser? _currentUser;
  bool _cubitInitialised = false;

  /// Video player controller for the simulated CCTV live feed.
  late VideoPlayerController _videoController;
  bool _videoInitialized = false;

  /// Dashboard stats fetched from the analytics API for the summary cards.
  OfficerDashboardStats? _dashboardStats;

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

    // Initialize demo CCTV video feed
    _videoController = VideoPlayerController.networkUrl(
      Uri.parse(
        'https://res.cloudinary.com/dkpcdc1pe/video/upload/VideoTest_kyeegx.mp4',
      ),
    );
    _videoController.initialize().then((_) {
      _videoController.setLooping(true);
      _videoController.setVolume(0.0);
      _videoController.play();
      if (mounted) setState(() => _videoInitialized = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cubitInitialised) {
      _cubitInitialised = true;
      _currentUser = ModalRoute.of(context)?.settings.arguments as AppUser?;

      final token = _currentUser?.token ?? '';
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

      // Load dashboard stats for home summary cards
      AnalyticsService.fetchDashboardStats(token: token)
          .then((stats) {
            if (mounted) setState(() => _dashboardStats = stats);
          })
          .catchError((e) {
            debugPrint('Officer dashboard stats fetch error: $e');
          });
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
    _videoController.dispose();
    _alertsCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _currentUser?.displayName ?? '';
    final initials = name.length >= 2
        ? name.substring(0, 2).toUpperCase()
        : 'SO';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        appBar: SalamtakHeader(
          showProfileAvatar: true,
          profileInitials: initials,
          onProfileTap: () => setState(() => _selectedIndex = 3),
          actions: [
            Stack(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.notifications_outlined,
                    color: Color(0xFF717880),
                    size: 24,
                  ),
                  onPressed: () => setState(() => _selectedIndex = 1),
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
          ],
        ),
        body: _buildBody(),
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  // ════════════════════════════════════════
  //  BODY ROUTING
  // ════════════════════════════════════════
  Widget _buildBody() {
    final token = _currentUser?.token ?? '';
    final userId = _currentUser?.userId ?? '';

    switch (_selectedIndex) {
      case 0:
        // Wrap in BlocBuilder so summary cards update when alerts load
        return BlocProvider.value(
          value: _alertsCubit,
          child: BlocBuilder<OfficerAlertsCubit, OfficerAlertsState>(
            builder: (_, _) => _buildOfficerHomeView(),
          ),
        );
      case 1:
        // Officer Alerts — uses the dashboard-owned cubit (WebSocket persists)
        return BlocProvider.value(
          value: _alertsCubit,
          child: OfficerAlertsView(token: token, cubit: _alertsCubit),
        );
      case 2:
        // Officer Analytics — dual-source dashboard
        return AnalyticsView(token: token, userId: userId);
      case 3:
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
    return _buildLiveVideoFeed();
  }

  /// Builds the first CCTV feed as a live video player with a blinking
  /// "مباشر" (LIVE) indicator overlay.
  Widget _buildLiveVideoFeed() {
    const lensName = 'ورشة العمل الرئيسية';
    const cameraId = 'CAM_01_NW';

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF191C1E),
            border: Border.all(
              color: const Color(0xFFC0C7D0).withValues(alpha: 0.2),
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // ── Video or loading placeholder ──
              if (_videoInitialized)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: _videoController.value.size.width,
                    height: _videoController.value.size.height,
                    child: VideoPlayer(_videoController),
                  ),
                )
              else
                const Center(
                  child: CircularProgressIndicator(
                    color: Color(0xFF005EA4),
                    strokeWidth: 2,
                  ),
                ),

              // ── Lens name + Camera ID badges ──
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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

              // ── Blinking "مباشر" LIVE indicator ──
              Positioned(
                top: 16,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF191C1E).withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Only the dot depends on the pulse animation, so scope
                      // the AnimatedBuilder to it — the pill and label are then
                      // built once instead of on every tick. Perf Plan 1.2.
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFBA1A1A,
                              ).withValues(alpha: _pulseAnimation.value),
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFBA1A1A).withValues(
                                    alpha: _pulseAnimation.value * 0.6,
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
                        'مباشر',
                        style: GoogleFonts.notoKufiArabic(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSystemSummary() {
    // ── Active alert count from the dashboard API ─────────────────────────
    final int activeCount = _dashboardStats?.totalAlerts ?? 0;

    // ── Compliance from the dashboard API ─────────────────────────────────
    final complianceText = _dashboardStats?.compliancePercentageString ?? '—';

    // ── System status derived from active alerts ──────────────────────────
    final bool hasActiveAlerts = activeCount > 0;
    final String statusLabel = hasActiveAlerts ? 'تحذير' : 'طبيعي';
    final IconData statusIcon = hasActiveAlerts
        ? Icons.warning_rounded
        : Icons.check_circle_rounded;
    final Color statusIconColor = hasActiveAlerts
        ? const Color(0xFFA96B00)
        : const Color(0xFF005EA4);

    return Column(
      children: [
        _buildSummaryCard(
          title: 'التنبيهات النشطة',
          value: activeCount.toString().padLeft(2, '0'),
          valueColor: const Color(0xFFBA1A1A),
        ),
        const SizedBox(height: 16),
        _buildSummaryCard(
          title: 'امتثال معدات السلامة',
          value: complianceText,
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
                  Icon(statusIcon, color: statusIconColor),
                  const SizedBox(width: 8),
                  Text(
                    statusLabel,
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
    return Column(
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
                icon: Icons.leaderboard_outlined,
                activeIcon: Icons.leaderboard_rounded,
                label: 'التحليلات',
                index: 2,
              ),
              _buildNavItem(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'الملف',
                index: 3,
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
