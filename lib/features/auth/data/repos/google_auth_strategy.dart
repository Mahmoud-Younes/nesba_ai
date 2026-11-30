import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';

/// Obtains a Google credential and nothing else.
///
/// It deliberately never signs anyone in: `AuthSession` owns the Firebase
/// SDK, so this hands back an [AuthCredential] and stops. That keeps Google
/// a strategy rather than a second, parallel way into the session.
///
/// Android resolves the web client id from `google-services.json`
/// (`default_web_client_id`), so no id is hard-coded here — one source of
/// truth, and no secret in the repository.
class GoogleAuthStrategy {
  GoogleAuthStrategy({GoogleSignIn? signIn})
    : _signIn = signIn ?? GoogleSignIn.instance;

  final GoogleSignIn _signIn;
  bool _initialized = false;

  /// Returns null when the user dismissed the picker.
  ///
  /// Cancellation is a decision, not a fault: the caller returns silently
  /// and the sign-in screen stays exactly as the user left it.
  Future<AuthCredential?> credential() async {
    await _ensureInitialized();
    try {
      final GoogleSignInAccount account = await _signIn.authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null) {
        // A completed flow with no token is a configuration fault, not a
        // user action — most often a SHA-1 that is not registered.
        appLog('google sign in returned no id token', level: AppLogLevel.error);
        throw AppError.unknown;
      }
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (exception) {
      return _mapException(exception);
    }
  }

  /// Clears the cached Google account so the next sign-in shows the picker
  /// instead of silently reusing the last one.
  Future<void> signOut() async {
    try {
      await _signIn.signOut();
    } catch (_) {
      // A session that is already gone is not a sign-out failure.
      appLog('google sign out skipped', level: AppLogLevel.warning);
    }
  }

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    await _signIn.initialize();
    _initialized = true;
  }

  AuthCredential? _mapException(GoogleSignInException exception) {
    switch (exception.code) {
      case GoogleSignInExceptionCode.canceled:
        // The only genuine dismissal: the sheet appeared and the user
        // backed out of it. They know what they did, so say nothing.
        appLog('google sign in dismissed');
        return null;
      case GoogleSignInExceptionCode.interrupted:
      case GoogleSignInExceptionCode.uiUnavailable:
        // The sheet never appeared, or was torn down mid-flow. On Android
        // this is what Credential Manager reports when the device has no
        // Google account or Play Services is missing or stale.
        //
        // These used to return null alongside canceled, which made the
        // cubit treat them as a dismissal: the button was pressed and
        // absolutely nothing happened, with no message and no log the
        // user could see. A failure the user did not cause has to be
        // visible, or the control reads as broken.
        appLog(
          'google sign in unavailable: ${exception.code.name}',
          level: AppLogLevel.error,
        );
        throw AppError.unknown;
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        // Wrong or missing SHA-1, or no web client. Nothing the user can
        // act on, so it reaches them as the generic failure.
        appLog(
          'google sign in misconfigured: ${exception.code.name}',
          level: AppLogLevel.error,
        );
        throw AppError.unknown;
      case GoogleSignInExceptionCode.userMismatch:
      case GoogleSignInExceptionCode.unknownError:
        appLog(
          'google sign in failed: ${exception.code.name}',
          level: AppLogLevel.warning,
        );
        throw AppError.unknown;
    }
  }
}
