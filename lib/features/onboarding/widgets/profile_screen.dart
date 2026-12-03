import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/common/widgets/text_app.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/core/helpers/format_helpers.dart';
import 'package:nesba_ai/core/helpers/spacing.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/style/fonts/app_type_scale.dart';
import 'package:nesba_ai/core/style/fonts/font_weight_helper.dart';
import 'package:nesba_ai/core/widgets/nes_app_bar.dart';
import 'package:nesba_ai/core/widgets/nes_page_header.dart';
import 'package:nesba_ai/core/widgets/nes_screen_body.dart';
import 'package:nesba_ai/core/widgets/nes_section_card.dart';
import 'package:nesba_ai/features/onboarding/logic/profile_cubit.dart';

/// The profile form, opened from the log gate on first use and from
/// Settings afterwards.
///
/// Optional throughout: every field can be left blank, Skip closes it for
/// good, and nothing in the app waits on it being filled.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ProfileCubit>(
      create: (_) => sl<ProfileCubit>()..load(),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileCubit, ProfileState>(
      listenWhen: (ProfileState a, ProfileState b) => a.status != b.status,
      listener: (BuildContext context, ProfileState state) {
        if (state.status == ProfileStatus.saved) Navigator.of(context).pop();
      },
      builder: (BuildContext context, ProfileState state) {
        return Scaffold(
          backgroundColor: Theme.of(context).colorScheme.surface,
          appBar: NesAppBar(showBack: true),
          body: SafeArea(
            child: NesScreenBody(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  NesPageHeader(
                    title: context.translate(LangKeys.profileEdit),
                    subtitle: context.translate(LangKeys.goalEstimate),
                  ),
                  verticalSpace(AppSpacing.s16),
                  _measurements(context, state),
                  verticalSpace(AppSpacing.s16),
                  _choices(context, state),
                  verticalSpace(AppSpacing.s16),
                  _restrictions(context, state),
                  if (state.showsRecalculate) ...<Widget>[
                    verticalSpace(AppSpacing.s16),
                    _recalculate(context, state),
                  ],
                  verticalSpace(AppSpacing.s16),
                  _actions(context, state),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---- measurements -------------------------------------------------

  Widget _measurements(BuildContext context, ProfileState state) {
    final ProfileCubit cubit = context.read<ProfileCubit>();
    return NesSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _numberField(
            context,
            label: context.translate(LangKeys.profileWeight),
            value: state.weightText,
            inRange: state.weightInRange,
            rangeKey: LangKeys.inputWeightRange,
            onChanged: cubit.weightChanged,
          ),
          verticalSpace(AppSpacing.s12),
          _numberField(
            context,
            label: context.translate(LangKeys.profileHeight),
            value: state.heightText,
            inRange: state.heightInRange,
            rangeKey: LangKeys.inputHeightRange,
            onChanged: cubit.heightChanged,
          ),
          verticalSpace(AppSpacing.s12),
          _numberField(
            context,
            label: context.translate(LangKeys.profileAge),
            value: state.ageText,
            inRange: state.ageInRange,
            rangeKey: LangKeys.inputAgeRange,
            onChanged: cubit.ageChanged,
          ),
        ],
      ),
    );
  }

  /// Accepts Arabic-Indic digits as readily as Latin ones — the cubit
  /// normalises, so no filter strips what an Arabic keyboard emits.
  Widget _numberField(
    BuildContext context, {
    required String label,
    required String value,
    required bool? inRange,
    required String rangeKey,
    required ValueChanged<String> onChanged,
  }) {
    final TextEditingValue current = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    return TextField(
      controller: TextEditingController.fromValue(current),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      onChanged: onChanged,
      inputFormatters: <TextInputFormatter>[
        LengthLimitingTextInputFormatter(6),
      ],
      decoration: InputDecoration(
        labelText: label,
        // Shown only once the field has content: an untouched form is not
        // a form full of errors.
        errorText: inRange == false ? context.translate(rangeKey) : null,
      ),
    );
  }

  // ---- sex, activity, goal ------------------------------------------

  Widget _choices(BuildContext context, ProfileState state) {
    final ProfileCubit cubit = context.read<ProfileCubit>();
    return NesSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          NesFieldLabel(text: context.translate(LangKeys.profileSex)),
          verticalSpace(AppSpacing.s8),
          _chips<ProfileSex>(
            context,
            values: ProfileSex.values,
            selected: state.sex,
            label: (ProfileSex value) => context.translate(switch (value) {
              ProfileSex.female => LangKeys.profileFemale,
              ProfileSex.male => LangKeys.profileMale,
            }),
            onSelected: cubit.sexChanged,
          ),
          verticalSpace(AppSpacing.s16),
          NesFieldLabel(text: context.translate(LangKeys.profileActivityLabel)),
          verticalSpace(AppSpacing.s8),
          _chips<ActivityLevel>(
            context,
            values: ActivityLevel.values,
            selected: state.activity,
            label: (ActivityLevel value) => context.translate(switch (value) {
              ActivityLevel.sedentary => LangKeys.activitySedentary,
              ActivityLevel.light => LangKeys.activityLight,
              ActivityLevel.moderate => LangKeys.activityModerate,
              ActivityLevel.high => LangKeys.activityHigh,
            }),
            onSelected: cubit.activityChanged,
          ),
          verticalSpace(AppSpacing.s16),
          NesFieldLabel(text: context.translate(LangKeys.profileGoalLabel)),
          verticalSpace(AppSpacing.s8),
          _chips<BodyGoal>(
            context,
            values: BodyGoal.values,
            selected: state.bodyGoal,
            // Only fat loss is ever withheld; the other two stay open.
            enabled: (BodyGoal value) =>
                value != BodyGoal.fatLoss || state.allowsFatLoss,
            label: (BodyGoal value) => context.translate(switch (value) {
              BodyGoal.fatLoss => LangKeys.goalFatLoss,
              BodyGoal.muscleGain => LangKeys.goalMuscleGain,
              BodyGoal.maintenance => LangKeys.goalMaintenance,
            }),
            onSelected: cubit.bodyGoalChanged,
          ),
          // A disabled option with no reason beside it reads as a bug.
          if (!state.allowsFatLoss) ...<Widget>[
            verticalSpace(AppSpacing.s8),
            TextApp(
              text: context.translate(LangKeys.under18OrLowBmi),
              theme: context.textStyle.copyWith(
                fontSize: AppTypeScale.bodySmall.sp,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chips<T>(
    BuildContext context, {
    required List<T> values,
    required T? selected,
    required String Function(T) label,
    required ValueChanged<T> onSelected,
    bool Function(T)? enabled,
  }) {
    return Wrap(
      spacing: AppSpacing.s8.w,
      runSpacing: AppSpacing.s8.h,
      children: <Widget>[
        for (final T value in values)
          ChoiceChip(
            label: TextApp(
              text: label(value),
              theme: context.textStyle.copyWith(
                fontSize: AppTypeScale.labelMedium.sp,
                fontWeight: FontWeightHelper.medium,
              ),
            ),
            selected: selected == value,
            onSelected: (enabled?.call(value) ?? true)
                ? (_) => onSelected(value)
                : null,
          ),
      ],
    );
  }

  // ---- restrictions --------------------------------------------------

  Widget _restrictions(BuildContext context, ProfileState state) {
    final ProfileCubit cubit = context.read<ProfileCubit>();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return NesSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Two separate lists on purpose: one filters, one is only sent
          // along as a preference. Merging them would imply the app
          // checks for allergens, which it does not.
          NesFieldLabel(text: context.translate(LangKeys.restrictionHealth)),
          verticalSpace(AppSpacing.s8),
          Wrap(
            spacing: AppSpacing.s8.w,
            runSpacing: AppSpacing.s8.h,
            children: <Widget>[
              for (final RestrictionCategory category
                  in RestrictionCategory.values.where(
                    (RestrictionCategory item) => item.isKnown,
                  ))
                FilterChip(
                  label: TextApp(
                    text: context.translate(_restrictionKey(category)),
                    theme: context.textStyle.copyWith(
                      fontSize: AppTypeScale.labelMedium.sp,
                      fontWeight: FontWeightHelper.medium,
                    ),
                  ),
                  selected: state.restrictions.contains(category),
                  onSelected: (_) => cubit.restrictionToggled(category),
                ),
            ],
          ),
          verticalSpace(AppSpacing.s16),
          NesFieldLabel(
            text: context.translate(LangKeys.restrictionPreference),
          ),
          verticalSpace(AppSpacing.s8),
          TextField(
            controller: TextEditingController.fromValue(
              TextEditingValue(
                text: state.preferenceText,
                selection: TextSelection.collapsed(
                  offset: state.preferenceText.length,
                ),
              ),
            ),
            onChanged: cubit.preferenceChanged,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: context.translate(LangKeys.restrictionPreference),
            ),
          ),
          verticalSpace(AppSpacing.s8),
          // States plainly that free text is not screened for allergens.
          TextApp(
            text: context.translate(LangKeys.restrictionUnchecked),
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.bodySmall.sp,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  String _restrictionKey(RestrictionCategory category) => switch (category) {
    RestrictionCategory.gluten => LangKeys.restrictionGluten,
    RestrictionCategory.dairy => LangKeys.restrictionDairy,
    RestrictionCategory.eggs => LangKeys.restrictionEggs,
    RestrictionCategory.treeNuts => LangKeys.restrictionTreeNuts,
    RestrictionCategory.peanuts => LangKeys.restrictionPeanuts,
    RestrictionCategory.sesame => LangKeys.restrictionSesame,
    RestrictionCategory.fish => LangKeys.restrictionFish,
    RestrictionCategory.shellfish => LangKeys.restrictionShellfish,
    RestrictionCategory.soy => LangKeys.restrictionSoy,
    RestrictionCategory.unknown => LangKeys.restrictionUnchecked,
  };

  // ---- recalculate -----------------------------------------------------

  /// Offered only for a goal this app worked out.
  ///
  /// A manual goal is never recalculated over — the user typed that
  /// number deliberately, and replacing it because a weight changed
  /// would quietly discard a decision. The goal card elsewhere shows the
  /// estimate and its source without this button, so there is exactly
  /// one place a recalculation can be asked for.
  Widget _recalculate(BuildContext context, ProfileState state) {
    final ProfileCubit cubit = context.read<ProfileCubit>();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool busy = state.status == ProfileStatus.saving;
    return NesSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          NesFieldLabel(text: context.translate(LangKeys.settingsDailyGoal)),
          verticalSpace(AppSpacing.s4),
          // The number the calculator produced, not the word for where it
          // came from. "calculated" told the user nothing they could act
          // on; the figure is the thing they came here to see, and seeing
          // it is also how they can tell a recalculation changed it.
          TextApp(
            text:
                '${isolateNumber(formatCalories(state.goal.kcal!))} '
                '${context.translate(LangKeys.unitKcal)}',
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.headlineSmall.sp,
              fontWeight: FontWeightHelper.semiBold,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              color: scheme.onSurface,
            ),
          ),
          verticalSpace(AppSpacing.s4),
          // The source stays, quietly, one step down: it is the reason
          // this button exists here and not on a manual goal.
          TextApp(
            text: context.translate(LangKeys.goalSourceCalculated),
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.bodySmall.sp,
              color: scheme.onSurfaceVariant,
            ),
          ),
          verticalSpace(AppSpacing.s12),
          OutlinedButton(
            onPressed: busy || !state.canCalculate ? null : cubit.recalculate,
            style: OutlinedButton.styleFrom(
              minimumSize: Size.fromHeight(AppSpacing.s48.h),
            ),
            child: TextApp(
              text: context.translate(LangKeys.goalRecalculate),
              theme: context.textStyle.copyWith(
                fontSize: AppTypeScale.labelLarge.sp,
                fontWeight: FontWeightHelper.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- actions --------------------------------------------------------

  Widget _actions(BuildContext context, ProfileState state) {
    final ProfileCubit cubit = context.read<ProfileCubit>();
    final bool busy = state.status == ProfileStatus.saving;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FilledButton(
          onPressed: busy || !state.canCalculate
              ? null
              : () => cubit.save(calculateGoal: true),
          child: TextApp(
            text: context.translate(LangKeys.profileCalculate),
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.labelLarge.sp,
              fontWeight: FontWeightHelper.semiBold,
              color: Theme.of(context).colorScheme.onPrimary,
            ),
          ),
        ),
        verticalSpace(AppSpacing.s12),
        OutlinedButton(
          onPressed: busy || !state.canSave
              ? null
              : () => cubit.save(calculateGoal: false),
          style: OutlinedButton.styleFrom(
            minimumSize: Size.fromHeight(AppSpacing.s48.h),
          ),
          child: TextApp(
            text: context.translate(LangKeys.profileSave),
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.labelLarge.sp,
              fontWeight: FontWeightHelper.semiBold,
            ),
          ),
        ),
        verticalSpace(AppSpacing.s8),
        TextButton(
          onPressed: busy ? null : cubit.skip,
          style: TextButton.styleFrom(
            minimumSize: Size.fromHeight(AppSpacing.s48.h),
          ),
          child: TextApp(
            text: context.translate(LangKeys.profileSkip),
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.labelLarge.sp,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
