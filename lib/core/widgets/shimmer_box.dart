import 'package:flutter/material.dart';

/// A shimmering skeleton placeholder shown while network content loads.
///
/// Sweeps a soft highlight across a rounded box using the "Atmospheric
/// Precision" neutrals, giving the app a premium, never-frozen feel while
/// on-demand data (e.g. an alert's base64 image) is fetched. Self-contained —
/// no third-party package required.
///
/// Compose several boxes to skeleton a whole panel; use [ShimmerBox.line] for
/// short text-line placeholders.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 16,
  });

  /// Convenience constructor for a short text-line skeleton.
  const ShimmerBox.line({
    super.key,
    this.width = double.infinity,
    this.height = 12,
    this.borderRadius = 6,
  });

  final double width;
  final double height;
  final double borderRadius;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  // Palette-aligned base + highlight tones for the sweep.
  static const Color _base = Color(0xFFE7ECF0);
  static const Color _highlight = Color(0xFFF6F9FB);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (bounds) {
                return LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: const [_base, _highlight, _base],
                  stops: const [0.25, 0.5, 0.75],
                  transform: _SlidingGradientTransform(_controller.value),
                ).createShader(bounds);
              },
              child: const ColoredBox(color: _base),
            );
          },
        ),
      ),
    );
  }
}

/// Slides the shimmer gradient horizontally from off-screen left to off-screen
/// right as [slide] runs 0 → 1, so the highlight sweeps fully across the box.
class _SlidingGradientTransform extends GradientTransform {
  const _SlidingGradientTransform(this.slide);

  final double slide;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final dx = bounds.width * (slide * 2 - 1);
    return Matrix4.translationValues(dx, 0, 0);
  }
}
