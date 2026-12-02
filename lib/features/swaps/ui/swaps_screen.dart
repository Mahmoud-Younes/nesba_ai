import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nesba_ai/core/common/animations/animate_do.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/helpers/spacing.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/routes/app_routes.dart';
import 'package:nesba_ai/core/widgets/feedback/error_card.dart';
import 'package:nesba_ai/core/widgets/feedback/skeleton_card.dart';
import 'package:nesba_ai/core/widgets/nes_app_bar.dart';
import 'package:nesba_ai/core/widgets/nes_screen_body.dart';
import 'package:nesba_ai/core/widgets/nes_section_card.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/features/swaps/data/repos/swap_repo.dart';
import 'package:nesba_ai/features/swaps/logic/swap_cubit.dart';
import 'package:nesba_ai/features/swaps/ui/widgets/meal_context_banner.dart';
import 'package:nesba_ai/features/swaps/ui/widgets/swap_pair_card.dart';
import 'package:nesba_ai/features/swaps/ui/widgets/swaps_empties.dart';

/// S08 / S09 Suggestions screen: reads raw Gemini alternatives stored with a
/// meal and renders display-time filtered & ranked pairs.
class SwapsScreen extends StatelessWidget {
  const SwapsScreen({
    this.mealContextDescription,
    this.seedAlternatives,
    this.mealKcal = 0,
    this.onGoToLog,
    this.onSwapApplied,
    this.onEditRestrictions,
    super.key,
  });

  final String? mealContextDescription;

  /// Alternatives of the meal the user just analyzed (meal-context mode);
  /// null on the Swaps tab, which follows today's latest saved meal.
  final List<RawAlternative>? seedAlternatives;
  final int mealKcal;
  final VoidCallback? onGoToLog;

  /// Runs after a swap is saved. Falls back to [onGoToLog] so the tab still
  /// lands on the log gate; the meal-context page uses it to hand a result
  /// back to the screen that opened it.
  final VoidCallback? onSwapApplied;
  final VoidCallback? onEditRestrictions;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SwapCubit>(
      create: (BuildContext context) => SwapCubit(
        sl<SwapRepo>(),
        mealsRepo: sl<MealsRepo>(),
        profileRepo: sl<ProfileRepository>(),
        goalRepo: sl<GoalRepo>(),
        mealDescription: mealContextDescription ?? '',
        loggedMealKcal: mealKcal,
        seedAlternatives: seedAlternatives,
      )..load(),
      child: BlocBuilder<SwapCubit, SwapState>(
        builder: (BuildContext context, SwapState state) {
          return Scaffold(
            backgroundColor: Theme.of(context).colorScheme.surface,
            appBar: NesAppBar(
              onSettingsTap: () => context.pushName(AppRoutes.settings),
              title: context.translate(LangKeys.swapsTitle),
            ),
            body: SafeArea(child: _body(context, state)),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, SwapState state) {
    if (state.isLoading) {
      return _skeleton(context);
    }
    return NesScreenBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (mealContextDescription != null) ...<Widget>[
            _fadeIn(
              context,
              400,
              MealContextBanner(
                mealDescription: mealContextDescription!,
                onBackToMeal: () => onGoToLog?.call(),
              ),
            ),
            verticalSpace(AppSpacing.s16),
          ],
          if (state.errorMsg != null) ...<Widget>[
            _fadeIn(context, 400, _errorCard(context)),
            verticalSpace(AppSpacing.s16),
          ],
          if (state.swaps.isEmpty)
            SwapsEmpties(
              onCta: onGoToLog,
              allFilteredOut: state.allFilteredOut,
              onEditRestrictions:
                  onEditRestrictions ??
                  () => context.pushName(AppRoutes.settings),
            )
          else ...<Widget>[
            if (mealContextDescription == null) ...<Widget>[
              _fadeIn(
                context,
                400,
                NesSectionHeading(
                  text: context.translate(LangKeys.swapsSectionHeader),
                ),
              ),
              verticalSpace(AppSpacing.s8),
            ],
            ..._pairCards(context, state),
          ],
        ],
      ),
    );
  }

  // Saves the swap, confirms it, then leaves for the log gate where the new
  // meal sits in today's list.
  Future<void> _applySwap(BuildContext context, int index) async {
    final SwapCubit cubit = context.read<SwapCubit>();
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String message = context.translate(LangKeys.swapApplied);
    final bool saved = await cubit.applySwap(index);
    if (!saved) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    (onSwapApplied ?? onGoToLog)?.call();
  }

  Widget _fadeIn(BuildContext context, int duration, Widget child) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : CustomFadeInUp(duration: duration, child: child);

  Widget _skeleton(BuildContext context) {
    return NesScreenBody(
      child: Column(
        children: <Widget>[
          const SkeletonCard(),
          verticalSpace(AppSpacing.s12),
          const SkeletonCard(),
        ],
      ),
    );
  }

  Widget _errorCard(BuildContext context) {
    return ErrorCard(
      icon: Icons.error_outline,
      title: context.translate(LangKeys.swapFailure),
      body: context.translate(LangKeys.errServerBody),
      actions: <(String, VoidCallback)>[
        (
          context.translate(LangKeys.swapRetry),
          () => context.read<SwapCubit>().load(),
        ),
      ],
    );
  }

  List<Widget> _pairCards(BuildContext context, SwapState state) {
    return <Widget>[
      for (int i = 0; i < state.swaps.length; i++) ...<Widget>[
        if (i > 0) verticalSpace(AppSpacing.s12),
        _fadeIn(
          context,
          400 + 100 * i,
          SwapPairCard(
            pair: state.swaps[i],
            isBookmarked: state.bookmarked.contains(
              state.swaps[i]['id'] as String? ?? 'pair-$i',
            ),
            onSwap: () => _applySwap(context, i),
            onBookmark: () => context.read<SwapCubit>().toggleBookmark(
              state.swaps[i]['id'] as String? ?? 'pair-$i',
            ),
          ),
        ),
      ],
    ];
  }
}
