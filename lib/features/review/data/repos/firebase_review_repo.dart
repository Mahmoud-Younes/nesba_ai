import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

class FirebaseReviewRepo implements ReviewRepo {
  FirebaseReviewRepo(this._meals);

  final MealsRepo _meals;

  // ---- الحذف والتراجع (المهمة 1) ----

  @override
  Future<void> removeMeal(String mealId) => _meals.removeMeal(mealId);

  @override
  Future<void> restoreMeal(String mealId) => _meals.restoreMeal(mealId);

  // ---- القراءات (المهام 2 و3): لسه مش متنفذة ----

  @override
  Future<List<Map<String, dynamic>>> todayMeals() =>
      throw UnimplementedError('task 2');

  @override
  Future<Map<String, dynamic>> todaySummary() =>
      throw UnimplementedError('task 2');

  @override
  Future<WeekSummary> weekSummary() => throw UnimplementedError('task 3');
}