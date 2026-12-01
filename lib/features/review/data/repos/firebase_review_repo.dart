import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

class FirebaseReviewRepo implements ReviewRepo {
  FirebaseReviewRepo(this._meals, this._goals);

  final MealsRepo _meals;
  final GoalRepo _goals;

  // ---- الحذف والتراجع (المهمة 1) ----

  @override
  Future<void> removeMeal(String mealId) => _meals.removeMeal(mealId);

  @override
  Future<void> restoreMeal(String mealId) => _meals.restoreMeal(mealId);

  // ---- القراءة من المصدر الحي (المهمة 2) ----

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async {
    final List<MealRow> rows = await _meals.watchTodayMeals().first;
    return rows.map(_toUiRow).toList();
  }

  @override
  Future<Map<String, dynamic>> todaySummary() async {
    final List<MealRow> rows = await _meals.watchTodayMeals().first;
    final GoalValue goal = await _goals.readGoal();
    final int consumed =
    rows.fold<int>(0, (int sum, MealRow r) => sum + r.kcal);
    return <String, dynamic>{
      'consumed': consumed,
      'goal': goal.isUnset ? 0 : goal.kcal!,
      // الماكروز صفر لحد ما MealRow يتحدّث من الشخص 1.
      'protein': 0,
      'carbs': 0,
      'fat': 0,
      'proteinGoal': 0,
      'carbsGoal': 0,
      'fatGoal': 0,
    };
  }

  Map<String, dynamic> _toUiRow(MealRow row) => <String, dynamic>{
    'id': row.id,
    'name': row.name,
    'type': row.type,
    'kcal': row.kcal,
    'time': row.timeText,
    'sync': row.sync,
    'groupKey': 'today',
  };

  // ---- الأسبوع (المهمة 3): مستنية watchMealsForDays من الشخص 1 ----

  @override
  Future<WeekSummary> weekSummary() => throw UnimplementedError('task 3');
}