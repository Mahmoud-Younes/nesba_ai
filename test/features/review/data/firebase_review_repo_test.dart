import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/firebase_review_repo.dart';

import '../../../helpers/fakes/fake_repos.dart';

void main() {
  late FakeMealsRepo meals;
  late FakeGoalRepo goals;
  late FirebaseReviewRepo repo;

  final String today = MealRow.dayKeyFor(DateTime.now());

  MealRow row(String id, int kcal) => MealRow(
    id: id,
    name: 'meal $id',
    type: 'lunch',
    kcal: kcal,
    loggedAt: DateTime.now(),
    dayKey: today,
    timeText: '12:00',
  );

  setUp(() {
    meals = FakeMealsRepo();
    goals = FakeGoalRepo();
    repo = FirebaseReviewRepo(meals, goals);
  });
  test('weekSummary puts each meal on its own day', () async {
    final DateTime now = DateTime.now();
    final String yesterdayKey = MealRow.dayKeyFor(
      now.subtract(const Duration(days: 1)),
    );

    await meals.saveMeal(
      MealRow(
        id: 'today_meal',
        name: 'today',
        type: 'lunch',
        kcal: 500,
        loggedAt: now,
        dayKey: today,
        timeText: '12:00',
      ),
    );
    await meals.saveMeal(
      MealRow(
        id: 'yesterday_meal',
        name: 'yesterday',
        type: 'lunch',
        kcal: 300,
        loggedAt: now.subtract(const Duration(days: 1)),
        dayKey: yesterdayKey,
        timeText: '12:00',
      ),
    );

    final WeekSummary week = await repo.weekSummary();
    expect(week.days.length, 7);
    expect(week.days.last.kcal, 500);
    expect(week.days[5].kcal, 300);
    expect(week.days.first.hasData, false);
  });
  test('goal comes from the goal repo when set', () async {
    await goals.writeGoal(
      const GoalValue(kcal: 2000, source: GoalSource.calculated),
    );
    final Map<String, dynamic> summary = await repo.todaySummary();
    expect(summary['goal'], 2000);
  });

  test('unset goal reads as zero', () async {
    final Map<String, dynamic> summary = await repo.todaySummary();
    expect(summary['goal'], 0);
  });

  test('todayMeals maps rows to UI rows grouped as today', () async {
    await meals.saveMeal(row('a', 300));
    final List<Map<String, dynamic>> result = await repo.todayMeals();
    expect(result.length, 1);
    expect(result.first['id'], 'a');
    expect(result.first['kcal'], 300);
    expect(result.first['groupKey'], 'today');
  });

  test('todaySummary sums kcal across today meals', () async {
    await meals.saveMeal(row('a', 300));
    await meals.saveMeal(row('b', 430));
    final Map<String, dynamic> summary = await repo.todaySummary();
    expect(summary['consumed'], 730);
    expect(summary['protein'], 0);
  });

  test('empty day gives zero consumed and no rows', () async {
    expect(await repo.todayMeals(), isEmpty);
    final Map<String, dynamic> summary = await repo.todaySummary();
    expect(summary['consumed'], 0);
  });

  test('remove then restore brings the same meal back', () async {
    await meals.saveMeal(row('a', 300));
    await repo.removeMeal('a');
    expect(await repo.todayMeals(), isEmpty);

    await repo.restoreMeal('a');
    final List<Map<String, dynamic>> back = await repo.todayMeals();
    expect(back.length, 1);
    expect(back.first['id'], 'a');
    expect(back.first['kcal'], 300);
  });
}
