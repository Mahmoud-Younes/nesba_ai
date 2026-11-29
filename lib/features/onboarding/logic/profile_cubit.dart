import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/goal_state.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/goal_writer.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/features/onboarding/data/calorie_calculator.dart';
import 'package:nesba_ai/features/onboarding/data/firebase_goal_reader.dart';
import 'package:nesba_ai/features/onboarding/data/firebase_profile_writer.dart';
import 'package:nesba_ai/features/onboarding/logic/arabic_numerals.dart';

part 'profile_cubit.freezed.dart';
part 'profile_state.dart';

/// Drives the profile form: the answers, the derived goal, and the three
/// ways out — save, calculate, skip.
///
/// The profile is optional throughout. Nothing here forces a complete
/// answer, and nothing blocks the rest of the app on one.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit(this._repository, this._writer, this._goals, this._session)
    : super(const ProfileState());

  final ProfileRepository _repository;
  final FirebaseProfileWriter _writer;
  final FirebaseGoalReader _goals;
  final AuthSession _session;

  /// Loads the stored profile into the form, carrying over a goal set
  /// before this release on the way.
  Future<void> load() async {
    emit(state.copyWith(status: ProfileStatus.loading, error: null));
    try {
      await _writer.migrateLegacyGoal();
      final UserProfile? profile = await _repository.read();
      final GoalValue goal = await _readGoal();
      if (profile == null) {
        emit(state.copyWith(status: ProfileStatus.idle, goal: goal));
        return;
      }
      emit(
        state.copyWith(
          status: ProfileStatus.idle,
          weightText: profile.weightKg?.toString() ?? '',
          heightText: profile.heightCm?.toString() ?? '',
          ageText: profile.age?.toString() ?? '',
          sex: profile.sex,
          activity: profile.activity,
          bodyGoal: profile.bodyGoal,
          restrictions: profile.restrictions.toSet(),
          preferenceText: profile.preferenceText,
          goal: goal,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(status: ProfileStatus.error, error: AppError.unknown),
      );
    }
  }

  void weightChanged(String value) =>
      emit(state.copyWith(weightText: value, error: null));

  void heightChanged(String value) =>
      emit(state.copyWith(heightText: value, error: null));

  void ageChanged(String value) =>
      emit(state.copyWith(ageText: value, error: null));

  void sexChanged(ProfileSex value) => emit(state.copyWith(sex: value));

  void activityChanged(ActivityLevel value) =>
      emit(state.copyWith(activity: value));

  /// Selecting fat loss is refused rather than silently swapped when the
  /// body it describes is one the gate withholds it from.
  void bodyGoalChanged(BodyGoal value) {
    if (value == BodyGoal.fatLoss && !state.allowsFatLoss) return;
    emit(state.copyWith(bodyGoal: value));
  }

  void restrictionToggled(RestrictionCategory category) {
    final Set<RestrictionCategory> next = <RestrictionCategory>{
      ...state.restrictions,
    };
    next.contains(category) ? next.remove(category) : next.add(category);
    emit(state.copyWith(restrictions: next));
  }

  void preferenceChanged(String value) =>
      emit(state.copyWith(preferenceText: value));

  /// Saves the answers. The goal is written only when the form can
  /// actually produce one, and only through the shared writer.
  Future<void> save({required bool calculateGoal}) async {
    if (!state.canSave) return;
    emit(state.copyWith(status: ProfileStatus.saving, error: null));
    try {
      await _writer.saveProfile(_profileFromState());
      GoalValue goal = state.goal;
      if (calculateGoal && state.canCalculate) {
        goal = _calculate();
        await _writeGoal(goal);
      }
      emit(state.copyWith(status: ProfileStatus.saved, goal: goal));
    } catch (_) {
      emit(
        state.copyWith(status: ProfileStatus.error, error: AppError.unknown),
      );
    }
  }

  /// Recalculates an already-calculated goal from the current answers.
  /// Refused for a manual goal: the user set that by hand.
  Future<void> recalculate() async {
    if (!state.showsRecalculate || !state.canCalculate) return;
    emit(state.copyWith(status: ProfileStatus.saving, error: null));
    try {
      final GoalValue goal = _calculate();
      if (goal.isUnset) {
        emit(state.copyWith(status: ProfileStatus.idle));
        return;
      }
      await _writeGoal(goal);
      emit(state.copyWith(status: ProfileStatus.saved, goal: goal));
    } catch (_) {
      emit(
        state.copyWith(status: ProfileStatus.error, error: AppError.unknown),
      );
    }
  }

  /// Dismisses the prompt for this account. The flag lives on the user
  /// document, so the answer travels with the account, not the phone.
  Future<void> skip() async {
    emit(state.copyWith(status: ProfileStatus.saving, error: null));
    try {
      await _writer.markSkipped();
      emit(state.copyWith(status: ProfileStatus.saved));
    } catch (_) {
      emit(
        state.copyWith(status: ProfileStatus.error, error: AppError.unknown),
      );
    }
  }

  GoalValue _calculate() => CalorieCalculator.calculate(
    weightKg: state.weightKg!,
    heightCm: state.heightCm!,
    age: state.age!,
    sex: state.sex!,
    activity: state.activity!,
    bodyGoal: state.bodyGoal!,
  );

  Future<void> _writeGoal(GoalValue goal) async {
    final String? uid = _session.uid;
    if (uid == null || goal.isUnset) return;
    await writeGoalValue(uid: uid, goal: goal);
    appLog('goal written: ${goal.source?.name}');
  }

  Future<GoalValue> _readGoal() async {
    try {
      return await _goals.read();
    } catch (_) {
      // An unreadable goal must not stop the profile form from opening;
      // it only costs the recalculate button, which is the safe default.
      appLog('goal not read', level: AppLogLevel.warning);
      return const GoalValue();
    }
  }

  UserProfile _profileFromState() => UserProfile(
    weightKg: state.weightKg,
    heightCm: state.heightCm,
    age: state.age,
    sex: state.sex,
    activity: state.activity,
    bodyGoal: state.bodyGoal,
    restrictions: state.restrictions.toList(),
    preferenceText: state.preferenceText,
  );
}

/// Whether the first-use prompt should open.
///
/// True only for a signed-in account with no profile and no recorded
/// skip. Person 2 calls this from the log gate; it lives here so the rule
/// has one definition rather than one per caller.
bool shouldPromptProfile(UserProfile? profile) {
  if (profile == null) return true;
  if (profile.profileSkipped) return false;
  return profile.weightKg == null &&
      profile.heightCm == null &&
      profile.age == null;
}
