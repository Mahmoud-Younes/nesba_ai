import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/features/swaps/data/repos/swap_repo.dart';
import 'package:nesba_ai/features/swaps/logic/swap_cubit.dart';

import '../../../helpers/fakes/fake_repos.dart';

class _InMemorySwapRepo implements SwapRepo {
  _InMemorySwapRepo({this.alternatives = const <RawAlternative>[]});

  List<RawAlternative> alternatives;

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      Stream<List<RawAlternative>>.value(alternatives);
}

class _TrackingMealsRepo extends FakeMealsRepo {
  _TrackingMealsRepo({
    this.initialMeals = const <MealRow>[],
    this.failNextSave = false,
  });

  final List<MealRow> initialMeals;
  bool failNextSave;

  @override
  Stream<List<MealRow>> watchTodayMeals() =>
      Stream<List<MealRow>>.value(initialMeals);

  @override
  Future<String> saveMeal(MealRow meal) async {
    if (failNextSave) {
      failNextSave = false;
      throw Exception('save failed');
    }
    return super.saveMeal(meal);
  }
}

void main() {
  group('SwapCubit display-time filtering & ranking', () {
    test(
      'filters restricted categories and ranks by calorie deficit & protein',
      () async {
        final _InMemorySwapRepo swapRepo = _InMemorySwapRepo(
          alternatives: const <RawAlternative>[
            // Contains dairy -> filtered out when dairy is restricted
            RawAlternative(
              name: 'Cheese omelette',
              type: 'breakfast',
              kcal: 250,
              protein: 28,
              contains: <RestrictionCategory>[RestrictionCategory.dairy],
            ),
            // 350 kcal, 20g protein
            RawAlternative(
              name: 'Poached eggs',
              type: 'breakfast',
              kcal: 350,
              protein: 20,
              contains: <RestrictionCategory>[],
            ),
            // 350 kcal, 30g protein -> wins protein tie-breaker over Poached eggs
            RawAlternative(
              name: 'Egg white scramble',
              type: 'breakfast',
              kcal: 350,
              protein: 30,
              contains: <RestrictionCategory>[],
            ),
            // 300 kcal, 18g protein -> lowest kcal when deficit needed
            RawAlternative(
              name: 'Veggie tofu scramble',
              type: 'breakfast',
              kcal: 300,
              protein: 18,
              contains: <RestrictionCategory>[],
            ),
          ],
        );

        final FakeProfileRepo profileRepo = FakeProfileRepo()
          ..setProfile(
            const UserProfile(
              restrictions: <RestrictionCategory>[RestrictionCategory.dairy],
            ),
          );
        final FakeGoalRepo goalRepo = FakeGoalRepo();
        await goalRepo.writeGoal(
          const GoalValue(kcal: 1800, source: GoalSource.manual),
        );

        final _TrackingMealsRepo mealsRepo = _TrackingMealsRepo(
          initialMeals: <MealRow>[
            MealRow(
              id: 'm1',
              name: 'Lunch',
              type: 'lunch',
              kcal: 1500,
              loggedAt: DateTime(2026, 4, 1, 13),
              dayKey: '2026-04-01',
            ),
          ],
        );

        final SwapCubit cubit = SwapCubit(
          swapRepo,
          mealsRepo: mealsRepo,
          profileRepo: profileRepo,
          goalRepo: goalRepo,
          mealId: 'm1',
          mealDescription: 'Full-fat shakshuka',
          loggedMealKcal: 500,
        );

        await cubit.load();
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.isLoading, isFalse);
        expect(cubit.state.allFilteredOut, isFalse);
        expect(
          cubit.state.swaps.map((SwapPair p) => p['alt_name']).toList(),
          <String>[
            'Veggie tofu scramble',
            'Egg white scramble',
            'Poached eggs',
          ],
        );
        expect(cubit.state.swaps.first['hasFit'], isTrue);
        expect(cubit.state.swaps.last['hasFit'], isFalse);

        await cubit.close();
      },
    );

    test(
      'sets allFilteredOut when stored alternatives exist but all are restricted',
      () async {
        final _InMemorySwapRepo swapRepo = _InMemorySwapRepo(
          alternatives: const <RawAlternative>[
            RawAlternative(
              name: 'Shrimp pasta',
              type: 'lunch',
              kcal: 420,
              protein: 32,
              contains: <RestrictionCategory>[RestrictionCategory.shellfish],
            ),
          ],
        );
        final FakeProfileRepo profileRepo = FakeProfileRepo()
          ..setProfile(
            const UserProfile(
              restrictions: <RestrictionCategory>[
                RestrictionCategory.shellfish,
              ],
            ),
          );

        final SwapCubit cubit = SwapCubit(
          swapRepo,
          profileRepo: profileRepo,
          mealId: 'm1',
          loggedMealKcal: 600,
        );

        await cubit.load();
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.rawAlternatives.length, 1);
        expect(cubit.state.swaps, isEmpty);
        expect(cubit.state.allFilteredOut, isTrue);

        await cubit.close();
      },
    );

    test(
      'keeps allFilteredOut false when no meal or no stored alternatives exist',
      () async {
        final _InMemorySwapRepo swapRepo = _InMemorySwapRepo();
        final SwapCubit cubit = SwapCubit(swapRepo, mealId: 'm1');

        await cubit.load();
        await Future<void>.delayed(Duration.zero);

        expect(cubit.state.rawAlternatives, isEmpty);
        expect(cubit.state.swaps, isEmpty);
        expect(cubit.state.allFilteredOut, isFalse);

        await cubit.close();
      },
    );
  });

  group('SwapCubit meals-interface apply, bookmark & retry', () {
    test(
      'applySwap saves via MealsRepo and retryLastAction recovers failure',
      () async {
        final _InMemorySwapRepo swapRepo = _InMemorySwapRepo(
          alternatives: const <RawAlternative>[
            RawAlternative(
              name: 'Low-fat shakshuka',
              type: 'breakfast',
              kcal: 290,
              protein: 22,
              contains: <RestrictionCategory>[],
            ),
          ],
        );
        final _TrackingMealsRepo mealsRepo = _TrackingMealsRepo(
          failNextSave: true,
        );

        final SwapCubit cubit = SwapCubit(
          swapRepo,
          mealsRepo: mealsRepo,
          mealId: 'm1',
          loggedMealKcal: 480,
        );

        await cubit.load();
        await Future<void>.delayed(Duration.zero);
        expect(cubit.state.swaps.length, 1);

        // First apply fails -> sets errorKind = applyFailed
        await cubit.applySwap(0);
        expect(cubit.state.errorKind, SwapErrorKind.applyFailed);
        expect(mealsRepo.rows, isEmpty);

        // Retry re-runs applySwap -> saves meal through MealsRepo
        await cubit.retryLastAction();
        expect(cubit.state.errorKind, isNull);
        expect(mealsRepo.rows.length, 1);
        expect(mealsRepo.rows.single.name, 'Low-fat shakshuka');
        expect(mealsRepo.rows.single.kcal, 290);

        await cubit.close();
      },
    );

    test('toggleBookmark toggles pair ids in and out of set', () async {
      final SwapCubit cubit = SwapCubit(_InMemorySwapRepo());
      cubit.toggleBookmark('p1');
      expect(cubit.state.bookmarked, <String>{'p1'});
      cubit.toggleBookmark('p1');
      expect(cubit.state.bookmarked, isEmpty);
      await cubit.close();
    });
  });
}
