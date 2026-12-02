import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/common/widgets/text_app.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/helpers/spacing.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/style/fonts/font_weight_helper.dart';
import 'package:nesba_ai/core/widgets/nes_app_bar.dart';
import 'package:nesba_ai/core/widgets/nes_screen_body.dart';
import 'package:nesba_ai/core/widgets/rows/ledger_row.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';
import 'package:nesba_ai/features/log/ui/widgets/result_card.dart';

/// History view of one saved meal: the same card the analysis showed, with
/// the details open and nothing editable. A meal saved before its analysis
/// details were stored still shows what it has (name, kcal, macros).
class MealDetailScreen extends StatelessWidget {
  const MealDetailScreen({required this.meal, super.key});

  /// The review UI row (see FirestoreMealMapper.toUiRow).
  final Map<String, dynamic> meal;

  AnalysisResult _result() {
    final Object? rawItems = meal['items'];
    final List<MealItem> items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(MealItem.fromMap)
              .toList(growable: false)
        : const <MealItem>[];
    return AnalysisResult(
      descriptionEcho: meal['name'] as String? ?? '',
      kcal: (meal['kcal'] as num? ?? 0).toInt(),
      verdict: _verdict() ?? VerdictLevel.balanced,
      proteinGrams: (meal['protein'] as num? ?? 0).toDouble(),
      carbsGrams: (meal['carbs'] as num? ?? 0).toDouble(),
      fatGrams: (meal['fat'] as num? ?? 0).toDouble(),
      items: items,
      advice: meal['advice'] as String? ?? '',
      verdictWhy: meal['verdictWhy'] as String? ?? '',
    );
  }

  VerdictLevel? _verdict() {
    final Object? name = meal['verdict'];
    for (final VerdictLevel level in VerdictLevel.values) {
      if (level.name == name) return level;
    }
    return null;
  }

  MealType _mealType() => switch (meal['type']) {
    'lunch' => MealType.lunch,
    'dinner' => MealType.dinner,
    'snack' => MealType.snack,
    _ => MealType.breakfast,
  };

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: NesAppBar(
        showBack: true,
        title: context.translate(LangKeys.mealDetailTitle),
      ),
      body: SafeArea(
        child: NesScreenBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              TextApp(
                text: mealSubLine(
                  context,
                  _mealType(),
                  mealRowTime(context, meal),
                ),
                theme: context.textStyle.copyWith(
                  fontSize: 14.sp,
                  fontWeight: FontWeightHelper.semiBold,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              verticalSpace(AppSpacing.s12),
              ResultCard(
                result: _result(),
                readOnly: true,
                showVerdict: _verdict() != null,
                onToggleExpand: () {},
                onSaveMeal: () {},
                onEditDescription: () {},
                onItemTap: (int index, MealItem item) {},
                onAddItem: () {},
                onTeaserTap: () {},
                kcalUnitText: context.translate(LangKeys.unitKcal),
                macroUnitText: context.translate(LangKeys.macroUnitGram),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
