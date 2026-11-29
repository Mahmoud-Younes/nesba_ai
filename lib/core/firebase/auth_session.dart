import 'package:firebase_auth/firebase_auth.dart';

/// Sign-in state exposed to the app shell. The unknown value exists for the
/// frame before Firebase restores a persisted session.
enum AuthStatus { unknown, signedIn, signedOut }

/// The only place that calls the Firebase Auth SDK. Feature code adds sign-in
/// strategies and repositories; it never talks to the SDK directly.
class AuthSession {
  AuthSession(this._auth);

  final FirebaseAuth _auth;

  Stream<AuthStatus> get status async* {
    yield AuthStatus.unknown;
    yield _auth.currentUser == null
        ? AuthStatus.signedOut
        : AuthStatus.signedIn;
    yield* _auth.authStateChanges().map(
      (user) => user == null ? AuthStatus.signedOut : AuthStatus.signedIn,
    );
  }

  String? get uid => _auth.currentUser?.uid;

  String? get email => _auth.currentUser?.email;

  String? get displayName => _auth.currentUser?.displayName;

  Future<String> signInWithCredential(AuthCredential credential) async {
    final UserCredential result = await _auth.signInWithCredential(credential);
    return result.user!.uid;
  }

  Future<String> signInWithEmail(String email, String password) async {
    final UserCredential result = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return result.user!.uid;
  }

  Future<String> createAccountWithEmail(String email, String password) async {
    final UserCredential result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    return result.user!.uid;
  }

  /// Email ownership is proved by the Firebase link, so a new account asks
  /// for one straight away. A send failure never fails the sign-up: the
  /// account exists either way and the link can be requested again.
  Future<void> sendEmailVerification() async {
    final User? user = _auth.currentUser;
    if (user == null || user.emailVerified) return;
    await user.sendEmailVerification();
  }

  Future<void> signOut() => _auth.signOut();
}
