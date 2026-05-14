import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../features/safety_alerts/data/alert_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  InAppNotificationService — Global singleton overlay-based notification
//
//  Architecture:
//   • A single global [OverlayEntry] slides down from the top of the screen.
//   • Plays a system sound + haptic feedback immediately on show.
//   • Suppresses the banner when the user is currently viewing the alerts tab.
//   • Tapping the banner invokes [onTap] (navigation callback).
//   • Auto-dismisses after 4 seconds with a slide-up animation.
//   • Queue-based: if a notification arrives while one is showing, the old one
//     is dismissed and the new one takes its place (no stacking).
// ─────────────────────────────────────────────────────────────────────────────

class InAppNotificationService {
  InAppNotificationService._();
  static final InAppNotificationService instance = InAppNotificationService._();

  /// The navigator key from MaterialApp — must be set in main.dart
  GlobalKey<NavigatorState>? navigatorKey;

  /// When true, banners are suppressed (user is on the alerts screen).
  bool _isOnAlertsScreen = false;

  /// Current overlay entry, if any.
  OverlayEntry? _currentEntry;
  Timer? _autoDismissTimer;

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Call when user navigates TO the alerts tab/screen.
  void markAlertsScreenActive() => _isOnAlertsScreen = true;

  /// Call when user navigates AWAY from the alerts tab/screen.
  void markAlertsScreenInactive() => _isOnAlertsScreen = false;

  /// Shows an in-app notification banner for the given alert.
  ///
  /// [onTap] is called when the user taps the banner (e.g., navigate to alerts).
  /// If the user is already on the alerts screen, the banner is suppressed.
  void show({
    required AlertModel alert,
    VoidCallback? onTap,
  }) {
    // Suppress if user is already viewing alerts
    if (_isOnAlertsScreen) {
      debugPrint('🔕 In-app notification suppressed (user on alerts screen)');
      return;
    }

    // Get the overlay from the navigator
    final overlay = navigatorKey?.currentState?.overlay;
    if (overlay == null) {
      debugPrint('⚠️ No overlay available for in-app notification');
      return;
    }

    // Dismiss any existing notification first
    _dismiss();

    // Play sound + vibration
    _playFeedback();

    // Create and insert the overlay entry
    _currentEntry = OverlayEntry(
      builder: (context) => _InAppNotificationBanner(
        alert: alert,
        onTap: () {
          _dismiss();
          onTap?.call();
        },
        onDismiss: _dismiss,
      ),
    );

    overlay.insert(_currentEntry!);

    // Auto-dismiss after 4 seconds
    _autoDismissTimer?.cancel();
    _autoDismissTimer = Timer(const Duration(seconds: 4), _dismiss);
  }

  /// Dismiss the current banner if showing.
  void _dismiss() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    _currentEntry?.remove();
    _currentEntry = null;
  }

  /// Plays system notification sound and haptic feedback.
  void _playFeedback() {
    // System click sound
    SystemSound.play(SystemSoundType.alert);
    // Medium-impact haptic vibration
    HapticFeedback.mediumImpact();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Banner Widget — animated slide-down card with premium styling
// ─────────────────────────────────────────────────────────────────────────────

class _InAppNotificationBanner extends StatefulWidget {
  const _InAppNotificationBanner({
    required this.alert,
    required this.onTap,
    required this.onDismiss,
  });

  final AlertModel alert;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  State<_InAppNotificationBanner> createState() =>
      _InAppNotificationBannerState();
}

class _InAppNotificationBannerState extends State<_InAppNotificationBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SafeArea(
            bottom: false,
            child: GestureDetector(
              onTap: widget.onTap,
              onVerticalDragEnd: (details) {
                // Swipe up to dismiss
                if (details.primaryVelocity != null &&
                    details.primaryVelocity! < -200) {
                  widget.onDismiss();
                }
              },
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  mq.padding.top > 0 ? 4 : 12,
                  12,
                  0,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: _buildCard(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    final alert = widget.alert;

    return Container(
      decoration: BoxDecoration(
        // Glassmorphism-inspired card
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _cardGradientStart(alert.type),
            _cardGradientEnd(alert.type),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: alert.typeColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: alert.typeColor.withValues(alpha: 0.15),
            blurRadius: 24,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.08),
            blurRadius: 40,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                // ── Icon container ────────────────────────────────────────
                _buildIconBadge(alert),
                const SizedBox(width: 12),

                // ── Text content ─────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Type label + time
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'تنبيه ${alert.typeArabic}',
                              style: GoogleFonts.notoKufiArabic(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF191C1E),
                                height: 1.2,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            alert.formattedTime,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF717880),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Message
                      Text(
                        alert.message,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF48626E),
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),

                      // Worker name + tap hint
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (alert.name.isNotEmpty)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.person_outline_rounded,
                                  size: 13,
                                  color: alert.typeColor.withValues(alpha: 0.7),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  alert.name,
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF48626E),
                                  ),
                                ),
                              ],
                            ),
                          const Spacer(),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'اضغط للعرض',
                                style: GoogleFonts.cairo(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF005EA4),
                                ),
                              ),
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.arrow_back_ios_rounded,
                                size: 10,
                                color: Color(0xFF005EA4),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIconBadge(AlertModel alert) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            alert.typeColor.withValues(alpha: 0.15),
            alert.typeColor.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: alert.typeColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            alert.typeIcon,
            size: 24,
            color: alert.typeColor,
          ),
          // Pulsing dot indicator
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: const Color(0xFFBA1A1A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFBA1A1A).withValues(alpha: 0.4),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Gradient helpers ─────────────────────────────────────────────────────

  Color _cardGradientStart(AlertType type) => switch (type) {
        AlertType.ppe  => const Color(0xFFFFF5F5),
        AlertType.zone => const Color(0xFFFFF8F0),
        AlertType.fall => const Color(0xFFFFF7ED),
        AlertType.unknown => const Color(0xFFF8FAFC),
      };

  Color _cardGradientEnd(AlertType type) => switch (type) {
        AlertType.ppe  => const Color(0xFFFFFFFF),
        AlertType.zone => const Color(0xFFFFFFFF),
        AlertType.fall => const Color(0xFFFFFFFF),
        AlertType.unknown => const Color(0xFFFFFFFF),
      };
}
