abstract interface class AuthRepo {
  Future<String> signInWithEmail(String email, String password);

  /// Creates the account and asks Firebase for a verification link.
  /// Separate from [signInWithEmail] because sign-up must not silently
  /// sign an existing user in, nor sign-in silently create one.
  Future<String> createAccountWithEmail(String email, String password);

  Future<String> signInWithGoogle();

  Future<void> signOut();
}
