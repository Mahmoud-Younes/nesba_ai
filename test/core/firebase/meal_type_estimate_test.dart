import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';

void main() {
  DateTime at(int h, [int m = 0]) => DateTime(2026, 12, 3, h, m);

  test('time of day picks breakfast, lunch and dinner', () {
    expect(MealRow.typeFor(at(8), 500), 'breakfast');
    expect(MealRow.typeFor(at(13, 30), 600), 'lunch');
    expect(MealRow.typeFor(at(20), 700), 'dinner');
  });

  test('between meals and late at night counts as a snack', () {
    expect(MealRow.typeFor(at(17), 500), 'snack');
    expect(MealRow.typeFor(at(2), 500), 'snack');
  });

  test('a small meal is a snack whatever the hour', () {
    expect(MealRow.typeFor(at(8), 150), 'snack');
    expect(MealRow.typeFor(at(13), 200), 'snack');
  });

  test('window edges: 05:00 breakfast, 11:00 lunch, 18:00 dinner', () {
    expect(MealRow.typeFor(at(5), 400), 'breakfast');
    expect(MealRow.typeFor(at(10, 59), 400), 'breakfast');
    expect(MealRow.typeFor(at(11), 400), 'lunch');
    expect(MealRow.typeFor(at(18), 400), 'dinner');
    expect(MealRow.typeFor(at(23), 400), 'snack');
  });
}
