import 'package:flutter/material.dart';

import 'shell_scope.dart';

class GradientBackground extends StatefulWidget {
  final Widget child;

  const GradientBackground({super.key, required this.child});

  @override
  State<GradientBackground> createState() => _GradientBackgroundState();
}

class _GradientBackgroundState extends State<GradientBackground>
    with TickerProviderStateMixin {
  late AnimationController _slowController;
  late AnimationController _mediumController;
  late AnimationController _fastController;

  @override
  void initState() {
    super.initState();
    _slowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);
    _mediumController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
    _fastController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _slowController.dispose();
    _mediumController.dispose();
    _fastController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Inside the swipeable pages the shell already draws one fixed background.
    if (ShellScope.isActive(context)) return widget.child;

    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B3B3F), Color(0xFF1E6A6F), Color(0xFF2E9E9E)],
        ),
      ),
      child: Stack(
        children: [
          // Large top‑right glow
          AnimatedBuilder(
            animation: _slowController,
            builder:
                (context, child) => Positioned(
                  top: -60 + (_slowController.value * 20),
                  right: -40 + (_slowController.value * 15),
                  child: child!,
                ),
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.tealAccent.withValues(alpha: 0.08),
              ),
            ),
          ),
          // Bottom‑left glow
          AnimatedBuilder(
            animation: _mediumController,
            builder:
                (context, child) => Positioned(
                  bottom: -70 + (_mediumController.value * 18),
                  left: -50 - (_mediumController.value * 10),
                  child: child!,
                ),
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
          // Center soft glow
          AnimatedBuilder(
            animation: _fastController,
            builder:
                (context, child) => Positioned(
                  top: 220 - (_fastController.value * 12),
                  left: 40 + (_fastController.value * 8),
                  child: child!,
                ),
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.tealAccent.withValues(alpha: 0.05),
              ),
            ),
          ),
          // BUBBLES
          _animatedBubble(
            controller: _slowController,
            top: 100,
            left: 30,
            size: 24,
            opacity: 0.12,
            moveX: 6,
            moveY: -15,
          ),
          _animatedBubble(
            controller: _mediumController,
            top: 150,
            right: 60,
            size: 38,
            opacity: 0.10,
            moveX: -10,
            moveY: 12,
          ),
          _animatedBubble(
            controller: _fastController,
            top: 300,
            left: 70,
            size: 16,
            opacity: 0.14,
            moveX: 8,
            moveY: -8,
          ),
          _animatedBubble(
            controller: _mediumController,
            bottom: 160,
            right: 40,
            size: 32,
            opacity: 0.11,
            moveX: 12,
            moveY: 10,
          ),
          _animatedBubble(
            controller: _slowController,
            bottom: 80,
            left: 100,
            size: 28,
            opacity: 0.09,
            moveX: -8,
            moveY: -12,
          ),
          _animatedBubble(
            controller: _fastController,
            top: 400,
            right: 110,
            size: 20,
            opacity: 0.08,
            moveX: 10,
            moveY: 6,
          ),
          // Accent lines
          AnimatedBuilder(
            animation: _slowController,
            builder:
                (context, child) => Positioned(
                  top: 120 + (_slowController.value * 10),
                  right: -20,
                  child: child!,
                ),
            child: Transform.rotate(
              angle: -0.4,
              child: Container(
                width: 180,
                height: 3,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [
                      Colors.tealAccent.withValues(alpha: 0.0),
                      Colors.tealAccent.withValues(alpha: 0.45),
                      Colors.tealAccent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _mediumController,
            builder:
                (context, child) => Positioned(
                  bottom: 140 - (_mediumController.value * 8),
                  left: -30,
                  child: child!,
                ),
            child: Transform.rotate(
              angle: 0.5,
              child: Container(
                width: 160,
                height: 2,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.0),
                      Colors.tealAccent.withValues(alpha: 0.25),
                      Colors.white.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Main content
          widget.child,
        ],
      ),
    );
  }

  Widget _animatedBubble({
    required AnimationController controller,
    double? top,
    double? left,
    double? right,
    double? bottom,
    required double size,
    required double opacity,
    required double moveX,
    required double moveY,
  }) {
    return AnimatedBuilder(
      animation: controller,
      builder:
          (context, _) => Positioned(
            top: top != null ? top + (controller.value * moveY) : null,
            left: left != null ? left + (controller.value * moveX) : null,
            right: right != null ? right - (controller.value * moveX) : null,
            bottom: bottom != null ? bottom + (controller.value * moveY) : null,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: opacity),
                boxShadow: [
                  BoxShadow(
                    color: Colors.tealAccent.withValues(alpha: opacity * 0.5),
                    blurRadius: size * 0.3,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
    );
  }
}
