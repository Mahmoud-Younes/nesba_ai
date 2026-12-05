import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/goal_cache_key.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/features/settings/data/repos/firebase_goal_repo.dart';
import 'package:nesba_ai/features/settings/ui/widgets/goal_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/pump_app.dart';

class _FakeUser implements User {
  _FakeUser(this._uid);
  final String _uid;

  @override
  String get uid => _uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth(this._user);
  final User? _user;

  @override
  User? get currentUser => _user;

  @override
  Stream<User?> authStateChanges() => Stream<User?>.value(_user);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InMemoryGoalRepo extends FirebaseGoalRepo {
  _InMemoryGoalRepo({
    required super.authSession,
    required super.writer,
    GoalValue initial = const GoalValue(),
  }) : _current = initial;

  GoalValue _current;
  final StreamController<GoalValue> _controller =
      StreamController<GoalValue>.broadcast();

  @override
  Stream<GoalValue> watchGoal() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Future<GoalValue> readGoal() async => _current;

  @override
  Future<void> writeGoal(GoalValue goal) async {
    await super.writeGoal(goal);
    // Reflect accepted write in memory for subsequent reads.
    final bool blocked =
        _current.source == GoalSource.manual &&
        goal.source == GoalSource.calculated;
    if (!blocked && !goal.isUnset) {
      _current = goal;
      _controller.add(_current);
    }
  }
}

class _WidgetGoalRepo implements GoalRepo {
  _WidgetGoalRepo(this._goal);

  GoalValue _goal;
  final StreamController<GoalValue> _controller =
      StreamController<GoalValue>.broadcast();
  final List<GoalValue> writes = <GoalValue>[];

  @override
  Stream<GoalValue> watchGoal() async* {
    yield _goal;
    yield* _controller.stream;
  }

  @override
  Future<GoalValue> readGoal() async => _goal;

  @override
  Future<void> writeGoal(GoalValue goal) async {
    writes.add(goal);
    _goal = goal;
    _controller.add(goal);
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await SharedPref().instantiatePreferences();
  });

  group('FirebaseGoalRepo', () {
    test(
      'unset accepts calculated, manual is never overwritten by calculated',
      () async {
        final List<GoalValue> written = <GoalValue>[];
        final AuthSession session = AuthSession(
          _FakeFirebaseAuth(_FakeUser('user-a')),
        );
        final _InMemoryGoalRepo repo = _InMemoryGoalRepo(
          authSession: session,
          writer: ({required String uid, required GoalValue goal}) async {
            written.add(goal);
          },
        );

        // 1. Unset -> calculated succeeds
        await repo.writeGoal(
          const GoalValue(kcal: 2100, source: GoalSource.calculated),
        );
        expect(written.length, 1);
        expect(written.last.kcal, 2100);
        expect(
          SharedPref().getString(goalCacheKey('user-a')),
          '2100:calculated',
        );

        // 2. Calculated -> explicit manual succeeds
        await repo.writeGoal(
          const GoalValue(kcal: 1950, source: GoalSource.manual),
        );
        expect(written.length, 2);
        expect(written.last.source, GoalSource.manual);
        expect(SharedPref().getString(goalCacheKey('user-a')), '1950:manual');

        // 3. Manual -> calculated is ignored (manual goal preserved)
        await repo.writeGoal(
          const GoalValue(kcal: 2300, source: GoalSource.calculated),
        );
        expect(written.length, 2);
        expect((await repo.readGoal()).kcal, 1950);
      },
    );

    test('goal cache is scoped per uid', () async {
      await SharedPref().setString(goalCacheKey('user-a'), '1800:manual');
      expect(SharedPref().getString(goalCacheKey('user-b')), isNull);
    });
  });

  group('GoalCard', () {
    testWidgets('shows estimate copy, source badge, and saves manual goal', (
      WidgetTester tester,
    ) async {
      final _WidgetGoalRepo repo = _WidgetGoalRepo(
        const GoalValue(kcal: 2200, source: GoalSource.calculated),
      );
      final AuthSession session = AuthSession(
        _FakeFirebaseAuth(_FakeUser('user-a')),
      );

      await pumpNesbaWidget(
        tester,
        Scaffold(
          body: GoalCard(goalRepo: repo, authSession: session),
        ),
        locale: const Locale('en'),
      );
      await tester.pumpAndSettle();

      // Declares estimate & shows calculated source; no recalculate button
      expect(find.text('An estimate you can edit'), findsOneWidget);
      expect(find.text('calculated'), findsOneWidget);
      expect(find.text('Recalculate'), findsNothing);

      // Edit goal and save -> writes manual GoalValue & switches badge to manual
      await tester.enterText(find.byType(TextField), '1900');
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(repo.writes.length, 1);
      expect(repo.writes.single.kcal, 1900);
      expect(repo.writes.single.source, GoalSource.manual);
      expect(find.text('manual'), findsOneWidget);
    });
  });
}
