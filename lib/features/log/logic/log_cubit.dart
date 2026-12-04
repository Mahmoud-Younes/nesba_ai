import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';
import 'package:nesba_ai/features/log/data/repos/log_repo.dart';

part 'log_cubit.freezed.dart';
part 'log_state.dart';

/// Drives the log gate: analysis timing, stale guard, save/undo and ledger.
class LogCubit extends Cubit<LogState> {
  LogCubit(this._repo) : super(const LogState());

  final LogRepo _repo;

  static const Duration _step2After = Duration(seconds: 3);
  static const Duration _step3After = Duration(seconds: 8);
  static const Duration _timeoutAfter = Duration(seconds: 45);

  Timer? _ticker;
  Timer? _midnightTimer;
  Stopwatch? _stopwatch;
  String _analyzedText = '';
  LogState? _analysisPreviousState;
  String _analysisPreviousAnalyzedText = '';
  int _requestId = 0;
  bool _inFlight = false;

  // Snapshot for the item-delete undo window (§2.4 — G-09 snackbar).
  MealItem? _removedItem;
  int? _removedIndex;
  int _resultVersion = 0;
  int? _removedAtVersion;

  // Deck §2.8: the inline disclaimer rides the first result only.
  bool _disclaimerShown = false;

  void descriptionChanged(String text) {
    final stale =
        state.status == LogStatus.result &&
        _analyzedText.isNotEmpty &&
        text.trim() != _analyzedText;
    emit(state.copyWith(description: text, isStale: stale));
  }

  Future<void> startAnalysis() async {
    final text = state.description.trim();
    // Also held off while a save writes — no orphan meal without a ledger row.
    if (text.isEmpty || _inFlight || state.isSaving) return;
    _clearError();
    _analysisPreviousState = state;
    _analysisPreviousAnalyzedText = _analyzedText;
    _inFlight = true;
    _analyzedText = text;
    final requestId = ++_requestId;
    _stopwatch = Stopwatch()..start();
    appLog('analysis started (${text.length} chars)');
    emit(
      state.copyWith(
        status: LogStatus.analyzing,
        progressStep: 1,
        elapsedSeconds: 0,
        isStale: false,
        isTimeout: false,
        savedMealId: null,
        isDetailsExpanded: false,
        error: null,
      ),
    );
    _startTicker();
    try {
      final result = await _repo.analyzeMeal(text);
      if (requestId == _requestId) resultArrived(result);
    } on Object catch (error) {
      if (requestId != _requestId) return;
      _finishAnalysis();
      _inFlight = false;
      _requestId++;
      _restoreAnalysisState(error);
    }
  }

  void cancelAnalysis() {
    if (state.status != LogStatus.analyzing) return;
    _requestId++;
    _finishAnalysis();
    _inFlight = false;
    _restoreAnalysisState(null);
  }

  /// G-12 «سجّلها تاني» — a clean draft seeded with the meal name; any
  /// in-flight or previous analysis is dropped without a Gemini call.
  void prefillMeal(String text) {
    _requestId++;
    _stopTicker();
    _stopwatch?.stop();
    _inFlight = false;
    _clearAnalysisSnapshot();
    _analyzedText = '';
    emit(
      state.copyWith(
        status: LogStatus.draft,
        description: text,
        result: null,
        progressStep: 1,
        elapsedSeconds: 0,
        isStale: false,
        isTimeout: false,
        isSaving: false,
        isDetailsExpanded: false,
        showDisclaimer: false,
        savedMealId: null,
        error: null,
      ),
    );
  }

  Future<void> reAnalyze() => startAnalysis();

  void resultArrived(AnalysisResult result) {
    final elapsed = _stopwatch?.elapsed.inSeconds ?? state.elapsedSeconds;
    _finishAnalysis();
    _inFlight = false;
    _clearAnalysisSnapshot();
    appLog(
      'analysis result: ${result.kcal} kcal in ${elapsed}s',
      level: AppLogLevel.info,
    );
    final firstResult = !_disclaimerShown;
    _disclaimerShown = true;
    _resultVersion++;
    emit(
      state.copyWith(
        status: LogStatus.result,
        result: result,
        elapsedSeconds: elapsed,
        isStale: state.description.trim() != _analyzedText,
        isTimeout: false,
        showDisclaimer: firstResult,
      ),
    );
  }

  // Re-reads today's meals when the date rolls over, so the calorie ring
  // resets even if the app sits open on this screen through midnight.
  void _scheduleMidnightReload() {
    _midnightTimer?.cancel();
    final DateTime now = DateTime.now();
    final DateTime nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      loadTodayMeals,
    );
  }

  Future<void> loadTodayMeals() async {
    // A closed cubit (signed-out session, screen gone) must not emit again.
    if (isClosed) return;
    _scheduleMidnightReload();
    _clearError();
    try {
      final rows = await _repo.todayMeals();
      final goal = await _repo.todayGoal();
      if (isClosed) return;
      emit(
        state.copyWith(
          todayMeals: rows,
          consumedKcal: _sumKcal(rows),
          goalKcal: goal,
          error: null,
        ),
      );
    } on Object catch (error) {
      if (isClosed) return;
      emit(state.copyWith(error: _asAppError(error)));
    }
  }

  /// S05 (§2.5): the button disables via [LogState.isSaving] while writing;
  /// on success the composer resets empty-expanded but the result stays
  /// stashed in state so the undo window can restore the card as it was.
  /// A timed-out result stays saveable (states §1.3) — only a missing
  /// result blocks.
  Future<void> saveMeal() async {
    final result = state.result;
    if (result == null ||
        state.status != LogStatus.result ||
        state.savedMealId != null ||
        state.isSaving) {
      return;
    }
    _clearError();
    emit(state.copyWith(isSaving: true, error: null));
    late final String mealId;
    try {
      mealId = await _repo.saveMeal(result);
    } on Object catch (error) {
      if (state.isSaving) {
        emit(state.copyWith(isSaving: false, error: _asAppError(error)));
      }
      return;
    }
    appLog('meal saved: $mealId (${result.kcal} kcal)');
    if (state.status != LogStatus.result || state.savedMealId != null) {
      emit(state.copyWith(isSaving: false));
      return;
    }
    final DateTime savedAt = DateTime.now();
    final row = <String, dynamic>{
      'id': mealId,
      'name': result.descriptionEcho,
      'type': result.mealType ?? MealRow.typeFor(savedAt, result.kcal),
      'kcal': result.kcal,
      'time': _timeLabel(savedAt),
      'loggedAt': savedAt,
      'sync': FirestoreSchema.syncOk,
    };
    final rows = [row, ...state.todayMeals];
    _analyzedText = '';
    emit(
      state.copyWith(
        status: LogStatus.saved,
        savedMealId: mealId,
        todayMeals: rows,
        consumedKcal: _sumKcal(rows),
        description: '',
        isSaving: false,
        isStale: false,
        isTimeout: false,
      ),
    );
  }

  /// Deletes the same mealId and brings the card back as it was (§2.5).
  /// A draft the user typed during the undo window is never overwritten
  /// (deck rule 8) — the restored card just comes back marked stale.
  Future<void> undoSave() async {
    final mealId = state.savedMealId;
    final result = state.result;
    if (mealId == null || result == null) return;
    _clearError();
    try {
      await _repo.undoSave(mealId);
    } on Object catch (error) {
      if (state.savedMealId == mealId && identical(state.result, result)) {
        emit(state.copyWith(error: _asAppError(error)));
      }
      return;
    }
    if (state.savedMealId != mealId) return;
    final rows = state.todayMeals.where((row) => row['id'] != mealId).toList();
    final String draft = state.description;
    final bool keepDraft =
        draft.trim().isNotEmpty && draft.trim() != result.descriptionEcho;
    final String restored = keepDraft ? draft : result.descriptionEcho;
    _analyzedText = result.descriptionEcho;
    _resultVersion++;
    emit(
      state.copyWith(
        status: LogStatus.result,
        savedMealId: null,
        todayMeals: rows,
        consumedKcal: _sumKcal(rows),
        description: restored,
        isStale: restored.trim() != result.descriptionEcho,
        isTimeout: false,
      ),
    );
  }

  /// Details toggle lives in the state, not the UI (spec §2.3).
  void toggleDetailsExpanded() =>
      emit(state.copyWith(isDetailsExpanded: !state.isDetailsExpanded));

  /// «اعتمد هذه» — the user accepts the analyzed result despite edits.
  void keepResult() => emit(state.copyWith(isStale: false));

  /// S04 apply (§2.4): swaps [updated] into the analyzed items at [index]
  /// and recomputes the meal totals.
  void applyItemCorrection(int index, MealItem updated) {
    final AnalysisResult? result = state.result;
    if (result == null || state.savedMealId != null) return;
    final List<MealItem> items = [...result.items];
    if (index < 0 || index >= items.length) return;
    items[index] = updated;
    emit(state.copyWith(result: _recalculated(result, items)));
  }

  /// §2.4 instant delete — no confirm; the undo snackbar is the screen's job.
  void removeItem(int index) {
    final AnalysisResult? result = state.result;
    if (result == null || state.savedMealId != null) return;
    final List<MealItem> items = [...result.items];
    if (index < 0 || index >= items.length) return;
    _removedItem = items[index];
    _removedIndex = index;
    _removedAtVersion = _resultVersion;
    items.removeAt(index);
    emit(state.copyWith(result: _recalculated(result, items)));
  }

  /// Undo of [removeItem] — the item returns to its old slot, but only on
  /// the same result it was removed from (a fresh analysis voids the window).
  void undoRemoveItem() {
    final MealItem? item = _removedItem;
    final int? index = _removedIndex;
    if (item == null || index == null) return;
    _removedItem = null;
    _removedIndex = null;
    final AnalysisResult? result = state.result;
    if (result == null ||
        state.savedMealId != null ||
        _resultVersion != _removedAtVersion) {
      _removedAtVersion = null;
      return;
    }
    _removedAtVersion = null;
    final List<MealItem> items = [...result.items];
    items.insert(index.clamp(0, items.length), item);
    emit(state.copyWith(result: _recalculated(result, items)));
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final elapsed = _stopwatch?.elapsed ?? Duration.zero;
      if (elapsed >= _timeoutAfter) {
        _emitTimeout();
        return;
      }
      emit(
        state.copyWith(
          elapsedSeconds: elapsed.inSeconds,
          progressStep: _stepFor(elapsed),
        ),
      );
    });
  }

  void _emitTimeout() {
    appLog(
      'analysis timed out after ${_timeoutAfter.inSeconds}s',
      level: AppLogLevel.warning,
    );
    _stopTicker();
    _stopwatch?.stop();
    _inFlight = false;
    _requestId++;
    final LogState? previous = _analysisPreviousState;
    if (previous != null &&
        previous.status == LogStatus.saved &&
        previous.savedMealId != null) {
      _analyzedText = _analysisPreviousAnalyzedText;
      _clearAnalysisSnapshot();
      emit(
        state.copyWith(
          status: LogStatus.saved,
          result: previous.result,
          savedMealId: previous.savedMealId,
          isStale: previous.isStale,
          isTimeout: false,
          isSaving: false,
          elapsedSeconds: _timeoutAfter.inSeconds,
          progressStep: 3,
          error: AppError.timeout,
        ),
      );
      return;
    }
    if (previous != null &&
        previous.status == LogStatus.result &&
        previous.result != null) {
      _analyzedText = previous.result!.descriptionEcho;
      emit(
        state.copyWith(
          status: LogStatus.result,
          result: previous.result,
          savedMealId: null,
          isStale: state.description.trim() != previous.result!.descriptionEcho,
          isTimeout: true,
          elapsedSeconds: _timeoutAfter.inSeconds,
          progressStep: 3,
        ),
      );
      _clearAnalysisSnapshot();
      return;
    }
    _clearAnalysisSnapshot();
    emit(
      state.copyWith(
        status: LogStatus.result,
        elapsedSeconds: _timeoutAfter.inSeconds,
        progressStep: 3,
        isTimeout: true,
      ),
    );
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _finishAnalysis() {
    _stopTicker();
    _stopwatch?.stop();
    _stopwatch = null;
  }

  void _restoreAnalysisState(Object? error) {
    final LogState? previous = _analysisPreviousState;
    if (previous == null) return;
    final AnalysisResult? previousResult = previous.result;
    final String? previousDescription = previousResult?.descriptionEcho;
    final bool restoreResult =
        previous.status == LogStatus.result && previousResult != null;
    final bool restoreSaved =
        previous.status == LogStatus.saved && previous.savedMealId != null;
    _analyzedText = restoreResult
        ? previousDescription!
        : _analysisPreviousAnalyzedText;
    emit(
      state.copyWith(
        status: restoreSaved
            ? LogStatus.saved
            : restoreResult
            ? LogStatus.result
            : LogStatus.draft,
        result: previousResult,
        savedMealId: restoreSaved ? previous.savedMealId : null,
        isStale: restoreResult
            ? state.description.trim() != previousDescription
            : previous.isStale,
        isTimeout: previous.isTimeout,
        isSaving: previous.isSaving,
        isDetailsExpanded: previous.isDetailsExpanded,
        progressStep: previous.progressStep,
        elapsedSeconds: previous.elapsedSeconds,
        error: error == null ? null : _asAppError(error),
      ),
    );
    _clearAnalysisSnapshot();
  }

  void _clearAnalysisSnapshot() {
    _analysisPreviousState = null;
    _analysisPreviousAnalyzedText = '';
  }

  void _clearError() {
    if (state.error != null) emit(state.copyWith(error: null));
  }

  static AppError _asAppError(Object error) =>
      error is AppError ? error : AppError.unknown;

  int _stepFor(Duration elapsed) {
    if (elapsed >= _step3After) return 3;
    if (elapsed >= _step2After) return 2;
    return 1;
  }

  int _sumKcal(List<Map<String, dynamic>> rows) =>
      rows.fold(0, (sum, row) => sum + (row['kcal'] as int? ?? 0));

  // Meal totals after an item change: kcal = Σ items, macros scale with the
  // meal kcal ratio (item macro shares are unknown at this layer — §2.4).
  // TODO(verdict): deck wants verdict/teaser recomputed too — awaits engine.
  AnalysisResult _recalculated(AnalysisResult result, List<MealItem> items) {
    final int newMealKcal = _itemsKcal(items);
    final double scale = result.kcal > 0 ? newMealKcal / result.kcal : 1.0;
    return result.copyWith(
      kcal: newMealKcal,
      proteinGrams: result.proteinGrams * scale,
      carbsGrams: result.carbsGrams * scale,
      fatGrams: result.fatGrams * scale,
      items: items,
    );
  }

  int _itemsKcal(List<MealItem> items) =>
      items.fold(0, (sum, item) => sum + item.kcal);

  String _timeLabel(DateTime time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Future<void> close() {
    _midnightTimer?.cancel();
    _stopTicker();
    _stopwatch?.stop();
    return super.close();
  }
}
