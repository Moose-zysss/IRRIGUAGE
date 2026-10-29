import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../widgets/gradient_background.dart';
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
  late Animation<double> _progressAnimation;
  double _progress = 0.0;
  String _statusMessage = 'Initializing...';
  bool _isLoadingComplete = false;

  final List<String> _statusMessages = [
    'Connecting to database...',
    'Checking user credentials...',
    'Loading your profile...',
    'Preparing dashboard...',
    'Almost ready...',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..addListener(() {
      setState(() {
        _progress = _controller.value;
        final index = (_progress * (_statusMessages.length - 1)).floor();
        _statusMessage =
            _statusMessages[index.clamp(0, _statusMessages.length - 1)];
      });
    });

    _controller.forward().then((_) async {
      if (!mounted) return;
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      _navigate();
    });
  }

  Future<void> _navigate() async {
    final user = FirebaseAuth.instance.currentUser;
    if (!mounted) return;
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final scale = (screenHeight / 800).clamp(0.75, 1.0);

    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Top spacer – increased to push content down
              const Spacer(flex: 3),

              // Logo + title (centered)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 160 * scale,
                      height: 160 * scale,
                      padding: EdgeInsets.all(16 * scale),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppPalette.of(
                          context,
                        ).ink.withValues(alpha: 0.1),
                        border: Border.all(
                          color: AppPalette.of(
                            context,
                          ).ink.withValues(alpha: 0.2),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppPalette.of(context).surface,
                            blurRadius: 30,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        'assets/logo.png',
                        fit: BoxFit.contain,
                        errorBuilder:
                            (_, __, ___) => Icon(
                              Icons.water_drop,
                              size: 70 * scale,
                              color: AppPalette.of(context).ink,
                            ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Text(
                      'Irrigauge',
                      style: TextStyle(
                        fontSize: 42 * scale,
                        fontWeight: FontWeight.bold,
                        color: AppPalette.of(context).ink,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 8),

                    Text(
                      'Smart Irrigation System',
                      style: TextStyle(
                        fontSize: 16 * scale,
                        color: AppPalette.of(
                          context,
                        ).ink.withValues(alpha: 0.7),
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ),

              // Flexible spacer to push loading section down
              const Spacer(flex: 2),

              // Loading section – pushed to bottom
              Column(
                children: [
                  // Progress bar
                  SizedBox(
                    width: 200 * scale,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 5,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppPalette.of(context).accent,
                        ),
                        backgroundColor: AppPalette.of(
                          context,
                        ).surface.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Status text – NOW BELOW the progress bar
                  Text(
                    _statusMessage,
                    style: TextStyle(
                      fontSize: 14 * scale,
                      color: AppPalette.of(context).ink.withValues(alpha: 0.8),
                      fontFamily: 'Poppins',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),

              // Bottom spacing
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}
