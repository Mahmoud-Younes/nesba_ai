import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/features/home/data/mock_today_data_source.dart';
import 'package:nesba_ai/features/review/data/repos/mock_review_repo.dart';
import 'package:nesba_ai/features/review/logic/review_cubit.dart';

/// Behaves like Firestore: a write notifies live listeners straight away
/// (from the local cache) while the write's own future only completes once
/// the server acknowledges it.
class _LiveRepo extends MockReviewRepo {
  final StreamController<List<MealRow>> _changes =
      StreamController<List<MealRow>>.broadcast();

  @override
  Stream<List<MealRow>> watchTodayMeals() => _changes.stream;

  @override
  Future<void> removeMeal(String mealId) async {
    await super.removeMeal(mealId);
    _changes.add(const <MealRow>[]);
  }

  @override
  Future<void> restoreMeal(String mealId) async {
    await super.restoreMeal(mealId);
    _changes.add(const <MealRow>[]);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
  }
}

void main() {
  setUp(() => MockTodayDataSource.instance.reset());

  test('undo after deleting every meal restores one row, not two', () async {
    final _LiveRepo repo = _LiveRepo();
    final ReviewCubit cubit = ReviewCubit(repo)..watchLive();
    await cubit.load();

    for (final String id
        in cubit.state.meals
            .map((Map<String, dynamic> m) => m['id'] as String)
            .toList()) {
      await cubit.removeMeal(id);
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(cubit.state.meals, isEmpty);

    await cubit.undoRemoveMeal();
    await Future<void>.delayed(const Duration(seconds: 2));

    final List<String> ids = cubit.state.meals
        .map((Map<String, dynamic> m) => m['id'] as String)
        .toList();
    expect(ids.length, 1);
    expect(ids.toSet().length, ids.length, reason: 'duplicate row ids: $ids');
    await cubit.close();
  });
}
