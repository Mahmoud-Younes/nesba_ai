import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/goal_state.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/features/onboarding/data/profile_ports.dart';
import 'package:nesba_ai/features/onboarding/logic/profile_cubit.dart';

class _FakeProfileRepo implements ProfileRepository {
  UserProfile? profile;

  @override
  Future<UserProfile?> read() async => profile;

  @override
  Stream<UserProfile> watch() => const Stream<UserProfile>.empty();
}

class _FakeWriter implements ProfileWriter {
  UserProfile? saved;
  GoalValue? wroteGoal;
  bool skipped = false;
  bool migrated = false;

  @override
  Future<void> saveProfile(UserProfile profile) async => saved = profile;

  @override
  Future<void> markSkipped() async => skipped = true;

  @override
  Future<void> migrateLegacyGoal() async => migrated = true;

  @override
  Future<void> writeGoal(GoalValue goal) async => wroteGoal = goal;
}

class _FakeGoalReader implements GoalReader {
  GoalValue goal = const GoalValue();

  @override
  Future<GoalValue> read() async => goal;
}

/// A complete, in-range set of answers.
void _answer(ProfileCubit cubit) {
  cubit
    ..weightChanged('70')
    ..heightChanged('165')
    ..ageChanged('30')
    ..sexChanged(ProfileSex.female)
    ..activityChanged(ActivityLevel.moderate)
    ..bodyGoalChanged(BodyGoal.maintenance);
}

void main() {
  late _FakeProfileRepo repo;
  late _FakeWriter writer;
  late _FakeGoalReader goals;
  late ProfileCubit cubit;

  setUp(() {
    repo = _FakeProfileRepo();
    writer = _FakeWriter();
    goals = _FakeGoalReader();
    cubit = ProfileCubit(repo, writer, goals);
  });

  tearDown(() => cubit.close());

  group('load', () {
    test('carries the legacy goal over exactly once per load', () async {
      await cubit.load();
      expect(writer.migrated, isTrue);
    });

    test(
      'an absent profile leaves an empty form rather than failing',
      () async {
        await cubit.load();
        expect(cubit.state.status, ProfileStatus.idle);
        expect(cubit.state.weightText, '');
      },
    );

    test('a stored profile fills the form', () async {
      repo.profile = const UserProfile(
        weightKg: 70,
        heightCm: 165,
        age: 30,
        sex: ProfileSex.female,
        restrictions: <RestrictionCategory>[RestrictionCategory.gluten],
      );
      await cubit.load();
      expect(cubit.state.weightText, '70.0');
      expect(cubit.state.sex, ProfileSex.female);
      expect(cubit.state.restrictions, contains(RestrictionCategory.gluten));
    });
  });

  group('arabic input', () {
    test('a weight typed in Arabic digits is in range and calculable', () {
      cubit
        ..weightChanged('٧٠')
        ..heightChanged('١٦٥')
        ..ageChanged('٣٠')
        ..sexChanged(ProfileSex.female)
        ..activityChanged(ActivityLevel.moderate)
        ..bodyGoalChanged(BodyGoal.maintenance);
      expect(cubit.state.weightKg, 70);
      expect(cubit.state.canCalculate, isTrue);
    });
  });

  group('input bounds', () {
    test('an empty field is not an error', () {
      expect(cubit.state.weightInRange, isNull);
    });

    test('an out-of-range weight blocks calculation', () {
      _answer(cubit);
      cubit.weightChanged('500');
      expect(cubit.state.weightInRange, isFalse);
      expect(cubit.state.canCalculate, isFalse);
    });
  });

  group('fat loss gate', () {
    test('is refused for a low bmi, leaving the previous choice', () {
      _answer(cubit);
      cubit
        ..weightChanged('45')
        ..heightChanged('175');
      expect(cubit.state.allowsFatLoss, isFalse);
      cubit.bodyGoalChanged(BodyGoal.fatLoss);
      expect(cubit.state.bodyGoal, BodyGoal.maintenance);
    });

    test('muscle gain stays selectable at the same low bmi', () {
      _answer(cubit);
      cubit
        ..weightChanged('45')
        ..heightChanged('175')
        ..bodyGoalChanged(BodyGoal.muscleGain);
      expect(cubit.state.bodyGoal, BodyGoal.muscleGain);
    });
  });

  group('saving', () {
    test('restrictions alone are worth saving', () async {
      cubit.restrictionToggled(RestrictionCategory.peanuts);
      await cubit.save(calculateGoal: false);
      expect(writer.saved, isNotNull);
      expect(writer.wroteGoal, isNull);
    });

    test('saving without calculating writes no goal', () async {
      _answer(cubit);
      await cubit.save(calculateGoal: false);
      expect(writer.saved, isNotNull);
      expect(writer.wroteGoal, isNull);
    });

    test('calculating writes a calculated goal', () async {
      _answer(cubit);
      await cubit.save(calculateGoal: true);
      expect(writer.wroteGoal?.source, GoalSource.calculated);
      expect(writer.wroteGoal?.kcal, 2201);
    });

    test('skip records the choice and writes no profile', () async {
      await cubit.skip();
      expect(writer.skipped, isTrue);
      expect(writer.saved, isNull);
    });
  });

  group('manual versus calculated', () {
    test('recalculate is offered for a calculated goal', () async {
      goals.goal = const GoalValue(kcal: 2000, source: GoalSource.calculated);
      await cubit.load();
      expect(cubit.state.goalState, GoalState.calculated);
      expect(cubit.state.showsRecalculate, isTrue);
    });

    test('recalculate is withheld from a manual goal', () async {
      goals.goal = const GoalValue(kcal: 1800, source: GoalSource.manual);
      await cubit.load();
      expect(cubit.state.goalState, GoalState.manual);
      expect(cubit.state.showsRecalculate, isFalse);
    });

    test('recalculate is withheld when no goal is set', () async {
      await cubit.load();
      expect(cubit.state.goalState, GoalState.unset);
      expect(cubit.state.showsRecalculate, isFalse);
    });

    test('a manual goal survives a weight change', () async {
      goals.goal = const GoalValue(kcal: 1800, source: GoalSource.manual);
      await cubit.load();
      _answer(cubit);
      cubit.weightChanged('90');
      await cubit.recalculate();
      // The call is refused outright: nothing written, nothing replaced.
      expect(writer.wroteGoal, isNull);
      expect(cubit.state.goal.kcal, 1800);
      expect(cubit.state.goal.source, GoalSource.manual);
    });

    test('a calculated goal is replaced on recalculate', () async {
      goals.goal = const GoalValue(kcal: 2000, source: GoalSource.calculated);
      await cubit.load();
      _answer(cubit);
      await cubit.recalculate();
      expect(writer.wroteGoal?.kcal, 2201);
      expect(writer.wroteGoal?.source, GoalSource.calculated);
    });
  });

  group('first-use rule', () {
    test('prompts when there is no profile at all', () {
      expect(shouldPromptProfile(null), isTrue);
    });

    test('prompts for a signed-in account with no measurements', () {
      expect(shouldPromptProfile(const UserProfile()), isTrue);
    });

    test('does not prompt once skipped', () {
      expect(
        shouldPromptProfile(const UserProfile(profileSkipped: true)),
        isFalse,
      );
    });

    test('does not prompt once measurements exist', () {
      expect(
        shouldPromptProfile(
          const UserProfile(weightKg: 70, heightCm: 165, age: 30),
        ),
        isFalse,
      );
    });
  });
}
