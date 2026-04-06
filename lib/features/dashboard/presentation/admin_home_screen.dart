import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/models/user_model.dart';
import '../../user_management/data/user_api_service.dart';
import '../../user_management/presentation/admin_add_user_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int _currentNavIndex = 0;
  String _searchQuery = '';

  // API state
  List<ApiUser> _users = [];
  bool _isLoading = true;
  String? _errorMessage;

  AppUser? _currentUser;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_currentUser == null) {
      _currentUser =
          ModalRoute.of(context)?.settings.arguments as AppUser?;
      _fetchUsers();
    }
  }

  Future<void> _fetchUsers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = _currentUser?.token ?? '';
      final users = await UserApiService.fetchUsers(token: token);
      if (!mounted) return;
      setState(() {
        _users = users;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'خطأ في الاتصال. تأكد من اتصالك بالإنترنت.';
        _isLoading = false;
      });
    }
  }

  List<ApiUser> get _filteredUsers {
    if (_searchQuery.isEmpty) return _users;
    final q = _searchQuery.toLowerCase();
    return _users
        .where((u) =>
            u.txtName.toLowerCase().contains(q) ||
            u.username.toLowerCase().contains(q) ||
            u.roleArabic.contains(q))
        .toList();
  }

  int get _adminCount => _users.where((u) => u.intLevel == 0).length;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: SafeArea(
          child: _currentNavIndex == 0
              ? _buildUsersView()
              : _buildProfileView(),
        ),
        floatingActionButton: _currentNavIndex == 0
            ? FloatingActionButton(
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AdminAddUserScreen(
                        token: _currentUser?.token ?? '',
                      ),
                    ),
                  );
                  _fetchUsers();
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
  Widget _buildUsersView() {
    return CustomScrollView(
      slivers: [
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
                      value: _isLoading ? '...' : '${_users.length}',
                      icon: Icons.people_outline_rounded,
                      iconBgColor: const Color(0xFFD3E4FF),
                      iconColor: const Color(0xFF005EA4),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      label: 'المديرون',
                      value: _isLoading ? '...' : '$_adminCount',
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
                hintText: 'البحث بالاسم أو اسم المستخدم أو الدور...',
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

        if (_isLoading)
          const SliverFillRemaining(
            child: Center(
              child: CircularProgressIndicator(
                color: Color(0xFF005EA4),
              ),
            ),
          )
        else if (_errorMessage != null)
          SliverFillRemaining(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off_rounded,
                        size: 48, color: Color(0xFF717880)),
                    const SizedBox(height: 16),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        color: const Color(0xFF717880),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _fetchUsers,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text('إعادة المحاولة',
                          style: GoogleFonts.cairo(
                              fontSize: 14, fontWeight: FontWeight.w600)),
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
            ),
          )
        else if (_filteredUsers.isEmpty)
          SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.person_search_rounded,
                      size: 48, color: Color(0xFF717880)),
                  const SizedBox(height: 16),
                  Text(
                    'لا يوجد مستخدمون',
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      color: const Color(0xFF717880),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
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
  //  STAT CARD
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
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 12),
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
  //  USER CARD
  // ══════════════════════════════════════
  Widget _buildUserCard(ApiUser u) {
    final roleColor = _getRoleColor(u.roleArabic);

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
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFFD3E4FF),
                backgroundImage: u.hasImage
                    ? MemoryImage(u.imageBytes!)
                    : null,
                child: u.hasImage
                    ? null
                    : Text(
                        u.avatarInitials,
                        style: GoogleFonts.notoKufiArabic(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF005EA4),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      u.txtName,
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${u.username}',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: const Color(0xFF717880),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: u.userStatus
                      ? const Color(0xFF2E7D32).withValues(alpha: 0.12)
                      : const Color(0xFF717880).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  u.statusArabic,
                  style: GoogleFonts.cairo(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: u.userStatus
                        ? const Color(0xFF2E7D32)
                        : const Color(0xFF717880),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Row(
            children: [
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
                        u.roleArabic,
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اسم المستخدم',
                      style: GoogleFonts.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF717880),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      u.username,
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

          Container(
            height: 1,
            color: const Color(0xFFF2F4F6),
          ),

          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              _buildActionIcon(
                icon: Icons.swap_horiz_rounded,
                tooltip: 'تغيير الدور',
                onTap: () => _showChangeRoleSheet(u),
              ),
              const SizedBox(width: 16),
              _buildActionIcon(
                icon: Icons.lock_reset_rounded,
                tooltip: 'تغيير كلمة المرور',
                onTap: () => _showChangePasswordDialog(u),
                color: const Color(0xFF005EA4),
              ),
              const SizedBox(width: 16),
              _buildActionIcon(
                icon: Icons.delete_outline_rounded,
                tooltip: 'حذف المستخدم',
                onTap: () => _showDeleteConfirmation(u),
                color: const Color(0xFFBA1A1A),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionIcon({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color color = const Color(0xFF717880),
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }

  // ══════════════════════════════════════
  //  CHANGE ROLE BOTTOM SHEET
  // ══════════════════════════════════════
  void _showChangeRoleSheet(ApiUser user) {
    int selectedLevel = user.intLevel;
    bool isUpdating = false;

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
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: const Color(0xFFD3E4FF),
                          child: Text(
                            user.avatarInitials,
                            style: GoogleFonts.notoKufiArabic(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF005EA4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.txtName,
                                style: GoogleFonts.notoKufiArabic(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF191C1E),
                                ),
                              ),
                              Text(
                                '@${user.username}',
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
                    const SizedBox(height: 24),
                    Text(
                      'تغيير الدور',
                      style: GoogleFonts.notoKufiArabic(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF191C1E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اختر الدور الجديد لهذا المستخدم',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: const Color(0xFF717880),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._buildRoleOptions(selectedLevel, (newLevel) {
                      setSheetState(() => selectedLevel = newLevel);
                    }),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: selectedLevel != user.intLevel
                              ? const LinearGradient(
                                  colors: [Color(0xFF005EA4), Color(0xFF0077CE)],
                                )
                              : null,
                          color: selectedLevel == user.intLevel
                              ? const Color(0xFFF2F4F6)
                              : null,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton(
                          onPressed: (selectedLevel == user.intLevel || isUpdating)
                              ? null
                              : () async {
                                  setSheetState(() => isUpdating = true);
                                  try {
                                    await UserApiService.updateUserRole(
                                      token: _currentUser?.token ?? '',
                                      username: user.username,
                                      newRole: selectedLevel,
                                    );
                                    if (!mounted) return;
                                    Navigator.pop(ctx);
                                    _fetchUsers();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('تم تحديث الدور بنجاح',
                                            style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                                            textDirection: TextDirection.rtl),
                                        backgroundColor: const Color(0xFF005EA4),
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        margin: const EdgeInsets.all(16),
                                      ),
                                    );
                                  } catch (e) {
                                    setSheetState(() => isUpdating = false);
                                    if (!mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('فشل في تحديث الدور. حاول مرة أخرى.',
                                            style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                                            textDirection: TextDirection.rtl),
                                        backgroundColor: const Color(0xFFBA1A1A),
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        margin: const EdgeInsets.all(16),
                                      ),
                                    );
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            disabledBackgroundColor: Colors.transparent,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          child: isUpdating
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                              : Text(
                                  'حفظ التغييرات',
                                  style: GoogleFonts.cairo(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: selectedLevel != user.intLevel ? Colors.white : const Color(0xFF717880),
                                  ),
                                ),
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

  // ══════════════════════════════════════
  //  CHANGE PASSWORD DIALOG
  // ══════════════════════════════════════
  void _showChangePasswordDialog(ApiUser user) {
    final newPasswordCtrl = TextEditingController();
    final confirmPasswordCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isSubmitting = false;
    bool obscureNew = true;
    bool obscureConfirm = true;
    String? errorMessage;

    showDialog<void>(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Dialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                insetPadding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 40),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Title ────────────────────────────────────
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD3E4FF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.lock_reset_rounded,
                                  size: 18, color: Color(0xFF005EA4)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'تغيير كلمة المرور',
                                    style: GoogleFonts.notoKufiArabic(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF191C1E),
                                    ),
                                  ),
                                  Text(
                                    user.username,
                                    style: GoogleFonts.cairo(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF717880),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // ── New Password ──────────────────────────────
                        Text(
                          'كلمة المرور الجديدة',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF48626E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: newPasswordCtrl,
                          obscureText: obscureNew,
                          textDirection: TextDirection.ltr,
                          style: GoogleFonts.cairo(
                              fontSize: 14,
                              color: const Color(0xFF191C1E)),
                          decoration: InputDecoration(
                            hintText: 'أدخل كلمة المرور الجديدة',
                            hintStyle: GoogleFonts.cairo(
                                fontSize: 13,
                                color: const Color(0xFFB0B7C0)),
                            filled: true,
                            fillColor: const Color(0xFFF7F9FB),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: Color(0xFF005EA4), width: 2),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureNew
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: const Color(0xFF717880),
                              ),
                              onPressed: () => setDialogState(
                                  () => obscureNew = !obscureNew),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'يرجى إدخال كلمة المرور';
                            }
                            if (v.trim().length < 6) {
                              return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // ── Confirm Password ──────────────────────────
                        Text(
                          'تأكيد كلمة المرور',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF48626E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: confirmPasswordCtrl,
                          obscureText: obscureConfirm,
                          textDirection: TextDirection.ltr,
                          style: GoogleFonts.cairo(
                              fontSize: 14,
                              color: const Color(0xFF191C1E)),
                          decoration: InputDecoration(
                            hintText: 'أعد إدخال كلمة المرور',
                            hintStyle: GoogleFonts.cairo(
                                fontSize: 13,
                                color: const Color(0xFFB0B7C0)),
                            filled: true,
                            fillColor: const Color(0xFFF7F9FB),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                  color: Color(0xFF005EA4), width: 2),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            suffixIcon: IconButton(
                              icon: Icon(
                                obscureConfirm
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: const Color(0xFF717880),
                              ),
                              onPressed: () => setDialogState(
                                  () => obscureConfirm = !obscureConfirm),
                            ),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'يرجى تأكيد كلمة المرور';
                            }
                            if (v.trim() != newPasswordCtrl.text.trim()) {
                              return 'كلمتا المرور غير متطابقتين';
                            }
                            return null;
                          },
                        ),

                        // ── Error Message ─────────────────────────────
                        if (errorMessage != null) ...
                          [
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFDAD6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline_rounded,
                                      size: 16, color: Color(0xFFBA1A1A)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      errorMessage!,
                                      style: GoogleFonts.cairo(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFBA1A1A),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                        const SizedBox(height: 24),

                        // ── Buttons ───────────────────────────────────
                        Row(
                          children: [
                            // Cancel
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                      color: Color(0xFFE2E8F0), width: 1.5),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14),
                                ),
                                child: Text(
                                  'إلغاء',
                                  style: GoogleFonts.cairo(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF48626E),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Submit
                            Expanded(
                              child: ElevatedButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () async {
                                        if (!formKey.currentState!.validate()) {
                                          return;
                                        }
                                        setDialogState(() {
                                          isSubmitting = true;
                                          errorMessage = null;
                                        });
                                        try {
                                          await UserApiService.updatePassword(
                                            token: _currentUser?.token ?? '',
                                            username: user.username,
                                            newPassword:
                                                newPasswordCtrl.text.trim(),
                                          );
                                          if (!mounted) return;
                                          Navigator.pop(ctx);
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'تم تحديث كلمة المرور بنجاح',
                                                style: GoogleFonts.cairo(
                                                    fontWeight:
                                                        FontWeight.w600),
                                                textDirection:
                                                    TextDirection.rtl,
                                              ),
                                              backgroundColor:
                                                  const Color(0xFF22C55E),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8)),
                                              margin: const EdgeInsets.all(16),
                                            ),
                                          );
                                        } catch (_) {
                                          setDialogState(() {
                                            isSubmitting = false;
                                            errorMessage =
                                                'فشل تحديث كلمة المرور. تحقق من اتصالك بالإنترنت.';
                                          });
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF005EA4),
                                  disabledBackgroundColor:
                                      const Color(0xFFB0B7C0),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 14),
                                  elevation: 0,
                                ),
                                child: isSubmitting
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: Colors.white),
                                      )
                                    : Text(
                                        'حفظ كلمة المرور',
                                        style: GoogleFonts.cairo(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  List<Widget> _buildRoleOptions(int selectedLevel, ValueChanged<int> onChanged) {
    final roles = [
      {'level': 0, 'label': 'مدير', 'icon': Icons.admin_panel_settings_outlined, 'desc': 'صلاحيات كاملة للإدارة'},
      {'level': 1, 'label': 'مسؤول سلامة', 'icon': Icons.shield_outlined, 'desc': 'إدارة تقارير السلامة والتنبيهات'},
      {'level': 2, 'label': 'عامل', 'icon': Icons.engineering_outlined, 'desc': 'عرض التعليمات والالتزام بالسلامة'},
    ];

    return roles.map((role) {
      final level = role['level'] as int;
      final isSelected = level == selectedLevel;

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GestureDetector(
          onTap: () => onChanged(level),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF005EA4).withValues(alpha: 0.06) : const Color(0xFFF7F9FB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected ? const Color(0xFF005EA4) : const Color(0xFFE6E8EA),
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFD3E4FF) : const Color(0xFFF2F4F6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(role['icon'] as IconData, size: 20,
                      color: isSelected ? const Color(0xFF005EA4) : const Color(0xFF717880)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(role['label'] as String,
                          style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700,
                              color: isSelected ? const Color(0xFF005EA4) : const Color(0xFF191C1E))),
                      Text(role['desc'] as String,
                          style: GoogleFonts.cairo(fontSize: 11, color: const Color(0xFF717880))),
                    ],
                  ),
                ),
                Icon(
                  isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: 22,
                  color: isSelected ? const Color(0xFF005EA4) : const Color(0xFFC0C7D0),
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  // ══════════════════════════════════════
  //  DELETE CONFIRMATION DIALOG
  // ══════════════════════════════════════
  void _showDeleteConfirmation(ApiUser user) {
    bool isDeleting = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFBA1A1A).withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.delete_forever_rounded, size: 36, color: Color(0xFFBA1A1A)),
                    ),
                    const SizedBox(height: 20),
                    Text('حذف المستخدم',
                        style: GoogleFonts.notoKufiArabic(fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFF191C1E))),
                    const SizedBox(height: 8),
                    RichText(
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      text: TextSpan(
                        style: GoogleFonts.cairo(fontSize: 13, color: const Color(0xFF48626E), height: 1.5),
                        children: [
                          const TextSpan(text: 'هل أنت متأكد من حذف '),
                          TextSpan(text: user.txtName,
                              style: GoogleFonts.cairo(fontWeight: FontWeight.w700, color: const Color(0xFF191C1E))),
                          const TextSpan(text: '؟\nلا يمكن التراجع عن هذا الإجراء.'),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF48626E),
                              side: const BorderSide(color: Color(0xFFC0C7D0)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text('إلغاء', style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w600)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: ElevatedButton(
                            onPressed: isDeleting
                                ? null
                                : () async {
                                    setDialogState(() => isDeleting = true);
                                    try {
                                      await UserApiService.deleteUser(
                                        token: _currentUser?.token ?? '',
                                        username: user.username,
                                      );
                                      if (!mounted) return;
                                      Navigator.pop(ctx);
                                      _fetchUsers();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('تم حذف المستخدم بنجاح',
                                              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                                              textDirection: TextDirection.rtl),
                                          backgroundColor: const Color(0xFF005EA4),
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          margin: const EdgeInsets.all(16),
                                        ),
                                      );
                                    } catch (e) {
                                      setDialogState(() => isDeleting = false);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('فشل في حذف المستخدم. حاول مرة أخرى.',
                                              style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                                              textDirection: TextDirection.rtl),
                                          backgroundColor: const Color(0xFFBA1A1A),
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          margin: const EdgeInsets.all(16),
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFBA1A1A),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: isDeleting
                                ? const SizedBox(width: 20, height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                                : Text('حذف', style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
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
                            onSelected: (_) {
                              Navigator.pop(context);
                              if (role == 'الكل') {
                                setState(() => _searchQuery = '');
                              } else {
                                setState(() => _searchQuery = role);
                              }
                            },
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
                            onSelected: (_) {
                              Navigator.pop(context);
                              if (status == 'الكل') {
                                setState(() => _searchQuery = '');
                              } else {
                                setState(() => _searchQuery = status);
                              }
                            },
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
  //  PROFILE TAB
  // ══════════════════════════════════════
  Widget _buildProfileView() {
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
            _currentUser?.displayName ?? 'المدير',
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
