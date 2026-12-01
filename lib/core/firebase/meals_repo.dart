import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';

abstract interface class MealsRepo {
  Stream<List<MealRow>> watchTodayMeals();

  /// Live meals across an explicit set of day keys, for the week view.
  ///
  /// Takes the keys rather than a date range so there is one definition
  /// of what a day is — [MealRow.dayKeyFor], the device's local calendar
  /// — and the caller passes [MealRow.lastSevenDayKeys] rather than
  /// rebuilding the window. A `whereIn` query bounds the list well
  /// inside Firestore's limit at seven.
  Stream<List<MealRow>> watchMealsForDays(List<String> dayKeys);
  Future<String> saveMeal(MealRow meal);
  Future<void> undoSave(String mealId);
  Future<void> removeMeal(String mealId);
  Future<void> restoreMeal(String mealId);
  Future<void> retryWrite(String mealId);

  /// Raw alternatives are stored with the meal and read back at display time.
  Stream<List<RawAlternative>> watchAlternatives(String mealId);
  Future<void> saveAlternatives(
    String mealId,
    List<RawAlternative> alternatives,
  );
}
