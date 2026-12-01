import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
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
  }) : _constraints = constraints ?? _defaultSwapConstraints,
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

  Future<void> load({String? overrideMealId}) async {
    final String? targetId = overrideMealId ?? mealId;
    if (targetId == null || targetId.isEmpty) {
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

    _alternativesSub = _repo
        .watchAlternatives(targetId)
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

    final List<RawAlternative> filtered = _constraints(
      candidates: _latestRaw,
      selectedCategories: selected,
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
  }) {
    final String originalLabel = mealDescription.isNotEmpty
        ? mealDescription
        : (mealId ?? '');
    return <SwapPair>[
      for (int i = 0; i < filtered.length; i++)
        <String, dynamic>{
          'id': '${mealId ?? 'meal'}-$i-${filtered[i].name}',
          'original_name': originalLabel,
          'original_kcal': loggedMealKcal,
          'alt_name': filtered[i].name,
          'alt_type': filtered[i].type,
          'alt_kcal': filtered[i].kcal,
          'alt_protein': filtered[i].protein,
          'savings': loggedMealKcal - filtered[i].kcal,
          'hasFit':
              _latestGoal.isUnset || filtered[i].kcal <= remainingCalories,
        },
    ];
  }

  Future<void> applySwap(int index) async {
    _lastAppliedIndex = index;
    final MealsRepo? repo = mealsRepo;
    if (repo == null || index < 0 || index >= state.swaps.length) return;
    final SwapPair pair = state.swaps[index];
    final DateTime now = DateTime.now();
    final MealRow replacement = MealRow(
      id: 'swap-${now.microsecondsSinceEpoch}',
      name: pair['alt_name'] as String? ?? '',
      type: pair['alt_type'] as String? ?? mealType,
      kcal: (pair['alt_kcal'] as num?)?.round() ?? 0,
      loggedAt: now,
      dayKey: MealRow.dayKeyFor(now),
    );
    try {
      await repo.saveMeal(replacement);
      emit(state.copyWith(errorKind: null, errorMsg: null));
    } on Exception catch (error) {
      AppLogger.error('swap apply failed', error);
      emit(
        state.copyWith(
          errorKind: SwapErrorKind.applyFailed,
          errorMsg: 'swap_failure',
        ),
      );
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

List<RawAlternative> _defaultSwapConstraints({
  required List<RawAlternative> candidates,
  required Set<RestrictionCategory> selectedCategories,
  required GoalValue goal,
  required int loggedMealKcal,
  required int remainingCalories,
}) {
  final List<({int index, RawAlternative item})> indexed =
      <({int index, RawAlternative item})>[];
  for (int i = 0; i < candidates.length; i++) {
    final RawAlternative item = candidates[i];
    final bool hasRestricted = item.contains.any(selectedCategories.contains);
    if (!hasRestricted) {
      indexed.add((index: i, item: item));
    }
  }

  indexed.sort((a, b) {
    final int cmp;
    if (goal.isUnset || remainingCalories >= loggedMealKcal) {
      cmp = (a.item.kcal - loggedMealKcal).abs().compareTo(
        (b.item.kcal - loggedMealKcal).abs(),
      );
    } else if (remainingCalories < 0) {
      cmp = a.item.kcal.compareTo(b.item.kcal);
    } else {
      final int kcalCmp = a.item.kcal.compareTo(b.item.kcal);
      cmp = kcalCmp != 0 ? kcalCmp : b.item.protein.compareTo(a.item.protein);
    }
    return cmp != 0 ? cmp : a.index.compareTo(b.index);
  });

  return indexed.map((entry) => entry.item).toList();
}
