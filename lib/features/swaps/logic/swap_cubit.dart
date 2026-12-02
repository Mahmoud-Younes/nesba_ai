import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/swap_constraints_contract.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/features/swaps/data/repos/swap_repo.dart';
import 'package:nesba_ai/features/swaps/logic/swap_constraints.dart';

part 'swap_cubit.freezed.dart';
part 'swap_state.dart';

/// Drives the suggestions gate: reads stored raw Gemini alternatives for a
/// logged meal and applies [SwapConstraints] at display time whenever the
/// alternatives, user restrictions, daily goal, or today's meals change.
class SwapCubit extends Cubit<SwapState> {
  SwapCubit(
    this._repo, {
    this.mealsRepo,
    this.profileRepo,
    this.goalRepo,
    SwapConstraints? constraints,
    this.mealId,
    this.mealDescription = '',
    this.loggedMealKcal = 0,
    this.mealType = 'lunch',
    this.seedAlternatives,
  }) : _constraints = constraints ?? swapConstraints,
       super(const SwapState());

  final SwapRepo _repo;
  final MealsRepo? mealsRepo;
  final ProfileRepository? profileRepo;
  final GoalRepo? goalRepo;
  final SwapConstraints _constraints;

  final String? mealId;
  final String mealDescription;
  final int loggedMealKcal;
  final String mealType;

  /// Alternatives of a meal that is analyzed but not saved yet (the log
  /// screen's teaser). With no [mealId] and no seed, the cubit follows the
  /// user's most recent meals instead (the Swaps tab).
  final List<RawAlternative>? seedAlternatives;

  // How many recent meals the Swaps tab covers, and how many of each meal's
  // ranked alternatives it offers, so the list spans meals, not one meal.
  static const int _recentMealCount = 3;
  static const int _suggestionsPerMeal = 1;

  List<MealRow>? _recentMeals;
  bool _hasLoaded = false;
  int? _lastAppliedIndex;
  List<RawAlternative> _latestRaw = const <RawAlternative>[];
  UserProfile _latestProfile = const UserProfile();
  GoalValue _latestGoal = const GoalValue();
  List<MealRow> _todayMeals = const <MealRow>[];

  StreamSubscription<List<RawAlternative>>? _alternativesSub;
  StreamSubscription<UserProfile>? _profileSub;
  StreamSubscription<GoalValue>? _goalSub;
  StreamSubscription<List<MealRow>>? _mealsSub;
  StreamSubscription<List<MealRow>>? _recentSub;

  Future<void> load({String? overrideMealId}) async {
    final String? targetId = overrideMealId ?? mealId;
    final bool hasId = targetId != null && targetId.isNotEmpty;
    final bool useSeed = !hasId && seedAlternatives != null;
    final bool useLatest = !hasId && !useSeed && mealsRepo != null;
    if (!hasId && !useSeed && !useLatest) {
      _hasLoaded = true;
      emit(
        state.copyWith(
          isLoading: false,
          rawAlternatives: const <RawAlternative>[],
          swaps: const <SwapPair>[],
          allFilteredOut: false,
          errorKind: null,
          errorMsg: null,
        ),
      );
      return;
    }

    if (!_hasLoaded) {
      emit(state.copyWith(isLoading: true, errorKind: null, errorMsg: null));
    }

    await _cancelSubscriptions();

    _profileSub = profileRepo?.watch().listen(
      (UserProfile profile) {
        _latestProfile = profile;
        _recomputeDisplay();
      },
      onError: (Object error) =>
          AppLogger.error('profile stream failed', error),
    );

    _goalSub = goalRepo?.watchGoal().listen((GoalValue goal) {
      _latestGoal = goal;
      _recomputeDisplay();
    }, onError: (Object error) => AppLogger.error('goal stream failed', error));

    _mealsSub = mealsRepo?.watchTodayMeals().listen(
      (List<MealRow> meals) {
        _todayMeals = meals;
        _recomputeDisplay();
      },
      onError: (Object error) => AppLogger.error('meals stream failed', error),
    );

    if (useSeed) {
      _latestRaw = seedAlternatives!;
      _hasLoaded = true;
      _recomputeDisplay();
      return;
    }
    if (useLatest) {
      _recentSub = mealsRepo!
          .watchMealsForDays(MealRow.lastSevenDayKeys())
          .listen(
            (List<MealRow> meals) {
              // Rows come oldest first; take the newest meals that carry
              // alternatives (a saved swap has none).
              _recentMeals = meals.reversed
                  .where((MealRow row) => row.alternatives.isNotEmpty)
                  .take(_recentMealCount)
                  .toList();
              _hasLoaded = true;
              _recomputeDisplay();
            },
            onError: (Object error) =>
                AppLogger.error('recent meals stream failed', error),
          );
      return;
    }

    _alternativesSub = _repo
        .watchAlternatives(targetId!)
        .listen(
          (List<RawAlternative> raw) {
            _hasLoaded = true;
            _latestRaw = raw;
            appLog('raw alternatives loaded: ${raw.length}');
            _recomputeDisplay();
          },
          onError: (Object error) {
            AppLogger.error('swaps load failed', error);
            emit(
              state.copyWith(
                isLoading: false,
                errorKind: SwapErrorKind.loadFailed,
                errorMsg: 'swap_failure',
              ),
            );
          },
        );
  }

  void _recomputeDisplay() {
    if (!_hasLoaded) return;

    final int consumedToday = _todayMeals.fold<int>(
      0,
      (int sum, MealRow row) => sum + row.kcal,
    );
    final int goalKcal = _latestGoal.kcal ?? 0;
    final int remainingCalories = goalKcal - consumedToday;
    final Set<RestrictionCategory> selected = _latestProfile.restrictions
        .where((RestrictionCategory item) => item.isKnown)
        .toSet();

    final List<MealRow>? recent = _recentMeals;
    if (recent != null) {
      final List<RawAlternative> allRaw = <RawAlternative>[];
      final List<SwapPair> pairs = <SwapPair>[];
      for (final MealRow meal in recent) {
        allRaw.addAll(meal.alternatives);
        final List<RawAlternative> ranked = _constraints(
          candidates: meal.alternatives,
          selectedCategories: selected,
          bodyGoal: _latestProfile.bodyGoal,
          goal: _latestGoal,
          loggedMealKcal: meal.kcal,
          remainingCalories: remainingCalories,
        );
        pairs.addAll(
          _toDisplayPairs(
            filtered: ranked.take(_suggestionsPerMeal).toList(),
            remainingCalories: remainingCalories,
            meal: meal,
          ),
        );
      }
      emit(
        state.copyWith(
          isLoading: false,
          rawAlternatives: allRaw,
          swaps: pairs,
          allFilteredOut: allRaw.isNotEmpty && pairs.isEmpty,
          errorKind: null,
          errorMsg: null,
        ),
      );
      return;
    }

    final List<RawAlternative> filtered = _constraints(
      candidates: _latestRaw,
      selectedCategories: selected,
      bodyGoal: _latestProfile.bodyGoal,
      goal: _latestGoal,
      loggedMealKcal: loggedMealKcal,
      remainingCalories: remainingCalories,
    );

    final List<SwapPair> pairs = _toDisplayPairs(
      filtered: filtered,
      remainingCalories: remainingCalories,
    );

    emit(
      state.copyWith(
        isLoading: false,
        rawAlternatives: _latestRaw,
        swaps: pairs,
        allFilteredOut: _latestRaw.isNotEmpty && filtered.isEmpty,
        errorKind: null,
        errorMsg: null,
      ),
    );
  }

  List<SwapPair> _toDisplayPairs({
    required List<RawAlternative> filtered,
    required int remainingCalories,
    MealRow? meal,
  }) {
    final int contextKcal = meal?.kcal ?? loggedMealKcal;
    final String originalLabel =
        meal?.name ??
        (mealDescription.isNotEmpty ? mealDescription : (mealId ?? ''));
    final String contextId = meal?.id ?? mealId ?? 'meal';
    return <SwapPair>[
      for (int i = 0; i < filtered.length; i++)
        <String, dynamic>{
          'id': '$contextId-$i-${filtered[i].name}',
          'original_name': originalLabel,
          'original_kcal': contextKcal,
          'alt_name': filtered[i].name,
          'alt_type': filtered[i].type,
          'alt_kcal': filtered[i].kcal,
          'alt_protein': filtered[i].protein,
          'savings': contextKcal - filtered[i].kcal,
          'hasFit':
              _latestGoal.isUnset || filtered[i].kcal <= remainingCalories,
        },
    ];
  }

  /// Saves the chosen alternative as a logged meal. Returns true once it is
  /// written so the screen can confirm and leave; false on any failure (the
  /// error state is set and a retry stays available).
  Future<bool> applySwap(int index) async {
    _lastAppliedIndex = index;
    final MealsRepo? repo = mealsRepo;
    if (repo == null || index < 0 || index >= state.swaps.length) return false;
    final SwapPair pair = state.swaps[index];
    final DateTime now = DateTime.now();
    final MealRow replacement = MealRow(
      id: 'swap-${now.microsecondsSinceEpoch}',
      name: pair['alt_name'] as String? ?? '',
      type: pair['alt_type'] as String? ?? mealType,
      kcal: (pair['alt_kcal'] as num?)?.round() ?? 0,
      loggedAt: now,
      dayKey: MealRow.dayKeyFor(now),
      // Without a time the ledger row shows a blank clock.
      timeText: DateFormat('HH:mm').format(now),
      // Only protein is known for an alternative; carbs and fat are not
      // estimated, so they stay 0 rather than invented.
      proteinG: (pair['alt_protein'] as num?)?.round() ?? 0,
    );
    try {
      await repo.saveMeal(replacement);
      emit(state.copyWith(errorKind: null, errorMsg: null));
      return true;
    } on Exception catch (error) {
      AppLogger.error('swap apply failed', error);
      emit(
        state.copyWith(
          errorKind: SwapErrorKind.applyFailed,
          errorMsg: 'swap_failure',
        ),
      );
      return false;
    }
  }

  Future<void> retryLastAction() async {
    if (state.errorKind == SwapErrorKind.applyFailed &&
        _lastAppliedIndex != null) {
      await applySwap(_lastAppliedIndex!);
      return;
    }
    await load();
  }

  void toggleBookmark(String pairId) {
    final Set<String> bookmarked = Set<String>.of(state.bookmarked);
    if (!bookmarked.remove(pairId)) {
      bookmarked.add(pairId);
    }
    emit(state.copyWith(bookmarked: bookmarked));
  }

  Future<void> _cancelSubscriptions() async {
    await _alternativesSub?.cancel();
    await _profileSub?.cancel();
    await _goalSub?.cancel();
    await _mealsSub?.cancel();
    await _recentSub?.cancel();
    _recentSub = null;
    _alternativesSub = null;
    _profileSub = null;
    _goalSub = null;
    _mealsSub = null;
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    return super.close();
  }
}
