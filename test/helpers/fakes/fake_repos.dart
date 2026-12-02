import 'dart:async';

import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_repo.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';

/// Test doubles for the shared contracts. Firebase is never initialized in
/// unit or widget tests.
class FakeAuthRepo implements AuthRepo {
  String? uid;

  /// Thrown by every method when set, so a provider failure can be
  /// driven without a Firebase project.
  AppError? failWith;

  /// Drives the dismissed-picker path without a real Google flow.
  bool cancelGoogle = false;

  void _maybeFail() {
    final AppError? error = failWith;
    if (error != null) throw error;
  }

  @override
  Future<String> signInWithEmail(String email, String password) async {
    _maybeFail();
    return uid = 'test-uid';
  }

  @override
  Future<String> createAccountWithEmail(String email, String password) async {
    _maybeFail();
    return uid = 'test-uid';
  }

  @override
  Future<String?> signInWithGoogle() async {
    _maybeFail();
    return cancelGoogle ? null : (uid = 'test-uid');
  }

  @override
  Future<void> signOut() async => uid = null;
}

class FakeMealsRepo implements MealsRepo {
  final List<MealRow> rows = <MealRow>[];
  final Map<String, MealRow> _removed = <String, MealRow>{};
  final Map<String, List<RawAlternative>> _alternatives =
  <String, List<RawAlternative>>{};
  final StreamController<List<MealRow>> _controller =
  StreamController<List<MealRow>>.broadcast();
  final StreamController<List<RawAlternative>> _alternativesController =
  StreamController<List<RawAlternative>>.broadcast();

  @override
  Stream<List<MealRow>> watchTodayMeals() async* {
    yield List<MealRow>.from(rows);
    yield* _controller.stream;
  }

  /// Filters the held rows by day key, so a week test can seed several
  /// days and assert the window rather than stubbing a whole stream.
  @override
  @override
  Stream<List<MealRow>> watchMealsForDays(List<String> dayKeys) async* {
    yield rows.where((MealRow r) => dayKeys.contains(r.dayKey)).toList();
    yield* _controller.stream.map(
          (List<MealRow> all) =>
          all.where((MealRow r) => dayKeys.contains(r.dayKey)).toList(),
    );
  }
  @override
  Future<String> saveMeal(MealRow meal) async {
    rows.add(meal);
    _controller.add(List<MealRow>.from(rows));
    return meal.id;
  }

  @override
  Future<void> undoSave(String mealId) async {
    rows.removeWhere((MealRow row) => row.id == mealId);
    _controller.add(List<MealRow>.from(rows));
  }

  @override
  Future<void> removeMeal(String mealId) async {
    final Iterable<MealRow> matches =
    rows.where((MealRow r) => r.id == mealId);
    if (matches.isNotEmpty) {
      _removed[mealId] = matches.first;
    }
    rows.removeWhere((MealRow r) => r.id == mealId);
    _controller.add(List<MealRow>.from(rows));
  }

  @override
  Future<void> restoreMeal(String mealId) async {
    final MealRow? row = _removed.remove(mealId);
    if (row == null) return;
    rows.add(row);
    _controller.add(List<MealRow>.from(rows));
  }

  @override
  Future<void> retryWrite(String mealId) async {
    _controller.add(List<MealRow>.from(rows));
  }

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      _alternativesController.stream;

  @override
  Future<void> saveAlternatives(
      String mealId,
      List<RawAlternative> alternatives,
      ) async {
    _alternatives[mealId] = List<RawAlternative>.from(alternatives);
    _alternativesController.add(List<RawAlternative>.from(alternatives));
  }
}

class FakeGoalRepo implements GoalRepo {
  GoalValue _goal = const GoalValue();

  @override
  Stream<GoalValue> watchGoal() => Stream<GoalValue>.value(_goal);

  @override
  Future<GoalValue> readGoal() async => _goal;

  @override
  Future<void> writeGoal(GoalValue goal) async => _goal = goal;
}

class FakeProfileRepo implements ProfileRepository {
  UserProfile _profile = const UserProfile();

  @override
  Future<UserProfile?> read() async => _profile;

  @override
  Stream<UserProfile> watch() => Stream<UserProfile>.value(_profile);

  void setProfile(UserProfile profile) => _profile = profile;
}