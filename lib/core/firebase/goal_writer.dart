import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';

/// The only writer of `dailyGoalKcal` and its source.
///
/// Most callers mean their write to land: the settings screen is the
/// user typing a number, and the onboarding calculation is the answer
/// to questions they just finished. Those merge straight in. A plain
/// merge is all they need, and wrapping one in a transaction that reads
/// nothing buys nothing but a retry loop.
///
/// [onlyIfAbsent] is for the caller that must not overwrite a goal the
/// account already has — the legacy migration, which carries a number
/// out of local preferences long after the user may have set a real one
/// elsewhere. That decision needs the read and the write to be one
/// step, or a goal written between them is lost; hence the transaction,
/// and hence only here.
Future<void> writeGoalValue({
  required String uid,
  required GoalValue goal,
  bool onlyIfAbsent = false,
}) async {
  final DocumentReference<Map<String, dynamic>> doc = FirebaseFirestore.instance
      .collection(FirestoreSchema.users)
      .doc(uid);

  if (!onlyIfAbsent) {
    await doc.set(goal.toFirestore(), SetOptions(merge: true));
    return;
  }

  await FirebaseFirestore.instance.runTransaction((Transaction tx) async {
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await tx.get(doc);
    if (holdsGoal(snapshot.data())) return;
    tx.set(doc, goal.toFirestore(), SetOptions(merge: true));
  });
}

/// Whether a user document already carries a goal worth keeping.
///
/// Zero and negative numbers do not count, and neither does a non-number
/// left by an older write: those are the states the migration exists to
/// replace, so treating them as a real goal would strand the account on
/// a figure it cannot use.
bool holdsGoal(Map<String, dynamic>? data) {
  final Object? existing = data?[FirestoreSchema.dailyGoalField];
  return existing is num && existing > 0;
}
