import 'package:flutter/material.dart';

/// Moving "shine" over skeleton placeholders.
///
/// Wrap a group of [SkeletonBox] / [SkeletonPanel] widgets in ONE [Shimmer]
/// so the highlight sweeps across the whole group in sync, instead of every
/// box animating on its own.
///
/// Place in `lib/widgets/shimmer.dart`.
class Shimmer extends StatefulWidget {
  final Widget child;
  final Duration period;

  /// Colour of the moving highlight (defaults to the app's light teal).
  final Color highlight;

  const Shimmer({
    super.key,
    required this.child,
    this.period = const Duration(milliseconds: 1600),
    this.highlight = const Color(0xFF81E6D9),
  });

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clear = widget.highlight.withValues(alpha: 0);
    final shine = widget.highlight.withValues(alpha: 0.38);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = Curves.easeInOutSine.transform(_controller.value);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback:
              (rect) => LinearGradient(
                begin: const Alignment(-1, -0.35),
                end: const Alignment(1, 0.35),
                colors: [clear, shine, clear],
                stops: const [0.30, 0.5, 0.70],
                transform: _SlideGradient(t),
              ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

/// Slides the gradient from fully off the left edge to fully off the right.
class _SlideGradient extends GradientTransform {
  final double t; // 0..1

  const _SlideGradient(this.t);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * (t * 2 - 1), 0, 0);
  }
}

/// A plain placeholder block (bar, pill or circle).
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final bool circle;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  }) : circle = false;

  const SkeletonBox.circle({super.key, required double size})
    : width = size,
      height = size,
      radius = 0,
      circle = true;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// A placeholder card that stands in for a glass container.
class SkeletonPanel extends StatelessWidget {
  final Widget child;
  final double? height;
  final EdgeInsetsGeometry padding;
  final double radius;

  const SkeletonPanel({
    super.key,
    required this.child,
    this.height,
    this.padding = const EdgeInsets.all(12),
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: child,
    );
  }
}
