import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../cubit/zone_access_notifier.dart';
import '../data/zone_access_service.dart';

class WorkerZoneAccessView extends StatefulWidget {
  final ZoneAccessNotifier notifier;
  final String token;

  const WorkerZoneAccessView({
    super.key,
    required this.notifier,
    required this.token,
  });

  @override
  State<WorkerZoneAccessView> createState() => _WorkerZoneAccessViewState();
}

class _WorkerZoneAccessViewState extends State<WorkerZoneAccessView> {
  // Form State
  String _selectedZone = 'المستودع ب - المركز اللوجستي';
  String _selectedDuration = 'ساعتان';
  final TextEditingController _purposeController = TextEditingController();

  final List<String> _zones = [
    'المستودع ب - المركز اللوجستي',
    'منطقة تخزين المواد الكيميائية - محظورة',
    'المحطة الفرعية للجهد العالي 4',
    'الطابق التصنيعي - المنطقة أ',
  ];

  final List<String> _durations = [
    '30 دقيقة',
    'ساعتان',
    '4 ساعات',
    'وردية كاملة',
  ];

  @override
  void initState() {
    super.initState();
    // Load initial history when the view first renders
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.notifier.status == ZoneAccessStatus.initial) {
        widget.notifier.loadHistory(token: widget.token);
      }
    });
  }

  @override
  void dispose() {
    _purposeController.dispose();
    super.dispose();
  }

  Future<void> _submitRequest() async {
    // Basic validation
    if (_purposeController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'يرجى إدخال سبب الدخول',
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFFBA1A1A), // Error color
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Dismiss keyboard
    FocusScope.of(context).unfocus();

    final success = await widget.notifier.submitRequest(
      token: widget.token,
      zoneName: _selectedZone,
      duration: _selectedDuration,
      purpose: _purposeController.text.trim(),
    );

    if (success && mounted) {
      _purposeController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم تقديم طلب التصريح بنجاح',
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFF005EA4), // Primary color
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (!success && mounted) {
      final error = widget.notifier.errorMessage ?? 'حدث خطأ';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error,
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          ),
          backgroundColor: const Color(0xFFBA1A1A), // Error color
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // RTL Layout required
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AnimatedBuilder(
        animation: widget.notifier,
        builder: (context, _) => _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 100), // Bottom padding for navbar
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeroSection(),
          const SizedBox(height: 32),
          _buildFormCard(),
          const SizedBox(height: 32),
          _buildHistorySection(),
        ],
      ),
    );
  }

  // ─── 1. Hero Section ───────────────────────────────────────────────────

  Widget _buildHeroSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'العامل - دخول المناطق',
          style: GoogleFonts.notoKufiArabic(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF191C1E), // limit/on-surface
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'طلب تصريح مؤقت للمناطق الصناعية المحظورة. الإشراف والسلامة هما أولويتنا المطلقة.',
          style: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF48626E), // secondary
            height: 1.6,
          ),
        ),
      ],
    );
  }

  // ─── 2. Request Form Card ──────────────────────────────────────────────

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF), // surface-container-lowest
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.06),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Select Zone
          _buildZoneDropdown(),
          const SizedBox(height: 24),
          
          // Select Duration
          _buildDurationSelector(),
          const SizedBox(height: 24),
          
          // Purpose TextField
          _buildPurposeField(),
          const SizedBox(height: 32),
          
          // Submit Button
          _buildSubmitButton(),
        ],
      ),
    );
  }

  Widget _buildZoneDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'تحديد المنطقة المخصصة',
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF48626E),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFF2F4F6), // surface-container-low
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedZone,
              isExpanded: true,
              icon: const Icon(Icons.expand_more, color: Color(0xFF48626E)),
              dropdownColor: const Color(0xFFFFFFFF),
              style: GoogleFonts.cairo(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF191C1E),
              ),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() => _selectedZone = newValue);
                }
              },
              items: _zones.map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(value),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'مدة التصريح',
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF48626E),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2, // 2 columns for mobile
          childAspectRatio: 2.8,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: _durations.map((duration) {
            final isSelected = _selectedDuration == duration;
            return GestureDetector(
              onTap: () {
                setState(() => _selectedDuration = duration);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected 
                      ? const Color(0xFFD3E4FF) // primary-fixed
                      : Colors.transparent,
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF005EA4).withValues(alpha: 0.2) // primary/20
                        : const Color(0xFFC0C7D0).withValues(alpha: 0.3), // outline-variant/30
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  duration,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected 
                        ? const Color(0xFF004881) // on-primary-fixed-variant
                        : const Color(0xFF191C1E), // on-surface
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPurposeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'سبب الدخول',
          style: GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF48626E),
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _purposeController,
          maxLines: 4,
          style: GoogleFonts.cairo(
            fontSize: 14,
            color: const Color(0xFF191C1E),
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            hintText: 'صف مهمة الصيانة أو المتطلبات التشغيلية الخاصة بك...',
            hintStyle: GoogleFonts.cairo(
              color: const Color(0xFF717880), // outline
              fontSize: 13,
            ),
            filled: true,
            fillColor: const Color(0xFFF2F4F6), // surface-container-low
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF005EA4), width: 1.5),
            ),
            contentPadding: const EdgeInsets.all(16),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton() {
    final isSubmitting = widget.notifier.isSubmitting;

    return ElevatedButton(
      onPressed: isSubmitting ? null : _submitRequest,
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        backgroundColor: const Color(0xFF005EA4), // primary
        disabledBackgroundColor: const Color(0xFF005EA4).withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        elevation: 8,
        shadowColor: const Color(0xFF005EA4).withValues(alpha: 0.4),
      ),
      child: isSubmitting
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  'تقديم الطلب',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
    );
  }

  // ─── 3. History Section ────────────────────────────────────────────────

  Widget _buildHistorySection() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4F6), // surface-container-low
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_rounded, color: Color(0xFF005EA4)),
              const SizedBox(width: 10),
              Text(
                'النشاط الأخير',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF191C1E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildHistoryList(),
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    final status = widget.notifier.status;
    
    if (status == ZoneAccessStatus.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    final history = widget.notifier.history;
    
    if (history.isEmpty) {
      return Center(
        child: Text(
          'لا توجد طلبات سابقة',
          style: GoogleFonts.cairo(color: const Color(0xFF717880)),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: history.length,
      separatorBuilder: (context, index) => const SizedBox(height: 20),
      itemBuilder: (context, index) {
        final request = history[index];
        return _buildHistoryItem(request);
      },
    );
  }

  Widget _buildHistoryItem(ZoneRequestModel request) {
    Color dotColor;
    String statusText;
    Color chipBgColor;
    Color chipTextColor;

    switch (request.status) {
      case ZoneRequestStatus.pending:
        dotColor = const Color(0xFF7F5300); // tertiary
        statusText = 'قيد الانتظار';
        chipBgColor = const Color(0xFFFFDDB3); // tertiary-fixed
        chipTextColor = const Color(0xFF624000); // on-tertiary-fixed-variant
        break;
      case ZoneRequestStatus.approved:
        dotColor = const Color(0xFF005EA4); // primary
        statusText = 'موافق عليه';
        chipBgColor = const Color(0xFFD3E4FF); // primary-fixed
        chipTextColor = const Color(0xFF004881); // on-primary-fixed-variant
        break;
      case ZoneRequestStatus.denied:
        dotColor = const Color(0xFFBA1A1A); // error
        statusText = 'مرفوض';
        chipBgColor = const Color(0xFFFFDAD6); // error-container
        chipTextColor = const Color(0xFF93000A); // on-error-container
        break;
    }

    final String timeAgo = _formatTimeAgo(request.timestamp);
    final String title = '${_getStatusVerb(request.status)} لـ ${request.zoneName}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Status Dot
        Container(
          margin: const EdgeInsets.only(top: 6),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 16),
        
        // Texts
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF191C1E),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${request.purpose} • $timeAgo',
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF48626E),
                ),
              ),
            ],
          ),
        ),
        
        // Status Chip
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: chipBgColor,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Text(
            statusText,
            style: GoogleFonts.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: chipTextColor,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }

  String _getStatusVerb(ZoneRequestStatus status) {
    switch (status) {
      case ZoneRequestStatus.pending: return 'بانتظار الموافقة';
      case ZoneRequestStatus.approved: return 'تم الموافقة';
      case ZoneRequestStatus.denied: return 'تم الرفض';
    }
  }

  String _formatTimeAgo(DateTime timestamp) {
    final difference = DateTime.now().difference(timestamp);
    if (difference.inMinutes < 1) return 'الآن';
    if (difference.inMinutes < 60) return 'منذ ${difference.inMinutes} دقيقة';
    if (difference.inHours < 24) return 'منذ ${difference.inHours} ساعة';
    if (difference.inDays == 1) return 'أمس';
    return 'منذ ${difference.inDays} يوم';
  }
}
