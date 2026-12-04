import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';

/// Filters and ranks raw Gemini alternatives for display.
///
/// [goal] and [remainingCalories] are part of the shared contract, but body
/// goal alone determines which ranking rule applies.
///
/// With no body goal set there is still an order worth showing: the
/// lighter alternative first, and the higher-protein one when two weigh
/// the same. Handing back the order the model happened to emit would be
/// arbitrary, and someone who has skipped the body-goal question is
/// exactly the person least equipped to re-sort the list themselves.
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
      null => _unsetGoalComparison(left.candidate, right.candidate),
    };
    return rankComparison != 0
        ? rankComparison
        : left.index.compareTo(right.index);
  });

  return filtered
      .map((({int index, RawAlternative candidate}) entry) => entry.candidate)
      .toList(growable: false);
}

/// Lighter first, and the higher-protein one when two weigh the same.
///
/// The protein tie-break is what separates this from the fat-loss rule:
/// with no stated goal there is nothing to say a lighter meal is wanted
/// for its own sake, so between two of equal weight the more filling one
/// is the better offer.
int _unsetGoalComparison(RawAlternative left, RawAlternative right) {
  final int byCalories = left.kcal.compareTo(right.kcal);
  return byCalories != 0 ? byCalories : right.protein.compareTo(left.protein);
}

BigInt _calorieDistance(int candidateKcal, int loggedMealKcal) =>
    (BigInt.from(candidateKcal) - BigInt.from(loggedMealKcal)).abs();
