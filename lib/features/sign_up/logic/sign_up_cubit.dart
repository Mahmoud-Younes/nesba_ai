import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_repo.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';

part 'sign_up_cubit.freezed.dart';
part 'sign_up_state.dart';

/// Account creation. The cubit never touches Firebase: it calls [AuthRepo]
/// and the repository hands back an [AppError] on failure.
class SignUpCubit extends Cubit<SignUpState> {
  SignUpCubit(this._authRepo) : super(const SignUpState());

  final AuthRepo _authRepo;

  static final RegExp _emailRegExp = RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$');

  // Editing a field clears its error, and the provider failure with it —
  // the old message must not outlive the input it described.
  void nameChanged(String value) =>
      emit(state.copyWith(name: value, nameError: null, error: null));

  void emailChanged(String value) =>
      emit(state.copyWith(email: value, emailError: null, error: null));

  void passwordChanged(String value) =>
      emit(state.copyWith(password: value, passwordError: null, error: null));

  void confirmPasswordChanged(String value) => emit(
    state.copyWith(
      confirmPassword: value,
      confirmPasswordError: null,
      error: null,
    ),
  );

  // Field error texts arrive pre-translated (cubit holds no BuildContext).
  Future<void> signup({
    required String nameEmptyText,
    required String invalidEmailText,
    required String shortPasswordText,
    required String passwordMismatchText,
  }) async {
    final String name = state.name.trim();
    final String email = state.email.trim();
    final bool nameOk = name.isNotEmpty;
    final bool emailOk = _emailRegExp.hasMatch(email);
    final bool passwordOk = state.password.length >= 6;
    final bool matchOk = state.confirmPassword == state.password;
    if (!nameOk || !emailOk || !passwordOk || !matchOk) {
      appLog('signup blocked: invalid fields', level: AppLogLevel.warning);
      emit(
        state.copyWith(
          nameError: nameOk ? null : nameEmptyText,
          emailError: emailOk ? null : invalidEmailText,
          passwordError: passwordOk ? null : shortPasswordText,
          confirmPasswordError: matchOk ? null : passwordMismatchText,
        ),
      );
      return;
    }
    // No address in the log line: the email is the user's, and a provider
    // failure is identifiable without it.
    appLog('signup started');
    emit(
      state.copyWith(
        status: SignUpStatus.loading,
        nameError: null,
        emailError: null,
        passwordError: null,
        confirmPasswordError: null,
        error: null,
      ),
    );
    try {
      await _authRepo.createAccountWithEmail(email, state.password);
      appLog('signup success');
      emit(state.copyWith(status: SignUpStatus.success));
    } on AppError catch (error) {
      // Loading clears and the typed failure lands in state; everything
      // the user typed stays, so a retry costs no retyping.
      emit(state.copyWith(status: SignUpStatus.error, error: error));
    }
  }

  /// Google sign-in from the create-account screen. Google has no separate
  /// register step — the first authentication creates the account — so
  /// this is the same call the sign-in screen makes.
  Future<void> signInWithGoogle() async {
    if (state.status == SignUpStatus.loading) return;
    appLog('google signup started');
    emit(state.copyWith(status: SignUpStatus.loading, error: null));
    try {
      final String? uid = await _authRepo.signInWithGoogle();
      if (uid == null) {
        emit(state.copyWith(status: SignUpStatus.idle));
        return;
      }
      appLog('google signup success');
      emit(state.copyWith(status: SignUpStatus.success));
    } on AppError catch (error) {
      emit(state.copyWith(status: SignUpStatus.error, error: error));
    }
  }
}
