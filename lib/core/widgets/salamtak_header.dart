import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/app_colors.dart';

/// Unified, reusable header/AppBar for the Salamtak application.
///
/// Features smooth rounded bottom corners with a brand-tinted elevation
/// shadow, inspired by modern card-style header designs. The pure-white
/// surface pops cleanly against the app's light-grey background.
///
/// Implements [PreferredSizeWidget] for use with `Scaffold(appBar: ...)`.
class SalamtakHeader extends StatelessWidget implements PreferredSizeWidget {
  /// Whether to show the lens-framed profile avatar.
  final bool showProfileAvatar;

  /// Called when the profile avatar is tapped.
  final VoidCallback? onProfileTap;

  /// Optional action widgets rendered before the profile avatar.
  final List<Widget>? actions;

  /// Profile image bytes for the avatar (decoded from Base64).
  final Uint8List? profileImageBytes;

  /// Fallback initials when no profile image is available.
  final String? profileInitials;

  /// Faint lens watermark behind the header content (dashboard pages).
  final bool showLensWatermark;

  // ── Geometry ────────────────────────────────────────────────────────────────
  static const double _kContentHeight = 85.0;
  static const double _kCornerRadius = 28.0;

  const SalamtakHeader({
    super.key,
    this.showProfileAvatar = true,
    this.onProfileTap,
    this.actions,
    this.profileImageBytes,
    this.profileInitials,
    this.showLensWatermark = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(_kContentHeight);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 8,
      shadowColor: AppColors.primary.withValues(alpha: 0.18),
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(_kCornerRadius),
        bottomRight: Radius.circular(_kCornerRadius),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: _kContentHeight,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 0),
            child: Stack(
              children: [
                // ── Optional lens watermark ──
                if (showLensWatermark) _buildLensWatermark(),

                // ── Centered: Brand Logo ──
                Center(child: _buildLogo()),

                // ── Trailing: Actions + Profile Avatar ──
                if (_hasTrailing)
                  PositionedDirectional(
                    end: 0,
                    top: 0,
                    bottom: 0,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: _buildTrailingActions(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Whether there are any trailing widgets to render.
  bool get _hasTrailing =>
      showProfileAvatar || (actions != null && actions!.isNotEmpty);

  // ═══════════════════════════════════════════════════════════════════════════
  //  LOGO (Centered)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildLogo() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 32),
      child: Image.asset(
        'images/logo.png',
        height: 30,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  TRAILING ACTIONS
  // ═══════════════════════════════════════════════════════════════════════════

  List<Widget> _buildTrailingActions() {
    final List<Widget> trailing = [];

    if (actions != null) {
      for (final action in actions!) {
        trailing.add(action);
        trailing.add(const SizedBox(width: 2));
      }
    }

    if (showProfileAvatar) {
      trailing.add(_buildProfileAvatar());
    }

    return trailing;
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  PROFILE AVATAR — Lens Integration
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildProfileAvatar() {
    final bool hasImage =
        profileImageBytes != null && profileImageBytes!.isNotEmpty;

    return GestureDetector(
      onTap: onProfileTap,
      child: Semantics(
        label: 'Profile',
        button: true,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // ── Outer decorative lens ring ──
              Positioned.fill(
                child: Image.asset(
                  'images/lens.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),

              // ── Inner profile circle ──
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primarySurface,
                  border: Border.all(color: AppColors.surface, width: 1.5),
                  image: hasImage
                      ? DecorationImage(
                          image: MemoryImage(profileImageBytes!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: hasImage
                    ? null
                    : Center(
                        child: Text(
                          profileInitials ?? '؟',
                          style: GoogleFonts.notoKufiArabic(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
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

  // ═══════════════════════════════════════════════════════════════════════════
  //  LENS WATERMARK
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildLensWatermark() {
    return Positioned.fill(
      child: Center(
        // Opacity applied via the image's own paint (GPU) rather than the
        // Opacity widget, which would allocate an offscreen layer. Perf Plan 1.3.
        child: Image.asset(
          'images/lens.png',
          height: 100,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.low,
          opacity: const AlwaysStoppedAnimation(0.03),
        ),
      ),
    );
  }
}
