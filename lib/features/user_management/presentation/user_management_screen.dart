import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../data/user_management_service.dart';

class UserManagementScreen extends StatefulWidget {
  final String token;

  const UserManagementScreen({super.key, required this.token});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String _selectedRole = 'عامل';
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  File? _pickedImage;
  final _imagePicker = ImagePicker();

  final _roles = ['مدير', 'مسؤول سلامة', 'عامل'];

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FB),
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              // ── Header bar ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 24, 0),
                  child: Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF191C1E)
                                  .withValues(alpha: 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_forward_rounded,
                              color: Color(0xFF191C1E)),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'إضافة مستخدم جديد',
                        style: GoogleFonts.notoKufiArabic(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF191C1E),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── Description ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Text(
                    'إنشاء ملف وصول آمن جديد لفريقك. تأكد من تعيين أدوار الأمان بشكل صحيح للحفاظ على بروتوكولات السلامة.',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: const Color(0xFF48626E),
                      height: 1.6,
                    ),
                  ),
                ),
              ),

              // ── Form content ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ═══════════════════════════════════
                        // PROFILE PICTURE
                        // ═══════════════════════════════════
                        Center(
                          child: Column(
                            children: [
                              GestureDetector(
                                onTap: _pickImage,
                                child: Stack(
                                  children: [
                                    Container(
                                      width: 110,
                                      height: 110,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFFE6E8EA),
                                        image: _pickedImage != null
                                            ? DecorationImage(
                                                image:
                                                    FileImage(_pickedImage!),
                                                fit: BoxFit.cover,
                                              )
                                            : null,
                                      ),
                                      child: _pickedImage == null
                                          ? const Icon(
                                              Icons.person_rounded,
                                              size: 52,
                                              color: Color(0xFF9EA3AB),
                                            )
                                          : null,
                                    ),
                                    Positioned(
                                      bottom: 2,
                                      right: 2,
                                      child: Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF005EA4),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'إضافة صورة شخصية',
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF717880),
                                  letterSpacing: 0,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 28),

                        // ═══════════════════════════════════
                        // SECTION 1: Personal Details
                        // ═══════════════════════════════════
                        _buildSectionHeader(
                          icon: Icons.person_outline_rounded,
                          title: 'البيانات الشخصية',
                        ),
                        const SizedBox(height: 16),

                        _buildFormCard(
                          children: [
                            _buildLabel('الاسم الكامل'),
                            const SizedBox(height: 8),
                            _buildTextField(
                              controller: _fullNameController,
                              hintText: 'مثال: أحمد منصور',
                              icon: Icons.badge_outlined,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'يرجى إدخال الاسم الكامل';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            _buildLabel('اسم المستخدم'),
                            const SizedBox(height: 8),
                            _buildTextField(
                              controller: _usernameController,
                              hintText: 'مثال: ahmed_mansour',
                              icon: Icons.alternate_email_rounded,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'يرجى إدخال اسم المستخدم';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            _buildLabel('رقم الهاتف'),
                            const SizedBox(height: 8),
                            _buildTextField(
                              controller: _phoneController,
                              hintText: 'مثال: +962 7XX XXX XXX',
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'يرجى إدخال رقم الهاتف';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),

                        const SizedBox(height: 28),

                        // ═══════════════════════════════════
                        // SECTION 2: Access Control
                        // ═══════════════════════════════════
                        _buildSectionHeader(
                          icon: Icons.shield_outlined,
                          title: 'التحكم بالوصول',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'تحدد الأدوار مستويات الوصول لسجلات السلامة وعناصر التحكم ولوحات الإدارة.',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            color: const Color(0xFF717880),
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),

                        _buildFormCard(
                          children: [
                            _buildLabel('الدور'),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: _roles.map((role) {
                                final isSelected = _selectedRole == role;
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _selectedRole = role),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFF005EA4)
                                          : const Color(0xFFF2F4F6),
                                      borderRadius:
                                          BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFF005EA4)
                                            : const Color(0xFFC0C7D0),
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _getRoleIcon(role),
                                          size: 18,
                                          color: isSelected
                                              ? Colors.white
                                              : const Color(0xFF717880),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          role,
                                          style: GoogleFonts.cairo(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: isSelected
                                                ? Colors.white
                                                : const Color(0xFF41474F),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),

                        const SizedBox(height: 28),

                        // ═══════════════════════════════════
                        // SECTION 3: Security Credentials
                        // ═══════════════════════════════════
                        _buildSectionHeader(
                          icon: Icons.lock_outline_rounded,
                          title: 'بيانات الأمان',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'راجع جميع الحقول قبل الإرسال.',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            color: const Color(0xFF717880),
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),

                        _buildFormCard(
                          children: [
                            _buildLabel('كلمة المرور'),
                            const SizedBox(height: 8),
                            _buildTextField(
                              controller: _passwordController,
                              hintText: 'أدخل كلمة مرور قوية',
                              icon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'يرجى إدخال كلمة المرور';
                                }
                                if (v.length < 6) {
                                  return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
                                }
                                return null;
                              },
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF717880),
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                            const SizedBox(height: 20),

                            _buildLabel('تأكيد كلمة المرور'),
                            const SizedBox(height: 8),
                            _buildTextField(
                              controller: _confirmPasswordController,
                              hintText: 'أعد إدخال كلمة المرور',
                              icon: Icons.lock_outline_rounded,
                              obscureText: _obscureConfirm,
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'يرجى تأكيد كلمة المرور';
                                }
                                if (v != _passwordController.text) {
                                  return 'كلمتا المرور غير متطابقتين';
                                }
                                return null;
                              },
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirm
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: const Color(0xFF717880),
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 36),

                        // ═══════════════════════════════════
                        // SUBMIT BUTTON
                        // ═══════════════════════════════════
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFF005EA4),
                                  Color(0xFF0077CE),
                                ],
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
                            child: ElevatedButton.icon(
                              onPressed: _isSubmitting ? null : _handleSubmit,
                              icon: _isSubmitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.person_add_rounded,
                                      color: Colors.white, size: 20),
                              label: Text(
                                _isSubmitting ? 'جاري الإنشاء...' : 'إنشاء المستخدم',
                                style: GoogleFonts.cairo(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF48626E),
                              side: const BorderSide(
                                  color: Color(0xFFC0C7D0), width: 1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              'إلغاء',
                              style: GoogleFonts.cairo(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF48626E),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════
  //  HELPERS
  // ══════════════════════════════════════

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFD3E4FF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: const Color(0xFF005EA4)),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: GoogleFonts.notoKufiArabic(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF191C1E),
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard({required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF191C1E).withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.cairo(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF41474F),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      style: GoogleFonts.cairo(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: const Color(0xFF191C1E),
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintTextDirection: TextDirection.rtl,
        hintStyle: GoogleFonts.cairo(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: const Color(0xFF717880),
        ),
        prefixIcon: Icon(icon, color: const Color(0xFF717880), size: 20),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFFF2F4F6),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF005EA4), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFBA1A1A), width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFBA1A1A), width: 2),
        ),
        errorStyle: GoogleFonts.cairo(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: const Color(0xFFBA1A1A),
        ),
      ),
    );
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFC0C7D0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'اختر مصدر الصورة',
                style: GoogleFonts.notoKufiArabic(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF191C1E),
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD3E4FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      color: Color(0xFF005EA4), size: 22),
                ),
                title: Text('الكاميرا',
                    style: GoogleFonts.cairo(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD3E4FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.photo_library_rounded,
                      color: Color(0xFF005EA4), size: 22),
                ),
                title: Text('المعرض',
                    style: GoogleFonts.cairo(
                        fontSize: 15, fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    final picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );

    if (picked != null) {
      setState(() => _pickedImage = File(picked.path));
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'مدير':
        return Icons.admin_panel_settings_outlined;
      case 'مسؤول سلامة':
        return Icons.shield_outlined;
      case 'عامل':
        return Icons.engineering_outlined;
      default:
        return Icons.person_outline;
    }
  }

  /// Maps Arabic role label → API level int.
  int _getRoleLevel(String role) {
    switch (role) {
      case 'مدير':
        return 0;
      case 'مسؤول سلامة':
        return 1;
      case 'عامل':
        return 2;
      default:
        return 2;
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      // Convert image to Base64 if selected
      String? imgBase64;
      if (_pickedImage != null) {
        final bytes = await _pickedImage!.readAsBytes();
        imgBase64 = base64Encode(bytes);
      }

      await UserManagementService.createUser(
        token: widget.token,
        name: _fullNameController.text.trim(),
        phone: _phoneController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        level: _getRoleLevel(_selectedRole),
        imgBase64: imgBase64,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم إنشاء المستخدم بنجاح',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          backgroundColor: const Color(0xFF005EA4),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          margin: const EdgeInsets.all(16),
        ),
      );
      Navigator.pop(context, true); // true = user was created, trigger refresh
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'فشل في إنشاء المستخدم. حاول مرة أخرى.',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
            textDirection: TextDirection.rtl,
          ),
          backgroundColor: const Color(0xFFBA1A1A),
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          margin: const EdgeInsets.all(16),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
