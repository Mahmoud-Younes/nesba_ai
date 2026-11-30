import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/features/onboarding/logic/arabic_numerals.dart';

void main() {
  group('normalizeNumerals', () {
    test('converts Arabic-Indic digits', () {
      expect(normalizeNumerals('٧٠'), '70');
      expect(normalizeNumerals('١٦٥'), '165');
      expect(normalizeNumerals('٠١٢٣٤٥٦٧٨٩'), '0123456789');
    });

    test('converts Eastern Arabic-Indic digits', () {
      // Which block a keyboard emits is a layout detail, not a choice
      // the user makes, so both have to parse.
      expect(normalizeNumerals('۷۰'), '70');
      expect(normalizeNumerals('۰۱۲۳۴۵۶۷۸۹'), '0123456789');
    });

    test('leaves Latin digits alone', () {
      expect(normalizeNumerals('70.5'), '70.5');
    });

    test('maps the Arabic decimal separator onto a point', () {
      expect(normalizeNumerals('٧٠٫٥'), '70.5');
    });

    test('keeps surrounding characters', () {
      expect(normalizeNumerals('كجم ٧٠'), 'كجم 70');
    });
  });

  group('parsing', () {
    test('a weight typed in Arabic parses as a number', () {
      expect(parseDecimal('٧٠'), 70);
      expect(parseDecimal('٧٠٫٥'), 70.5);
    });

    test('an age typed in Arabic parses as a whole number', () {
      expect(parseWhole('٣٠'), 30);
    });

    test('mixed scripts still parse', () {
      expect(parseDecimal('٧0'), 70);
    });

    test('nonsense returns null rather than throwing', () {
      expect(parseDecimal('abc'), isNull);
      expect(parseWhole(''), isNull);
    });

    test('surrounding whitespace is tolerated', () {
      expect(parseDecimal('  ٧٠  '), 70);
    });
  });
}
