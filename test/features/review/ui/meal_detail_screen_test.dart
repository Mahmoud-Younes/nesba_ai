import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/features/review/ui/meal_detail_screen.dart';

import '../../../helpers/pump_app.dart';

void main() {
  final Map<String, dynamic> saved = <String, dynamic>{
    'id': 'm1',
    'name': 'Grilled chicken and rice',
    'type': 'dinner',
    'kcal': 640,
    'time': '20:15',
    'loggedAt': DateTime(2026, 12, 3, 20, 15),
    'protein': 42,
    'carbs': 70,
    'fat': 18,
    'verdict': 'balanced',
    'advice': 'Add a side of vegetables.',
    'verdictWhy': 'Protein is well covered.',
    'items': <Map<String, dynamic>>[
      <String, dynamic>{
        'name': 'Grilled chicken',
        'quantityMultiplier': 1.0,
        'grams': 150,
        'unit': 'gram',
        'kcal': 250,
        'isLowConfidence': false,
      },
      <String, dynamic>{
        'name': 'White rice',
        'quantityMultiplier': 1.0,
        'grams': null,
        'unit': 'cup',
        'kcal': 390,
        'isLowConfidence': true,
      },
    ],
  };

  testWidgets('shows the saved analysis with nothing editable', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(
      tester,
      MealDetailScreen(meal: saved),
      locale: const Locale('en'),
    );

    expect(find.text('Meal details'), findsOneWidget);
    expect(find.textContaining('Grilled chicken and rice'), findsOneWidget);
    expect(find.text('Grilled chicken'), findsOneWidget);
    expect(find.text('White rice'), findsOneWidget);
    expect(find.text('Add a side of vegetables.'), findsOneWidget);
    expect(find.text('Protein is well covered.'), findsOneWidget);
    expect(find.text('Balanced'), findsOneWidget);

    // History: no save / edit / add-item / details toggle / swap teaser.
    expect(find.text('Save meal'), findsNothing);
    expect(find.text('Edit description'), findsNothing);
    expect(find.text('Add an item'), findsNothing);
    expect(find.text('Details'), findsNothing);
    expect(find.textContaining('swap'), findsNothing);
  });

  testWidgets('an older meal without details shows no verdict or notes', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(
      tester,
      MealDetailScreen(
        meal: <String, dynamic>{
          'id': 'old',
          'name': 'Old meal',
          'type': 'breakfast',
          'kcal': 300,
          'time': '08:00',
          'protein': 0,
          'carbs': 0,
          'fat': 0,
        },
      ),
      locale: const Locale('en'),
    );

    expect(find.textContaining('Old meal'), findsOneWidget);
    expect(find.text('Balanced'), findsNothing);
    expect(find.text('The items we found'), findsNothing);
    expect(find.text('null'), findsNothing);
  });
}
