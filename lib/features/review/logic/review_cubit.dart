import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/features/review/data/models/week_summary.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';

part 'review_cubit.freezed.dart';

/// day/week surface of the review gate (spec §2.6/§2.7).
enum ReviewMode { day, week }

@freezed
abstract class ReviewState with _$ReviewState {
  const factory ReviewState({
    @Default(ReviewMode.day) ReviewMode mode,
    @Default(false) bool isLoading,
    @Default(false) bool isFirstRun,
    @Default(<Map<String, dynamic>>[]) List<Map<String, dynamic>> meals,
    Map<String, dynamic>? summary,
    WeekSummary? week,
    ({int protein, int carbs, int fat})? macros,
    String? errorMessage,
    AppError? writeError,
  }) = _ReviewState;
}

/// Drives the review gate: day ring + macros + full meals list, and the
/// day/week switch (S06/S07, spec §2.6).
class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit(this._repo) : super(const ReviewState());

  final ReviewRepo _repo;

  // Skeleton rides the first read only — later loads swap in place.
  bool _hasLoaded = false;

  StreamSubscription<List<MealRow>>? _todaySub;
  Timer? _midnightTimer;

  // Day the live subscription was opened for. The repo pins its query to
  // "today" at subscribe time, so a stream left open overnight keeps
  // serving yesterday's meals unless it is re-opened.
  String? _liveDayKey;

  /// Subscribes to the live day source: a save or delete anywhere reloads
  /// the gate without a tab change. Re-opens itself at midnight so the day
  /// ring, macros and meals reset when the date rolls over.
  void watchLive() {
    _todaySub?.cancel();
    _liveDayKey = MealRow.dayKeyFor(DateTime.now());
    _todaySub = _repo.watchTodayMeals().listen(
      (_) => load(),
      // Signing out revokes read access while this listener is still open
      // (permission-denied); the gate is about to close, so just note it.
      onError: (Object error) => appLog(
        'review live stream ended: $error',
        level: AppLogLevel.warning,
      ),
    );
    _scheduleMidnightRefresh();
  }

  /// Cheap guard for moments the timer can miss (app resumed after the
  /// device slept, a tab arrival): re-opens the stream if the date moved.
  void refreshIfDayChanged() {
    if (_liveDayKey == null) return;
    if (MealRow.dayKeyFor(DateTime.now()) == _liveDayKey) return;
    appLog('review: day changed, reopening live source');
    watchLive();
    load();
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();
    final DateTime now = DateTime.now();
    final DateTime nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      refreshIfDayChanged,
    );
  }

  Future<void> load() async {
    if (isClosed) return;
    final bool firstRead = !_hasLoaded;
    if (firstRead) {
      emit(state.copyWith(isLoading: true));
    }
    try {
      final Future<Map<String, dynamic>> summaryFuture = _repo.todaySummary();
      final Future<List<Map<String, dynamic>>> mealsFuture = _repo.todayMeals();
      final Future<WeekSummary> weekFuture = _repo.weekSummary();
      final Map<String, dynamic> summary = await summaryFuture;
      final List<Map<String, dynamic>> meals = await mealsFuture;
      final WeekSummary week = await weekFuture;
      if (isClosed) return;
      _hasLoaded = true;
      appLog('review loaded: ${meals.length} meals, ${week.days.length} days');
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: null,
          summary: summary,
          week: week,
          macros: (
          protein: (summary['protein'] as num? ?? 0).toInt(),
          carbs: (summary['carbs'] as num? ?? 0).toInt(),
          fat: (summary['fat'] as num? ?? 0).toInt(),
          ),
          meals: meals,
        ),
      );
    } on Exception catch (error) {
      AppLogger.error('review load failed', error);
      if (isClosed) return;
      emit(state.copyWith(isLoading: false, errorMessage: 'server'));
    }
  }

  void toggleMode(ReviewMode mode) {
    if (mode == state.mode) return;
    appLog('review mode -> ${mode.name}');
    emit(state.copyWith(mode: mode));
  }

  ({String id, Map<String, dynamic> row, int index})? _pendingUndo;

  Future<void> removeMeal(String mealId) async {
    final int index = state.meals.indexWhere(
          (Map<String, dynamic> m) => m['id'] == mealId,
    );
    if (index < 0) return;
    final Map<String, dynamic> row = state.meals[index];
    _pendingUndo = (id: mealId, row: row, index: index);

    emit(
      _withMeals(
        state,
        List.of(state.meals)..removeAt(index),
      ).copyWith(writeError: null),
    );

    try {
      await _repo.removeMeal(mealId);
    } on MealWriteException catch (e) {
      _pendingUndo = null;
      _insertAt(index, row);
      emit(state.copyWith(writeError: e.error));
    }
  }

  Future<void> undoRemoveMeal() async {
    final pending = _pendingUndo;
    if (pending == null) return;
    try {
      await _repo.restoreMeal(pending.id);
      _pendingUndo = null;
      _insertAt(pending.index, pending.row);
    } on MealWriteException catch (e) {
      emit(state.copyWith(writeError: e.error));
    }
  }

  void _insertAt(int index, Map<String, dynamic> row) {
    // The live stream may already have brought the restored meal back (a
    // write notifies listeners before its own future completes). Adding it
    // again would show the meal twice, with two rows sharing one widget key.
    final bool alreadyListed = state.meals.any(
      (Map<String, dynamic> m) => m['id'] == row['id'],
    );
    if (alreadyListed) {
      emit(state.copyWith(writeError: null));
      return;
    }
    final List<Map<String, dynamic>> meals = List.of(state.meals)
      ..insert(index.clamp(0, state.meals.length), row);
    emit(_withMeals(state, meals).copyWith(writeError: null));
  }

  ReviewState _withMeals(ReviewState base, List<Map<String, dynamic>> meals) {
    final int consumed = meals.fold<int>(
      0,
          (int sum, Map<String, dynamic> row) =>
      sum + ((row['kcal'] as num? ?? 0).toInt()),
    );
    final Map<String, dynamic>? summary = base.summary == null
        ? null
        : (Map<String, dynamic>.of(base.summary!)..['consumed'] = consumed);
    final WeekSummary? week = base.week;
    WeekSummary? nextWeek;
    if (week != null && week.days.isNotEmpty) {
      final List<WeekDay> days = List.of(week.days);
      days[days.length - 1] = WeekDay(date: days.last.date, kcal: consumed);
      nextWeek = WeekSummary(
        days: days,
        proteinGrams: week.proteinGrams,
        carbsGrams: week.carbsGrams,
        fatGrams: week.fatGrams,
      );
    }
    return base.copyWith(meals: meals, summary: summary, week: nextWeek);
  }

  Future<void> retrySync(Map<String, dynamic> meal) async {
    final String id = meal['id'] as String? ?? '';
    final int index = state.meals.indexWhere(
          (Map<String, dynamic> m) => m['id'] == id,
    );
    if (index < 0 || state.meals[index]['sync'] != 'failed') return;
    _patchRow(id, sync: 'pending');
    await Future<void>.delayed(const Duration(milliseconds: 800));
    _patchRow(id, sync: 'ok');
  }

  void _patchRow(String id, {required String sync}) {
    final List<Map<String, dynamic>> meals = List.of(state.meals);
    final int index = meals.indexWhere(
          (Map<String, dynamic> m) => m['id'] == id,
    );
    if (index < 0) return;
    meals[index] = Map<String, dynamic>.of(meals[index])..['sync'] = sync;
    emit(state.copyWith(meals: meals));
  }

  @override
  Future<void> close() {
    _midnightTimer?.cancel();
    _todaySub?.cancel();
    return super.close();
  }
}