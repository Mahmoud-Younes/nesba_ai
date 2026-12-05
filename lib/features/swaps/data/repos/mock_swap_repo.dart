import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/features/swaps/data/repos/swap_repo.dart';

/// Placeholder [SwapRepo] until DI wires [MealsSwapRepo].
class MockSwapRepo implements SwapRepo {
  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      Stream<List<RawAlternative>>.value(const <RawAlternative>[]);
}
