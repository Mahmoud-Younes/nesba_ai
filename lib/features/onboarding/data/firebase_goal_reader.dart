import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/features/onboarding/data/profile_ports.dart';

/// Reads the goal field so the profile screen can tell a calculated goal
/// from a hand-set one, which is what decides whether the recalculate
/// button belongs on screen at all.
///
/// Deliberately read-only and deliberately not `GoalRepo`: that interface
/// is Person 4's and still bound to a throwing stub, and the goal card is
/// theirs to render. Both sides decode the same field with the same
/// [GoalValue.fromMap], so there is one parsing rule even though there
/// are two readers.
class FirebaseGoalReader implements GoalReader {
  FirebaseGoalReader(this._session);

  final AuthSession _session;

  @override
  Future<GoalValue> read() async {
    final String? uid = _session.uid;
    if (uid == null) return const GoalValue();
    final DocumentSnapshot<Map<String, dynamic>> snapshot =
        await FirebaseFirestore.instance
            .collection(FirestoreSchema.users)
            .doc(uid)
            .get();
    final Map<String, dynamic>? data = snapshot.data();
    if (data == null) return const GoalValue();
    return GoalValue.fromMap(data);
  }
}
