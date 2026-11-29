import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_repo.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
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

  @override
  Future<String> signInWithEmail(String email, String password) =>
      _guard(() => _session.signInWithEmail(email, password), 'sign in');

  @override
  Future<String> createAccountWithEmail(String email, String password) {
    return _guard(() async {
      final String uid = await _session.createAccountWithEmail(email, password);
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
      return _session.signInWithCredential(credential);
    }, 'google sign in');
  }

  @override
  Future<void> signOut() async {
    // Google's cached account is cleared too, or the next sign-in would
    // skip the picker and silently reuse the account just signed out of.
    await _guard<void>(() async {
      await _google.signOut();
      await _session.signOut();
    }, 'sign out');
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
