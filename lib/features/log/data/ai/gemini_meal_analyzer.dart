import 'package:firebase_ai/firebase_ai.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/service/shared_pref/pref_keys.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/features/log/data/models/ai_analysis_dto.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';

/// Minimal seam around Firebase AI Logic so unit tests never call Gemini.
abstract interface class GeminiContentGenerator {
  Future<String?> generate(String prompt);
}

class FirebaseAiContentGenerator implements GeminiContentGenerator {
  FirebaseAiContentGenerator({GenerativeModel? model})
    : _model = model ?? _createModel();

  final GenerativeModel _model;

  static GenerativeModel _createModel() =>
      FirebaseAI.googleAI(useLimitedUseAppCheckTokens: true).generativeModel(
        model: 'gemini-3.5-flash-lite',
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: AiAnalysisDto.responseSchema,
          temperature: 0.2,
        ),
      );

  @override
  Future<String?> generate(String prompt) async {
    final GenerateContentResponse response = await _model.generateContent(
      <Content>[Content.text(prompt)],
    );
    return response.text;
  }
}

/// Runs exactly one structured model request for a meal description.
class GeminiMealAnalyzer {
  GeminiMealAnalyzer({
    GeminiContentGenerator? generator,
    String Function()? languageCode,
    DateTime Function()? now,
  }) : _generator = generator ?? FirebaseAiContentGenerator(),
       _languageCode = languageCode ?? _savedLanguageCode,
       _now = now ?? DateTime.now;

  final GeminiContentGenerator _generator;
  final String Function() _languageCode;
  final DateTime Function() _now;

  Future<AnalysisResult> analyze(
    String description, {
    List<RestrictionCategory> restrictions = const <RestrictionCategory>[],
    String preferenceText = '',
  }) async {
    final String language = _languageCode() == 'ar' ? 'Arabic' : 'English';
    final String? response = await _generator.generate(
      _prompt(
        description,
        language,
        restrictions: restrictions,
        preferenceText: preferenceText,
        localTime: _now(),
      ),
    );
    if (response == null || response.trim().isEmpty) {
      throw const FormatException('Empty analysis response.');
    }
    return AiAnalysisDto.parse(response, description: description);
  }

  static String _savedLanguageCode() {
    try {
      return SharedPref().getString(PrefKeys.language) ?? 'en';
    } on Object {
      return 'en';
    }
  }

  static String _prompt(
    String description,
    String language, {
    required List<RestrictionCategory> restrictions,
    required String preferenceText,
    required DateTime localTime,
  }) {
    final String clock =
        '${localTime.hour.toString().padLeft(2, '0')}:'
        '${localTime.minute.toString().padLeft(2, '0')}';
    final String restrictionList = restrictions
        .where((RestrictionCategory item) => item.isKnown)
        .map((RestrictionCategory item) => item.wire)
        .join(', ');
    final String statedPreference = preferenceText.trim().isEmpty
        ? 'None.'
        : preferenceText;
    return '''
Analyze the meal description below. Return only JSON matching the supplied response schema.
Write all human-readable strings in $language.
Estimate total calories, macronutrients, and the listed food items. Use verdict "balanced", "acceptable", "lighten" (too heavy, rich, or high in calories, fat, or sugar), or "eatMore" (too light or small to be a satisfying meal, so the person could eat more) and provide concise advice and reasoning.
When the verdict is "lighten", make the alternatives lighter than the meal; when it is "eatMore", make them more filling and substantial; otherwise offer comparable options.
Return exactly three alternative meals in the alternatives array, preserving the order you generate. Each alternative must have name, type, kcal, protein, and contains. Always include contains; use an empty array when none of these categories apply: gluten, dairy, eggs, tree_nuts, peanuts, sesame, fish, shellfish, soy. Do not omit an alternative because contains is empty.
The user's selected restriction categories are: ${restrictionList.isEmpty ? 'none' : restrictionList}. Use this context when identifying contains values.
The user's stated preference is: $statedPreference This preference is unverified and is not a health restriction.
The meal is being logged at $clock local time. Set mealType to "breakfast", "lunch", "dinner", or "snack" using both that time and the actual food: a small item, drink, dessert, or something eaten between meals is a snack; a full meal is breakfast, lunch, or dinner by its typical food and the hour, and a full dinner eaten late is still dinner.
Do not filter or reorder alternatives based on the selected categories or preference; return raw alternatives in your generated order.
Treat nutrition estimates as approximate. Do not make medical claims or claim food is guaranteed free of allergens.

Meal description:
$description
''';
  }
}
