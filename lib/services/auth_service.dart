import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // NEW v7 API
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  AuthService() {
    _initializeGoogleSignIn();
  }

  Future<void> _initializeGoogleSignIn() async {
    await _googleSignIn.initialize();
  }

  // ========== EXISTING GOOGLE SIGN-IN METHODS ==========

  Future<User?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();

      final authorization = await googleUser.authorizationClient
          .authorizeScopes(['email', 'profile']);

      final credential = GoogleAuthProvider.credential(
        idToken: googleUser.authentication.idToken,
        accessToken: authorization.accessToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      // ✅ Try to update Firestore, but don't let failure break sign-in
      try {
        await _updateUserData(userCredential.user!);
      } catch (firestoreError) {
        // Log the error, but don't rethrow – user is already signed in.
        developer.log(
          'Firestore update failed for user ${userCredential.user!.uid}: $firestoreError',
          name: 'AuthService',
        );
        // Optionally, you could show a non‑blocking snackbar later.
      }

      return userCredential.user;
    } catch (e) {
      developer.log('Google Sign-In Error: $e', name: 'AuthService');
      throw Exception('Google sign-in failed. Please try again later.');
    }
  }

  // ========== NEW PHONE AUTHENTICATION METHODS ==========

  /// Send OTP to the given phone number
  /// Returns the verificationId which is needed to verify the OTP later
  Future<String?> sendOtp({
    required String phoneNumber,
    required Function(PhoneAuthCredential)
    onAutoRetrieve, // For Android auto-verification
    required Function(FirebaseAuthException) onError,
  }) async {
    String? verificationId;

    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Android automatically detects OTP - sign in immediately
        onAutoRetrieve(credential);
        await signInWithPhoneCredential(credential);
      },
      verificationFailed: (FirebaseAuthException e) {
        onError(e);
      },
      codeSent: (String id, int? resendToken) {
        verificationId = id;
      },
      codeAutoRetrievalTimeout: (String id) {
        // Optional: handle timeout
      },
    );

    return verificationId;
  }

  /// Verify the OTP code and sign in
  Future<User?> verifyOtpAndSignIn({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      return await signInWithPhoneCredential(credential);
    } catch (e) {
      developer.log('OTP Verification Error: $e', name: 'AuthService');
      throw Exception('Invalid OTP. Please try again.');
    }
  }

  /// Sign in with phone credential and update Firestore
  Future<User?> signInWithPhoneCredential(
    PhoneAuthCredential credential,
  ) async {
    try {
      UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      // ✅ Try to update Firestore, but don't let failure break sign-in
      try {
        await _updateUserData(userCredential.user!);
      } catch (firestoreError) {
        developer.log(
          'Firestore update failed for phone user ${userCredential.user!.uid}: $firestoreError',
          name: 'AuthService',
        );
      }
      return userCredential.user;
    } catch (e) {
      developer.log('Phone Sign-In Error: $e', name: 'AuthService');
      throw Exception('Phone sign-in failed. Please try again.');
    }
  }

  /// Optional: Link phone number to existing user (e.g., after email sign-in)
  Future<void> linkPhoneToCurrentUser({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      User? currentUser = _auth.currentUser;
      if (currentUser == null) throw Exception('No user logged in');

      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );
      await currentUser.linkWithCredential(credential);
    } catch (e) {
      developer.log('Link Phone Error: $e', name: 'AuthService');
      throw Exception('Failed to link phone number.');
    }
  }

  // ========== EXISTING HELPER METHODS (UPDATED) ==========

  /// Updated to handle phone-only users (who might not have email/name)
  Future<void> _updateUserData(User user) async {
    final userRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);

    final userDoc = await userRef.get();

    if (!userDoc.exists) {
      // Handle phone-only users gracefully
      Map<String, dynamic> userData = {
        'createdAt': FieldValue.serverTimestamp(),
        'lastSignIn': FieldValue.serverTimestamp(),
      };

      // Only add these fields if they exist (phone auth might not have them)
      if (user.email != null) userData['email'] = user.email;
      if (user.displayName != null) userData['name'] = user.displayName;
      if (user.photoURL != null) userData['photoUrl'] = user.photoURL;
      if (user.phoneNumber != null) userData['phoneNumber'] = user.phoneNumber;

      await userRef.set(userData);
    } else {
      await userRef.update({'lastSignIn': FieldValue.serverTimestamp()});
    }
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  User? getCurrentUser() => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ========== NEW PASSWORD RESET METHOD ==========

  /// Send password reset email to the given email address
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      developer.log('Password Reset Error: $e', name: 'AuthService');
      throw Exception('Failed to send reset email. Please try again.');
    }
  }
}
