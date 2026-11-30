import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';

/// The daily-goal estimate: Mifflin-St Jeor, an activity factor, a goal
/// adjustment, and a floor.
///
/// Pure and dependency-free on purpose — no Firestore, no preferences, no
/// clock. The number this returns is an estimate the user may overwrite by
/// hand, and a hand-set goal is never recalculated over.
///
/// One owner for the equation, the factors and the input bounds, so the
/// profile screen, the recalculate button and the tests cannot disagree
/// about what a goal is.
abstract final class CalorieCalculator {
  const CalorieCalculator._();

  /// Stored next to a calculated goal, so a later change to this file can
  /// be told apart from a goal produced by the current rules.
  static const int formulaVersion = 1;

  // Input bounds. Outside them the estimate stops being meaningful, so it
  // is refused rather than clamped: a clamped answer looks authoritative.
  static const double minWeightKg = 20;
  static const double maxWeightKg = 300;
  static const double minHeightCm = 100;
  static const double maxHeightCm = 250;
  static const int minAge = 13;
  static const int maxAge = 100;

  /// Below this BMI, fat loss is withheld.
  static const double fatLossMinimumBmi = 18.5;

  /// Below this age, fat loss is withheld.
  static const int fatLossMinimumAge = 18;

  // Daily floors. An estimate must never advise less than this.
  static const int femaleFloorKcal = 1200;
  static const int maleFloorKcal = 1500;

  static bool isWeightInRange(double kg) =>
      kg >= minWeightKg && kg <= maxWeightKg;

  static bool isHeightInRange(double cm) =>
      cm >= minHeightCm && cm <= maxHeightCm;

  static bool isAgeInRange(int years) => years >= minAge && years <= maxAge;

  /// Body mass index in kg/m². Returns null for a height that cannot
  /// produce one.
  static double? bmi({required double weightKg, required double heightCm}) {
    if (heightCm <= 0) return null;
    final double metres = heightCm / 100;
    return weightKg / (metres * metres);
  }

  /// Whether fat loss may be offered at all.
  ///
  /// Only fat loss is withheld. Maintenance and muscle gain stay available
  /// to everyone — someone with a low BMI may well be here to gain.
  static bool allowsFatLoss({
    required double weightKg,
    required double heightCm,
    required int age,
  }) {
    if (age < fatLossMinimumAge) return false;
    final double? index = bmi(weightKg: weightKg, heightCm: heightCm);
    if (index == null) return false;
    return index >= fatLossMinimumBmi;
  }

  /// The resting burn, in kcal/day.
  static double basalRate({
    required double weightKg,
    required double heightCm,
    required int age,
    required ProfileSex sex,
  }) {
    final double shared = (10 * weightKg) + (6.25 * heightCm) - (5 * age);
    return switch (sex) {
      ProfileSex.male => shared + 5,
      ProfileSex.female => shared - 161,
    };
  }

  static double activityFactor(ActivityLevel activity) => switch (activity) {
    ActivityLevel.sedentary => 1.2,
    ActivityLevel.light => 1.375,
    ActivityLevel.moderate => 1.55,
    ActivityLevel.high => 1.725,
  };

  /// Total daily burn before the goal adjustment.
  static double totalExpenditure({
    required double weightKg,
    required double heightCm,
    required int age,
    required ProfileSex sex,
    required ActivityLevel activity,
  }) {
    return basalRate(
          weightKg: weightKg,
          heightCm: heightCm,
          age: age,
          sex: sex,
        ) *
        activityFactor(activity);
  }

  /// The daily goal.
  ///
  /// Returns an **unset** [GoalValue] rather than a number when an input
  /// is out of range, or when fat loss was asked for by someone it is
  /// withheld from. Both are states the screen should have prevented, and
  /// no goal is safer than a confident wrong one.
  static GoalValue calculate({
    required double weightKg,
    required double heightCm,
    required int age,
    required ProfileSex sex,
    required ActivityLevel activity,
    required BodyGoal bodyGoal,
  }) {
    if (!isWeightInRange(weightKg) ||
        !isHeightInRange(heightCm) ||
        !isAgeInRange(age)) {
      return const GoalValue();
    }
    if (bodyGoal == BodyGoal.fatLoss &&
        !allowsFatLoss(weightKg: weightKg, heightCm: heightCm, age: age)) {
      return const GoalValue();
    }

    final double tdee = totalExpenditure(
      weightKg: weightKg,
      heightCm: heightCm,
      age: age,
      sex: sex,
      activity: activity,
    );
    final double adjusted = switch (bodyGoal) {
      BodyGoal.fatLoss => tdee * 0.85,
      BodyGoal.muscleGain => tdee * 1.10,
      BodyGoal.maintenance => tdee,
    };

    // The floor applies last, so a deficit can never push the estimate
    // under it.
    final int floor = sex == ProfileSex.female
        ? femaleFloorKcal
        : maleFloorKcal;
    final int kcal = adjusted.round();

    return GoalValue(
      kcal: kcal < floor ? floor : kcal,
      source: GoalSource.calculated,
    );
  }
}
