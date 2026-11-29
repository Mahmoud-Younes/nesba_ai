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
  Stream<List<MealRow>> watchTodayMeals() =>
      throw UnimplementedError('task 5');

  @override
  Future<String> saveMeal(MealRow meal) => throw UnimplementedError('task 5');

  @override
  Future<void> undoSave(String mealId) => throw UnimplementedError('task 5');

  @override
  Future<void> retryWrite(String mealId) => throw UnimplementedError('task 5');

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      throw UnimplementedError('task 5');

  @override
  Future<void> saveAlternatives(
      String mealId,
      List<RawAlternative> alternatives,
      ) =>
      throw UnimplementedError('task 5');
}