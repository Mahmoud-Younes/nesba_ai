import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/features/login/logic/login_cubit.dart';

import '../../../helpers/fakes/fake_repos.dart';

/// Sign-in against the repository: what reaches state on success, on each
/// kind of failure, and when a Google picker is dismissed.
///
/// Nothing here touches Firebase — the fake stands in for the provider.
void main() {
  late FakeAuthRepo repo;
  late LoginCubit cubit;

  setUp(() {
    repo = FakeAuthRepo();
    cubit = LoginCubit(repo);
  });

  tearDown(() => cubit.close());

  Future<void> submit() async {
    cubit
      ..emailChanged('user@example.com')
      ..passwordChanged('secret123');
    await cubit.login(
      invalidEmailText: 'bad email',
      shortPasswordText: 'short password',
    );
  }

  group('email', () {
    test('a valid submission signs in and reports success', () async {
      await submit();
      expect(cubit.state.status, LoginStatus.success);
      expect(cubit.state.error, isNull);
      expect(repo.uid, 'test-uid');
    });

    test('invalid fields never reach the repository', () async {
      cubit
        ..emailChanged('not-an-email')
        ..passwordChanged('123');
      await cubit.login(
        invalidEmailText: 'bad email',
        shortPasswordText: 'short password',
      );
      expect(repo.uid, isNull);
      expect(cubit.state.emailError, 'bad email');
      expect(cubit.state.passwordError, 'short password');
      expect(cubit.state.status, LoginStatus.idle);
    });

    test('a provider failure surfaces as the mapped error', () async {
      repo.failWith = AppError.invalidCredentials;
      await submit();
      expect(cubit.state.status, LoginStatus.error);
      expect(cubit.state.error, AppError.invalidCredentials);
    });

    test('a network failure is distinguishable from bad credentials', () async {
      repo.failWith = AppError.network;
      await submit();
      expect(cubit.state.error, AppError.network);
      expect(
        cubit.state.error?.copyKey,
        isNot(AppError.invalidCredentials.copyKey),
      );
    });

    test('loading clears and the typed text survives a failure', () async {
      repo.failWith = AppError.network;
      await submit();
      expect(cubit.state.status, isNot(LoginStatus.loading));
      expect(cubit.state.email, 'user@example.com');
      expect(cubit.state.password, 'secret123');
    });

    test('editing a field clears the stale failure', () async {
      repo.failWith = AppError.network;
      await submit();
      cubit.emailChanged('other@example.com');
      expect(cubit.state.error, isNull);
      expect(cubit.state.status, LoginStatus.idle);
    });
  });

  group('google', () {
    test('a completed flow signs in', () async {
      await cubit.signInWithGoogle();
      expect(cubit.state.status, LoginStatus.success);
      expect(repo.uid, 'test-uid');
    });

    test('a dismissed picker returns to idle with no error', () async {
      repo.cancelGoogle = true;
      await cubit.signInWithGoogle();
      expect(cubit.state.status, LoginStatus.idle);
      expect(cubit.state.error, isNull);
      expect(repo.uid, isNull);
    });

    test('a provider failure is reported, unlike a dismissal', () async {
      repo.failWith = AppError.unknown;
      await cubit.signInWithGoogle();
      expect(cubit.state.status, LoginStatus.error);
      expect(cubit.state.error, AppError.unknown);
    });
  });
}
