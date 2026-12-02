import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/common/widgets/text_app.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/style/fonts/font_weight_helper.dart';

/// Meal type of a logged meal — drives the 4 demo food icons (spec §1.5).
enum MealType { breakfast, lunch, dinner, snack }

/// Food icon per meal type — Icons.* stand-in until the duotone set lands.
IconData mealTypeIcon(MealType type) {
  return switch (type) {
    MealType.breakfast => Icons.free_breakfast_outlined,
    MealType.lunch => Icons.lunch_dining_outlined,
    MealType.dinner => Icons.dinner_dining_outlined,
    MealType.snack => Icons.cookie_outlined,
  };
}

/// Localized meal label key per type (deck meal_type_*).
String mealTypeLabelKey(MealType type) {
  return switch (type) {
    MealType.breakfast => LangKeys.mealTypeBreakfast,
    MealType.lunch => LangKeys.mealTypeLunch,
    MealType.dinner => LangKeys.mealTypeDinner,
    MealType.snack => LangKeys.mealTypeSnack,
  };
}

/// The meal time in the phone's own clock style: 24-hour when the device is
/// set to it, otherwise 12-hour with am/pm («ص»/«م» in Arabic). Western
/// digits, like the kcal values beside it.
String formatMealTime(BuildContext context, DateTime time) {
  final String minutes = time.minute.toString().padLeft(2, '0');
  if (MediaQuery.alwaysUse24HourFormatOf(context)) {
    return '${time.hour.toString().padLeft(2, '0')}:$minutes';
  }
  final bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
  final bool isPm = time.hour >= 12;
  final int hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final String suffix = isArabic ? (isPm ? 'م' : 'ص') : (isPm ? 'PM' : 'AM');
  return '$hour:$minutes $suffix';
}

/// Row time text: the phone-formatted time when the row carries its
/// timestamp, else the precomputed string.
String mealRowTime(BuildContext context, Map<String, dynamic> row) {
  final Object? loggedAt = row['loggedAt'];
  if (loggedAt is DateTime) return formatMealTime(context, loggedAt);
  return row['time'] as String? ?? '';
}

/// «فطار · 8:15 ص» — meal label + FSI-isolated time path (states §3.3).
String mealSubLine(BuildContext context, MealType type, String timeText) {
  return '${context.translate(mealTypeLabelKey(type))} · \u2068$timeText\u2069';
}

/// Ledger mini row: 64dp — food icon, name, meal·time line, tabular kcal,
/// outlineVariant divider with 12 spacing (spec §1.5 LedgerRow).
class LedgerRow extends StatelessWidget {
  const LedgerRow({
    required this.name,
    required this.mealType,
    required this.timeText,
    required this.kcalText,
    this.badge,
    this.semanticsLabel,
    super.key,
  });

  final String name;
  final MealType mealType;
  final String timeText;

  /// Pre-formatted kcal value — western digits, rendered tabular.
  final String kcalText;

  /// Optional trailing badge (e.g. pending sync) — passed ready-built.
  final Widget? badge;

  /// Whole-row a11y summary; null keeps the default text traversal.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: 64.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Icon(
            mealTypeIcon(mealType),
            size: 24.r,
            color: scheme.onSurfaceVariant,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextApp(
                  text: name,
                  theme: context.textStyle.copyWith(
                    fontSize: 14.sp,
                    fontWeight: FontWeightHelper.semiBold,
                    color: scheme.onSurface,
                  ),
                ),
                SizedBox(height: 2.h),
                TextApp(
                  text: mealSubLine(context, mealType, timeText),
                  theme: context.textStyle.copyWith(
                    fontSize: 12.sp,
                    fontWeight: FontWeightHelper.regular,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          TextApp(
            text: kcalText,
            theme: context.textStyle.copyWith(
              fontSize: 14.sp,
              fontWeight: FontWeightHelper.regular,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              color: scheme.onSurface,
            ),
          ),
          if (badge != null) ...<Widget>[
            SizedBox(width: 8.w),
            badge!,
          ],
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          label: semanticsLabel,
          excludeSemantics: true,
          child: row,
        ),
        SizedBox(height: 12.h),
        Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
      ],
    );
  }
}
