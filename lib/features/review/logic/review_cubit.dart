import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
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
    // TODO(review-data): first-run flag needs a real history source — the
    // mock keeps it false so the seeded meals show the list branch.
    @Default(false) bool isFirstRun,
    @Default(<Map<String, dynamic>>[]) List<Map<String, dynamic>> meals,
    Map<String, dynamic>? summary,

    /// Last seven days + weekly macro grams for S07.
    WeekSummary? week,

    /// Grams per macro for the day grid — null until the summary lands.
    ({int protein, int carbs, int fat})? macros,

    /// Set on load failure (states §1.5) — the screen shows the error card
    /// with retry above whatever cache survived.
    String? errorMessage,

    /// آخر فشل كتابة (حذف أو تراجع) — يُعرض بنص معتمد.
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

  Future<void> load() async {
    final bool firstRead = !_hasLoaded;
    if (firstRead) {
      emit(state.copyWith(isLoading: true));
    }
    try {
      // Both requests start together; the 600ms mock latency overlaps.
      final Future<Map<String, dynamic>> summaryFuture = _repo.todaySummary();
      final Future<List<Map<String, dynamic>>> mealsFuture = _repo.todayMeals();
      final Future<WeekSummary> weekFuture = _repo.weekSummary();
      final Map<String, dynamic> summary = await summaryFuture;
      final List<Map<String, dynamic>> meals = await mealsFuture;
      final WeekSummary week = await weekFuture;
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
      // states §1.5 review-day: error card + retry, previous cache stays.
      AppLogger.error('review load failed', error);
      emit(state.copyWith(isLoading: false, errorMessage: 'server'));
    }
  }

  /// Day/week switch — both readings come from the same load.
  void toggleMode(ReviewMode mode) {
    if (mode == state.mode) return;
    appLog('review mode -> ${mode.name}');
    emit(state.copyWith(mode: mode));
  }

  // بيانات التراجع: الوجبة وموضعها لحد ما الخادم يأكد الحذف.
  ({String id, Map<String, dynamic> row, int index})? _pendingUndo;

  /// Swipe-to-delete by id. Optimistic: the row leaves the list at once and
  /// returns if the server rejects the delete.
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

  /// Undo the latest delete. The row comes back only after the server accepts.
  Future<void> undoRemoveMeal() async {
    final pending = _pendingUndo;
    if (pending == null) return;
    try {
      await _repo.restoreMeal(pending.id);
      _pendingUndo = null;
      _insertAt(pending.index, pending.row);
    } on MealWriteException catch (e) {
      // _pendingUndo stays so the user can retry.
      emit(state.copyWith(writeError: e.error));
    }
  }

  void _insertAt(int index, Map<String, dynamic> row) {
    final List<Map<String, dynamic>> meals = List.of(state.meals)
      ..insert(index.clamp(0, state.meals.length), row);
    emit(_withMeals(state, meals).copyWith(writeError: null));
  }

  // Deletes move the day total with the list — ring, status row and today's
  // chart bar stay on the same truth as the rows (§3.1).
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

  /// Failed-row swipe/badge retry (states §1.5): pending, then ok on the mock.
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
}
