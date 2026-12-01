import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

class FirebaseMealsRepo implements MealsRepo {
  FirebaseMealsRepo(this._firestore, this._uid);

  final FirebaseFirestore _firestore;
  final String _uid;

  // آخر الوجبات المحذوفة من الخادم، عشان التراجع يرجّع نفس البيانات.
  final Map<String, MealRow> _removed = <String, MealRow>{};

  CollectionReference<Map<String, dynamic>> get _meals =>
      _firestore.collection(FirestoreSchema.mealsCollection(_uid));

  @override
  Future<void> removeMeal(String mealId) async {
    final DocumentReference<Map<String, dynamic>> ref = _meals.doc(mealId);
    try {
      // قراءة من الخادم مش من الكاش: التراجع لازم يعتمد على نسخة حقيقية.
      final DocumentSnapshot<Map<String, dynamic>> snap =
      await ref.get(const GetOptions(source: Source.server));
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
      // نحتفظ بالنسخة عشان المحاولة الجاية.
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  // ---- المهمة 5: تُنفَّذ لاحقًا ----

  @override
  @override
  Stream<List<MealRow>> watchTodayMeals() {
    final String dayKey = MealRow.dayKeyFor(DateTime.now());
    return _meals
        .where(FirestoreSchema.dayKeyField, isEqualTo: dayKey)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) {
      final List<MealRow> rows = snap.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
          MealRow.fromDoc(doc))
          .toList()
        ..sort((MealRow a, MealRow b) => a.loggedAt.compareTo(b.loggedAt));
      return rows;
    });
  }
  @override
  Future<String> saveMeal(MealRow meal) => throw UnimplementedError('task 5');

  @override
  Future<void> undoSave(String mealId) => throw UnimplementedError('task 5');

  @override
  Future<void> retryWrite(String mealId) => throw UnimplementedError('task 5');

  @override
  Future<void> saveAlternatives(
      String mealId,
      List<RawAlternative> alternatives,
      ) async {
    try {
      await _meals.doc(mealId).update(<String, dynamic>{
        FirestoreSchema.alternativesField:
        alternatives.map((RawAlternative a) => a.toMap()).toList(),
      });
    } on FirebaseException catch (e) {
      throw MealWriteException(appErrorFromFirestoreCode(e.code));
    }
  }

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      _meals.doc(mealId).snapshots().map(
            (DocumentSnapshot<Map<String, dynamic>> snap) {
          if (!snap.exists) return const <RawAlternative>[];
          return MealRow.fromDoc(snap).alternatives;
        },
      );
}