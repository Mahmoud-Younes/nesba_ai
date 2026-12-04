import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

class FirebaseReviewRepo implements ReviewRepo {
  FirebaseReviewRepo(this._meals, this._goals);
  @override
  Stream<List<MealRow>> watchTodayMeals() => _meals.watchTodayMeals();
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
    final int consumed = rows.fold<int>(
      0,
      (int sum, MealRow r) => sum + r.kcal,
    );
    final int goalKcal = goal.isUnset ? 0 : goal.kcal!;
    return <String, dynamic>{
      'consumed': consumed,
      'goal': goalKcal,
      'protein': rows.fold<int>(0, (int s, MealRow r) => s + r.proteinG),
      'carbs': rows.fold<int>(0, (int s, MealRow r) => s + r.carbsG),
      'fat': rows.fold<int>(0, (int s, MealRow r) => s + r.fatG),
      // GoalRepo is kcal-only, so macro targets are derived from the kcal
      // goal with a fixed split; 0 while no goal is set.
      'proteinGoal': _macroTarget(goalKcal, _proteinShare, 4),
      'carbsGoal': _macroTarget(goalKcal, _carbsShare, 4),
      'fatGoal': _macroTarget(goalKcal, _fatShare, 9),
    };
  }

  // Share of daily kcal per macro (sums to 1.0).
  static const double _proteinShare = 0.25;
  static const double _carbsShare = 0.45;
  static const double _fatShare = 0.30;

  static int _macroTarget(int goalKcal, double share, int kcalPerGram) =>
      goalKcal <= 0 ? 0 : (goalKcal * share / kcalPerGram).round();

  Map<String, dynamic> _toUiRow(MealRow row) => <String, dynamic>{
    'id': row.id,
    'name': row.name,
    'type': row.type,
    'kcal': row.kcal,
    'time': row.timeText,
    'loggedAt': row.loggedAt,
    'protein': row.proteinG,
    'carbs': row.carbsG,
    'fat': row.fatG,
    'items': row.items,
    'verdict': row.verdict,
    'advice': row.advice,
    'verdictWhy': row.verdictWhy,
    'sync': row.sync,
    'groupKey': 'today',
  };

  // ---- الأسبوع (المهمة 3): مستنية watchMealsForDays من الشخص 1 ----

  @override
  Future<WeekSummary> weekSummary() async {
    final List<String> keys = MealRow.lastSevenDayKeys();
    final List<MealRow> rows = await _meals.watchMealsForDays(keys).first;

    // Sum kcal per day key, so each day shows its own total.
    final Map<String, int> kcalByDay = <String, int>{};
    for (final MealRow row in rows) {
      kcalByDay[row.dayKey] = (kcalByDay[row.dayKey] ?? 0) + row.kcal;
    }

    // Oldest first, matching the mock: keys come newest first, so reverse.
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<WeekDay> days = <WeekDay>[
      for (int i = 6; i >= 0; i--)
        WeekDay(
          date: today.subtract(Duration(days: i)),
          kcal: kcalByDay[MealRow.dayKeyFor(today.subtract(Duration(days: i)))],
        ),
    ];

    return WeekSummary(
      days: days,
      proteinGrams: rows.fold<int>(0, (int s, MealRow r) => s + r.proteinG),
      carbsGrams: rows.fold<int>(0, (int s, MealRow r) => s + r.carbsG),
      fatGrams: rows.fold<int>(0, (int s, MealRow r) => s + r.fatG),
    );
  }
}
