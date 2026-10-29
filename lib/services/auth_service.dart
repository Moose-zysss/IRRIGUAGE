import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:google_sign_in/google_sign_in.dart';

import '../config/app_messages.dart';
import '../providers/connection_service.dart';

/// Error with a message that is safe to show to the user.
class AuthFailure implements Exception {
  static const String badCredentials = 'bad-credentials';
  static const String other = 'other';

  final String message;
  final String code;

  const AuthFailure(this.message, {this.code = other});

  @override
  String toString() => message;
}

/// Singleton: one Google initialisation, one place that writes `users/{uid}`.
class AuthService {
  static final AuthService _instance = AuthService._();

  factory AuthService() => _instance;

  AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  Future<void>? _googleInit;

  /// Initialises Google Sign-In once. authenticate() always waits for it.
  Future<void> _ensureGoogleInit() {
    return _googleInit ??= _googleSignIn.initialize().catchError((Object e) {
      _googleInit = null; // allow a retry next time
      throw e;
    });
  }

  // ------------------------------------------------------------ Google

  /// Returns null when the user cancels. Throws [AuthFailure] otherwise.
  Future<User?> signInWithGoogle() async {
    try {
      await _ensureGoogleInit();
      final googleUser = await _googleSignIn.authenticate();

      final authorization = await googleUser.authorizationClient
          .authorizeScopes(['email', 'profile']);

      final credential = GoogleAuthProvider.credential(
        idToken: googleUser.authentication.idToken,
        accessToken: authorization.accessToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      await _safeUpdateUserData(userCredential.user!);
      return userCredential.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint(
        'Google sign-in failed: code=${e.code} description=${e.description}',
      );
      developer.log('Google Sign-In Error: $e', name: 'AuthService');
      throw const AuthFailure('Google sign-in failed. Please try again later.');
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase auth error: ${e.code} ${e.message}');
      throw _fromFirebase(e);
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      developer.log('Google Sign-In Error: $e', name: 'AuthService');
      throw const AuthFailure('Google sign-in failed. Please try again later.');
    }
  }

  // ------------------------------------------------------------- Email

  Future<User> signInWithEmail(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _safeUpdateUserData(cred.user!);
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw _fromFirebase(e);
    }
  }

  Future<User> signUpWithEmail(String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _safeUpdateUserData(cred.user!);
      return cred.user!;
    } on FirebaseAuthException catch (e) {
      throw _fromFirebase(e);
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      developer.log('Password Reset Error: $e', name: 'AuthService');
      throw _fromFirebase(e);
    } catch (e) {
      developer.log('Password Reset Error: $e', name: 'AuthService');
      throw const AuthFailure(AppMessages.resetFailed);
    }
  }

  // ------------------------------------------------------------- Phone

  /// Used by the OTP screen (manual code entry and Android auto-retrieval).
  Future<User?> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) async {
    try {
      final userCredential = await _auth.signInWithCredential(credential);
      await _safeUpdateUserData(userCredential.user!);
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      developer.log('Phone Sign-In Error: $e', name: 'AuthService');
      throw _fromFirebase(e);
    } catch (e) {
      developer.log('Phone Sign-In Error: $e', name: 'AuthService');
      throw const AuthFailure('Phone sign-in failed. Please try again.');
    }
  }

  Future<User?> verifyOtpAndSignIn({
    required String verificationId,
    required String smsCode,
  }) {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    return signInWithPhoneCredential(credential);
  }

  Future<void> linkPhoneToCurrentUser({
    required String verificationId,
    required String smsCode,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw const AuthFailure('No user is signed in.');
    }
    try {
      final credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      await currentUser.linkWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      developer.log('Link Phone Error: $e', name: 'AuthService');
      throw _fromFirebase(e);
    }
  }

  // -------------------------------------------------------- Session

  /// Signs out of Google and Firebase and drops the paired device, so the
  /// next account on this phone never inherits it.
  Future<void> signOut() async {
    ConnectionService().disconnect(byUser: true);
    try {
      await _ensureGoogleInit();
      await _googleSignIn.signOut();
    } catch (e) {
      developer.log('Google sign-out failed: $e', name: 'AuthService');
    }
    await _auth.signOut();
  }

  User? getCurrentUser() => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ----------------------------------------------------------- Helpers

  /// Creates / updates `users/{uid}` for EVERY sign-in method. A Firestore
  /// problem is logged but never blocks the sign-in.
  Future<void> _safeUpdateUserData(User user) async {
    try {
      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);
      final doc = await userRef.get();

      if (!doc.exists) {
        final data = <String, dynamic>{
          'createdAt': FieldValue.serverTimestamp(),
          'lastSignIn': FieldValue.serverTimestamp(),
        };
        if (user.email != null) data['email'] = user.email;
        if (user.displayName != null) data['name'] = user.displayName;
        if (user.photoURL != null) data['photoUrl'] = user.photoURL;
        if (user.phoneNumber != null) data['phoneNumber'] = user.phoneNumber;
        await userRef.set(data);
      } else {
        await userRef.update({'lastSignIn': FieldValue.serverTimestamp()});
      }
    } catch (e) {
      developer.log(
        'Firestore update failed for user ${user.uid}: $e',
        name: 'AuthService',
      );
    }
  }

  /// Safe, user-facing message for a Firebase error (phone screen etc.).
  AuthFailure describe(FirebaseAuthException e) => _fromFirebase(e);

  AuthFailure _fromFirebase(FirebaseAuthException e) {
    debugPrint('Firebase auth error: ${e.code} ${e.message}');
    switch (e.code) {
      // With email-enumeration protection Firebase reports all three the same.
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return const AuthFailure(
          'Incorrect email or password.',
          code: AuthFailure.badCredentials,
        );
      case 'email-already-in-use':
        return const AuthFailure('That email already has an account.');
      case 'weak-password':
        return const AuthFailure(
          'Password too weak. Use at least 6 characters.',
        );
      case 'invalid-email':
        return const AuthFailure('That email address isn’t valid.');
      case 'user-disabled':
        return const AuthFailure('This account has been disabled.');
      case 'too-many-requests':
        return const AuthFailure(
          'Too many attempts. Wait a few minutes and try again.',
        );
      case 'network-request-failed':
        return const AuthFailure(AppMessages.noInternetRetry);
      case 'invalid-phone-number':
        return const AuthFailure('That phone number isn’t valid.');
      case 'invalid-verification-code':
      case 'invalid-verification-id':
        return const AuthFailure('Invalid or expired code. Please try again.');
      case 'requires-recent-login':
        return const AuthFailure(
          'For security, sign out and sign back in, then try again.',
        );
      default:
        return AuthFailure('Something went wrong (${e.code}). Try again.');
    }
  }
}
