import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_service.dart';
import '../utils/error_utils.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/foreground_card.dart';
import '../widgets/gradient_background.dart';
import '../widgets/gradient_button.dart';
import 'main_navigation_screen.dart';
import 'phone_auth_screen.dart';
import 'signup_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  final AuthService _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ========== SIGN IN METHOD ==========
  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
      if (mounted) await _showSuccessAndNavigate();
    } on FirebaseAuthException catch (e) {
      String message = 'Sign in failed';
      switch (e.code) {
        case 'user-not-found':
          message = 'No account found';
          if (mounted) showErrorDialog(context, message);
          break;
        case 'wrong-password':
          // Show forgot password dialog as an extra helper
          if (mounted) {
            _showForgotPasswordDialog(context, _emailController.text.trim());
          }
          return; // Don't show generic error dialog
        case 'invalid-credential':
          message = 'Invalid credentials';
          if (mounted) showErrorDialog(context, message);
          break;
        default:
          if (mounted) showErrorDialog(context, message);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ========== FORGOT PASSWORD (from link) ==========
  Future<void> _forgotPasswordTap() async {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      if (mounted) {
        showErrorDialog(context, 'Please enter your email address first.');
      }
      return;
    }
    // Optional: basic email validation
    if (!email.contains('@') || !email.contains('.')) {
      if (mounted) {
        showErrorDialog(context, 'Please enter a valid email address.');
      }
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authService.resetPassword(email);
      if (mounted) {
        showDialog(
          context: context,
          builder:
              (ctx) => AlertDialog(
                title: const Text('Reset Email Sent'),
                content: Text(
                  'A password reset link has been sent to $email.\n'
                  'Check your inbox and follow the instructions.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('OK'),
                  ),
                ],
              ),
        );
      }
    } catch (e) {
      if (mounted) {
        showErrorDialog(
          context,
          'Failed to send reset email. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ========== FORGOT PASSWORD DIALOG (shown on wrong password) ==========
  void _showForgotPasswordDialog(BuildContext context, String email) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Forgot Password?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'The password you entered is incorrect.',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 12),
                Text(
                  'We can send a password reset link to:',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                Text(
                  email.isEmpty ? '(no email provided)' : email,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  if (email.isEmpty) {
                    if (mounted) {
                      showErrorDialog(
                        context,
                        'Please enter your email address first.',
                      );
                    }
                    return;
                  }
                  setState(() => _isLoading = true);
                  try {
                    await _authService.resetPassword(email);
                    if (mounted) {
                      showDialog(
                        context: context,
                        builder:
                            (ctx) => AlertDialog(
                              title: const Text('Reset Email Sent'),
                              content: Text(
                                'A password reset link has been sent to $email.\n'
                                'Check your inbox and follow the instructions.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      showErrorDialog(
                        context,
                        'Failed to send reset email. Please try again.',
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _isLoading = false);
                  }
                },
                child: const Text('Send Reset Email'),
              ),
            ],
          ),
    );
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final user = await _authService.signInWithGoogle();
      if (user != null && mounted) await _showSuccessAndNavigate();
    } on PlatformException catch (e) {
      if (e.code != 'sign_in_canceled' && mounted)
        showErrorDialog(context, 'Google sign-in failed');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showSuccessAndNavigate() async {
    await showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Success'),
            content: const Text('Signed in successfully'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'OK',
                  style: TextStyle(color: Color(0xFF2E9E9E)),
                ),
              ),
            ],
          ),
    );
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder:
              (_) => MainNavigationScreen(
                user: FirebaseAuth.instance.currentUser!,
              ),
        ),
      );
    }
  }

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
                          const Text(
                            'Irrigauge',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 30),
                          ForegroundCard(
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Sign In',
                                    style: TextStyle(
                                      fontSize: 32,
                                      color: Colors.teal,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Welcome back! Please login',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  CustomTextField(
                                    hint: 'Email or Phone',
                                    icon: Icons.email,
                                    controller: _emailController,
                                  ),
                                  CustomTextField(
                                    hint: 'Password',
                                    icon: Icons.lock,
                                    obscure: !_isPasswordVisible,
                                    controller: _passwordController,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _isPasswordVisible
                                            ? Icons.visibility_off
                                            : Icons.visibility,
                                        size: 20,
                                      ),
                                      onPressed:
                                          () => setState(
                                            () =>
                                                _isPasswordVisible =
                                                    !_isPasswordVisible,
                                          ),
                                    ),
                                  ),
                                  // ========== FORGOT PASSWORD LINK ==========
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: _forgotPasswordTap,
                                      style: TextButton.styleFrom(
                                        foregroundColor: const Color(
                                          0xFF2E9E9E,
                                        ),
                                      ),
                                      child: const Text('Forgot Password?'),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Center(
                                    child: SizedBox(
                                      width: 260,
                                      child: GradientButton(
                                        text:
                                            _isLoading
                                                ? 'Loading...'
                                                : 'SIGN IN',
                                        onPressed: _signIn,
                                        isLoading: _isLoading,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // "or" divider
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Divider(
                                          color: Colors.grey.shade300,
                                          thickness: 1,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                        ),
                                        child: Text(
                                          'OR',
                                          style: TextStyle(
                                            color: Colors.grey.shade500,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Divider(
                                          color: Colors.grey.shade300,
                                          thickness: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  // Google and Phone icon buttons with vertical divider
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      // Google button
                                      IconButton(
                                        onPressed: _signInWithGoogle,
                                        icon: Image.asset(
                                          'assets/google_logo.png',
                                          width: 32,
                                          height: 32,
                                          errorBuilder:
                                              (_, __, ___) => const Icon(
                                                Icons.g_mobiledata,
                                                size: 32,
                                                color: Color(0xFF2E9E9E),
                                              ),
                                        ),
                                        tooltip: 'Sign in with Google',
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        height: 30,
                                        width: 1,
                                        color: Colors.grey.shade400,
                                      ),
                                      const SizedBox(width: 8),
                                      // Phone button
                                      IconButton(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder:
                                                  (_) =>
                                                      const PhoneAuthScreen(),
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.phone_android,
                                          size: 32,
                                          color: Color(0xFF2E9E9E),
                                        ),
                                        tooltip: 'Sign in with Phone',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // Don't have an account
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Text(
                                        "Don't have an account? ",
                                        style: TextStyle(fontSize: 13),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder:
                                                  (_) => const SignUpScreen(),
                                            ),
                                          );
                                        },
                                        child: const Text(
                                          'Sign Up',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    ],
                                  ),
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
