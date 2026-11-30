import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_repo.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/goal_cache_key.dart';
import 'package:nesba_ai/core/firebase/user_document.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/core/service/shared_pref/pref_keys.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/features/auth/data/repos/google_auth_strategy.dart';

/// The real [AuthRepo]. Every call goes through [AuthSession], which owns
/// the Firebase Auth SDK, and every failure leaves here as an [AppError].
///
/// Nothing above this class ever sees a `FirebaseAuthException`, its code,
/// or its message — the cubits catch [AppError] and the screens turn that
/// into approved copy. That is the whole point of the boundary: a raw
/// provider string must never reach a user, in either language.
class FirebaseAuthRepo implements AuthRepo {
  FirebaseAuthRepo(this._session, this._google);

  final AuthSession _session;
  final GoogleAuthStrategy _google;

  /// Firebase's own provider ids, so the stored value matches what the
  /// console shows for the same account.
  static const String _passwordProvider = 'password';
  static const String _googleProvider = 'google.com';

  /// How long a sign-in will wait on the user document before going
  /// ahead without it. Bounded so authentication never hangs behind a
  /// Firestore round trip.
  static const Duration _documentTimeout = Duration(seconds: 6);

  @override
  Future<String> signInWithEmail(String email, String password) {
    return _guard(() async {
      final String uid = await _session.signInWithEmail(email, password);
      await _ensureDoc(uid, _passwordProvider);
      return uid;
    }, 'sign in');
  }

  @override
  Future<String> createAccountWithEmail(String email, String password) {
    return _guard(() async {
      final String uid = await _session.createAccountWithEmail(email, password);
      await _ensureDoc(uid, _passwordProvider);
      // The account exists now; a failed link send must not undo that, so
      // it is deliberately not inside the guard's failure path.
      unawaited(_sendVerificationQuietly());
      return uid;
    }, 'create account');
  }

  @override
  Future<String?> signInWithGoogle() {
    return _guard(() async {
      final AuthCredential? credential = await _google.credential();
      // Dismissed picker: no session, no error, no message.
      if (credential == null) return null;
      final String uid = await _session.signInWithCredential(credential);
      await _ensureDoc(uid, _googleProvider);
      return uid;
    }, 'google sign in');
  }

  @override
  Future<void> signOut() async {
    // Read the uid first: after the session closes there is no way left
    // to work out whose cached goal to drop.
    final String? uid = _session.uid;
    // Google's cached account is cleared too, or the next sign-in would
    // skip the picker and silently reuse the account just signed out of.
    await _guard<void>(() async {
      await _google.signOut();
      await _session.signOut();
    }, 'sign out');
    await _clearUserScopedState(uid);
  }

  /// Drops only what belongs to the account that just left.
  ///
  /// Theme and language are the device's, not the user's, so they survive
  /// — signing out must not flip someone's phone back to English. The key
  /// comes from the shared [goalCacheKey], so what Person 4 reads and what
  /// this clears cannot drift apart.
  Future<void> _clearUserScopedState(String? uid) async {
    if (uid == null) return;
    await SharedPref().removePreference(goalCacheKey(uid));
    appLog('cleared user scoped state');
  }

  /// Creates the user document on first sign-in and backfills missing
  /// fields afterwards. The goal is never written here — that field has
  /// one writer, and it is not this one.
  ///
  /// A failure must not fail the sign-in: the user is authenticated, and
  /// the next sign-in calls this again.
  Future<void> _ensureDoc(String uid, String provider) async {
    try {
      await ensureUserDoc(
        uid: uid,
        authProvider: provider,
        locale: SharedPref().getString(PrefKeys.language) ?? 'en',
        email: _session.email,
        displayName: _session.displayName,
      ).timeout(_documentTimeout);
    } on TimeoutException {
      // Firestore can sit on a request for a long time when the network
      // is unreachable or App Check is rejecting it. The account already
      // exists, so the user must not be held on a spinner waiting for a
      // document that the next sign-in will create anyway.
      appLog('user document timed out', level: AppLogLevel.warning);
    } catch (_) {
      appLog('user document not ensured', level: AppLogLevel.warning);
    }
  }

  /// Runs [action] and converts anything it throws into an [AppError].
  ///
  /// `unknown` is the floor, not a gap: an unrecognised provider code still
  /// produces approved copy rather than leaking through.
  Future<T> _guard<T>(Future<T> Function() action, String label) async {
    try {
      return await action();
    } on AppError {
      // Already mapped further in (the Google strategy does its own).
      rethrow;
    } on FirebaseAuthException catch (exception) {
      final AppError error = appErrorFromAuthCode(exception.code);
      // The code is safe to log — it is a provider constant, not user text
      // and not a credential. The message is not logged.
      appLog(
        '$label failed: ${exception.code} -> ${error.name}',
        level: AppLogLevel.warning,
      );
      throw error;
    } on TimeoutException {
      appLog('$label timed out', level: AppLogLevel.warning);
      throw AppError.timeout;
    } catch (_) {
      appLog('$label failed: unknown', level: AppLogLevel.error);
      throw AppError.unknown;
    }
  }

  Future<void> _sendVerificationQuietly() async {
    try {
      await _session.sendEmailVerification();
    } catch (_) {
      appLog('verification link not sent', level: AppLogLevel.warning);
    }
  }
}
