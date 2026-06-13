import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../cubit/officer_alerts_cubit.dart';
import '../../data/alert_model.dart';
import '../../data/alerts_repository.dart';
import 'incident_detail_view.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Officer Alerts View — entry point
// ─────────────────────────────────────────────────────────────────────────────

/// Displays the officer alert feed.
///
/// The [cubit] is owned and managed by the parent [OfficerHomeScreen] so the
/// WebSocket stays alive across ALL bottom-nav tabs, not just this one.
/// If no cubit is provided, the view looks for one in the widget tree via
/// `context.read<OfficerAlertsCubit>()`.
class OfficerAlertsView extends StatelessWidget {
  const OfficerAlertsView({
    super.key,
    required this.token,
    this.cubit,
  });

  final String token;

  /// Optional externally-owned cubit. When provided, used directly.
  /// When null, the view reads from the nearest BlocProvider in the tree.
  final OfficerAlertsCubit? cubit;

  @override
  Widget build(BuildContext context) {
    // If a cubit was provided directly, wrap in BlocProvider.value;
    // otherwise assume the parent already provides one.
    if (cubit != null) {
      return BlocProvider.value(
        value: cubit!,
        child: _OfficerAlertsBody(token: token),
      );
    }
    return _OfficerAlertsBody(token: token);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Internal body — stateful for ScrollController
// ─────────────────────────────────────────────────────────────────────────────

class _OfficerAlertsBody extends StatefulWidget {
  const _OfficerAlertsBody({required this.token});
  final String token;

  @override
  State<_OfficerAlertsBody> createState() => _OfficerAlertsBodyState();
}

class _OfficerAlertsBodyState extends State<_OfficerAlertsBody> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent * 0.9) {
      context.read<OfficerAlertsCubit>().fetchMoreAlerts();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: BlocBuilder<OfficerAlertsCubit, OfficerAlertsState>(
          builder: (context, state) {
            if (state is OfficerAlertsLoading ||
                state is OfficerAlertsInitial) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF005EA4)),
              );
            }

            if (state is OfficerAlertsError) {
              return _buildError(context, state.message);
            }

            if (state is OfficerAlertsLoaded) {
              return _buildContent(context, state);
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  // ── Content ───────────────────────────────────────────────────────────────

  Widget _buildContent(BuildContext context, OfficerAlertsLoaded state) {
    final alerts = state.alerts;
    // Extra item slot for the bottom loader when fetching more pages
    final itemCount = alerts.isEmpty
        ? 0
        : alerts.length + (state.isFetchingMore ? 1 : 0);

    return RefreshIndicator(
      color: const Color(0xFF005EA4),
      onRefresh: () =>
          context.read<OfficerAlertsCubit>().loadAlerts(token: widget.token),
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          // ── Vigilant Gradient Header ──────────────────────────────────────
          SliverToBoxAdapter(child: _buildHeader(alerts.length)),

          // ── Filter toggle (الكل / عامل مجهول) ─────────────────────────────
          SliverToBoxAdapter(
            child: _FilterToggle(currentFilter: state.currentFilter),
          ),

          // ── Type filter chips (الكل / معدات / سقوط / منطقة) ────────────────
          SliverToBoxAdapter(
            child: _TypeFilterChips(
              currentTypeFilter: state.currentTypeFilter,
            ),
          ),

          // ── Empty state ──────────────────────────────────────────────────
          if (alerts.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: _buildEmptyState())
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((ctx, index) {
                  // Bottom loader slot
                  if (index == alerts.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFF005EA4),
                          strokeWidth: 2.5,
                        ),
                      ),
                    );
                  }

                  return _AlertCard(
                    alert: alerts[index],
                    isNew: state.newAlertIds.contains(alerts[index].alertId),
                    token: widget.token,
                    onTap: () {
                      context.read<OfficerAlertsCubit>().clearNewBadge(
                        alerts[index].alertId,
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BlocProvider.value(
                            value: context.read<OfficerAlertsCubit>(),
                            child: IncidentDetailView(
                              alert: alerts[index],
                              token: widget.token,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                }, childCount: itemCount),
              ),
            ),
        ],
      ),
    );
  }

  // ── Vigilant Gradient Header ──────────────────────────────────────────────

  Widget _buildHeader(int count) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFFFFFF), Color(0xFFF0F5FC)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Kicker ───────────────────────────────────────────────────────
          Row(
            children: [
              Container(
                width: 4,
                height: 20,
                decoration: BoxDecoration(
                  color: const Color(0xFF005EA4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'السلامة والمراقبة',
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: const Color(0xFF48626E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // ── Title + Count badge ───────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'تنبيهات الضباط',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF191C1E),
                  height: 1.15,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: _countBadge(count),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Stats row ────────────────────────────────────────────────────
          Row(
            children: [
              _statChip(
                Icons.sensors_rounded,
                'بث مباشر',
                const Color(0xFF005EA4),
                const Color(0xFFD3E4FF),
              ),
              const SizedBox(width: 8),
              _statChip(
                Icons.warning_amber_rounded,
                '$count تنبيه',
                count == 0 ? const Color(0xFF004881) : const Color(0xFF93000A),
                count == 0 ? const Color(0xFFD3E4FF) : const Color(0xFFFFDAD6),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countBadge(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: count == 0 ? const Color(0xFFD3E4FF) : const Color(0xFFFFDAD6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        count == 0 ? 'الكل آمن' : '$count تنبيه نشط',
        style: GoogleFonts.cairo(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: count == 0 ? const Color(0xFF004881) : const Color(0xFF93000A),
        ),
      ),
    );
  }

  Widget _statChip(
    IconData icon,
    String label,
    Color textColor,
    Color bgColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // ── Empty state ───────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 64),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Color(0xFFD3E4FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                size: 44,
                color: Color(0xFF005EA4),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'لا توجد تنبيهات نشطة',
              style: GoogleFonts.notoKufiArabic(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF191C1E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'جميع مناطق العمل آمنة حالياً.',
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

  // ── Error state ───────────────────────────────────────────────────────────

  Widget _buildError(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: Color(0xFFFFDAD6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 38,
                color: Color(0xFFBA1A1A),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: const Color(0xFF48626E),
                height: 1.6,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => context.read<OfficerAlertsCubit>().loadAlerts(
                token: widget.token,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: Text(
                'إعادة المحاولة',
                style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF005EA4),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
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
//  Filter Toggle — "الكل" / "عامل مجهول"
// ─────────────────────────────────────────────────────────────────────────────

class _FilterToggle extends StatelessWidget {
  const _FilterToggle({required this.currentFilter});
  final AlertFilterMode currentFilter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF2F4F6),
          borderRadius: BorderRadius.circular(14),
        ),
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            _tab(
              context,
              label: 'الكل',
              icon: Icons.list_alt_rounded,
              mode: AlertFilterMode.all,
              isActive: currentFilter == AlertFilterMode.all,
            ),
            const SizedBox(width: 4),
            _tab(
              context,
              label: 'عامل مجهول',
              icon: Icons.person_off_outlined,
              mode: AlertFilterMode.unknown,
              isActive: currentFilter == AlertFilterMode.unknown,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context, {
    required String label,
    required IconData icon,
    required AlertFilterMode mode,
    required bool isActive,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () => context.read<OfficerAlertsCubit>().changeFilter(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isActive ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: const Color(0xFF191C1E).withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isActive
                    ? const Color(0xFF005EA4)
                    : const Color(0xFF717880),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive
                      ? const Color(0xFF005EA4)
                      : const Color(0xFF717880),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Type Filter Chips — الكل / معدات الوقاية / سقوط / منطقة محظورة
// ─────────────────────────────────────────────────────────────────────────────

class _TypeFilterChips extends StatelessWidget {
  const _TypeFilterChips({required this.currentTypeFilter});
  final AlertTypeFilter currentTypeFilter;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _chip(
              context,
              label: 'الكل',
              icon: Icons.dashboard_rounded,
              color: const Color(0xFF005EA4),
              filter: AlertTypeFilter.all,
            ),
            const SizedBox(width: 8),
            _chip(
              context,
              label: 'معدات الوقاية',
              icon: Icons.engineering_rounded,
              color: const Color(0xFFBA1A1A),
              filter: AlertTypeFilter.ppe,
            ),
            const SizedBox(width: 8),
            _chip(
              context,
              label: 'سقوط',
              icon: Icons.personal_injury_outlined,
              color: const Color(0xFF7F5300),
              filter: AlertTypeFilter.fall,
            ),
            const SizedBox(width: 8),
            _chip(
              context,
              label: 'منطقة محظورة',
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFD97706),
              filter: AlertTypeFilter.zone,
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    required String label,
    required IconData icon,
    required Color color,
    required AlertTypeFilter filter,
  }) {
    final isActive = currentTypeFilter == filter;

    return GestureDetector(
      onTap: () =>
          context.read<OfficerAlertsCubit>().changeTypeFilter(filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? color.withValues(alpha: 0.5)
                : const Color(0xFFDDE3EA),
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isActive ? color : const Color(0xFF717880),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                color: isActive ? color : const Color(0xFF717880),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Alert Card
// ─────────────────────────────────────────────────────────────────────────────

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.alert,
    required this.isNew,
    required this.token,
    required this.onTap,
  });

  final AlertModel alert;
  final bool isNew;
  final String token;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: isNew
                ? Border.all(color: const Color(0xFF005EA4), width: 1.5)
                : null,
            boxShadow: [
              BoxShadow(
                color: isNew
                    ? const Color(0xFF005EA4).withValues(alpha: 0.12)
                    : const Color(0xFF191C1E).withValues(alpha: 0.05),
                blurRadius: isNew ? 20 : 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Top section ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badge row
                    Row(
                      children: [
                        _typeBadge(),
                        if (isNew) ...[const SizedBox(width: 8), _newBadge()],
                        const Spacer(),
                        Text(
                          alert.formattedTime,
                          style: GoogleFonts.cairo(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF717880),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Title
                    Text(
                      alert.typeArabic,
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF191C1E),
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Message
                    Text(
                      alert.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: const Color(0xFF48626E),
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Worker row
                    _workerRow(),

                    // Missing items chip (PPE alerts only)
                    if (alert.type == AlertType.ppe &&
                        alert.missingItem != null &&
                        alert.missingItem!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFDAD6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(
                                0xFFBA1A1A,
                              ).withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.shield_outlined,
                                size: 13,
                                color: Color(0xFFBA1A1A),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  'مفقود: ${alert.missingItem}',
                                  style: GoogleFonts.cairo(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFBA1A1A),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── Image area (only when worker is unknown) ──────────────────
              if (!alert.isWorkerKnown)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                  child: _imageArea()!,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _typeBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: alert.typeBgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(alert.typeIcon, size: 12, color: alert.typeColor),
          const SizedBox(width: 5),
          Text(
            alert.typeArabic,
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: alert.typeColor,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _newBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF005EA4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'جديد',
            style: GoogleFonts.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _workerRow() {
    final isUnknown = alert.hasUnknownWorker;

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isUnknown
                ? const Color(0xFFFFE0B2)
                : const Color(0xFFD3E4FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isUnknown
                ? Icons.person_off_outlined
                : Icons.person_outline_rounded,
            size: 14,
            color: isUnknown
                ? const Color(0xFFD97706)
                : const Color(0xFF005EA4),
          ),
        ),
        const SizedBox(width: 8),
        // Flexible prevents the name from overflowing the Row
        Flexible(
          child: Text(
            isUnknown ? 'عامل غير معروف' : alert.name,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isUnknown
                  ? const Color(0xFFD97706)
                  : const Color(0xFF191C1E),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (isUnknown) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFFE0B2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFD97706).withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              'تعيين عامل',
              style: GoogleFonts.cairo(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFD97706),
              ),
            ),
          ),
        ],
        // workerId deliberately omitted — causes overflow and is not user-facing
      ],
    );
  }

  /// Returns the image widget to display, or null if it should be hidden.
  /// Returns null when the worker is known (image not needed for identification).
  Widget? _imageArea() {
    // Business rule: hide screenshot when worker was already identified by AI
    if (alert.isWorkerKnown) return null;

    if (alert.imgImage == null || alert.imgImage!.isEmpty) {
      return _noScreenshotPlaceholder();
    }

    // Try to decode base64
    Uint8List? bytes;
    try {
      bytes = base64Decode(alert.imgImage!);
    } catch (_) {
      // Not base64 — might be a URL; show placeholder for now
    }

    if (bytes != null) {
      return Image.memory(
        bytes,
        width: double.infinity,
        height: 160,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _noScreenshotPlaceholder(),
      );
    }

    return _noScreenshotPlaceholder();
  }

  Widget _noScreenshotPlaceholder() {
    return Container(
      width: double.infinity,
      height: 90,
      decoration: const BoxDecoration(
        color: Color(0xFFF2F4F6),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.videocam_off_outlined,
            size: 22,
            color: Color(0xFF717880),
          ),
          const SizedBox(height: 6),
          Text(
            'لا توجد لقطة شاشة لهذا التنبيه',
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF717880),
            ),
          ),
        ],
      ),
    );
  }
}
