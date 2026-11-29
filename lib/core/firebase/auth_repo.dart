abstract interface class AuthRepo {
  Future<String> signInWithEmail(String email, String password);

  /// Creates the account and asks Firebase for a verification link.
  /// Separate from [signInWithEmail] because sign-up must not silently
  /// sign an existing user in, nor sign-in silently create one.
  Future<String> createAccountWithEmail(String email, String password);

  /// Returns null when the user dismissed the account picker. Backing out
  /// of a chooser is not a failure, so it must not reach the user as one.
  Future<String?> signInWithGoogle();

  Future<void> signOut();
}
