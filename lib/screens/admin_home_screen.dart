import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import 'admin_add_user_screen.dart';

// ── Mock data for Admin - Users screen ──
class _MockUserData {
  final String name;
  final String email;
  final String role;
  final String lastLogin;
  final String avatarInitials;

  const _MockUserData({
    required this.name,
    required this.email,
    required this.role,
    required this.lastLogin,
    required this.avatarInitials,
  });
}

const _mockUsers = [
  _MockUserData(
    name: 'أحمد منصور',
    email: 'ahmed.mansour@salamtak.com',
    role: 'مدير',
    lastLogin: 'منذ ساعتين',
    avatarInitials: 'أم',
  ),
  _MockUserData(
    name: 'سارة خليل',
    email: 's.khalil@salamtak.com',
    role: 'مسؤول سلامة',
    lastLogin: 'منذ 5 ساعات',
    avatarInitials: 'سخ',
  ),
  _MockUserData(
    name: 'عمر محمود',
    email: 'o.mahmoud@salamtak.com',
    role: 'عامل',
    lastLogin: 'منذ يوم',
    avatarInitials: 'عم',
  ),
  _MockUserData(
    name: 'ليلى ياسين',
    email: 'l.yassin@salamtak.com',
    role: 'عامل',
    lastLogin: 'منذ 3 أيام',
    avatarInitials: 'لي',
  ),
  _MockUserData(
    name: 'خالد ناصر',
    email: 'k.nasser@salamtak.com',
    role: 'مسؤول سلامة',
    lastLogin: 'منذ 12 ساعة',
    avatarInitials: 'خن',
  ),
  _MockUserData(
    name: 'فاطمة علي',
    email: 'f.ali@salamtak.com',
    role: 'مدير',
    lastLogin: 'منذ 30 دقيقة',
    avatarInitials: 'فع',
  ),
];

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _currentNavIndex = 0;
  String _searchQuery = '';

  List<_MockUserData> get _filteredUsers {
    if (_searchQuery.isEmpty) return _mockUsers;
    final q = _searchQuery.toLowerCase();
    return _mockUsers
        .where((u) =>
            u.name.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q) ||
            u.role.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final user = ModalRoute.of(context)?.settings.arguments as AppUser?;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: SafeArea(
          child: _currentNavIndex == 0
              ? _buildUsersView(user)
              : _buildProfileView(user),
        ),
        floatingActionButton: _currentNavIndex == 0
            ? FloatingActionButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AdminAddUserScreen(),
                    ),
                  );
                },
                backgroundColor: const Color(0xFF005EA4),
                child:
                    const Icon(Icons.person_add_outlined, color: Colors.white),
              )
            : null,
        bottomNavigationBar: _buildBottomNav(),
      ),
    );
  }

  // ══════════════════════════════════════
  //  USERS TAB
  // ══════════════════════════════════════
  Widget _buildUsersView(AppUser? user) {
    return CustomScrollView(
      slivers: [
        // ── Header: سلامتك + logout ──
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 24, 0),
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
                IconButton(
                  icon: const Icon(Icons.logout_rounded,
                      color: Color(0xFF717880)),
                  onPressed: () {
                    Navigator.pushReplacementNamed(context, '/login');
                  },
                ),
              ],
            ),
          ),
        ),

        // ── Section header ──
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'إدارة المستخدمين',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'إدارة صلاحيات الوصول والأمان للمؤسسة',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: const Color(0xFF48626E),
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Stat cards (horizontal layout) ──
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildStatCard(
                      label: 'إجمالي\nالمستخدمين',
                      value: '124',
                      icon: Icons.people_outline_rounded,
                      iconBgColor: const Color(0xFFD3E4FF),
                      iconColor: const Color(0xFF005EA4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      label: 'المديرون',
                      value: '12',
                      icon: Icons.admin_panel_settings_outlined,
                      iconBgColor: const Color(0xFFFFDDB3),
                      iconColor: const Color(0xFF7F5300),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Search bar ──
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: GoogleFonts.cairo(
                fontSize: 14,
                color: const Color(0xFF191C1E),
              ),
              decoration: InputDecoration(
                hintText: 'البحث بالاسم أو البريد أو الدور...',
                hintTextDirection: TextDirection.rtl,
                hintStyle: GoogleFonts.cairo(
                  fontSize: 13,
                  color: const Color(0xFF717880),
                ),
                prefixIcon: const Icon(Icons.search_rounded,
                    color: Color(0xFF717880), size: 20),
                filled: true,
                fillColor: const Color(0xFFF2F4F6),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),

        // ── Filters button ──
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _showFilterSheet(context),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(
                  'تصفية',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF48626E),
                  side: const BorderSide(color: Color(0xFFC0C7D0), width: 1),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  minimumSize: Size.zero,
                ),
              ),
            ),
          ),
        ),

        // ── User list ──
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 100),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final u = _filteredUsers[index];
                return Padding(
                  padding: EdgeInsets.only(top: index == 0 ? 0 : 16),
                  child: _buildUserCard(u),
                );
              },
              childCount: _filteredUsers.length,
            ),
          ),
        ),
      ],
    );
  }

  // ══════════════════════════════════════
  //  STAT CARD (Horizontal like design)
  // ══════════════════════════════════════
  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconBgColor,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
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
          // Icon badge
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 12),
          // Label + value column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.cairo(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF717880),
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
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

  // ══════════════════════════════════════
  //  USER CARD (matching Stitch design)
  // ══════════════════════════════════════
  Widget _buildUserCard(_MockUserData u) {
    final roleColor = _getRoleColor(u.role);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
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
        children: [
          // ── Top row: avatar + name/email ──
          Row(
            children: [
              // Circular avatar
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFD3E4FF),
                child: Text(
                  u.avatarInitials,
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF005EA4),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Name + email
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.name,
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      u.email,
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: const Color(0xFF717880),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Middle row: ROLE + LAST LOGIN ──
          Row(
            children: [
              // Role section
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الدور',
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF717880),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: roleColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        u.role,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: roleColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Last login section
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'آخر تسجيل دخول',
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF717880),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      u.lastLogin,
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── Divider ──
          Container(
            height: 1,
            color: const Color(0xFFF2F4F6),
          ),

          const SizedBox(height: 10),

          // ── Bottom row: action icons ──
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              _buildActionIcon(
                icon: Icons.edit_outlined,
                tooltip: 'تعديل المستخدم',
                onTap: () {},
              ),
              const SizedBox(width: 16),
              _buildActionIcon(
                icon: Icons.lock_reset_rounded,
                tooltip: 'إعادة تعيين كلمة المرور',
                onTap: () {},
              ),
              const SizedBox(width: 16),
              _buildActionIcon(
                icon: Icons.swap_horiz_rounded,
                tooltip: 'تغيير الدور',
                onTap: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Action icon button ──
  Widget _buildActionIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 20, color: const Color(0xFF717880)),
        ),
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'مدير':
        return const Color(0xFF7F5300);
      case 'مسؤول سلامة':
        return const Color(0xFF005EA4);
      case 'عامل':
        return const Color(0xFF48626E);
      default:
        return const Color(0xFF717880);
    }
  }

  // ── Filters bottom sheet ──
  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                  'تصفية المستخدمين',
                  style: GoogleFonts.notoKufiArabic(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF191C1E),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'حسب الدور',
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF717880),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['الكل', 'مدير', 'مسؤول سلامة', 'عامل']
                      .map((role) => FilterChip(
                            label: Text(role),
                            selected: false,
                            onSelected: (_) => Navigator.pop(context),
                            labelStyle: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            backgroundColor: const Color(0xFFF2F4F6),
                            selectedColor: const Color(0xFFD3E4FF),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide.none,
                            ),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  'حسب الحالة',
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF717880),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['الكل', 'نشط', 'غير نشط']
                      .map((status) => FilterChip(
                            label: Text(status),
                            selected: false,
                            onSelected: (_) => Navigator.pop(context),
                            labelStyle: GoogleFonts.cairo(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                            backgroundColor: const Color(0xFFF2F4F6),
                            selectedColor: const Color(0xFFD3E4FF),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide.none,
                            ),
                          ))
                      .toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ══════════════════════════════════════
  //  PROFILE TAB (placeholder)
  // ══════════════════════════════════════
  Widget _buildProfileView(AppUser? user) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFFFDDB3),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.account_circle_outlined,
              size: 48,
              color: Color(0xFF7F5300),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            user?.displayName ?? 'المدير',
            style: GoogleFonts.notoKufiArabic(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF191C1E),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'الملف الشخصي — قريباً',
            style: GoogleFonts.cairo(
              fontSize: 14,
              color: const Color(0xFF48626E),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════
  //  BOTTOM NAVIGATION
  // ══════════════════════════════════════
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                icon: Icons.group_outlined,
                activeIcon: Icons.group_rounded,
                label: 'المستخدمون',
                index: 0,
              ),
              _buildNavItem(
                icon: Icons.account_circle_outlined,
                activeIcon: Icons.account_circle_rounded,
                label: 'الملف الشخصي',
                index: 1,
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
    final isActive = _currentNavIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentNavIndex = index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
