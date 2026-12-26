import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../coaching/firebase_runtime_config.dart';

class AccountUser {
  const AccountUser({
    required this.id,
    required this.email,
    required this.usesPassword,
  });
  final String id, email;
  final bool usesPassword;
}

/// A failure with a message that can be shown to the learner as is.
class AccountException implements Exception {
  const AccountException(this.message);
  final String message;
}

/// The learner closed the sign-in window. Nothing needs to be shown.
class AccountCancelled implements Exception {
  const AccountCancelled();
}

abstract interface class AccountService {
  /// Connects and returns the remembered user, if any.
  Future<AccountUser?> start();

  /// Whether this sign-in is still accepted. It ends when the account is
  /// deleted or turned off, or its password changes, on another device.
  Future<bool> isStillSignedIn();
  Future<AccountUser> signInWithGoogle();
  Future<AccountUser> signIn(String email, String password);
  Future<AccountUser> createAccount(String email, String password);
  Future<void> sendPasswordReset(String email);
  Future<void> confirmIdentity({String? password});
  Future<void> signOut();
  Future<void> deleteAccount();
}

class FirebaseAccountService implements AccountService {
  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  Future<AccountUser?> start() async {
    await FirebaseRuntimeConfig.initialize();
    final user = await _auth.authStateChanges().first;
    return user == null ? null : _map(user);
  }

  @override
  Future<bool> isStillSignedIn() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
      return true;
    } on FirebaseAuthException catch (error) {
      if (const {
        'user-not-found',
        'user-disabled',
        'user-token-expired',
        'invalid-user-token',
      }.contains(error.code)) {
        return false;
      }
      rethrow; // Offline, for example. The sign-in may still be fine.
    }
  }

  AccountUser _map(User user) => AccountUser(
    id: user.uid,
    email: user.email ?? '',
    usesPassword: user.providerData.any(
      (provider) => provider.providerId == EmailAuthProvider.PROVIDER_ID,
    ),
  );

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (error) {
      if (const {
        'popup-closed-by-user',
        'cancelled-popup-request',
        'web-context-canceled',
        'web-context-cancelled',
        'canceled',
      }.contains(error.code)) {
        throw const AccountCancelled();
      }
      debugPrint('Account error: ${error.code}');
      throw AccountException(accountErrorMessage(error.code));
    }
  }

  @override
  Future<AccountUser> signInWithGoogle() => _guard(() async {
    final provider = GoogleAuthProvider();
    final result = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    return _map(result.user!);
  });

  @override
  Future<AccountUser> signIn(String email, String password) => _guard(
    () async => _map(
      (await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      )).user!,
    ),
  );

  @override
  Future<AccountUser> createAccount(String email, String password) =>
      _guard(() async {
        final result = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        try {
          await result.user!.sendEmailVerification();
        } catch (_) {
          // The account works without it; a reset email can confirm it later.
        }
        return _map(result.user!);
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Do not reveal whether an address has an account.
      if (error.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> confirmIdentity({String? password}) => _guard(() async {
    final user = _auth.currentUser!;
    if (password != null) {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email!, password: password),
      );
    } else if (kIsWeb) {
      await user.reauthenticateWithPopup(GoogleAuthProvider());
    } else {
      await user.reauthenticateWithProvider(GoogleAuthProvider());
    }
  });

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  @override
  Future<void> deleteAccount() => _guard(() => _auth.currentUser!.delete());
}

String accountErrorMessage(String code) => switch (code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' ||
  'user-mismatch' => 'That email and password don’t match.',
  'invalid-email' => 'Check the email address.',
  'email-already-in-use' =>
    'This email may already have an account. Try signing in or resetting your password.',
  'weak-password' ||
  'password-does-not-meet-requirements' => 'Choose a stronger password.',
  'too-many-requests' => 'Too many tries. Wait a few minutes, then try again.',
  'network-request-failed' => 'You seem to be offline. Connect and try again.',
  'user-disabled' => 'This account has been turned off.',
  'popup-blocked' => 'Your browser blocked the sign-in window. Allow pop-ups.',
  'operation-not-allowed' => 'This way of signing in isn’t available yet.',
  'account-exists-with-different-credential' =>
    'You signed up another way. Use that way to sign in.',
  _ => 'Something went wrong. Please try again.',
};
