part of 'profile_cubit.dart';

enum ProfileStatus { idle, loading, saving, saved, error }

@freezed
abstract class ProfileState with _$ProfileState {
  const factory ProfileState({
    @Default(ProfileStatus.idle) ProfileStatus status,
    // Raw text, not parsed numbers: what the user typed is preserved
    // exactly, including Arabic-Indic digits, until it is normalised.
    @Default('') String weightText,
    @Default('') String heightText,
    @Default('') String ageText,
    ProfileSex? sex,
    ActivityLevel? activity,
    BodyGoal? bodyGoal,
    @Default(<RestrictionCategory>{}) Set<RestrictionCategory> restrictions,
    @Default('') String preferenceText,
    // The goal currently stored for this account, so the screen can show
    // the source and decide whether recalculate belongs on screen.
    @Default(GoalValue()) GoalValue goal,
    AppError? error,
  }) = _ProfileState;

  const ProfileState._();

  double? get weightKg => parseDecimal(weightText);

  double? get heightCm => parseDecimal(heightText);

  int? get age => parseWhole(ageText);

  /// Null until the field has something in it — an empty form should not
  /// read as a form full of errors.
  bool? get weightInRange => weightText.trim().isEmpty
      ? null
      : weightKg != null && CalorieCalculator.isWeightInRange(weightKg!);

  bool? get heightInRange => heightText.trim().isEmpty
      ? null
      : heightCm != null && CalorieCalculator.isHeightInRange(heightCm!);

  bool? get ageInRange => ageText.trim().isEmpty
      ? null
      : age != null && CalorieCalculator.isAgeInRange(age!);

  /// Every measurement present and inside its bounds.
  bool get hasValidMeasurements =>
      (weightInRange ?? false) &&
      (heightInRange ?? false) &&
      (ageInRange ?? false);

  /// Fat loss is withheld under 18 or below a BMI of 18.5. Unknown
  /// measurements leave it available — the gate is a fact about a body,
  /// and an empty form has not described one yet.
  bool get allowsFatLoss {
    if (!hasValidMeasurements) return true;
    return CalorieCalculator.allowsFatLoss(
      weightKg: weightKg!,
      heightCm: heightCm!,
      age: age!,
    );
  }

  /// A goal can only be calculated from a complete, in-range profile.
  bool get canCalculate =>
      hasValidMeasurements &&
      sex != null &&
      activity != null &&
      bodyGoal != null;

  /// Restrictions alone are worth saving, so the save button does not
  /// depend on the measurements the user may have chosen to skip.
  bool get canSave =>
      canCalculate || restrictions.isNotEmpty || preferenceText.isNotEmpty;

  GoalState get goalState => goalStateOf(goal);

  /// The recalculate button belongs only to a goal this app worked out.
  /// A hand-set goal is never recalculated over.
  bool get showsRecalculate => goalState == GoalState.calculated;
}
