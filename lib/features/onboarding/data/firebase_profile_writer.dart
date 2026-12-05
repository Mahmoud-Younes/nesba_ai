import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/goal_writer.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/core/service/shared_pref/pref_keys.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/features/onboarding/data/profile_ports.dart';

/// Writes the profile — everything except the goal number.
///
/// `dailyGoalKcal` is deliberately absent from every map built here. It
/// has one writer, [writeGoalValue], which is the only place that knows
/// when a goal may be overwritten and when it must not be; a second
/// path into the field would route around that judgement.
class FirebaseProfileWriter implements ProfileWriter {
  FirebaseProfileWriter(this._session);

  final AuthSession _session;

  /// Delegates to the one shared writer, inside its transaction. The
  /// cubit calls this instead of holding a uid, and the field still has
  /// a single way in.
  @override
  Future<void> writeGoal(GoalValue goal) async {
    final String? uid = _session.uid;
    if (uid == null || goal.isUnset) return;
    await writeGoalValue(uid: uid, goal: goal);
    appLog('goal written: ${goal.source?.name}');
  }

  DocumentReference<Map<String, dynamic>>? _doc() {
    final String? uid = _session.uid;
    if (uid == null) return null;
    return FirebaseFirestore.instance
        .collection(FirestoreSchema.users)
        .doc(uid);
  }

  /// Saves the answered profile fields.
  ///
  /// Nulls are dropped rather than written: a field the form did not ask
  /// about must not erase a value already in the document. Writing is a
  /// single merge — no read first, so two devices saving at once cannot
  /// overwrite each other's untouched fields.
  @override
  Future<void> saveProfile(UserProfile profile) async {
    final DocumentReference<Map<String, dynamic>>? doc = _doc();
    if (doc == null) return;

    final Map<String, dynamic> patch = <String, dynamic>{};
    profile.toMap().forEach((String key, dynamic value) {
      // The goal belongs to writeGoalValue; it is not in UserProfile's map
      // today, and this guard keeps it that way if that ever changes.
      if (key == FirestoreSchema.dailyGoalField) return;
      if (key == FirestoreSchema.goalSourceField) return;
      if (value == null) return;
      patch[key] = value;
    });

    patch[FirestoreSchema.schemaMarkerField] = FirestoreSchema.schemaVersion;
    patch[FirestoreSchema.restrictionVersionField] =
        RestrictionCategory.version;

    await doc.set(patch, SetOptions(merge: true));
    appLog('profile saved');
  }

  /// Records that the user dismissed the prompt.
  ///
  /// Stored on the user document, not in preferences, so the choice is
  /// the account's: skipping on one phone must not re-prompt on another,
  /// and a different account on the same phone must still be asked.
  @override
  Future<void> markSkipped() async {
    final DocumentReference<Map<String, dynamic>>? doc = _doc();
    if (doc == null) return;
    await doc.set(<String, dynamic>{
      FirestoreSchema.profileSkippedField: true,
    }, SetOptions(merge: true));
    appLog('profile prompt skipped');
  }

  /// Moves a goal set before this release into the document, once.
  ///
  /// The old screen kept the number in a single device-wide preference
  /// with no owner and no source. It is carried over as `manual` — the
  /// user typed it by hand, and a hand-set goal is never recalculated
  /// over — then the local key is removed so the migration cannot run
  /// twice or outlive the account that owned it.
  @override
  Future<void> migrateLegacyGoal() async {
    final String? uid = _session.uid;
    if (uid == null) return;
    final String? legacy = SharedPref().getString(PrefKeys.dailyGoalKcal);
    final int? kcal = int.tryParse(legacy ?? '');
    if (kcal == null || kcal <= 0) {
      // Nothing to carry over, but a junk value should not sit there.
      if (legacy != null) {
        await SharedPref().removePreference(PrefKeys.dailyGoalKcal);
      }
      return;
    }
    // A number left in local preferences is the oldest thing we know
    // about this account. If the document already carries a goal, that
    // one was chosen later and on purpose, so the migration stands down
    // rather than dragging the user back to a figure they moved on from.
    await writeGoalValue(
      uid: uid,
      goal: GoalValue(kcal: kcal, source: GoalSource.manual),
      onlyIfAbsent: true,
    );
    await SharedPref().removePreference(PrefKeys.dailyGoalKcal);
    appLog('legacy goal migrated as manual');
  }
}
