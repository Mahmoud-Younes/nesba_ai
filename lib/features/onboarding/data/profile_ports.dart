import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';

/// The write side of the profile, as the cubit sees it.
///
/// An interface rather than the Firestore class directly, so the cubit
/// can be driven in a test without a Firebase app. That is not a
/// nicety here: the brief requires that no test reaches a real project,
/// and a cubit wired straight to Firestore cannot honour it.
abstract interface class ProfileWriter {
  Future<void> saveProfile(UserProfile profile);

  Future<void> markSkipped();

  Future<void> migrateLegacyGoal();

  /// Writes the goal through the one shared writer. It lives here so the
  /// cubit never needs the uid, and so there is still exactly one path
  /// to the field.
  Future<void> writeGoal(GoalValue goal);
}

/// The read side of the goal field.
abstract interface class GoalReader {
  Future<GoalValue> read();
}
