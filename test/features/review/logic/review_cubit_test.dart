import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/features/home/data/mock_today_data_source.dart';
import 'package:nesba_ai/features/review/data/repos/mock_review_repo.dart';
import 'package:nesba_ai/features/review/logic/review_cubit.dart';

void main() {
  setUp(() => MockTodayDataSource.instance.reset());

  test('load shows the skeleton then swaps in meals, summary and macros',
          () async {
        final MockReviewRepo repo = MockReviewRepo();
        final ReviewCubit cubit = ReviewCubit(repo);
        final Future<void> future = cubit.load();
        expect(cubit.state.isLoading, true);
        expect(cubit.state.meals, isEmpty);
        await future;
        expect(cubit.state.isLoading, false);
        expect(cubit.state.meals.length, 4);
        expect(cubit.state.meals[0]['id'], 'mock_meal_101');
        expect(cubit.state.summary?['consumed'], 1240);
        expect(cubit.state.summary?['goal'], 0);
        expect(cubit.state.macros, (protein: 78, carbs: 120, fat: 64));
        expect(cubit.state.week?.days.length, 7);
        expect(cubit.state.week?.days.last.kcal, 1240);
        expect(cubit.state.week?.days.first.hasData, false);
        await cubit.close();
      });

  test('second load skips the skeleton and swaps in place', () async {
    final ReviewCubit cubit = ReviewCubit(MockReviewRepo());
    await cubit.load();
    final Future<void> second = cubit.load();
    expect(cubit.state.isLoading, false);
    await second;
    expect(cubit.state.meals.length, 4);
    await cubit.close();
  });

  test('toggleMode switches day/week without dropping the week data',
          () async {
        final ReviewCubit cubit = ReviewCubit(MockReviewRepo());
        await cubit.load();
        expect(cubit.state.mode, ReviewMode.day);
        cubit.toggleMode(ReviewMode.week);
        expect(cubit.state.mode, ReviewMode.week);
        expect(cubit.state.week?.days.length, 7);
        cubit.toggleMode(ReviewMode.day);
        expect(cubit.state.mode, ReviewMode.day);
        await cubit.close();
      });

  test('removeMeal deletes by id and undo restores the same slot', () async {
    final ReviewCubit cubit = ReviewCubit(MockReviewRepo());
    await cubit.load();

    await cubit.removeMeal('unknown_id'); // no-op
    expect(cubit.state.meals.length, 4);

    final Map<String, dynamic> target = cubit.state.meals[1];
    await cubit.removeMeal('mock_meal_102');
    expect(cubit.state.meals.length, 3);
    expect(cubit.state.summary?['consumed'], 1240 - 90);

    await cubit.undoRemoveMeal();
    expect(cubit.state.meals.length, 4);
    expect(cubit.state.meals[1]['id'], 'mock_meal_102');
    expect(cubit.state.meals[1], same(target));
    expect(cubit.state.writeError, isNull);
    await cubit.close();
  });

  test('undo without a prior removal is a no-op', () async {
    final ReviewCubit cubit = ReviewCubit(MockReviewRepo());
    await cubit.load();
    await cubit.undoRemoveMeal();
    expect(cubit.state.meals.length, 4);
    await cubit.close();
  });

  test('a rejected delete puts the row back and reports the error', () async {
    final MockReviewRepo repo = MockReviewRepo();
    final ReviewCubit cubit = ReviewCubit(repo);
    await cubit.load();

    repo.failWrites = true;
    await cubit.removeMeal('mock_meal_102');
    expect(cubit.state.meals.length, 4);
    expect(cubit.state.writeError, AppError.network);
    await cubit.close();
  });

  test('a rejected undo keeps the removal so the user can retry', () async {
    final MockReviewRepo repo = MockReviewRepo();
    final ReviewCubit cubit = ReviewCubit(repo);
    await cubit.load();

    await cubit.removeMeal('mock_meal_102');
    repo.failWrites = true;
    await cubit.undoRemoveMeal();
    expect(cubit.state.meals.length, 3);
    expect(cubit.state.writeError, AppError.network);

    repo.failWrites = false;
    await cubit.undoRemoveMeal();
    expect(cubit.state.meals.length, 4);
    expect(cubit.state.writeError, isNull);
    await cubit.close();
  });
}