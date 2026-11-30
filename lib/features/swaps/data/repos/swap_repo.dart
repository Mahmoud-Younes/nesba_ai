import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';

/// Reads raw Gemini alternatives stored with a logged meal at display time.
abstract interface class SwapRepo {
  Stream<List<RawAlternative>> watchAlternatives(String mealId);
}

/// Thin [SwapRepo] backed by [MealsRepo.watchAlternatives]. Stores neither
/// ranked lists nor hardcoded fallback pairs.
class MealsSwapRepo implements SwapRepo {
  MealsSwapRepo(this._mealsRepo);

  final MealsRepo _mealsRepo;

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      _mealsRepo.watchAlternatives(mealId);
}
