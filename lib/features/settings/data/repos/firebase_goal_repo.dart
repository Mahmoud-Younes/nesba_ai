import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_cache_key.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_state.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/goal_writer.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';

typedef GoalWriterFn =
    Future<void> Function({required String uid, required GoalValue goal});

/// Firestore-backed [GoalRepo] that checks state via [goalStateOf], writes
/// atomically via [writeGoalValue], and caches per-uid via [goalCacheKey].
class FirebaseGoalRepo implements GoalRepo {
  FirebaseGoalRepo({
    required this.authSession,
    this.firestore,
    GoalWriterFn? writer,
    SharedPref? sharedPref,
  }) : _writer = writer ?? writeGoalValue,
       _sharedPref = sharedPref ?? SharedPref();

  final AuthSession authSession;
  final FirebaseFirestore? firestore;
  final GoalWriterFn _writer;
  final SharedPref _sharedPref;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  @override
  Stream<GoalValue> watchGoal() {
    final String? uid = authSession.uid;
    if (uid == null || uid.isEmpty) {
      return Stream<GoalValue>.value(const GoalValue());
    }
    return _db.collection(FirestoreSchema.users).doc(uid).snapshots().map((
      DocumentSnapshot snap,
    ) {
      final Map<String, dynamic>? data = snap.data() as Map<String, dynamic>?;
      if (data == null) {
        return _readCachedGoal(uid);
      }
      final GoalValue value = GoalValue.fromMap(data);
      _cacheGoal(uid, value);
      return value;
    });
  }

  @override
  Future<GoalValue> readGoal() async {
    final String? uid = authSession.uid;
    if (uid == null || uid.isEmpty) {
      return const GoalValue();
    }
    final DocumentSnapshot snap = await _db
        .collection(FirestoreSchema.users)
        .doc(uid)
        .get();
    final Map<String, dynamic>? data = snap.data() as Map<String, dynamic>?;
    if (data == null) {
      return _readCachedGoal(uid);
    }
    final GoalValue value = GoalValue.fromMap(data);
    await _cacheGoal(uid, value);
    return value;
  }

  @override
  Future<void> writeGoal(GoalValue goal) async {
    final String? uid = authSession.uid;
    if (uid == null || uid.isEmpty || goal.isUnset) return;

    final GoalValue current = await readGoal();
    final GoalState currentState = goalStateOf(current);

    // Explicit manual goals are never overwritten by calculated estimates.
    if (currentState == GoalState.manual &&
        goal.source == GoalSource.calculated) {
      return;
    }

    await _writer(uid: uid, goal: goal);
    await _cacheGoal(uid, goal);
  }

  GoalValue _readCachedGoal(String uid) {
    final String? raw = _sharedPref.getString(goalCacheKey(uid));
    if (raw == null || raw.isEmpty) return const GoalValue();
    final List<String> parts = raw.split(':');
    final int? kcal = int.tryParse(parts.first);
    if (kcal == null || kcal <= 0) return const GoalValue();
    final GoalSource source = parts.length > 1 && parts[1] == 'calculated'
        ? GoalSource.calculated
        : GoalSource.manual;
    return GoalValue(kcal: kcal, source: source);
  }

  Future<void> _cacheGoal(String uid, GoalValue goal) async {
    if (goalStateOf(goal) == GoalState.unset) {
      await _sharedPref.removePreference(goalCacheKey(uid));
      return;
    }
    await _sharedPref.setString(
      goalCacheKey(uid),
      '${goal.kcal}:${goal.source!.name}',
    );
  }
}
