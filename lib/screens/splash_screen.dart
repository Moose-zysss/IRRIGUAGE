import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'main_navigation_screen.dart';
import 'welcome_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _zoomAnimation;
  late Animation<double> _rotateAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    // Subtle zoom: 1.0 ↔ 1.04
    _zoomAnimation = Tween<double>(
      begin: 1.0,
      end: 1.04,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    // Gentle rotation for the logo: -5° ↔ 5°
    _rotateAnimation = Tween<double>(
      begin: -0.05,
      end: 0.05,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

    _checkAuthAndNavigate();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _checkAuthAndNavigate() async {
    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => MainNavigationScreen(user: user)),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      );
    }
  }

  Widget buildDrop({
    double? top,
    double? left,
    double? right,
    double? bottom,
    required double size,
    required double opacity,
  }) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: FadeTransition(
        opacity: Tween<double>(
          begin: opacity * 0.5,
          end: opacity,
        ).animate(_controller),
        child: Icon(
          Icons.water_drop,
          size: size,
          color: Colors.tealAccent.withOpacity(opacity),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0B3B3F), Color(0xFF1E6A6F), Color(0xFF2E9E9E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            // TOP RIGHT GLOW
            Positioned(
              top: -60,
              right: -40,
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.tealAccent.withOpacity(0.08),
                ),
              ),
            ),

            // BOTTOM LEFT GLOW
            Positioned(
              bottom: -70,
              left: -50,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.04),
                ),
              ),
            ),

            // CENTER GLOW
            Positioned(
              top: 220,
              left: 40,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.tealAccent.withOpacity(0.05),
                ),
              ),
            ),

            // WATER DROPS
            buildDrop(top: 90, left: 35, size: 26, opacity: 0.10),
            buildDrop(top: 160, right: 70, size: 40, opacity: 0.08),
            buildDrop(top: 320, left: 80, size: 18, opacity: 0.12),
            buildDrop(bottom: 180, right: 45, size: 34, opacity: 0.10),
            buildDrop(bottom: 100, left: 110, size: 24, opacity: 0.09),
            buildDrop(top: 420, right: 120, size: 20, opacity: 0.07),

            // ACCENT LINE 1
            Positioned(
              top: 120,
              right: -20,
              child: Transform.rotate(
                angle: -0.4,
                child: Container(
                  width: 180,
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [
                        Colors.tealAccent.withOpacity(0.0),
                        Colors.tealAccent.withOpacity(0.45),
                        Colors.tealAccent.withOpacity(0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ACCENT LINE 2
            Positioned(
              bottom: 140,
              left: -30,
              child: Transform.rotate(
                angle: 0.5,
                child: Container(
                  width: 160,
                  height: 2,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withOpacity(0.0),
                        Colors.tealAccent.withOpacity(0.25),
                        Colors.white.withOpacity(0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // MAIN CONTENT with subtle zoom + logo rotation + progress bar
            Center(
              child: AnimatedBuilder(
                animation: _zoomAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _zoomAnimation.value,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // LOGO + ROTATION ANIMATION
                        SizedBox(
                          width: 250,
                          height: 250,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Outer decorative ring (no loading)
                              Container(
                                width: 245,
                                height: 245,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.08),
                                    width: 2,
                                  ),
                                ),
                              ),

                              // Second ring
                              Container(
                                width: 228,
                                height: 228,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.06),
                                    width: 1.5,
                                  ),
                                ),
                              ),

                              // Logo with rotation
                              RotationTransition(
                                turns: _rotateAnimation,
                                child: Container(
                                  width: 210,
                                  height: 210,
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withOpacity(0.08),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.12),
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.15),
                                        blurRadius: 30,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Image.asset(
                                    'assets/logo.png',
                                    fit: BoxFit.contain,
                                    errorBuilder:
                                        (_, __, ___) => const Icon(
                                          Icons.water_drop,
                                          size: 100,
                                          color: Colors.white,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 28),

                        // APP NAME
                        const Text(
                          'Irrigauge',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),

                        const SizedBox(height: 10),

                        // SUBTITLE
                        Text(
                          'Smart Irrigation System',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.75),
                            fontSize: 15,
                            letterSpacing: 1,
                          ),
                        ),

                        const SizedBox(height: 30),

                        // HORIZONTAL PROGRESS BAR (indeterminate)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 60),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              minHeight: 6,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.tealAccent,
                              ),
                              backgroundColor: Colors.white.withOpacity(0.15),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
