// lib/widgets/auth_widgets.dart
//
// Building blocks shared by the Sign In and Sign Up screens, so the two stay
// identical and each screen only contains what is specific to it.

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import 'custom_text_field.dart';
import 'foreground_card.dart';
import 'gradient_background.dart';
import 'gradient_button.dart';

const Color _authTeal = Color(0xFF2E9E9E);

/// Quick format check used before calling Firebase.
bool looksLikeEmail(String value) => value.contains('@') && value.contains('.');

/// Page frame: gradient background, logo and app name, then a white card with
/// a title, a subtitle and [children]. Scrolls on small screens and when the
/// keyboard is open; centers vertically on tall ones.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder:
                (context, constraints) => SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/logo.png',
                            width: 120,
                            height: 120,
                            fit: BoxFit.contain,
                          ),
                          Text(
                            'Irrigauge',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: AppPalette.of(context).ink,
                            ),
                          ),
                          const SizedBox(height: 30),
                          ForegroundCard(
                            child: Form(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 32,
                                      color: AppPalette.of(context).accent,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    subtitle,
                                    style: TextStyle(
                                      color: AppPalette.of(context).muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  ...children,
                                  const SizedBox(height: 12),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }
}

/// Password input with its own show / hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.hint = 'Password',
    this.icon = Icons.lock,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    return CustomTextField(
      hint: widget.hint,
      icon: widget.icon,
      obscure: !_visible,
      controller: widget.controller,
      suffixIcon: IconButton(
        tooltip: _visible ? 'Hide password' : 'Show password',
        icon: Icon(
          _visible ? Icons.visibility_off : Icons.visibility,
          size: 20,
        ),
        onPressed: () => setState(() => _visible = !_visible),
      ),
    );
  }
}

/// The main call to action (SIGN IN / SIGN UP).
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 260,
        child: GradientButton(
          text: loading ? 'Loading...' : label,
          onPressed: onPressed,
          isLoading: loading,
        ),
      ),
    );
  }
}

/// "—— OR ——" separator between the form and the Google button.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Divider(color: AppPalette.of(context).border, thickness: 1),
    );
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: TextStyle(color: AppPalette.of(context).muted, fontSize: 12),
          ),
        ),
        line,
      ],
    );
  }
}

/// Full-width "Continue with Google" button. Pass `null` to disable it (for
/// example while another request is running).
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Image.asset(
          'assets/google_logo.png',
          width: 22,
          height: 22,
          errorBuilder:
              (_, __, ___) =>
                  const Icon(Icons.g_mobiledata, size: 26, color: _authTeal),
        ),
        label: const Text('Continue with Google'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppPalette.of(context).ink,
          side: BorderSide(color: AppPalette.of(context).border),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// "Already have an account?  Sign In" / "Don't have an account?  Sign Up".
class AuthSwitchRow extends StatelessWidget {
  const AuthSwitchRow({
    super.key,
    required this.prompt,
    required this.action,
    required this.onPressed,
  });

  final String prompt;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(prompt, style: const TextStyle(fontSize: 13)),
        TextButton(
          onPressed: onPressed,
          child: Text(action, style: const TextStyle(fontSize: 13)),
        ),
      ],
    );
  }
}
