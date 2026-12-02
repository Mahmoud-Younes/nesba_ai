import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/swap_constraints_contract.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/features/swaps/logic/swap_constraints.dart';

const RawAlternative _dairy = RawAlternative(
  name: 'Dairy meal',
  type: 'lunch',
  kcal: 400,
  protein: 20,
  contains: <RestrictionCategory>[RestrictionCategory.dairy],
);

const RawAlternative _plain = RawAlternative(
  name: 'Plain meal',
  type: 'lunch',
  kcal: 300,
  protein: 15,
  contains: <RestrictionCategory>[],
);

const RawAlternative _unknown = RawAlternative(
  name: 'Unknown meal',
  type: 'lunch',
  kcal: 250,
  protein: 12,
  contains: <RestrictionCategory>[RestrictionCategory.unknown],
);

List<RawAlternative> _apply(
  List<RawAlternative> candidates, {
  required BodyGoal? bodyGoal,
  Set<RestrictionCategory> selectedCategories = const <RestrictionCategory>{},
  int loggedMealKcal = 500,
  GoalValue goal = const GoalValue(kcal: 2000, source: GoalSource.manual),
  int remainingCalories = 1000,
}) => swapConstraints(
  candidates: candidates,
  selectedCategories: selectedCategories,
  bodyGoal: bodyGoal,
  goal: goal,
  loggedMealKcal: loggedMealKcal,
  remainingCalories: remainingCalories,
);

void main() {
  group('swapConstraints filtering', () {
    test(
      'excludes a selected restriction and keeps unrestricted candidates',
      () {
        final List<RawAlternative> result = _apply(
          <RawAlternative>[_dairy, _plain],
          bodyGoal: null,
          selectedCategories: <RestrictionCategory>{RestrictionCategory.dairy},
        );

        expect(result, <RawAlternative>[_plain]);
      },
    );

    test('excludes a partial intersection across multiple restrictions', () {
      const RawAlternative multiRestriction = RawAlternative(
        name: 'Multi restriction meal',
        type: 'lunch',
        kcal: 450,
        protein: 25,
        contains: <RestrictionCategory>[
          RestrictionCategory.eggs,
          RestrictionCategory.sesame,
          RestrictionCategory.soy,
        ],
      );
      const RawAlternative unrelatedRestriction = RawAlternative(
        name: 'Unrelated restriction meal',
        type: 'dinner',
        kcal: 500,
        protein: 20,
        contains: <RestrictionCategory>[RestrictionCategory.fish],
      );

      expect(
        _apply(
          <RawAlternative>[multiRestriction, unrelatedRestriction],
          bodyGoal: null,
          selectedCategories: <RestrictionCategory>{RestrictionCategory.sesame},
        ),
        <RawAlternative>[unrelatedRestriction],
      );
    });

    test('excludes candidates containing an unknown category', () {
      final List<RawAlternative> result = _apply(<RawAlternative>[
        _unknown,
        _plain,
      ], bodyGoal: null);

      expect(result, <RawAlternative>[_plain]);
    });

    test('returns an empty list for empty candidates', () {
      expect(_apply(<RawAlternative>[], bodyGoal: null), isEmpty);
    });

    test('returns an empty list when every candidate is excluded', () {
      expect(
        _apply(
          <RawAlternative>[_dairy, _unknown],
          bodyGoal: null,
          selectedCategories: <RestrictionCategory>{RestrictionCategory.dairy},
        ),
        isEmpty,
      );
    });
  });

  group('swapConstraints ranking', () {
    test('null body goal ranks the lighter alternative first', () {
      const RawAlternative expensive = RawAlternative(
        name: 'Expensive',
        type: 'dinner',
        kcal: 900,
        protein: 10,
        contains: <RestrictionCategory>[],
      );
      final List<RawAlternative> candidates = <RawAlternative>[
        expensive,
        _unknown,
        _plain,
      ];

      expect(
        _apply(
          candidates,
          bodyGoal: null,
          goal: const GoalValue(),
          remainingCalories: -400,
        ),
        // _plain is 300 kcal against 900, so it leads despite the model
        // having emitted it last.
        <RawAlternative>[_plain, expensive],
      );
    });

    test('null body goal breaks a calorie tie on protein', () {
      const RawAlternative leaner = RawAlternative(
        name: 'Leaner',
        type: 'lunch',
        kcal: 300,
        protein: 30,
        contains: <RestrictionCategory>[],
      );

      expect(
        _apply(<RawAlternative>[_plain, leaner], bodyGoal: null),
        // Same 300 kcal, so the more filling one is the better offer.
        <RawAlternative>[leaner, _plain],
      );
    });

    test('fat loss ranks lower calories first and preserves ties', () {
      const RawAlternative firstTie = RawAlternative(
        name: 'First tie',
        type: 'lunch',
        kcal: 300,
        protein: 20,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative secondTie = RawAlternative(
        name: 'Second tie',
        type: 'dinner',
        kcal: 300,
        protein: 30,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative fewerCalories = RawAlternative(
        name: 'Fewer calories',
        type: 'snack',
        kcal: 200,
        protein: 5,
        contains: <RestrictionCategory>[],
      );

      expect(
        _apply(<RawAlternative>[
          firstTie,
          secondTie,
          fewerCalories,
        ], bodyGoal: BodyGoal.fatLoss),
        <RawAlternative>[fewerCalories, firstTie, secondTie],
      );
    });

    test('muscle gain ranks higher protein first and preserves ties', () {
      const RawAlternative firstTie = RawAlternative(
        name: 'First tie',
        type: 'lunch',
        kcal: 600,
        protein: 30,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative secondTie = RawAlternative(
        name: 'Second tie',
        type: 'dinner',
        kcal: 200,
        protein: 30,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative moreProtein = RawAlternative(
        name: 'More protein',
        type: 'snack',
        kcal: 800,
        protein: 40,
        contains: <RestrictionCategory>[],
      );

      expect(
        _apply(<RawAlternative>[
          firstTie,
          secondTie,
          moreProtein,
        ], bodyGoal: BodyGoal.muscleGain),
        <RawAlternative>[moreProtein, firstTie, secondTie],
      );
    });

    test('maintenance ranks nearest calories first and preserves ties', () {
      const RawAlternative firstTie = RawAlternative(
        name: 'First tie',
        type: 'lunch',
        kcal: 400,
        protein: 20,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative secondTie = RawAlternative(
        name: 'Second tie',
        type: 'dinner',
        kcal: 600,
        protein: 40,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative nearest = RawAlternative(
        name: 'Nearest',
        type: 'snack',
        kcal: 500,
        protein: 5,
        contains: <RestrictionCategory>[],
      );

      expect(
        _apply(
          <RawAlternative>[firstTie, secondTie, nearest],
          bodyGoal: BodyGoal.maintenance,
          loggedMealKcal: 500,
        ),
        <RawAlternative>[nearest, firstTie, secondTie],
      );
    });

    test('maintenance ranks int extremes without distance overflow', () {
      const int maxInt = 0x7fffffffffffffff;
      const int minInt = -0x7fffffffffffffff - 1;
      const RawAlternative distanceOverflowsSubtraction = RawAlternative(
        name: 'Extreme far candidate',
        type: 'lunch',
        kcal: minInt,
        protein: 10,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative subtractionSafeNearCandidate = RawAlternative(
        name: 'Near candidate',
        type: 'dinner',
        kcal: maxInt - 1,
        protein: 10,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative absOverflowsCandidate = RawAlternative(
        name: 'Minimum int candidate',
        type: 'lunch',
        kcal: minInt,
        protein: 10,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative absSafeNearCandidate = RawAlternative(
        name: 'One calorie away',
        type: 'dinner',
        kcal: 1,
        protein: 10,
        contains: <RestrictionCategory>[],
      );

      expect(
        _apply(
          <RawAlternative>[
            distanceOverflowsSubtraction,
            subtractionSafeNearCandidate,
          ],
          bodyGoal: BodyGoal.maintenance,
          loggedMealKcal: maxInt,
        ),
        <RawAlternative>[
          subtractionSafeNearCandidate,
          distanceOverflowsSubtraction,
        ],
      );
      expect(
        _apply(
          <RawAlternative>[absOverflowsCandidate, absSafeNearCandidate],
          bodyGoal: BodyGoal.maintenance,
          loggedMealKcal: 0,
        ),
        <RawAlternative>[absSafeNearCandidate, absOverflowsCandidate],
      );
    });

    test('goal calories and remaining calories do not choose the ranking', () {
      const RawAlternative lowerCalories = RawAlternative(
        name: 'Lower calories',
        type: 'lunch',
        kcal: 300,
        protein: 10,
        contains: <RestrictionCategory>[],
      );
      const RawAlternative closerToMeal = RawAlternative(
        name: 'Closer to meal',
        type: 'dinner',
        kcal: 490,
        protein: 5,
        contains: <RestrictionCategory>[],
      );

      expect(
        _apply(
          <RawAlternative>[lowerCalories, closerToMeal],
          bodyGoal: BodyGoal.maintenance,
          loggedMealKcal: 500,
          goal: const GoalValue(kcal: 500, source: GoalSource.calculated),
          remainingCalories: -1000,
        ),
        <RawAlternative>[closerToMeal, lowerCalories],
      );
    });
  });

  test('does not mutate the candidates list or its alternative objects', () {
    final List<RawAlternative> candidates = <RawAlternative>[_dairy, _plain];
    final List<RawAlternative> originalOrder = List<RawAlternative>.of(
      candidates,
    );

    final List<RawAlternative> result = _apply(
      candidates,
      bodyGoal: BodyGoal.fatLoss,
      selectedCategories: <RestrictionCategory>{RestrictionCategory.dairy},
    );

    expect(candidates, originalOrder);
    expect(identical(candidates[0], _dairy), isTrue);
    expect(identical(candidates[1], _plain), isTrue);
    expect(identical(result.single, _plain), isTrue);
  });

  test('does not change contains values inside the candidates', () {
    final List<RestrictionCategory> contains = <RestrictionCategory>[
      RestrictionCategory.gluten,
      RestrictionCategory.peanuts,
    ];
    final RawAlternative candidate = RawAlternative(
      name: 'Mutable contains list',
      type: 'lunch',
      kcal: 400,
      protein: 20,
      contains: contains,
    );
    final List<RestrictionCategory> originalContains =
        List<RestrictionCategory>.of(contains);

    _apply(<RawAlternative>[candidate], bodyGoal: BodyGoal.fatLoss);

    expect(contains, originalContains);
    expect(identical(candidate.contains, contains), isTrue);
  });

  test('swapConstraints is assignable to the shared typedef', () {
    final SwapConstraints constraints = swapConstraints;

    expect(
      constraints(
        candidates: const <RawAlternative>[_plain],
        selectedCategories: const <RestrictionCategory>{},
        bodyGoal: null,
        goal: const GoalValue(),
        loggedMealKcal: 500,
        remainingCalories: 0,
      ),
      <RawAlternative>[_plain],
    );
  });
}
