import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';

enum VerdictLevel { balanced, acceptable, lighten, eatMore }

class AnalysisResult {
  const AnalysisResult({
    required this.descriptionEcho,
    required this.kcal,
    required this.verdict,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.items,
    required this.advice,
    required this.verdictWhy,
    this.alternatives = const <RawAlternative>[],
    this.mealType,
  });

  final String descriptionEcho;
  final int kcal;
  final VerdictLevel verdict;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final List<MealItem> items;
  final String advice;
  final String verdictWhy;
  final List<RawAlternative> alternatives;

  /// Model's call on which meal this is — breakfast, lunch, dinner or snack —
  /// from the time it was logged and the food itself. Null when the model
  /// left it out; the save then falls back to a clock-based estimate.
  final String? mealType;

  AnalysisResult copyWith({
    String? descriptionEcho,
    int? kcal,
    VerdictLevel? verdict,
    double? proteinGrams,
    double? carbsGrams,
    double? fatGrams,
    List<MealItem>? items,
    String? advice,
    String? verdictWhy,
    List<RawAlternative>? alternatives,
    String? mealType,
  }) {
    return AnalysisResult(
      descriptionEcho: descriptionEcho ?? this.descriptionEcho,
      kcal: kcal ?? this.kcal,
      verdict: verdict ?? this.verdict,
      proteinGrams: proteinGrams ?? this.proteinGrams,
      carbsGrams: carbsGrams ?? this.carbsGrams,
      fatGrams: fatGrams ?? this.fatGrams,
      items: items ?? this.items,
      advice: advice ?? this.advice,
      verdictWhy: verdictWhy ?? this.verdictWhy,
      alternatives: alternatives ?? this.alternatives,
      mealType: mealType ?? this.mealType,
    );
  }
}
