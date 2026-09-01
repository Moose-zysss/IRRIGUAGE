import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
    'Connecting to Firebase...',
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
        // Update status message based on progress
        final index = (_progress * (_statusMessages.length - 1)).floor();
        _statusMessage =
            _statusMessages[index.clamp(0, _statusMessages.length - 1)];
      });
    });

    // Start loading process
    _controller.forward().then((_) async {
      if (!mounted) return;
      // Wait a tiny bit to show "Almost ready..." before navigating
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
              const Spacer(flex: 2),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Logo
                    Container(
                      width: 160 * scale,
                      height: 160 * scale,
                      padding: EdgeInsets.all(16 * scale),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.1),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.2),
                          width: 2,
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
                            (_, __, ___) => Icon(
                              Icons.water_drop,
                              size: 70 * scale,
                              color: Colors.white,
                            ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // App name
                    Text(
                      'Irrigauge',
                      style: TextStyle(
                        fontSize: 42 * scale,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Subtitle
                    Text(
                      'Smart Irrigation System',
                      style: TextStyle(
                        fontSize: 16 * scale,
                        color: Colors.white.withOpacity(0.7),
                        fontFamily: 'Poppins',
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Progress bar + status message
                    Column(
                      children: [
                        // Status text
                        Text(
                          _statusMessage,
                          style: TextStyle(
                            fontSize: 14 * scale,
                            color: Colors.white.withOpacity(0.8),
                            fontFamily: 'Poppins',
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Progress bar
                        SizedBox(
                          width: 200 * scale,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: _progress,
                              minHeight: 5,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.tealAccent,
                              ),
                              backgroundColor: Colors.white.withOpacity(0.2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 3),
            ],
          ),
        ),
      ),
    );
  }
}
