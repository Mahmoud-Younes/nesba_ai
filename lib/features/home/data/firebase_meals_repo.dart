import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

class FirebaseMealsRepo implements MealsRepo {
  FirebaseMealsRepo(this._firestore, this._session);

  final FirebaseFirestore _firestore;
  final AuthSession _session;

  // Last meals removed from the server, kept so restore writes the same data.
  final Map<String, MealRow> _removed = <String, MealRow>{};

  String get _uid {
    final String? uid = _session.uid;
    if (uid == null || uid.isEmpty) {
      throw MealWriteException(AppError.invalidCredentials);
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _meals =>
      _firestore.collection(FirestoreSchema.mealsCollection(_uid));

  // ---- Reads ----

  @override
  Stream<List<MealRow>> watchTodayMeals() {
    final String dayKey = MealRow.dayKeyFor(DateTime.now());
    return _meals
        .where(FirestoreSchema.dayKeyField, isEqualTo: dayKey)
        .snapshots()
        .map(_sortedRows);
  }

  @override
  Stream<List<MealRow>> watchMealsForDays(List<String> dayKeys) {
    if (dayKeys.isEmpty) {
      return Stream<List<MealRow>>.value(const <MealRow>[]);
    }
    return _meals
        .where(FirestoreSchema.dayKeyField, whereIn: dayKeys)
        .snapshots()
        .map(_sortedRows);
  }

  List<MealRow> _sortedRows(QuerySnapshot<Map<String, dynamic>> snap) {
    final List<MealRow> rows = snap.docs.map(MealRow.fromDoc).toList()
      ..sort((MealRow a, MealRow b) => a.loggedAt.compareTo(b.loggedAt));
    return rows;
  }

  // ---- Delete and restore (task 1) ----

  @override
  Future<void> removeMeal(String mealId) async {
    final DocumentReference<Map<String, dynamic>> ref = _meals.doc(mealId);
    try {
      // Read from the server, not the cache: restore must use real data.
      final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get(
        const GetOptions(source: Source.server),
      );
      if (!snap.exists) {
        throw const MealWriteException(AppError.unknown);
      }
      final MealRow row = MealRow.fromDoc(snap);
      await ref.delete();
      _removed[mealId] = row;
    } on FirebaseException catch (e) {
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  @override
  Future<void> restoreMeal(String mealId) async {
    final MealRow? row = _removed[mealId];
    if (row == null) {
      throw const MealWriteException(AppError.unknown);
    }
    try {
      await _meals.doc(mealId).set(row.toMap());
      _removed.remove(mealId);
    } on FirebaseException catch (e) {
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  // ---- Alternatives (task 5, part owned by this repo) ----

  @override
  Future<void> saveAlternatives(
    String mealId,
    List<RawAlternative> alternatives,
  ) async {
    try {
      await _meals.doc(mealId).update(<String, dynamic>{
        FirestoreSchema.alternativesField: alternatives
            .map((RawAlternative a) => a.toMap())
            .toList(),
      });
    } on FirebaseException catch (e) {
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) => _meals
      .doc(mealId)
      .snapshots()
      .map((DocumentSnapshot<Map<String, dynamic>> snap) {
        if (!snap.exists) return const <RawAlternative>[];
        return MealRow.fromDoc(snap).alternatives;
      });

  // ---- Save and undo (task 5, log feature owns the id) ----

  @override
  Future<String> saveMeal(MealRow meal) async {
    try {
      // The id comes from the log feature, so a repeated tap writes the same
      // document instead of creating a second meal.
      await _meals.doc(meal.id).set(meal.toMap());
      // The write reached the server: the meal is no longer pending.
      await _meals.doc(meal.id).update(<String, dynamic>{
        FirestoreSchema.syncField: FirestoreSchema.syncOk,
      });
      return meal.id;
    } on FirebaseException catch (e) {
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  @override
  Future<void> undoSave(String mealId) async {
    try {
      await _meals.doc(mealId).delete();
    } on FirebaseException catch (e) {
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  // ---- Sync retry (task 4) ----

  @override
  Future<void> retryWrite(String mealId) async {
    final DocumentReference<Map<String, dynamic>> ref = _meals.doc(mealId);
    final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get(
      const GetOptions(source: Source.server),
    );
    if (!snap.exists) throw const MealWriteException(AppError.unknown);
    try {
      await ref.update(<String, dynamic>{
        FirestoreSchema.syncField: FirestoreSchema.syncPending,
      });
      await ref.update(<String, dynamic>{
        FirestoreSchema.syncField: FirestoreSchema.syncOk,
      });
    } on FirebaseException catch (e) {
      await ref
          .update(<String, dynamic>{
            FirestoreSchema.syncField: FirestoreSchema.syncFailed,
          })
          .catchError((_) {});
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }
}
