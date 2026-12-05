import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';

/// فشل كتابة رفضه الخادم. الـ cubit بيحوّله لرسالة معتمدة،
/// ومفيش استثناء Firebase خام بيطلع من طبقة البيانات.
class MealWriteException implements Exception {
  const MealWriteException(this.error);
  final AppError error;
}

abstract class ReviewRepo {
  Stream<List<MealRow>> watchTodayMeals();
  Future<List<Map<String, dynamic>>> todayMeals();
  Future<Map<String, dynamic>> todaySummary();
  Future<WeekSummary> weekSummary();
  Future<void> removeMeal(String mealId);
  Future<void> restoreMeal(String mealId);
}
