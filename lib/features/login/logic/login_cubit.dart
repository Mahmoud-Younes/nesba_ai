import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_repo.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';

part 'login_cubit.freezed.dart';
part 'login_state.dart';

/// Sign-in. The cubit never touches Firebase: it calls [AuthRepo] and the
/// repository hands back an [AppError] on failure.
class LoginCubit extends Cubit<LoginState> {
  LoginCubit(this._authRepo) : super(const LoginState());

  final AuthRepo _authRepo;

  static final RegExp _emailRegExp = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  // Editing a field clears its error, and the provider failure with it —
  // the old message must not outlive the input it described.
  void emailChanged(String value) => emit(
    state.copyWith(
      email: value,
      emailError: null,
      error: null,
      status: LoginStatus.idle,
    ),
  );

  void passwordChanged(String value) => emit(
    state.copyWith(
      password: value,
      passwordError: null,
      error: null,
      status: LoginStatus.idle,
    ),
  );

  // Field error texts arrive pre-translated (cubit holds no BuildContext).
  Future<void> login({
    required String invalidEmailText,
    required String shortPasswordText,
  }) async {
    final String email = state.email.trim();
    final bool emailOk = _emailRegExp.hasMatch(email);
    final bool passwordOk = state.password.length >= 6;
    if (!emailOk || !passwordOk) {
      appLog('login blocked: invalid fields', level: AppLogLevel.warning);
      emit(
        state.copyWith(
          emailError: emailOk ? null : invalidEmailText,
          passwordError: passwordOk ? null : shortPasswordText,
        ),
      );
      return;
    }
    // No address in the log line: the email is the user's, and a provider
    // failure is identifiable without it.
    appLog('login started');
    emit(
      state.copyWith(
        status: LoginStatus.loading,
        emailError: null,
        passwordError: null,
        error: null,
      ),
    );
    try {
      await _authRepo.signInWithEmail(email, state.password);
      appLog('login success');
      emit(state.copyWith(status: LoginStatus.success));
    } on AppError catch (error) {
      // Loading clears and the typed failure lands in state; the typed
      // text the user wrote is untouched, so a retry costs no retyping.
      emit(state.copyWith(status: LoginStatus.error, error: error));
    }
  }

  /// Google sign-in. A dismissed picker returns the screen to idle with no
  /// message — the user chose to back out and already knows they did.
  Future<void> signInWithGoogle() async {
    if (state.status == LoginStatus.loading) return;
    appLog('google login started');
    emit(
      state.copyWith(
        status: LoginStatus.loading,
        emailError: null,
        passwordError: null,
        error: null,
      ),
    );
    try {
      final String? uid = await _authRepo.signInWithGoogle();
      if (uid == null) {
        emit(state.copyWith(status: LoginStatus.idle));
        return;
      }
      appLog('google login success');
      emit(state.copyWith(status: LoginStatus.success));
    } on AppError catch (error) {
      emit(state.copyWith(status: LoginStatus.error, error: error));
    }
  }
}
