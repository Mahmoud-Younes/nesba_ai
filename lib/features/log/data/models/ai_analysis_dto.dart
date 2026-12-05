import 'dart:convert';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';

/// The structured response contract used by the single Gemini analysis call.
class AiAnalysisDto {
  const AiAnalysisDto._();

  static final Schema responseSchema = Schema.object(
    properties: <String, Schema>{
      'kcal': Schema.integer(),
      'verdict': Schema.enumString(
        enumValues: <String>['balanced', 'acceptable', 'lighten', 'eatMore'],
      ),
      'proteinGrams': Schema.number(),
      'carbsGrams': Schema.number(),
      'fatGrams': Schema.number(),
      'items': Schema.array(items: _mealItemSchema),
      'advice': Schema.string(),
      'verdictWhy': Schema.string(),
      'alternatives': Schema.array(items: _alternativeSchema, maxItems: 3),
      'mealType': Schema.enumString(enumValues: mealTypes),
    },
  );

  static const List<String> mealTypes = <String>[
    'breakfast',
    'lunch',
    'dinner',
    'snack',
  ];

  static final Schema _mealItemSchema = Schema.object(
    properties: <String, Schema>{
      'name': Schema.string(),
      'quantityMultiplier': Schema.number(),
      'grams': Schema.integer(nullable: true),
      'unit': Schema.enumString(
        enumValues: <String>['piece', 'cup', 'gram', 'spoon'],
      ),
      'kcal': Schema.integer(),
      'isLowConfidence': Schema.boolean(),
    },
  );

  static final Schema _alternativeSchema = Schema.object(
    properties: <String, Schema>{
      'name': Schema.string(),
      'type': Schema.string(),
      'kcal': Schema.integer(),
      'protein': Schema.integer(),
      'contains': Schema.array(
        items: Schema.enumString(
          enumValues: RestrictionCategory.values
              .where((RestrictionCategory value) => value.isKnown)
              .map((RestrictionCategory value) => value.wire)
              .toList(growable: false),
        ),
      ),
    },
  );

  static AnalysisResult parse(String json, {required String description}) {
    try {
      final Object? decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected a JSON object.');
      }
      final List<dynamic> rawItems = _list(decoded, 'items');
      final List<dynamic> rawAlternatives = _list(decoded, 'alternatives');
      if (rawAlternatives.length != 3) {
        throw const FormatException('Expected exactly three alternatives.');
      }

      final List<MealItem> items = rawItems
          .map((dynamic value) => _parseMealItem(_object(value)))
          .toList(growable: false);
      final List<RawAlternative> alternatives = rawAlternatives
          .map((dynamic value) => _parseAlternative(_object(value)))
          .toList(growable: false);

      return AnalysisResult(
        descriptionEcho: description,
        kcal: _integer(decoded, 'kcal'),
        verdict: VerdictLevel.values.byName(_string(decoded, 'verdict')),
        proteinGrams: _number(decoded, 'proteinGrams'),
        carbsGrams: _number(decoded, 'carbsGrams'),
        fatGrams: _number(decoded, 'fatGrams'),
        items: items,
        advice: _string(decoded, 'advice'),
        verdictWhy: _string(decoded, 'verdictWhy'),
        alternatives: alternatives,
        // Lenient: a missing or unknown value never fails the analysis.
        mealType: mealTypes.contains(decoded['mealType'])
            ? decoded['mealType'] as String
            : null,
      );
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      throw FormatException('Invalid analysis response: $error');
    }
  }

  static MealItem _parseMealItem(Map<String, dynamic> value) {
    final Object? rawGrams = value['grams'];
    if (rawGrams != null && rawGrams is! num) {
      throw const FormatException('Invalid item grams.');
    }
    return MealItem(
      name: _string(value, 'name'),
      quantityMultiplier: _number(value, 'quantityMultiplier'),
      grams: rawGrams == null ? null : (rawGrams as num).round(),
      unit: MealUnit.values.byName(_string(value, 'unit')),
      kcal: _integer(value, 'kcal'),
      isLowConfidence: _boolean(value, 'isLowConfidence'),
    );
  }

  static RawAlternative _parseAlternative(Map<String, dynamic> value) {
    final List<dynamic> rawContains = _list(value, 'contains');
    final List<RestrictionCategory> contains = rawContains
        .map((dynamic item) {
          if (item is! String) {
            throw const FormatException('Invalid contains item.');
          }
          final RestrictionCategory category = RestrictionCategory.fromWire(
            item,
          );
          if (!category.isKnown) {
            throw const FormatException('Unknown restriction category.');
          }
          return category;
        })
        .toList(growable: false);
    return RawAlternative(
      name: _string(value, 'name'),
      type: _string(value, 'type'),
      kcal: _integer(value, 'kcal'),
      protein: _integer(value, 'protein'),
      contains: contains,
    );
  }

  static Map<String, dynamic> _object(Object? value) {
    if (value is Map<String, dynamic>) return value;
    throw const FormatException('Expected an object.');
  }

  static List<dynamic> _list(Map<String, dynamic> value, String key) {
    final Object? item = value[key];
    if (item is List<dynamic>) return item;
    throw FormatException('Expected a list for $key.');
  }

  static String _string(Map<String, dynamic> value, String key) {
    final Object? item = value[key];
    if (item is String) return item;
    throw FormatException('Expected a string for $key.');
  }

  static int _integer(Map<String, dynamic> value, String key) {
    final Object? item = value[key];
    if (item is int) return item;
    throw FormatException('Expected an integer for $key.');
  }

  static double _number(Map<String, dynamic> value, String key) {
    final Object? item = value[key];
    if (item is num) {
      final double number = item.toDouble();
      if (number.isFinite) return number;
    }
    throw FormatException('Expected a number for $key.');
  }

  static bool _boolean(Map<String, dynamic> value, String key) {
    final Object? item = value[key];
    if (item is bool) return item;
    throw FormatException('Expected a boolean for $key.');
  }
}
