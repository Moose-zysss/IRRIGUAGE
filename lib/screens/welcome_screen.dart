import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../widgets/gradient_background.dart';
import 'signin_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Spacer(flex: 2),
              Center(
                child: Column(
                  children: [
                    Image.asset(
                      'assets/logo.png',
                      width: 160,
                      height: 160,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Irrigauge',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                        color: AppPalette.of(context).ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Smart Irrigation System',
                      style: TextStyle(
                        fontSize: 16,
                        color: AppPalette.of(context).muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(flex: 3),
              // Custom white button with gradient text
              SizedBox(
                width: 260,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SignInScreen()),
                    );
                  },
                  child: const Text('Get started'),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
