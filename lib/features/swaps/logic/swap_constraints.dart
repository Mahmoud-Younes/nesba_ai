import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';

/// Filters and ranks raw Gemini alternatives for display.
///
/// [goal] and [remainingCalories] are part of the shared contract, but body
/// goal alone determines ranking. When [bodyGoal] is null, the filtered
/// candidates retain their original Gemini order.
List<RawAlternative> swapConstraints({
  required List<RawAlternative> candidates,
  required Set<RestrictionCategory> selectedCategories,
  required BodyGoal? bodyGoal,
  required GoalValue goal,
  required int loggedMealKcal,
  required int remainingCalories,
}) {
  final List<({int index, RawAlternative candidate})> filtered =
      <({int index, RawAlternative candidate})>[];

  for (int index = 0; index < candidates.length; index++) {
    final RawAlternative candidate = candidates[index];
    if (candidate.contains.contains(RestrictionCategory.unknown)) continue;
    if (candidate.contains.any(selectedCategories.contains)) continue;
    filtered.add((index: index, candidate: candidate));
  }

  if (bodyGoal == null) {
    return filtered
        .map((({int index, RawAlternative candidate}) entry) => entry.candidate)
        .toList(growable: false);
  }

  filtered.sort((
    ({int index, RawAlternative candidate}) left,
    ({int index, RawAlternative candidate}) right,
  ) {
    final int rankComparison = switch (bodyGoal) {
      BodyGoal.fatLoss => left.candidate.kcal.compareTo(right.candidate.kcal),
      BodyGoal.muscleGain => right.candidate.protein.compareTo(
        left.candidate.protein,
      ),
      BodyGoal.maintenance => _calorieDistance(
        left.candidate.kcal,
        loggedMealKcal,
      ).compareTo(_calorieDistance(right.candidate.kcal, loggedMealKcal)),
    };
    return rankComparison != 0
        ? rankComparison
        : left.index.compareTo(right.index);
  });

  return filtered
      .map((({int index, RawAlternative candidate}) entry) => entry.candidate)
      .toList(growable: false);
}

BigInt _calorieDistance(int candidateKcal, int loggedMealKcal) =>
    (BigInt.from(candidateKcal) - BigInt.from(loggedMealKcal)).abs();
