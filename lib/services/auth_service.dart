import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart' as facebook;
import 'package:http/http.dart' as http;
import '../models/user_model.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final facebook.FacebookAuth _facebookAuth = facebook.FacebookAuth.instance;

  UserModel? _user;
  UserModel? get user => _user;
  User? get currentFirebaseUser => _auth.currentUser;
  bool get isAuthenticated => _auth.currentUser != null;
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;
  bool _wasEmailVerified = false; // Track previous verification status

  AuthService() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
    _auth.userChanges().listen(_onUserChanged); // Listen to user property changes
  }

  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    if (firebaseUser != null) {
      _wasEmailVerified = firebaseUser.emailVerified;
      await _loadUserData(firebaseUser.uid);
    } else {
      _user = null;
      _wasEmailVerified = false;
      notifyListeners();
    }
  }

  // Listen to user property changes (like emailVerified status)
  Future<void> _onUserChanged(User? firebaseUser) async {
    if (firebaseUser != null) {
      final isNowVerified = firebaseUser.emailVerified;
      // Detect when email becomes verified
      if (!_wasEmailVerified && isNowVerified) {
        debugPrint('Email verification detected! User email is now verified.');
        await firebaseUser.reload(); // Reload to get latest status
        _wasEmailVerified = true;
        notifyListeners();
        // This will trigger listeners in UI to show success message
      } else if (_wasEmailVerified != isNowVerified) {
        _wasEmailVerified = isNowVerified;
        notifyListeners();
      }
    }
  }

  Future<void> _loadUserData(String uid) async {
    try {
      final firebaseUser = _auth.currentUser;
      final email = firebaseUser?.email ?? '';
      
      // Check if admin (always check, even if user exists)
      final isAdmin = email == 'alessandroarmani@gmail.com' || 
                     email == 'tranphuocdev@gmail.com';
      final adminUsername = email == 'alessandroarmani@gmail.com' 
          ? 'manager' 
          : (email == 'tranphuocdev@gmail.com' ? 'fortune' : null);
      
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        // User exists, but update admin status if needed
        final data = doc.data() as Map<String, dynamic>;
        _user = UserModel.fromMap(data, uid);
        
        // Update admin status if it changed (e.g., user was created before admin check)
        if (_user!.isAdmin != isAdmin || _user!.adminUsername != adminUsername) {
          // Update Firestore with correct admin status
          await _firestore.collection('users').doc(uid).update({
            'isAdmin': isAdmin,
            'adminUsername': adminUsername,
          });
          // Reload user data with updated admin status
          _user = UserModel(
            uid: uid,
            email: _user!.email,
            displayName: _user!.displayName,
            firstName: _user!.firstName,
            lastName: _user!.lastName,
            photoURL: _user!.photoURL,
            createdAt: _user!.createdAt,
            rollsPurchased: _user!.rollsPurchased,
            rollsCompleted: _user!.rollsCompleted,
            referralsCount: _user!.referralsCount,
            isAdmin: isAdmin,
            adminUsername: adminUsername,
          );
        }
      } else {
        // Create new user document
        _user = UserModel(
          uid: uid,
          email: email,
          displayName: firebaseUser?.displayName,
          photoURL: firebaseUser?.photoURL,
          createdAt: DateTime.now(),
          isAdmin: isAdmin,
          adminUsername: adminUsername,
        );
        await _firestore.collection('users').doc(uid).set(_user!.toMap());
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }

  // Email/Password Sign Up
  Future<UserCredential?> signUpWithEmail({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final displayName = '$firstName $lastName';
      await credential.user?.updateDisplayName(displayName);
      
      // Send email verification with error handling
      try {
        await credential.user?.sendEmailVerification();
        debugPrint('Email verification sent to: $email');
      } catch (e) {
        debugPrint('Error sending verification email: $e');
        // Don't fail signup if email sending fails - user can request resend later
      }
      
      await credential.user?.reload();

      // Check if admin
      final isAdmin = email == 'alessandroarmani@gmail.com' || 
                     email == 'tranphuocdev@gmail.com';
      final adminUsername = email == 'alessandroarmani@gmail.com' 
          ? 'manager' 
          : (email == 'tranphuocdev@gmail.com' ? 'fortune' : null);

      // Create user document
      _user = UserModel(
        uid: credential.user!.uid,
        email: email,
        displayName: displayName,
        firstName: firstName,
        lastName: lastName,
        createdAt: DateTime.now(),
        isAdmin: isAdmin,
        adminUsername: adminUsername,
      );
      await _firestore.collection('users').doc(credential.user!.uid).set(_user!.toMap());

      notifyListeners();
      return credential;
    } catch (e) {
      debugPrint('Sign up error: $e');
      rethrow;
    }
  }

  // Email/Password Sign In
  Future<UserCredential?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw TimeoutException(
            'Connection timeout. Please check your internet connection and try again.',
            const Duration(seconds: 30),
          );
        },
      );
      
      if (credential.user != null) {
        await _loadUserData(credential.user!.uid);
      }
      
      return credential;
    } on FirebaseAuthException catch (e) {
      debugPrint('Email sign in error: $e');
      // Provide user-friendly error messages
      String errorMessage;
      switch (e.code) {
        case 'user-not-found':
          errorMessage = 'No account found with this email. Please sign up first.';
          break;
        case 'wrong-password':
          errorMessage = 'Incorrect password. Please try again.';
          break;
        case 'invalid-email':
          errorMessage = 'Invalid email address. Please check and try again.';
          break;
        case 'user-disabled':
          errorMessage = 'This account has been disabled. Please contact support.';
          break;
        case 'too-many-requests':
          errorMessage = 'Too many failed attempts. Please try again later.';
          break;
        case 'network-request-failed':
          errorMessage = 'Network error. Please check your internet connection and try again.';
          break;
        default:
          errorMessage = 'Login failed: ${e.message ?? e.code}';
      }
      throw Exception(errorMessage);
    } on TimeoutException catch (e) {
      debugPrint('Login timeout: $e');
      rethrow;
    } catch (e) {
      debugPrint('Email sign in error: $e');
      if (e.toString().contains('network') || e.toString().contains('timeout')) {
        throw Exception('Network error. Please check your internet connection and try again.');
      }
      rethrow;
    }
  }

  // Google Sign In
  Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn()
          .timeout(
            const Duration(seconds: 60),
            onTimeout: () {
              throw TimeoutException(
                'Google Sign-In timeout. Please check your internet connection and try again.',
                const Duration(seconds: 60),
              );
            },
          );
      
      if (googleUser == null) {
        // User cancelled the sign-in
        return null;
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw TimeoutException(
                'Authentication timeout. Please try again.',
                const Duration(seconds: 30),
              );
            },
          );
      
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw TimeoutException(
                'Sign-in timeout. Please check your internet connection and try again.',
                const Duration(seconds: 30),
              );
            },
          );
      
      if (userCredential.user != null) {
        await _loadUserData(userCredential.user!.uid);
      }
      
      return userCredential;
    } on TimeoutException catch (e) {
      debugPrint('Google sign in timeout: $e');
      rethrow;
    } on FirebaseAuthException catch (e) {
      debugPrint('Google sign in Firebase error: $e');
      String errorMessage;
      switch (e.code) {
        case 'network-request-failed':
          errorMessage = 'Network error. Please check your internet connection and try again.';
          break;
        case 'account-exists-with-different-credential':
          errorMessage = 'An account already exists with this email. Please use email sign in.';
          break;
        default:
          errorMessage = 'Google Sign-In failed: ${e.message ?? e.code}';
      }
      throw Exception(errorMessage);
    } catch (e) {
      debugPrint('Google sign in error: $e');
      // Handle PlatformException for Google Sign-In
      if (e.toString().contains('10') || e.toString().contains('DEVELOPER_ERROR')) {
        throw Exception('Google Sign-In configuration error. Please contact support or use email sign in.');
      } else if (e.toString().contains('7') || e.toString().contains('network_error')) {
        throw Exception('Network error. Please check your internet connection and try again.');
      } else if (e.toString().contains('12500') || e.toString().contains('SIGN_IN_CANCELLED')) {
        throw Exception('Google Sign-In was cancelled.');
      } else if (e.toString().contains('12501') || e.toString().contains('SIGN_IN_FAILED')) {
        throw Exception('Google Sign-In failed. Please try again or use email sign in.');
      } else if (e.toString().contains('network') || e.toString().contains('timeout')) {
        throw Exception('Network error. Please check your internet connection and try again.');
      }
      rethrow;
    }
  }

  // Apple Sign In
  Future<UserCredential?> signInWithApple() async {
    try {
      // Check if running on Android - Apple Sign In on Android requires web authentication
      if (defaultTargetPlatform == TargetPlatform.android) {
        // On Android, use web-based Apple Sign In
        final appleCredential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
          webAuthenticationOptions: WebAuthenticationOptions(
            clientId: 'com.alessandro.cameraapp', // Your app's bundle ID
            redirectUri: Uri.parse('https://camera-app-12a7d.firebaseapp.com/__/auth/handler'),
          ),
        );

        final oauthCredential = OAuthProvider("apple.com").credential(
          idToken: appleCredential.identityToken,
          accessToken: appleCredential.authorizationCode,
        );

        final userCredential = await _auth.signInWithCredential(oauthCredential);
        await _loadUserData(userCredential.user!.uid);
        return userCredential;
      } else {
        // On iOS, use native Apple Sign In
        final appleCredential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
        );

        final oauthCredential = OAuthProvider("apple.com").credential(
          idToken: appleCredential.identityToken,
          accessToken: appleCredential.authorizationCode,
        );

        final userCredential = await _auth.signInWithCredential(oauthCredential);
        await _loadUserData(userCredential.user!.uid);
        return userCredential;
      }
    } catch (e) {
      debugPrint('Apple sign in error: $e');
      rethrow;
    }
  }

  // Facebook Sign In
  Future<UserCredential?> signInWithFacebook() async {
    try {
      final facebook.LoginResult result = await _facebookAuth.login()
          .timeout(
            const Duration(seconds: 60),
            onTimeout: () {
              throw TimeoutException(
                'Facebook login timeout. Please check your internet connection and try again.',
                const Duration(seconds: 60),
              );
            },
          );
      
      if (result.status != facebook.LoginStatus.success) {
        if (result.status == facebook.LoginStatus.cancelled) {
          throw Exception('Facebook login was cancelled.');
        } else {
          throw Exception('Facebook login failed. Please try again or use email/Google sign in.');
        }
      }

      final accessToken = result.accessToken;
      if (accessToken == null) {
        throw Exception('Failed to get Facebook access token. Please try again.');
      }

      final credential = FacebookAuthProvider.credential(accessToken.tokenString);
      final userCredential = await _auth.signInWithCredential(credential)
          .timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              throw TimeoutException(
                'Authentication timeout. Please check your internet connection and try again.',
                const Duration(seconds: 30),
              );
            },
          );
      
      if (userCredential.user != null) {
        await _loadUserData(userCredential.user!.uid);
      }
      
      return userCredential;
    } on TimeoutException catch (e) {
      debugPrint('Facebook sign in timeout: $e');
      rethrow;
    } on MissingPluginException catch (e) {
      debugPrint('Facebook plugin not available: $e');
      throw Exception('Facebook login requires app rebuild. Please rebuild the app or use email/Google sign in.');
    } on FirebaseAuthException catch (e) {
      debugPrint('Facebook sign in Firebase error: $e');
      String errorMessage;
      switch (e.code) {
        case 'network-request-failed':
          errorMessage = 'Network error. Please check your internet connection and try again.';
          break;
        case 'account-exists-with-different-credential':
          errorMessage = 'An account already exists with this email. Please use email sign in.';
          break;
        default:
          errorMessage = 'Facebook login failed: ${e.message ?? e.code}';
      }
      throw Exception(errorMessage);
    } catch (e) {
      debugPrint('Facebook sign in error: $e');
      // Re-throw with user-friendly message
      if (e.toString().contains('MissingPluginException')) {
        throw Exception('Facebook login requires app rebuild. Please rebuild the app or use email/Google sign in.');
      } else if (e.toString().contains('network') || e.toString().contains('timeout')) {
        throw Exception('Network error. Please check your internet connection and try again.');
      }
      rethrow;
    }
  }

  // Password Reset - Only for registered emails (checks Firestore first)
  Future<void> resetPassword(String email) async {
    try {
      // First, verify email exists in Firestore via Cloud Function
      const backendUrl = 'https://us-central1-camera-app-12a7d.cloudfunctions.net/resetPassword';
      
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email}),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['error'] ?? 'Failed to verify email');
      }

      // Email verified in Firestore, now send reset email via Firebase Auth
      await _auth.sendPasswordResetEmail(email: email);
    } on http.ClientException catch (e) {
      debugPrint('Network error: $e');
      throw Exception('Network error: ${e.message}');
    } on TimeoutException {
      throw Exception('Request timed out. Please check your internet connection.');
    } on FirebaseAuthException catch (e) {
      debugPrint('Password reset error: $e');
      if (e.code == 'invalid-email') {
        throw Exception('Invalid email address. Please check and try again.');
      } else if (e.code == 'too-many-requests') {
        throw Exception('Too many requests. Please try again later.');
      }
      throw Exception('Failed to send reset email. Please try again.');
    } catch (e) {
      debugPrint('Password reset error: $e');
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Failed to send reset email. Please try again.');
    }
  }

  /// Resend email verification
  Future<void> resendEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user != null && !user.emailVerified) {
        await user.sendEmailVerification();
        debugPrint('Verification email re-sent to ${user.email}');
      } else {
        debugPrint('User is null or email already verified. Cannot resend verification.');
      }
    } catch (e) {
      debugPrint('Error resending email verification: $e');
      rethrow;
    }
  }

  /// Check email verification status (refreshes from server)
  Future<bool> checkEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await user.reload();
        final isVerified = user.emailVerified;
        if (_wasEmailVerified != isVerified) {
          _wasEmailVerified = isVerified;
          notifyListeners();
        }
        return isVerified;
      }
      return false;
    } catch (e) {
      debugPrint('Error checking email verification: $e');
      return false;
    }
  }

  /// Check if email verification is required for an action
  /// Returns true if verification is required but not completed
  bool requiresEmailVerification({bool enforceVerification = false}) {
    if (!enforceVerification) return false; // Verification not enforced
    return !isEmailVerified;
  }

  /// Update user profile (firstName, lastName, photoURL)
  Future<void> updateUserProfile({
    required String firstName,
    required String lastName,
    String? photoURL,
  }) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Update Firestore
      final updateData = <String, dynamic>{
        'firstName': firstName,
        'lastName': lastName,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (photoURL != null) {
        updateData['photoURL'] = photoURL;
      }

      await _firestore.collection('users').doc(user.uid).update(updateData);

      // Update Firebase Auth display name (optional)
      if (photoURL != null) {
        await user.updatePhotoURL(photoURL);
      }
      await user.updateDisplayName('$firstName $lastName');

      // Reload user data
      await _loadUserData(user.uid);
      notifyListeners();

      debugPrint('Profile updated successfully');
    } catch (e) {
      debugPrint('Error updating profile: $e');
      rethrow;
    }
  }

  // Sign Out
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Error signing out from Google: $e');
    }
    
    try {
      await _facebookAuth.logOut();
    } catch (e) {
      debugPrint('Error signing out from Facebook: $e');
      // Facebook logout may fail if plugin not available, continue anyway
    }
    
    try {
      await _auth.signOut();
    } catch (e) {
      debugPrint('Error signing out from Firebase: $e');
      rethrow; // Re-throw Firebase errors as they're critical
    }
    
    _user = null;
    notifyListeners();
  }
}

