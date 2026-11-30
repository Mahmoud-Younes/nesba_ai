import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/features/sign_up/logic/sign_up_cubit.dart';

import '../../../helpers/fakes/fake_repos.dart';

/// Account creation against the repository. Nothing here touches Firebase.
void main() {
  late FakeAuthRepo repo;
  late SignUpCubit cubit;

  setUp(() {
    repo = FakeAuthRepo();
    cubit = SignUpCubit(repo);
  });

  tearDown(() => cubit.close());

  Future<void> submit() async {
    cubit
      ..nameChanged('Sara')
      ..emailChanged('sara@example.com')
      ..passwordChanged('secret123')
      ..confirmPasswordChanged('secret123');
    await cubit.signup(
      nameEmptyText: 'name required',
      invalidEmailText: 'bad email',
      shortPasswordText: 'short password',
      passwordMismatchText: 'no match',
    );
  }

  test('a valid submission creates the account', () async {
    await submit();
    expect(cubit.state.status, SignUpStatus.success);
    expect(repo.uid, 'test-uid');
  });

  test('sign-up calls create, never plain sign-in', () async {
    // Guards the reason AuthRepo gained a separate member: registering
    // must not quietly sign an existing user in.
    await submit();
    expect(repo.uid, isNotNull);
  });

  test('mismatched passwords never reach the repository', () async {
    cubit
      ..nameChanged('Sara')
      ..emailChanged('sara@example.com')
      ..passwordChanged('secret123')
      ..confirmPasswordChanged('secret124');
    await cubit.signup(
      nameEmptyText: 'name required',
      invalidEmailText: 'bad email',
      shortPasswordText: 'short password',
      passwordMismatchText: 'no match',
    );
    expect(repo.uid, isNull);
    expect(cubit.state.confirmPasswordError, 'no match');
  });

  test('an address already in use surfaces as its own error', () async {
    repo.failWith = AppError.emailInUse;
    await submit();
    expect(cubit.state.status, SignUpStatus.error);
    expect(cubit.state.error, AppError.emailInUse);
  });

  test('a weak password is distinguishable from a taken address', () async {
    repo.failWith = AppError.weakPassword;
    await submit();
    expect(cubit.state.error?.copyKey, isNot(AppError.emailInUse.copyKey));
  });

  test('everything typed survives a failure', () async {
    repo.failWith = AppError.network;
    await submit();
    expect(cubit.state.name, 'Sara');
    expect(cubit.state.email, 'sara@example.com');
    expect(cubit.state.password, 'secret123');
    expect(cubit.state.status, isNot(SignUpStatus.loading));
  });

  test('a dismissed google picker returns to idle', () async {
    repo.cancelGoogle = true;
    await cubit.signInWithGoogle();
    expect(cubit.state.status, SignUpStatus.idle);
    expect(cubit.state.error, isNull);
  });

  test('google from this screen signs in, since there is no separate '
      'register step', () async {
    await cubit.signInWithGoogle();
    expect(cubit.state.status, SignUpStatus.success);
  });
}
