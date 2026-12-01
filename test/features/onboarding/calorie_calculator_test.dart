import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/goal_state.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/features/onboarding/data/calorie_calculator.dart';

/// A 30-year-old woman, 70kg, 165cm.
/// BMR = 10*70 + 6.25*165 - 5*30 - 161 = 700 + 1031.25 - 150 - 161 = 1420.25
GoalValue _womanAt({
  ActivityLevel activity = ActivityLevel.sedentary,
  BodyGoal bodyGoal = BodyGoal.maintenance,
  double weightKg = 70,
  double heightCm = 165,
  int age = 30,
}) {
  return CalorieCalculator.calculate(
    weightKg: weightKg,
    heightCm: heightCm,
    age: age,
    sex: ProfileSex.female,
    activity: activity,
    bodyGoal: bodyGoal,
  );
}

void main() {
  group('Mifflin-St Jeor', () {
    test('female subtracts 161 from the shared term', () {
      expect(
        CalorieCalculator.basalRate(
          weightKg: 70,
          heightCm: 165,
          age: 30,
          sex: ProfileSex.female,
        ),
        closeTo(1420.25, 0.001),
      );
    });

    test('male adds 5 to the shared term', () {
      expect(
        CalorieCalculator.basalRate(
          weightKg: 80,
          heightCm: 180,
          age: 30,
          sex: ProfileSex.male,
        ),
        // 800 + 1125 - 150 + 5
        closeTo(1780, 0.001),
      );
    });

    test('the two sexes differ by exactly 166 on the same body', () {
      final double female = CalorieCalculator.basalRate(
        weightKg: 70,
        heightCm: 165,
        age: 30,
        sex: ProfileSex.female,
      );
      final double male = CalorieCalculator.basalRate(
        weightKg: 70,
        heightCm: 165,
        age: 30,
        sex: ProfileSex.male,
      );
      expect(male - female, closeTo(166, 0.001));
    });
  });

  group('activity factors', () {
    test('match the four agreed multipliers', () {
      expect(CalorieCalculator.activityFactor(ActivityLevel.sedentary), 1.2);
      expect(CalorieCalculator.activityFactor(ActivityLevel.light), 1.375);
      expect(CalorieCalculator.activityFactor(ActivityLevel.moderate), 1.55);
      expect(CalorieCalculator.activityFactor(ActivityLevel.high), 1.725);
    });

    test('scale the resting burn', () {
      // 1420.25 * 1.55 = 2201.3875 -> 2201
      expect(_womanAt(activity: ActivityLevel.moderate).kcal, 2201);
    });
  });

  group('goal adjustment', () {
    // 1420.25 * 1.55 = 2201.3875
    test('maintenance leaves the expenditure alone', () {
      expect(_womanAt(activity: ActivityLevel.moderate).kcal, 2201);
    });

    test('fat loss takes 15 percent off', () {
      // 2201.3875 * 0.85 = 1871.179... -> 1871
      expect(
        _womanAt(
          activity: ActivityLevel.moderate,
          bodyGoal: BodyGoal.fatLoss,
        ).kcal,
        1871,
      );
    });

    test('muscle gain adds 10 percent', () {
      // 2201.3875 * 1.10 = 2421.526... -> 2422
      expect(
        _womanAt(
          activity: ActivityLevel.moderate,
          bodyGoal: BodyGoal.muscleGain,
        ).kcal,
        2422,
      );
    });

    test('a calculated goal is marked calculated, never manual', () {
      expect(_womanAt().source, GoalSource.calculated);
      expect(goalStateOf(_womanAt()), GoalState.calculated);
    });
  });

  group('floors', () {
    test('a female deficit never drops below 1200', () {
      // Small, sedentary, older, and deliberately at BMI 20 — below 18.5
      // fat loss is withheld entirely and there would be no goal to floor.
      // Raw: (450 + 937.5 - 350 - 161) * 1.2 * 0.85 = 894.
      final GoalValue goal = CalorieCalculator.calculate(
        weightKg: 45,
        heightCm: 150,
        age: 70,
        sex: ProfileSex.female,
        activity: ActivityLevel.sedentary,
        bodyGoal: BodyGoal.fatLoss,
      );
      expect(goal.kcal, CalorieCalculator.femaleFloorKcal);
    });

    test('a male deficit never drops below 1500', () {
      final GoalValue goal = CalorieCalculator.calculate(
        weightKg: 45,
        heightCm: 155,
        age: 80,
        sex: ProfileSex.male,
        activity: ActivityLevel.sedentary,
        bodyGoal: BodyGoal.fatLoss,
      );
      expect(goal.kcal, CalorieCalculator.maleFloorKcal);
    });

    test('the floor does not raise a goal that already clears it', () {
      expect(
        _womanAt(activity: ActivityLevel.high).kcal,
        greaterThan(CalorieCalculator.femaleFloorKcal),
      );
    });
  });

  group('bmi', () {
    test('is computed in kg per square metre', () {
      // 70 / (1.70 * 1.70) = 24.22
      expect(
        CalorieCalculator.bmi(weightKg: 70, heightCm: 170),
        closeTo(24.221, 0.001),
      );
    });

    test('is null for a height of zero', () {
      expect(CalorieCalculator.bmi(weightKg: 70, heightCm: 0), isNull);
    });
  });

  group('fat loss availability', () {
    test('is withheld under 18 even at a healthy bmi', () {
      expect(
        CalorieCalculator.allowsFatLoss(weightKg: 70, heightCm: 170, age: 17),
        isFalse,
      );
    });

    test('is withheld below a bmi of 18.5', () {
      // 50 / (1.75 * 1.75) = 16.3
      expect(
        CalorieCalculator.allowsFatLoss(weightKg: 50, heightCm: 175, age: 30),
        isFalse,
      );
    });

    test('is allowed exactly at a bmi of 18.5', () {
      // 18.5 * 1.70 * 1.70 = 53.465
      expect(
        CalorieCalculator.allowsFatLoss(
          weightKg: 53.465,
          heightCm: 170,
          age: 30,
        ),
        isTrue,
      );
    });

    test('is allowed exactly at 18', () {
      expect(
        CalorieCalculator.allowsFatLoss(weightKg: 70, heightCm: 170, age: 18),
        isTrue,
      );
    });

    test('maintenance and muscle gain stay open to a low bmi', () {
      final GoalValue maintenance = CalorieCalculator.calculate(
        weightKg: 50,
        heightCm: 175,
        age: 16,
        sex: ProfileSex.female,
        activity: ActivityLevel.light,
        bodyGoal: BodyGoal.maintenance,
      );
      final GoalValue gain = CalorieCalculator.calculate(
        weightKg: 50,
        heightCm: 175,
        age: 16,
        sex: ProfileSex.female,
        activity: ActivityLevel.light,
        bodyGoal: BodyGoal.muscleGain,
      );
      expect(maintenance.isUnset, isFalse);
      expect(gain.isUnset, isFalse);
    });

    test('asking for fat loss anyway yields no goal, not a wrong one', () {
      final GoalValue goal = CalorieCalculator.calculate(
        weightKg: 50,
        heightCm: 175,
        age: 16,
        sex: ProfileSex.female,
        activity: ActivityLevel.light,
        bodyGoal: BodyGoal.fatLoss,
      );
      expect(goal.isUnset, isTrue);
      expect(goalStateOf(goal), GoalState.unset);
    });
  });

  group('input bounds', () {
    test('accept the inclusive edges', () {
      expect(CalorieCalculator.isWeightInRange(20), isTrue);
      expect(CalorieCalculator.isWeightInRange(300), isTrue);
      expect(CalorieCalculator.isHeightInRange(100), isTrue);
      expect(CalorieCalculator.isHeightInRange(250), isTrue);
      expect(CalorieCalculator.isAgeInRange(13), isTrue);
      expect(CalorieCalculator.isAgeInRange(100), isTrue);
    });

    test('reject just outside them', () {
      expect(CalorieCalculator.isWeightInRange(19.9), isFalse);
      expect(CalorieCalculator.isWeightInRange(300.1), isFalse);
      expect(CalorieCalculator.isHeightInRange(99.9), isFalse);
      expect(CalorieCalculator.isHeightInRange(250.1), isFalse);
      expect(CalorieCalculator.isAgeInRange(12), isFalse);
      expect(CalorieCalculator.isAgeInRange(101), isFalse);
    });

    test('an out-of-range input yields an unset goal, not a clamped one', () {
      expect(_womanAt(weightKg: 500).isUnset, isTrue);
      expect(_womanAt(heightCm: 60).isUnset, isTrue);
      expect(_womanAt(age: 5).isUnset, isTrue);
    });
  });
}
