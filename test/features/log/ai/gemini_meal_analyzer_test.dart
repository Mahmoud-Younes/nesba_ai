import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/features/log/data/ai/gemini_meal_analyzer.dart';
import 'package:nesba_ai/features/log/data/models/ai_analysis_dto.dart';

class _FakeGenerator implements GeminiContentGenerator {
  _FakeGenerator(this.response);

  final String? response;
  int calls = 0;
  String? prompt;

  @override
  Future<String?> generate(String value) async {
    calls++;
    prompt = value;
    return response;
  }
}

const String _validResponse = '''
{"kcal":600,"verdict":"balanced","proteinGrams":30,"carbsGrams":50,"fatGrams":20,"items":[],"advice":"advice","verdictWhy":"reason","alternatives":[{"name":"One","type":"lunch","kcal":400,"protein":25,"contains":[]},{"name":"Two","type":"dinner","kcal":500,"protein":30,"contains":["dairy","soy"]},{"name":"Three","type":"snack","kcal":200,"protein":10,"contains":["gluten"]}]}
''';

void main() {
  test('sends the local time and reads the mealType from the model', () async {
    final _FakeGenerator generator = _FakeGenerator(
      _validResponse.replaceFirst(
        '{"kcal":600,',
        '{"mealType":"dinner","kcal":600,',
      ),
    );
    final analyzer = GeminiMealAnalyzer(
      generator: generator,
      languageCode: () => 'en',
      now: () => DateTime(2026, 12, 3, 21, 5),
    );

    final result = await analyzer.analyze('grilled chicken and rice');

    expect(generator.prompt, contains('21:05'));
    expect(generator.prompt, contains('mealType'));
    expect(result.mealType, 'dinner');
  });

  test('a missing or unknown mealType is null, not a failure', () async {
    final missing = await GeminiMealAnalyzer(
      generator: _FakeGenerator(_validResponse),
      languageCode: () => 'en',
    ).analyze('meal');
    final unknown = await GeminiMealAnalyzer(
      generator: _FakeGenerator(
        _validResponse.replaceFirst(
          '{"kcal":600,',
          '{"mealType":"brunch","kcal":600,',
        ),
      ),
      languageCode: () => 'en',
    ).analyze('meal');

    expect(missing.mealType, isNull);
    expect(unknown.mealType, isNull);
  });

  test(
    'makes one request in the app language and preserves raw alternatives',
    () async {
      final _FakeGenerator generator = _FakeGenerator(_validResponse);
      final analyzer = GeminiMealAnalyzer(
        generator: generator,
        languageCode: () => 'ar',
      );

      final result = await analyzer.analyze(
        'meal description',
        restrictions: <RestrictionCategory>[
          RestrictionCategory.dairy,
          RestrictionCategory.gluten,
        ],
        preferenceText: 'prefer mild flavors',
      );

      expect(generator.calls, 1);
      expect(generator.prompt, contains('Arabic'));
      expect(generator.prompt, contains('dairy, gluten'));
      expect(generator.prompt, contains('prefer mild flavors'));
      expect(result.descriptionEcho, 'meal description');
      expect(result.alternatives.map((item) => item.name), <String>[
        'One',
        'Two',
        'Three',
      ]);
      expect(result.alternatives.first.type, 'lunch');
      expect(result.alternatives.first.kcal, 400);
      expect(result.alternatives.first.protein, 25);
      expect(result.alternatives.first.contains, isEmpty);
      expect(result.alternatives[2].kcal, 200);
      expect(result.alternatives[2].protein, 10);
      expect(result.alternatives[2].contains, <RestrictionCategory>[
        RestrictionCategory.gluten,
      ]);
      expect(result.alternatives[1].contains, <RestrictionCategory>[
        RestrictionCategory.dairy,
        RestrictionCategory.soy,
      ]);
      expect(
        result.copyWith(advice: 'edited').alternatives,
        result.alternatives,
      );
      final replacement = result.alternatives.reversed.toList();
      expect(
        result.copyWith(alternatives: replacement).alternatives,
        replacement,
      );
    },
  );

  test('rejects a response without exactly three alternatives', () {
    const String twoAlternatives =
        '{"kcal":1,"verdict":"balanced","proteinGrams":1,"carbsGrams":1,"fatGrams":1,"items":[],"advice":"","verdictWhy":"","alternatives":[]}';
    expect(
      () => AiAnalysisDto.parse(twoAlternatives, description: 'meal'),
      throwsFormatException,
    );
  });

  test('requires contains and rejects unknown categories', () {
    const String missingContains =
        '{"kcal":1,"verdict":"balanced","proteinGrams":1,"carbsGrams":1,"fatGrams":1,"items":[],"advice":"","verdictWhy":"","alternatives":[{"name":"1","type":"lunch","kcal":1,"protein":1},{"name":"2","type":"lunch","kcal":1,"protein":1,"contains":[]},{"name":"3","type":"lunch","kcal":1,"protein":1,"contains":[]}]}';
    expect(
      () => AiAnalysisDto.parse(missingContains, description: 'meal'),
      throwsFormatException,
    );
    final String unknownCategory = _validResponse.replaceFirst(
      '"dairy","soy"',
      '"unknown-category"',
    );
    expect(
      () => AiAnalysisDto.parse(unknownCategory, description: 'meal'),
      throwsFormatException,
    );
  });

  test('empty response is malformed and still performs one request', () async {
    final _FakeGenerator generator = _FakeGenerator(null);
    final analyzer = GeminiMealAnalyzer(
      generator: generator,
      languageCode: () => 'en',
    );

    await expectLater(analyzer.analyze('meal'), throwsFormatException);
    expect(generator.calls, 1);
  });

  test('malformed JSON is rejected', () {
    expect(
      () => AiAnalysisDto.parse('{not-json', description: 'meal'),
      throwsFormatException,
    );
  });

  test('extreme exponent cannot produce a non-finite analysis number', () {
    Object? decodedNumber;
    try {
      decodedNumber = jsonDecode('1e999');
    } on FormatException {
      // This Dart decoder rejects the exponent before the DTO sees it.
      return;
    }
    expect(decodedNumber, isA<num>());
    expect((decodedNumber! as num).toDouble().isInfinite, isTrue);
    final String response = _validResponse.replaceFirst(
      '"proteinGrams":30',
      '"proteinGrams":1e999',
    );
    expect(
      () => AiAnalysisDto.parse(response, description: 'meal'),
      throwsFormatException,
    );
  });
}
