import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

import '../config/app_messages.dart';
import '../services/auth_service.dart';
import '../widgets/app_notice.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/terms_screen.dart';
import 'main_navigation_screen.dart';
import 'signin_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _termsAccepted = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ actions

  void _openTerms() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TermsScreen()),
    );
  }

  void _openSignIn() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const SignInScreen()),
    );
  }

  /// Both sign-up methods need the terms accepted first.
  bool _requireTerms() {
    if (_termsAccepted) return true;
    AppNotice.warning('Accept the Terms & Conditions to continue.');
    return false;
  }

  /// Runs [action] with the loading state on. Shows [fallbackError] for
  /// anything that is not an [AuthFailure]; ignores taps while busy.
  Future<void> _run(
    Future<void> Function() action, {
    required String fallbackError,
  }) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await action();
    } on AuthFailure catch (e) {
      if (mounted) AppNotice.error(e.message);
    } catch (_) {
      if (mounted) AppNotice.error(fallbackError);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signUpWithEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (!looksLikeEmail(email)) {
      AppNotice.error('Enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      AppNotice.error('Password must be at least 6 characters.');
      return;
    }
    if (password != _confirmController.text.trim()) {
      AppNotice.error('Passwords do not match.');
      return;
    }
    if (!_requireTerms()) return;

    await _run(() async {
      // Creates the account AND users/{uid}; a Firestore hiccup is logged,
      // it no longer turns a successful sign-up into an error.
      await _authService.signUpWithEmail(email, password);
      _goToApp();
    }, fallbackError: AppMessages.generic);
  }

  Future<void> _signUpWithGoogle() async {
    if (!_requireTerms()) return;

    await _run(() async {
      final user = await _authService.signInWithGoogle();
      // null = the user cancelled: nothing to report.
      if (user != null) _goToApp();
    }, fallbackError: 'Google sign-in failed. Try again.');
  }

  void _goToApp() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
                MainNavigationScreen(user: FirebaseAuth.instance.currentUser!),
      ),
      (route) => false,
    );
    AppNotice.success('Account created');
  }

  // -------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Create Account',
      subtitle: 'Sign up to get started',
      children: [
        CustomTextField(
          hint: 'Email',
          icon: Icons.email,
          controller: _emailController,
        ),
        PasswordField(controller: _passwordController),
        PasswordField(
          controller: _confirmController,
          hint: 'Confirm Password',
          icon: Icons.lock_outline,
        ),
        const SizedBox(height: 8),
        _TermsCheckbox(
          accepted: _termsAccepted,
          onChanged: (value) => setState(() => _termsAccepted = value),
          onOpenTerms: _openTerms,
        ),
        const SizedBox(height: 20),
        AuthSubmitButton(
          label: 'SIGN UP',
          loading: _isLoading,
          onPressed: _signUpWithEmail,
        ),
        const SizedBox(height: 16),
        const AuthOrDivider(),
        const SizedBox(height: 16),
        GoogleSignInButton(onPressed: _isLoading ? null : _signUpWithGoogle),
        const SizedBox(height: 12),
        AuthSwitchRow(
          prompt: 'Already have an account? ',
          action: 'Sign In',
          onPressed: _openSignIn,
        ),
      ],
    );
  }
}

/// "I agree to the Terms & Conditions" row. Tapping the sentence toggles the
/// checkbox; tapping the underlined link opens the full terms screen.
class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({
    required this.accepted,
    required this.onChanged,
    required this.onOpenTerms,
  });

  final bool accepted;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenTerms;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Transform.scale(
          scale: 0.9,
          child: Checkbox(
            value: accepted,
            onChanged: (value) => onChanged(value ?? false),
            activeColor: AppPalette.of(context).accent,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(!accepted),
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 12,
                  color: AppPalette.of(context).ink,
                ),
                children: [
                  const TextSpan(text: 'I agree to the '),
                  WidgetSpan(
                    child: GestureDetector(
                      onTap: onOpenTerms,
                      child: Text(
                        'Terms & Conditions',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppPalette.of(context).accent,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
