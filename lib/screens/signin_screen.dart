import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../config/app_messages.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/app_notice.dart';
import '../widgets/app_ui.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/custom_text_field.dart';
import 'main_navigation_screen.dart';
import 'signup_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ actions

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

  Future<void> _signInWithEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      AppNotice.error('Enter your email and password.');
      return;
    }
    if (_isLoading) return;

    setState(() => _isLoading = true);
    try {
      await _authService.signInWithEmail(email, password);
      _goToApp();
    } on AuthFailure catch (e) {
      if (!mounted) return;
      if (e.code == AuthFailure.badCredentials) {
        // Wrong password, unknown user and invalid-credential look the same
        // to Firebase, so always offer the reset helper.
        _offerPasswordReset(email);
      } else {
        AppNotice.error(e.message);
      }
    } catch (_) {
      if (mounted) AppNotice.error('Sign-in failed. Try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithGoogle() => _run(() async {
    final user = await _authService.signInWithGoogle();
    // null = the user cancelled: nothing to report.
    if (user != null) _goToApp();
  }, fallbackError: 'Google sign-in failed. Try again.');

  /// "Forgot Password?" link: uses whatever is typed in the email field.
  Future<void> _onForgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      AppNotice.warning(AppMessages.enterEmailFirst);
      return;
    }
    if (!looksLikeEmail(email)) {
      AppNotice.warning(AppMessages.invalidEmail);
      return;
    }
    await _sendResetEmail(email);
  }

  /// Offered after a failed sign-in.
  Future<void> _offerPasswordReset(String email) async {
    final send = await AppDialog.confirm(
      context,
      title: 'Incorrect email or password',
      message: 'Send a password reset link to $email?',
      confirmLabel: 'Send reset link',
    );
    if (send && mounted) await _sendResetEmail(email);
  }

  /// One reset flow for both entry points above.
  Future<void> _sendResetEmail(String email) => _run(() async {
    await _authService.resetPassword(email);
    if (!mounted) return;
    await AppDialog.info(
      context,
      title: 'Reset email sent',
      message:
          'A password reset link has been sent to $email. '
          'Check your inbox and follow the instructions.',
    );
  }, fallbackError: AppMessages.resetFailed);

  void _goToApp() {
    if (!mounted) return;
    // Clear Welcome / Sign-in so Back can't return to them.
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
                MainNavigationScreen(user: FirebaseAuth.instance.currentUser!),
      ),
      (route) => false,
    );
    AppNotice.success('Signed in successfully');
  }

  void _openSignUp() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SignUpScreen()),
    );
  }

  // -------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Sign In',
      subtitle: 'Welcome back! Please login',
      children: [
        CustomTextField(
          hint: 'Email',
          icon: Icons.email,
          controller: _emailController,
        ),
        PasswordField(controller: _passwordController),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _onForgotPassword,
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.of(context).accent,
            ),
            child: const Text('Forgot Password?'),
          ),
        ),
        const SizedBox(height: 8),
        AuthSubmitButton(
          label: 'SIGN IN',
          loading: _isLoading,
          onPressed: _signInWithEmail,
        ),
        const SizedBox(height: 16),
        const AuthOrDivider(),
        const SizedBox(height: 16),
        GoogleSignInButton(onPressed: _isLoading ? null : _signInWithGoogle),
        const SizedBox(height: 12),
        AuthSwitchRow(
          prompt: "Don't have an account? ",
          action: 'Sign Up',
          onPressed: _openSignUp,
        ),
      ],
    );
  }
}
