import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';
import 'package:nesba_ai/features/log/ui/widgets/result_card.dart';

import '../../../helpers/pump_app.dart';

const AnalysisResult _result = AnalysisResult(
  descriptionEcho: 'Meal',
  kcal: 420,
  verdict: VerdictLevel.balanced,
  proteinGrams: 20,
  carbsGrams: 40,
  fatGrams: 10,
  items: <MealItem>[],
  advice: 'Advice',
  verdictWhy: 'Reason',
);

Widget _card({String preferenceText = ''}) => ResultCard(
  result: _result,
  preferenceText: preferenceText,
  onToggleExpand: () {},
  onSaveMeal: () {},
  onEditDescription: () {},
  onItemTap: (int index, MealItem item) {},
  onAddItem: () {},
  onTeaserTap: () {},
);

void main() {
  testWidgets('shows a nonempty preference with the unchecked label', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(
      tester,
      _card(preferenceText: 'Prefer mild flavors'),
      locale: const Locale('en'),
    );

    expect(find.text('I prefer not to have it'), findsOneWidget);
    expect(find.text('Prefer mild flavors'), findsOneWidget);
    expect(find.text('Not checked'), findsOneWidget);
  });

  testWidgets('hides the preference note when the profile text is empty', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(tester, _card(), locale: const Locale('en'));

    expect(find.text('I prefer not to have it'), findsNothing);
    expect(find.text('Not checked'), findsNothing);
  });
}
