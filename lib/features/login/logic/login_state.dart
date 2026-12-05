part of 'login_cubit.dart';

enum LoginStatus { idle, loading, success, error }

@freezed
abstract class LoginState with _$LoginState {
  const factory LoginState({
    @Default(LoginStatus.idle) LoginStatus status,
    @Default('') String email,
    @Default('') String password,
    // Ready-translated field messages — the screen supplies them to login().
    String? emailError,
    String? passwordError,
    // The mapped provider failure. The cubit holds no BuildContext, so it
    // carries the typed error and the screen resolves `copyKey` to text.
    AppError? error,
  }) = _LoginState;
}
