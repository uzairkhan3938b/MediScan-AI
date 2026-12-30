import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // google_sign_in 7.x initialization is required on Android/iOS.
  // On web, Firebase Authentication handles Google sign-in using a popup.
  static Future<void>? _googleInitialization;

  Future<void> _initializeGoogleSignIn() async {
    _googleInitialization ??= GoogleSignIn.instance.initialize();

    try {
      await _googleInitialization;
    } catch (_) {
      _googleInitialization = null;
      rethrow;
    }
  }

  // EMAIL/PASSWORD LOGIN
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    // Some accounts were created in Firebase Authentication before the
    // Firestore users/{uid} write was rejected. Repair the missing profile
    // automatically after a successful manual login.
    final user = credential.user;
    if (user != null) {
      await _ensureEmailUserProfile(user);
    }

    return credential;
  }

  Future<void> _ensureEmailUserProfile(User user) async {
    final reference = _firestore.collection('users').doc(user.uid);
    final existing = await reference.get();

    final profile = <String, dynamic>{
      'uid': user.uid,
      'email': user.email,
      'provider': 'password',
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final displayName = user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      profile['name'] = displayName;
    }

    if (!existing.exists) {
      profile['name'] ??= 'MediScan User';
      profile['createdAt'] = FieldValue.serverTimestamp();
    }

    await reference.set(profile, SetOptions(merge: true));
  }

  // EMAIL/PASSWORD SIGNUP
  // phone is optional, so both the old and phone-enabled signup screens work.
  Future<UserCredential> signup({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) async {
    final userCredential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = userCredential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-created',
        message: 'Firebase did not return a user after account creation.',
      );
    }

    // This is a Firebase Auth profile update, not a Firestore operation.
    await user.updateDisplayName(name.trim());

    final profile = <String, dynamic>{
      'uid': user.uid,
      'name': name.trim(),
      'email': email.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    };

    final cleanPhone = phone?.trim();
    if (cleanPhone != null && cleanPhone.isNotEmpty) {
      profile['phone'] = cleanPhone;
    }

    try {
      await _firestore.collection('users').doc(user.uid).set(profile);
    } on FirebaseException catch (e, stackTrace) {
      // Authentication account creation succeeded, but the profile write failed.
      // Keep the Auth account; sign out so the user can return to Login and
      // authenticate manually after the Firestore rules are corrected.
      debugPrint(
        '[AUTH SERVICE][SIGNUP PROFILE WRITE FAILED] '
        'plugin=${e.plugin}; code=${e.code}; message=${e.message}\n$stackTrace',
      );
      try {
        await _auth.signOut();
      } catch (signOutError) {
        debugPrint('[AUTH SERVICE] Sign-out after profile failure also failed: $signOutError');
      }
      throw FirebaseAuthException(
        code: 'profile-save-failed',
        message:
            'Your Firebase Authentication account was created, but Firestore rejected the users profile write (${e.code}). Publish the owner-only users/{uid} Firestore rule, then sign in again.',
      );
    }

    return userCredential;
  }

  // GOOGLE SIGN-IN
  Future<UserCredential?> signInWithGoogle() async {
    late final UserCredential userCredential;

    if (kIsWeb) {
      // Use a popup on web, and explicitly show the Google account chooser.
      final provider = GoogleAuthProvider();
      provider.addScope('email');
      provider.setCustomParameters({
        'prompt': 'select_account',
      });
      userCredential = await _auth.signInWithPopup(provider);
    } else {
      // Native Android/iOS flow.
      await _initializeGoogleSignIn();

      try {
        final googleUser = await GoogleSignIn.instance.authenticate();
        final idToken = googleUser.authentication.idToken;

        if (idToken == null) {
          throw FirebaseAuthException(
            code: 'missing-google-id-token',
            message:
                'Google did not return an ID token. Verify the Android/iOS OAuth configuration and SHA-1.',
          );
        }

        final credential = GoogleAuthProvider.credential(idToken: idToken);
        userCredential = await _auth.signInWithCredential(credential);
      } on GoogleSignInException catch (e) {
        if (e.code == GoogleSignInExceptionCode.canceled) {
          return null;
        }
        rethrow;
      }
    }

    await _saveSocialUserProfile(
      userCredential,
      provider: 'google.com',
    );
    return userCredential;
  }

  // APPLE SIGN-IN
  Future<UserCredential> signInWithApple() async {
    final provider = AppleAuthProvider();
    provider.addScope('email');
    provider.addScope('name');

    final UserCredential userCredential;
    if (kIsWeb) {
      userCredential = await _auth.signInWithPopup(provider);
    } else {
      userCredential = await _auth.signInWithProvider(provider);
    }

    await _saveSocialUserProfile(
      userCredential,
      provider: 'apple.com',
    );
    return userCredential;
  }

  // Save/update the social profile without overwriting an existing name or
  // original creation date.
  Future<void> _saveSocialUserProfile(
    UserCredential userCredential, {
    required String provider,
  }) async {
    final user = userCredential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'social-user-not-found',
        message: 'The identity provider did not return a Firebase user.',
      );
    }

    final userDocument = _firestore.collection('users').doc(user.uid);
    final existingDocument = await userDocument.get();

    final profile = <String, dynamic>{
      'uid': user.uid,
      'provider': provider,
      'email': user.email,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    final displayName = user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      profile['name'] = displayName;
    }

    final photoUrl = user.photoURL;
    if (photoUrl != null && photoUrl.isNotEmpty) {
      profile['photoUrl'] = photoUrl;
    }

    if (!existingDocument.exists) {
      profile['name'] ??= 'MediScan User';
      profile['createdAt'] = FieldValue.serverTimestamp();
    }

    await userDocument.set(profile, SetOptions(merge: true));
  }

  // LOGOUT
  Future<void> logout() => _auth.signOut();
}
