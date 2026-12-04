import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';
import 'package:nesba_ai/features/review/logic/review_cubit.dart';
import 'package:nesba_ai/features/review/ui/review_screen.dart';

import '../../../helpers/pump_app.dart';

class _FakeReviewRepo implements ReviewRepo {
  @override
  Stream<List<MealRow>> watchTodayMeals() =>
      Stream<List<MealRow>>.value(const []);

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async => const [];

  @override
  Future<Map<String, dynamic>> todaySummary() async => const {};

  @override
  Future<WeekSummary> weekSummary() async => const WeekSummary(
    days: <WeekDay>[],
    proteinGrams: 0,
    carbsGrams: 0,
    fatGrams: 0,
  );

  @override
  Future<void> removeMeal(String mealId) async {}

  @override
  Future<void> restoreMeal(String mealId) async {}
}

class _TestReviewCubit extends ReviewCubit {
  _TestReviewCubit(super.repo);

  void setTestState(ReviewState state) => emit(state);

  @override
  Future<void> load() async {}
}

void main() {
  late _TestReviewCubit cubit;

  setUp(() async {
    await sl.reset();
    cubit = _TestReviewCubit(_FakeReviewRepo());
    sl.registerSingleton<ReviewCubit>(cubit);
  });

  testWidgets('an unset goal never shows a negative remaining value', (
    WidgetTester tester,
  ) async {
    cubit.setTestState(
      const ReviewState(
        summary: <String, dynamic>{'consumed': 450, 'goal': 0},
        meals: <Map<String, dynamic>>[
          <String, dynamic>{'id': 'm1', 'name': 'Eggs', 'kcal': 450},
        ],
      ),
    );

    await pumpNesbaWidget(
      tester,
      const ReviewScreen(),
      locale: const Locale('en'),
    );

    expect(find.text('No goal'), findsWidgets);
    expect(find.textContaining('-450'), findsNothing);
    expect(find.byIcon(Icons.trending_down), findsNothing);
    expect(find.byIcon(Icons.trending_up), findsNothing);
  });
}
