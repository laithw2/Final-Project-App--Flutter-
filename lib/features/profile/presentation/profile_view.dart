import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/secure_storage_service.dart';
import '../../user_management/data/user_management_service.dart';
import '../cubit/profile_cubit.dart';
import '../data/profile_model.dart';
import 'camera_management_view.dart';

/// Shared profile view used across all 3 dashboards (Worker, Officer, Admin).
///
/// Accepts a [token] from the parent dashboard for API calls.
class ProfileView extends StatelessWidget {
  final String token;

  const ProfileView({super.key, required this.token});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfileCubit()..loadProfile(token: token),
      child: _ProfileBody(token: token),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final String token;
  const _ProfileBody({required this.token});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        if (state is ProfileLoading || state is ProfileInitial) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF005EA4)),
          );
        }

        if (state is ProfileError) {
          return _buildErrorView(context, state.message);
        }

        if (state is ProfileLoaded) {
          return _buildProfileContent(context, state.profile);
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildErrorView(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 48,
              color: Color(0xFF717880),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: const Color(0xFF717880),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                context.read<ProfileCubit>().loadProfile(token: token);
              },
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                'إعادة المحاولة',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF005EA4),
                side: const BorderSide(color: Color(0xFF005EA4)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileContent(BuildContext context, UserProfile profile) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),

          // ── 1. Profile Header Card ──
          _buildProfileHeader(profile),
          const SizedBox(height: 20),

          // ── 2. Bento Info Cards ──
          Row(
            children: [
              Expanded(child: _buildStatusCard(profile)),
              const SizedBox(width: 14),
              Expanded(child: _buildPhoneCard(profile)),
            ],
          ),
          const SizedBox(height: 28),

          // ── 3. Account Workspace ──
          _buildSectionHeader(),
          const SizedBox(height: 14),
          _buildWorkspaceList(context, profile),
          const SizedBox(height: 28),

          // ── 4. Logout Button ──
          _buildLogoutButton(context),
          const SizedBox(height: 16),

          // ── 5. Version footer ──
          Center(
            child: Text(
              'VERSION 2.4.0 (BUILD 592)',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: const Color(0xFFC0C7D0),
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  1. PROFILE HEADER
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildProfileHeader(UserProfile profile) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar
          Stack(
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: const Color(0xFFD3E4FF),
                  image: profile.hasImage
                      ? DecorationImage(
                          image: MemoryImage(profile.imageBytes!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: profile.hasImage
                    ? null
                    : Center(
                        child: Text(
                          profile.avatarInitials,
                          style: GoogleFonts.notoKufiArabic(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF005EA4),
                          ),
                        ),
                      ),
              ),
              // Online indicator
              Positioned(
                bottom: 0,
                left: 0,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: profile.active
                        ? const Color(0xFF005EA4)
                        : const Color(0xFF717880),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),

          // Name + username + badge
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Full name
                Text(
                  profile.fullName,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 2),

                // Username
                Text(
                  '#${profile.id}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF717880),
                  ),
                ),
                const SizedBox(height: 10),

                // Role badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: profile.roleBgColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    profile.roleEnglish.toUpperCase(),
                    style: GoogleFonts.inter(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: profile.roleColor,
                      letterSpacing: 1.2,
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

  // ════════════════════════════════════════════════════════════════════════════
  //  2. BENTO INFO CARDS
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildStatusCard(UserProfile profile) {
    final isActive = profile.active;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
            'حالة الحساب',
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF717880),
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: isActive
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFFBA1A1A),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                profile.statusArabic,
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isActive
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFFBA1A1A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneCard(UserProfile profile) {
    final hasPhone = profile.phone != null && profile.phone!.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
            'رقم الهاتف',
            style: GoogleFonts.cairo(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF717880),
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            hasPhone ? profile.phone! : 'غير متوفر',
            style: GoogleFonts.notoKufiArabic(
              fontSize: hasPhone ? 16 : 14,
              fontWeight: FontWeight.w700,
              color: hasPhone
                  ? const Color(0xFF191C1E)
                  : const Color(0xFF717880),
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  3. ACCOUNT WORKSPACE
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildSectionHeader() {
    return Text(
      'مساحة العمل',
      style: GoogleFonts.cairo(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF717880),
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildWorkspaceList(BuildContext context, UserProfile profile) {
    return Column(
      children: [
        _buildWorkspaceTile(
          icon: Icons.language_rounded,
          iconBg: const Color(0xFFD3E4FF),
          iconColor: const Color(0xFF005EA4),
          title: 'تفضيلات اللغة',
          trailing: Text(
            'العربية',
            style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: const Color(0xFF717880),
            ),
          ),
          onTap: () => _showLanguageSheet(context),
        ),
        // Camera management — officer only
        if (profile.role == 1) ...[
          const SizedBox(height: 12),
          _buildWorkspaceTile(
            icon: Icons.videocam_rounded,
            iconBg: const Color(0xFFFFDAD6),
            iconColor: const Color(0xFFBA1A1A),
            title: 'إدارة الكاميرات',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CameraManagementView(),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        _buildWorkspaceTile(
          icon: Icons.settings_outlined,
          iconBg: const Color(0xFFF2F4F6),
          iconColor: const Color(0xFF48626E),
          title: 'إعدادات النظام',
          onTap: () => _showSystemSettingsSheet(context, profile),
        ),
        const SizedBox(height: 12),
        _buildWorkspaceTile(
          icon: Icons.shield_outlined,
          iconBg: const Color(0xFFF3E5F5),
          iconColor: const Color(0xFF6A1B9A),
          title: 'الأمان والخصوصية',
          onTap: () => _showSecuritySheet(context, profile),
        ),
        const SizedBox(height: 12),
        _buildWorkspaceTile(
          icon: Icons.help_outline_rounded,
          iconBg: const Color(0xFFE8F5E9),
          iconColor: const Color(0xFF2E7D32),
          title: 'مركز الدعم',
          onTap: () => _showSupportSheet(context),
        ),
      ],
    );
  }

  Widget _buildWorkspaceTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF191C1E),
                ),
              ),
            ),
            if (trailing != null) ...[
              trailing,
              const SizedBox(width: 8),
            ],
            const Icon(
              Icons.chevron_left_rounded,
              color: Color(0xFFC0C7D0),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  LANGUAGE BOTTOM SHEET
  // ════════════════════════════════════════════════════════════════════════════

  void _showLanguageSheet(BuildContext context) {
    int selectedLang = 0; // 0 = Arabic (default)

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag handle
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
                    const SizedBox(height: 20),
                    Text(
                      'اختر اللغة',
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'لغة واجهة التطبيق',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        color: const Color(0xFF717880),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildRadioOption(
                      label: 'العربية',
                      subtitle: 'Arabic',
                      isSelected: selectedLang == 0,
                      onTap: () => setSheetState(() => selectedLang = 0),
                    ),
                    const SizedBox(height: 10),
                    _buildRadioOption(
                      label: 'English',
                      subtitle: 'الإنجليزية',
                      isSelected: selectedLang == 1,
                      onTap: () => setSheetState(() => selectedLang = 1),
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Text(
                        'التطبيق يدعم اللغة العربية حالياً',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: const Color(0xFFC0C7D0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildRadioOption({
    required String label,
    required String subtitle,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFD3E4FF).withValues(alpha: 0.5)
              : const Color(0xFFF2F4F6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF005EA4)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.cairo(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF191C1E),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: const Color(0xFF717880),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected
                  ? const Color(0xFF005EA4)
                  : const Color(0xFFC0C7D0),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  SYSTEM SETTINGS BOTTOM SHEET
  // ════════════════════════════════════════════════════════════════════════════

  void _showSystemSettingsSheet(BuildContext context, UserProfile profile) {
    bool notificationsEnabled = true;
    final bool isAdmin = profile.role == 0;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag handle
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
                    const SizedBox(height: 20),
                    Text(
                      'إعدادات النظام',
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Notifications toggle — only for Officer & Worker
                    if (!isAdmin) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F4F6),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD3E4FF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.notifications_active_outlined,
                                size: 18,
                                color: Color(0xFF005EA4),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'الإشعارات',
                                style: GoogleFonts.cairo(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF191C1E),
                                ),
                              ),
                            ),
                            Switch.adaptive(
                              value: notificationsEnabled,
                              activeColor: const Color(0xFF005EA4),
                              onChanged: (val) {
                                setSheetState(
                                  () => notificationsEnabled = val,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // App info
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F4F6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'معلومات التطبيق',
                            style: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF717880),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _buildInfoRow('الإصدار', '2.4.0'),
                          const SizedBox(height: 6),
                          _buildInfoRow('رقم البناء', '592'),
                          const SizedBox(height: 6),
                          _buildInfoRow('النظام', 'Flutter / Dart'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF48626E),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF191C1E),
          ),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  SECURITY & PRIVACY BOTTOM SHEET (sub-menu with options)
  // ════════════════════════════════════════════════════════════════════════════

  void _showSecuritySheet(BuildContext context, UserProfile profile) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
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
                const SizedBox(height: 20),
                Text(
                  'الأمان والخصوصية',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'إدارة إعدادات الأمان لحسابك',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: const Color(0xFF717880),
                  ),
                ),
                const SizedBox(height: 20),

                // Change Password option
                _buildSecurityOption(
                  icon: Icons.lock_outline_rounded,
                  iconBg: const Color(0xFFF3E5F5),
                  iconColor: const Color(0xFF6A1B9A),
                  title: 'تغيير كلمة المرور',
                  subtitle: 'تحديث كلمة مرور حسابك',
                  onTap: () {
                    Navigator.pop(ctx);
                    _showChangePasswordSheet(context, profile);
                  },
                ),
                const SizedBox(height: 10),

                // Login sessions info
                _buildSecurityOption(
                  icon: Icons.devices_rounded,
                  iconBg: const Color(0xFFD3E4FF),
                  iconColor: const Color(0xFF005EA4),
                  title: 'جلسات تسجيل الدخول',
                  subtitle: 'عرض الأجهزة المتصلة بحسابك',
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'هذه الميزة قيد التطوير',
                          style: GoogleFonts.cairo(
                            fontWeight: FontWeight.w600,
                          ),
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
                  },
                ),
                const SizedBox(height: 10),

                // Privacy policy
                _buildSecurityOption(
                  icon: Icons.privacy_tip_outlined,
                  iconBg: const Color(0xFFE8F5E9),
                  iconColor: const Color(0xFF2E7D32),
                  title: 'سياسة الخصوصية',
                  subtitle: 'اطلع على سياسة حماية البيانات',
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'هذه الميزة قيد التطوير',
                          style: GoogleFonts.cairo(
                            fontWeight: FontWeight.w600,
                          ),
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
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSecurityOption({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F4F6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF191C1E),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: const Color(0xFF717880),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_left_rounded,
              color: Color(0xFFC0C7D0),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  SUPPORT CENTER BOTTOM SHEET
  // ════════════════════════════════════════════════════════════════════════════

  void _showSupportSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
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
                const SizedBox(height: 20),
                Text(
                  'مركز الدعم',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'نحن هنا لمساعدتك',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: const Color(0xFF717880),
                  ),
                ),
                const SizedBox(height: 20),

                // Email support
                _buildSupportTile(
                  icon: Icons.email_outlined,
                  iconBg: const Color(0xFFD3E4FF),
                  iconColor: const Color(0xFF005EA4),
                  title: 'البريد الإلكتروني',
                  value: 'support@salamtak.app',
                ),
                const SizedBox(height: 10),

                // Phone support
                _buildSupportTile(
                  icon: Icons.phone_outlined,
                  iconBg: const Color(0xFFE8F5E9),
                  iconColor: const Color(0xFF2E7D32),
                  title: 'الهاتف',
                  value: '+966 XX XXX XXXX',
                ),
                const SizedBox(height: 10),

                // FAQ
                _buildSupportTile(
                  icon: Icons.quiz_outlined,
                  iconBg: const Color(0xFFFFF3E0),
                  iconColor: const Color(0xFF7F5300),
                  title: 'الأسئلة الشائعة',
                  value: 'قريباً',
                ),
                const SizedBox(height: 16),

                Center(
                  child: Text(
                    'ساعات العمل: الأحد - الخميس ٨ ص - ٥ م',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: const Color(0xFFC0C7D0),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSupportTile({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4F6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF717880),
                  ),
                ),
                Text(
                  value,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF191C1E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  CHANGE PASSWORD BOTTOM SHEET
  // ════════════════════════════════════════════════════════════════════════════

  void _showChangePasswordSheet(BuildContext context, UserProfile profile) {
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isUpdating = false;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  16,
                  24,
                  MediaQuery.of(ctx).viewInsets.bottom + 32,
                ),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Drag handle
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
                      const SizedBox(height: 20),

                      // Title
                      Text(
                        'تغيير كلمة المرور',
                        style: GoogleFonts.notoKufiArabic(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF191C1E),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'أدخل كلمة مرور جديدة لحسابك',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: const Color(0xFF717880),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // New password field
                      Text(
                        'كلمة المرور الجديدة',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF41474F),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: newPasswordController,
                        obscureText: obscureNew,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.cairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF191C1E),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'يرجى إدخال كلمة المرور الجديدة';
                          }
                          if (value.length < 4) {
                            return 'كلمة المرور قصيرة جداً';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          hintText: '••••••••',
                          hintStyle: GoogleFonts.cairo(
                            fontSize: 15,
                            color: const Color(0xFF717880),
                          ),
                          prefixIcon: const Icon(
                            Icons.lock_outline_rounded,
                            color: Color(0xFF717880),
                            size: 20,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureNew
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: const Color(0xFF717880),
                              size: 20,
                            ),
                            onPressed: () {
                              setSheetState(() => obscureNew = !obscureNew);
                            },
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F6),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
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
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFBA1A1A),
                              width: 1.5,
                            ),
                          ),
                          errorStyle: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFBA1A1A),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Confirm password field
                      Text(
                        'تأكيد كلمة المرور',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF41474F),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: confirmPasswordController,
                        obscureText: obscureConfirm,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.cairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF191C1E),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'يرجى تأكيد كلمة المرور';
                          }
                          if (value != newPasswordController.text) {
                            return 'كلمات المرور غير متطابقة';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          hintText: '••••••••',
                          hintStyle: GoogleFonts.cairo(
                            fontSize: 15,
                            color: const Color(0xFF717880),
                          ),
                          prefixIcon: const Icon(
                            Icons.lock_outline_rounded,
                            color: Color(0xFF717880),
                            size: 20,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscureConfirm
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: const Color(0xFF717880),
                              size: 20,
                            ),
                            onPressed: () {
                              setSheetState(
                                () => obscureConfirm = !obscureConfirm,
                              );
                            },
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF2F4F6),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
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
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Color(0xFFBA1A1A),
                              width: 1.5,
                            ),
                          ),
                          errorStyle: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFBA1A1A),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF005EA4), Color(0xFF0077CE)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF005EA4)
                                    .withValues(alpha: 0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: isUpdating
                                ? null
                                : () async {
                                    if (!formKey.currentState!.validate()) {
                                      return;
                                    }

                                    setSheetState(() => isUpdating = true);

                                    try {
                                      await UserManagementService.updatePassword(
                                        token: token,
                                        username: profile.username,
                                        newPassword:
                                            newPasswordController.text,
                                      );

                                      if (!ctx.mounted) return;
                                      Navigator.pop(ctx);

                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'تم تحديث كلمة المرور بنجاح',
                                            style: GoogleFonts.cairo(
                                              fontWeight: FontWeight.w600,
                                            ),
                                            textDirection: TextDirection.rtl,
                                          ),
                                          backgroundColor:
                                              const Color(0xFF005EA4),
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          margin: const EdgeInsets.all(16),
                                        ),
                                      );
                                    } catch (e) {
                                      setSheetState(
                                        () => isUpdating = false,
                                      );
                                      if (!ctx.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'فشل في تحديث كلمة المرور. حاول مرة أخرى.',
                                            style: GoogleFonts.cairo(
                                              fontWeight: FontWeight.w600,
                                            ),
                                            textDirection: TextDirection.rtl,
                                          ),
                                          backgroundColor:
                                              const Color(0xFFBA1A1A),
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          margin: const EdgeInsets.all(16),
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              disabledBackgroundColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: isUpdating
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    'تحديث كلمة المرور',
                                    style: GoogleFonts.cairo(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  //  4. LOGOUT BUTTON
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildLogoutButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton.icon(
        onPressed: () => _handleLogout(context),
        icon: const Icon(Icons.logout_rounded, size: 20),
        label: Text(
          'تسجيل الخروج من سلامتك',
          style: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFFDAD6),
          foregroundColor: const Color(0xFFBA1A1A),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    // Clear all stored credentials
    await SecureStorageService.clearAll();

    if (!context.mounted) return;

    // Navigate to login and remove all previous routes
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/login',
      (route) => false,
    );
  }
}
