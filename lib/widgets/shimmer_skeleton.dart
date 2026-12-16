import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class ShimmerScope extends StatefulWidget {
  const ShimmerScope({super.key, required this.child});

  final Widget child;

  @override
  State<ShimmerScope> createState() => _ShimmerScopeState();
}

class _ShimmerScopeState extends State<ShimmerScope>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? const Color(0xFF1A2922)
        : const Color(0xFFE3ECE7);
    final highlightColor = isDark
        ? const Color(0xFF283E34)
        : const Color(0xFFF3F8F5);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = _controller.value * 2.4 - 0.7;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide, -0.2),
              end: Alignment(0.2 + slide, 0.2),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.1, 0.5, 0.9],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.radius = 10,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2922) : const Color(0xFFE3ECE7),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class CenterListSkeleton extends StatelessWidget {
  const CenterListSkeleton({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    return ShimmerScope(
      child: Column(
        children: List.generate(itemCount, (i) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ShimmerBox(width: 68, height: 22, radius: 12),
                    SizedBox(width: 8),
                    ShimmerBox(width: 58, height: 14, radius: 8),
                    Spacer(),
                    ShimmerBox(width: 28, height: 28, radius: 14),
                  ],
                ),
                SizedBox(height: 10),
                ShimmerBox(width: 200, height: 18, radius: 8),
                SizedBox(height: 6),
                ShimmerBox(width: 150, height: 13, radius: 6),
                SizedBox(height: 12),
                Row(
                  children: [
                    ShimmerBox(width: 72, height: 24, radius: 12),
                    SizedBox(width: 8),
                    ShimmerBox(width: 64, height: 24, radius: 12),
                    SizedBox(width: 8),
                    ShimmerBox(width: 84, height: 24, radius: 12),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class CardListSkeleton extends StatelessWidget {
  const CardListSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    return ShimmerScope(
      child: Column(
        children: List.generate(itemCount, (i) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
            ),
            child: const Row(
              children: [
                ShimmerBox(width: 44, height: 44, radius: 22),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 160, height: 15, radius: 6),
                      SizedBox(height: 6),
                      ShimmerBox(width: 210, height: 12, radius: 6),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
