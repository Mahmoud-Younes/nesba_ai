import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/features/home/data/mock_today_data_source.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

/// Mock review data — 600ms latency keeps the first-read skeleton honest.
/// Meals and the summary read the shared today truth so review can never
/// disagree with the log strip.
class MockReviewRepo implements ReviewRepo {
  static const Duration _latency = Duration(milliseconds: 600);
  @override
  Stream<List<MealRow>> watchTodayMeals() async* {
    yield const <MealRow>[];
  }

  // Six closed days, oldest first; null keeps one day honestly blank.
  static const List<int?> _history = <int?>[null, 1320, 1100, 2140, 1650, 1510];

  /// Test hook: when true, the next write fails like a rejected Firestore
  /// call. Used only by tests.
  bool failWrites = false;

  // Removed rows keyed by id, with their original position, so undo puts
  // the row back in the same slot.
  final Map<String, ({int index, Map<String, dynamic> row})> _removed =
      <String, ({int index, Map<String, dynamic> row})>{};

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async {
    await Future.delayed(_latency);
    return MockTodayDataSource.instance.todayMeals();
  }

  @override
  Future<Map<String, dynamic>> todaySummary() async {
    await Future.delayed(_latency);
    final MockTodayDataSource source = MockTodayDataSource.instance;
    return <String, dynamic>{
      'consumed': source.consumedKcal,
      'goal': source.goalKcal,
      // Macro grams + daily targets — canned demo values until the
      // analysis engine feeds real ones (declared mock).
      'protein': 78,
      'carbs': 120,
      'fat': 64,
      'proteinGoal': 120,
      'carbsGoal': 260,
      'fatGoal': 70,
    };
  }

  @override
  Future<void> removeMeal(String mealId) async {
    if (failWrites) throw const MealWriteException(AppError.network);
    final List<Map<String, dynamic>> rows = MockTodayDataSource.instance
        .todayMeals();
    final int index = rows.indexWhere(
      (Map<String, dynamic> r) => r['id'] == mealId,
    );
    if (index < 0) throw const MealWriteException(AppError.unknown);
    _removed[mealId] = (index: index, row: rows[index]);
    MockTodayDataSource.instance.removeMeal(mealId);
  }

  @override
  Future<void> restoreMeal(String mealId) async {
    if (failWrites) throw const MealWriteException(AppError.network);
    final ({int index, Map<String, dynamic> row})? saved = _removed.remove(
      mealId,
    );
    if (saved == null) throw const MealWriteException(AppError.unknown);
    MockTodayDataSource.instance.insertMeal(saved.index, saved.row);
  }

  @override
  Future<WeekSummary> weekSummary() async {
    await Future.delayed(_latency);
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<WeekDay> days = <WeekDay>[
      for (int i = 0; i < _history.length; i++)
        WeekDay(
          date: today.subtract(Duration(days: _history.length - i)),
          kcal: _history[i],
        ),
      WeekDay(date: today, kcal: MockTodayDataSource.instance.consumedKcal),
    ];
    return WeekSummary(
      days: days,
      // Weekly grams — demo values until the engine supplies them.
      proteinGrams: 520,
      carbsGrams: 840,
      fatGrams: 400,
    );
  }
}
