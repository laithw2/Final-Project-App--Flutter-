import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/widgets/widgets.dart';
import '../../cubit/officer_alerts_cubit.dart';
import '../../data/alert_model.dart';
import '../../data/alerts_service.dart';
import '../../../../features/user_management/data/user_management_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Incident Detail View — Bento Box layout
// ─────────────────────────────────────────────────────────────────────────────

class IncidentDetailView extends StatefulWidget {
  const IncidentDetailView({
    super.key,
    required this.alert,
    required this.token,
    this.showOfficerActions = true,
  });

  /// The summary alert tapped in a list. Carries every field **except** the
  /// heavy base64 [AlertModel.imgImage], which is fetched on-demand here.
  final AlertModel alert;
  final String token;

  /// When `true` (officer flow) the confirm CTA and worker-assignment
  /// affordances are shown. Workers open this screen read-only to view the
  /// visual evidence of their own violation, so they pass `false`.
  final bool showOfficerActions;

  @override
  State<IncidentDetailView> createState() => _IncidentDetailViewState();
}

class _IncidentDetailViewState extends State<IncidentDetailView> {
  late AlertModel _alert;
  bool _isConfirming = false;

  /// True while the full alert (incl. base64 image) is being fetched on-demand.
  bool _isLoadingDetail = false;

  @override
  void initState() {
    super.initState();
    _alert = widget.alert;
    _fetchDetail();
  }

  // ── On-demand detail fetch ──────────────────────────────────────────────────

  /// Fetches the full alert payload — including the base64 [AlertModel.imgImage]
  /// that bulk lists no longer return — and swaps it in when it arrives. While
  /// in flight the image area renders a shimmer skeleton. On failure we keep the
  /// summary data already in hand and fall back to the image placeholder.
  Future<void> _fetchDetail() async {
    // Nothing to resolve for an unknown type or without a token/id
    // (e.g. the FCM placeholder alert) — just show what we already have.
    if (_alert.type == AlertType.unknown ||
        _alert.alertId.isEmpty ||
        widget.token.isEmpty) {
      return;
    }

    setState(() => _isLoadingDetail = true);
    try {
      final full = await AlertsService.fetchAlertDetail(
        token: widget.token,
        alertId: _alert.alertId,
        type: _alert.type,
      );
      if (!mounted) return;
      setState(() {
        if (full != null) _alert = _alert.mergeDetail(full);
        _isLoadingDetail = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingDetail = false);
    }
  }

  // ── Confirm action ─────────────────────────────────────────────────────────

  Future<void> _confirmAlert() async {
    setState(() => _isConfirming = true);
    try {
      await AlertsService.confirmAlerts(
        token: widget.token,
        alertIds: [_alert.alertId],
      );
      setState(() => _alert = _alert.copyWithConfirmed());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم تأكيد الحادثة بنجاح',
              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
              textDirection: TextDirection.rtl,
            ),
            backgroundColor: const Color(0xFF005EA4),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'فشل تأكيد الحادثة. حاول مجدداً.',
              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
              textDirection: TextDirection.rtl,
            ),
            backgroundColor: const Color(0xFFBA1A1A),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            margin: const EdgeInsets.all(16),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  // ── Worker assignment sheet ────────────────────────────────────────────────

  void _showWorkerSelectionSheet(BuildContext ctx) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _WorkerSelectionSheet(
        token: widget.token,
        onWorkerSelected: (worker) async {
          // 1. Optimistically update local state so the UI responds instantly
          final updated = _alert.copyWithWorker(
            workerId: worker.id,
            workerName: worker.fullName,
          );
          setState(() => _alert = updated);

          // 2. Show a loading SnackBar
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'جارٍ تعيين العامل...',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                      textDirection: TextDirection.rtl,
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF005EA4),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                margin: const EdgeInsets.all(16),
                duration: const Duration(seconds: 30), // dismissed on result
              ),
            );

          // 3. Call the real API via cubit
          try {
            await ctx.read<OfficerAlertsCubit>().assignWorker(
              alertId: _alert.alertId,
              workerUsername: worker.fullName, // backend expects username
              workerUserId: worker.id,
              workerDisplayName: worker.fullName,
            );

            if (!mounted) return;
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    'تم تعيين العامل بنجاح ✓',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                    textDirection: TextDirection.rtl,
                  ),
                  backgroundColor: const Color(0xFF005EA4),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  margin: const EdgeInsets.all(16),
                ),
              );
          } catch (_) {
            // Cubit not available (standalone navigation) — local state is enough
            if (!mounted) return;
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    'فشل تعيين العامل. حاول مجدداً.',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                    textDirection: TextDirection.rtl,
                  ),
                  backgroundColor: const Color(0xFFBA1A1A),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  margin: const EdgeInsets.all(16),
                ),
              );
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: CustomScrollView(
          slivers: [
            // ── App Bar ──────────────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 56,
              pinned: true,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              shadowColor: const Color(0xFF191C1E).withValues(alpha: 0.08),
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  color: Color(0xFF191C1E),
                ),
                onPressed: () => Navigator.pop(context),
              ),
              title: Column(
                children: [
                  Text(
                    widget.showOfficerActions
                        ? 'مراجعة الحادثة'
                        : 'تفاصيل التنبيه',
                    style: GoogleFonts.notoKufiArabic(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF191C1E),
                    ),
                  ),
                  Text(
                    'تنبيه #${_alert.alertId.substring(0, 8).toUpperCase()}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF717880),
                    ),
                  ),
                ],
              ),
              centerTitle: true,
            ),

            // ── Body ─────────────────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Evidence image — now shown for EVERY incident (known
                    //    and unknown workers alike) as proof of the violation.
                    //    Fetched on-demand; shows a shimmer skeleton while loading.
                    _imagePanel(),
                    const SizedBox(height: 16),

                    // 2. Worker Profile Card — officer flow only. A worker
                    //    viewing their own violation doesn't need to identify
                    //    themselves, and their alert carries no name/id, which
                    //    would otherwise render a misleading "unknown worker".
                    if (widget.showOfficerActions) ...[
                      _workerProfileCard(context),
                      const SizedBox(height: 12),
                    ],

                    // 3. Alert Details Card
                    _alertDetailsCard(),
                    const SizedBox(height: 12),

                    // 5. Status card
                    _statusCard(),
                  ],
                ),
              ),
            ),
          ],
        ),

        // ── Sticky Confirm CTA (officer flow only; workers view read-only) ────
        bottomNavigationBar: widget.showOfficerActions
            ? _bottomCta(context)
            : null,
      ),
    );
  }

  // ── Widget builders ───────────────────────────────────────────────────────

  Widget _imagePanel() {
    // While the on-demand payload is in flight, show a shimmer skeleton so the
    // screen feels instant and never freezes waiting for the base64 image.
    if (_isLoadingDetail) {
      return const ShimmerBox(height: 200, borderRadius: 16);
    }

    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        color: const Color(0xFFECEEF0),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: _resolveImage(),
    );
  }

  Widget _resolveImage() {
    final raw = _alert.imgImage;
    if (raw != null && raw.isNotEmpty) {
      final bytes = _decodeImageBytes(raw);
      if (bytes != null && bytes.isNotEmpty) {
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          // A test/placeholder alert may carry a truncated or non-image
          // payload; decode failures fall back to the placeholder instead of
          // throwing "Invalid image data" onto the screen.
          errorBuilder: (_, _, _) => _imageUnavailablePlaceholder(),
        );
      }
    }

    return _imageUnavailablePlaceholder();
  }

  /// Decodes the alert's [AlertModel.imgImage] into raw bytes, tolerating a
  /// `data:image/...;base64,` URI prefix and any embedded whitespace/newlines
  /// (MIME-wrapped base64). Returns null when the string isn't valid base64.
  Uint8List? _decodeImageBytes(String raw) {
    var data = raw.trim();
    if (data.startsWith('data:')) {
      final comma = data.indexOf(',');
      if (comma != -1) data = data.substring(comma + 1);
    }
    data = data.replaceAll(RegExp(r'\s'), '');
    try {
      return base64Decode(data);
    } catch (_) {
      return null;
    }
  }

  // Stylised "no screenshot" placeholder, shared by the empty and decode-error
  // paths in [_resolveImage].
  Widget _imageUnavailablePlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: Color(0xFFD5DDE6),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.videocam_off_outlined,
            size: 32,
            color: Color(0xFF717880),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'لقطة الشاشة غير متوفرة لهذا التنبيه',
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF717880),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFBA1A1A),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _alert.formattedTime,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF717880),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _workerProfileCard(BuildContext context) {
    final isUnknown = _alert.hasUnknownWorker;

    return _bentoCard(
      child: Row(
        children: [
          // Avatar
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isUnknown
                  ? const Color(0xFFFFE0B2)
                  : const Color(0xFFD3E4FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Icon(
                isUnknown ? Icons.person_off_outlined : Icons.person_rounded,
                size: 28,
                color: isUnknown
                    ? const Color(0xFFD97706)
                    : const Color(0xFF005EA4),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Name & ID
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isUnknown ? 'عامل غير معروف' : _alert.name,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isUnknown
                        ? const Color(0xFFD97706)
                        : const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isUnknown
                      ? 'لم يتم تعيين عامل بعد'
                      : 'معرف: ${_alert.workerId ?? "غير معروف"}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF717880),
                  ),
                ),
              ],
            ),
          ),

          // Assign button (officer flow, unknown worker only)
          if (widget.showOfficerActions && isUnknown) ...[
            GestureDetector(
              onTap: () => _showWorkerSelectionSheet(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF005EA4), Color(0xFF0077CE)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF005EA4).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  'اختيار عامل',
                  style: GoogleFonts.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _alertDetailsCard() {
    return _bentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          _sectionHeader(Icons.info_outline_rounded, 'تفاصيل الحادثة'),
          const SizedBox(height: 14),

          // Type + severity row
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(
                _alert.typeArabic,
                bgColor: _alert.typeBgColor,
                textColor: _alert.typeColor,
                icon: _alert.typeIcon,
              ),
              if (_alert.severity != null)
                _chip(
                  _alert.severityArabic,
                  bgColor: const Color(0xFFFFDAD6),
                  textColor: const Color(0xFF93000A),
                  icon: Icons.warning_rounded,
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Message
          Text(
            _alert.message,
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF48626E),
              height: 1.7,
            ),
          ),

          // Extra detail rows
          if (_alert.type == AlertType.ppe && _alert.missingItem != null) ...[
            const SizedBox(height: 10),
            _detailRow(
              Icons.engineering_rounded,
              'العنصر المفقود',
              _alert.missingItem!,
            ),
          ],
          if (_alert.type == AlertType.zone && _alert.zoneId != null) ...[
            const SizedBox(height: 10),
            _detailRow(
              Icons.location_on_outlined,
              'المنطقة',
              'المنطقة ${_alert.zoneId}',
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusCard() {
    final isConfirmed = _alert.conf;
    return _bentoCard(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isConfirmed
                  ? const Color(0xFFD3E4FF)
                  : const Color(0xFFFFDAD6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isConfirmed
                  ? Icons.check_circle_outline_rounded
                  : Icons.pending_outlined,
              size: 18,
              color: isConfirmed
                  ? const Color(0xFF004881)
                  : const Color(0xFF93000A),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isConfirmed ? 'تم التأكيد' : 'بانتظار التأكيد',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF191C1E),
                ),
              ),
              Text(
                isConfirmed
                    ? 'تمت معالجة هذه الحادثة وإغلاقها.'
                    : 'يتطلب هذا التنبيه مراجعة وتأكيد.',
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: const Color(0xFF717880),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Bottom CTA ─────────────────────────────────────────────────────────────

  Widget _bottomCta(BuildContext context) {
    if (_alert.conf) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFD3E4FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                '✓ تم تأكيد هذه الحادثة',
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF004881),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 52,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF005EA4), Color(0xFF0077CE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF005EA4).withValues(alpha: 0.35),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _isConfirming ? null : _confirmAlert,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isConfirming
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'تأكيد الحادثة',
                          style: GoogleFonts.cairo(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Shared helpers ─────────────────────────────────────────────────────────

  Widget _bentoCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFFD3E4FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: const Color(0xFF005EA4)),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.notoKufiArabic(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF191C1E),
          ),
        ),
      ],
    );
  }

  Widget _chip(
    String label, {
    required Color bgColor,
    required Color textColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFF717880)),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF717880),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF191C1E),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Worker Selection Modal Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────

class _WorkerSelectionSheet extends StatefulWidget {
  const _WorkerSelectionSheet({
    required this.token,
    required this.onWorkerSelected,
  });

  final String token;
  final void Function(ApiUser worker) onWorkerSelected;

  @override
  State<_WorkerSelectionSheet> createState() => _WorkerSelectionSheetState();
}

class _WorkerSelectionSheetState extends State<_WorkerSelectionSheet> {
  List<ApiUser> _workers = [];
  List<ApiUser> _filtered = [];
  bool _loading = true;
  String? _error;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadWorkers();
    _searchController.addListener(_onSearch);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadWorkers() async {
    try {
      final users = await UserManagementService.fetchUsers(token: widget.token);
      // Filter workers only (role == 2)
      final workers = users.where((u) => u.role == 2).toList();
      setState(() {
        _workers = workers;
        _filtered = workers;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = 'فشل في تحميل قائمة العمال';
        _loading = false;
      });
    }
  }

  void _onSearch() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filtered = _workers
          .where(
            (w) =>
                w.fullName.toLowerCase().contains(query) ||
                w.username.toLowerCase().contains(query),
          )
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // ── Handle ───────────────────────────────────────────────────
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC0C7D0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Title ────────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const Icon(
                      Icons.people_outline_rounded,
                      size: 20,
                      color: Color(0xFF005EA4),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'اختيار عامل',
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ── Search ───────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextFormField(
                  controller: _searchController,
                  textDirection: TextDirection.rtl,
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    color: const Color(0xFF191C1E),
                  ),
                  decoration: InputDecoration(
                    hintText: 'البحث بالاسم أو اسم المستخدم...',
                    hintStyle: GoogleFonts.cairo(
                      fontSize: 13,
                      color: const Color(0xFF717880),
                    ),
                    hintTextDirection: TextDirection.rtl,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFF717880),
                      size: 20,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF2F4F6),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF005EA4),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // ── List ─────────────────────────────────────────────────────
              Expanded(child: _buildList(controller)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(ScrollController controller) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF005EA4)),
      );
    }

    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          style: GoogleFonts.cairo(
            fontSize: 14,
            color: const Color(0xFF717880),
          ),
        ),
      );
    }

    if (_filtered.isEmpty) {
      return Center(
        child: Text(
          'لا توجد نتائج مطابقة',
          style: GoogleFonts.cairo(
            fontSize: 14,
            color: const Color(0xFF717880),
          ),
        ),
      );
    }

    return ListView.separated(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: _filtered.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final worker = _filtered[index];
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.pop(context);
            widget.onWorkerSelected(worker);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F9FB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFC0C7D0).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD3E4FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      worker.avatarInitials,
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF005EA4),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name + username
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.fullName,
                        style: GoogleFonts.cairo(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF191C1E),
                        ),
                      ),
                      Text(
                        worker.username,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: const Color(0xFF717880),
                        ),
                      ),
                    ],
                  ),
                ),

                // Status dot
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: worker.active
                        ? const Color(0xFF004881)
                        : const Color(0xFF717880),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
