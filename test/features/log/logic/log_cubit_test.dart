import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/features/home/data/mock_today_data_source.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';
import 'package:nesba_ai/features/log/data/repos/log_repo.dart';
import 'package:nesba_ai/features/log/data/repos/mock_log_repo.dart';
import 'package:nesba_ai/features/log/logic/log_cubit.dart';

/// todayMeals waits for finish(), so a test can close the cubit mid-load.
class _SlowLogRepo extends MockLogRepo {
  final Completer<void> _gate = Completer<void>();

  void finish() => _gate.complete();

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async {
    await _gate.future;
    return <Map<String, dynamic>>[];
  }
}

/// analyzeMeal never resolves — the ticker keeps ticking until close().
class _NeverResolvingLogRepo implements LogRepo {
  @override
  Future<AnalysisResult> analyzeMeal(String description) =>
      Completer<AnalysisResult>().future;

  @override
  Future<String> saveMeal(AnalysisResult result) async => 'unused_id';

  @override
  Future<void> undoSave(String mealId) async {}

  @override
  Future<int> todayGoal() async => 0;

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async =>
      <Map<String, dynamic>>[];
}

/// First analysis resolves instantly, the second hangs forever.
class _HangsOnSecondLogRepo implements LogRepo {
  _HangsOnSecondLogRepo(this._first);

  final AnalysisResult _first;
  int _calls = 0;

  @override
  Future<AnalysisResult> analyzeMeal(String description) async {
    _calls++;
    if (_calls == 1) return _first;
    return Completer<AnalysisResult>().future;
  }

  @override
  Future<String> saveMeal(AnalysisResult result) async => 'unused_id';

  @override
  Future<void> undoSave(String mealId) async {}

  @override
  Future<int> todayGoal() async => 0;

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async =>
      <Map<String, dynamic>>[];
}

/// analyzeMeal resolves only when the test completes the gate.
class _GatedLogRepo implements LogRepo {
  _GatedLogRepo(this._gate);

  final Completer<AnalysisResult> _gate;

  @override
  Future<AnalysisResult> analyzeMeal(String description) => _gate.future;

  @override
  Future<String> saveMeal(AnalysisResult result) async => 'unused_id';

  @override
  Future<void> undoSave(String mealId) async {}

  @override
  Future<int> todayGoal() async => 0;

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async =>
      <Map<String, dynamic>>[];
}

const AnalysisResult _result = AnalysisResult(
  descriptionEcho: 'بيض وتوست وعصير برتقال',
  kcal: 430,
  verdict: VerdictLevel.acceptable,
  proteinGrams: 22,
  carbsGrams: 55,
  fatGrams: 13,
  items: [
    MealItem(
      name: 'بيض مسلوق',
      quantityMultiplier: 2,
      unit: MealUnit.piece,
      kcal: 156,
    ),
    MealItem(
      name: 'توست أسمر',
      quantityMultiplier: 2,
      unit: MealUnit.piece,
      kcal: 150,
      isLowConfidence: true,
    ),
    MealItem(
      name: 'عصير برتقال',
      quantityMultiplier: 1,
      grams: 248,
      unit: MealUnit.cup,
      kcal: 124,
    ),
  ],
  advice: 'الوجبة قريبة من المتوازن',
  verdictWhy: 'البروتين جيد',
);

class _ControlledLogRepo implements LogRepo {
  Object? analysisError;
  Object? saveError;
  Object? undoError;
  Object? todayMealsError;
  Object? todayGoalError;
  Completer<AnalysisResult>? analysisGate;
  List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
  int goal = 0;
  int analysisCalls = 0;
  int saveCalls = 0;
  int undoCalls = 0;
  int todayMealsCalls = 0;
  int todayGoalCalls = 0;

  @override
  Future<AnalysisResult> analyzeMeal(String description) async {
    analysisCalls++;
    if (analysisGate != null) return analysisGate!.future;
    if (analysisError case final Object error) throw error;
    return _result.copyWith(descriptionEcho: description);
  }

  @override
  Future<String> saveMeal(AnalysisResult result) async {
    saveCalls++;
    if (saveError case final Object error) throw error;
    return 'saved-meal-id';
  }

  @override
  Future<void> undoSave(String mealId) async {
    undoCalls++;
    if (undoError case final Object error) throw error;
  }

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async {
    todayMealsCalls++;
    if (todayMealsError case final Object error) throw error;
    return rows;
  }

  @override
  Future<int> todayGoal() async {
    todayGoalCalls++;
    if (todayGoalError case final Object error) throw error;
    return goal;
  }
}

// Runs the full analyze path against MockLogRepo (5s latency — crosses the 3s footnote).
// fakeAsync fakes the mock's Future.delayed and microtasks; the cubit's
// Stopwatch stays real, so the step/timeout ticks live in real-time tests.
LogCubit _analyzedCubit(FakeAsync async) {
  final cubit = LogCubit(MockLogRepo());
  cubit.descriptionChanged('بيض وتوست وعصير برتقال');
  unawaited(cubit.startAnalysis());
  async.elapse(const Duration(milliseconds: 5000));
  return cubit;
}

void main() {
  test('first analysis failure restores draft and can be retried', () async {
    final repo = _ControlledLogRepo()..analysisError = AppError.network;
    final cubit = LogCubit(repo)..descriptionChanged('first meal draft');

    await expectLater(cubit.startAnalysis(), completes);

    expect(cubit.state.status, LogStatus.draft);
    expect(cubit.state.description, 'first meal draft');
    expect(cubit.state.result, isNull);
    expect(cubit.state.error, AppError.network);
    expect(cubit.state.isTimeout, false);
    expect(cubit.state.elapsedSeconds, 0);
    expect(cubit.state.progressStep, 1);
    expect(repo.analysisCalls, 1);

    await Future<void>.delayed(const Duration(milliseconds: 1100));
    expect(cubit.state.elapsedSeconds, 0);
    expect(cubit.state.status, LogStatus.draft);

    repo.analysisError = null;
    await expectLater(cubit.startAnalysis(), completes);
    expect(cubit.state.status, LogStatus.result);
    expect(cubit.state.result?.descriptionEcho, 'first meal draft');
    expect(cubit.state.error, isNull);
    expect(repo.analysisCalls, 2);
    await cubit.close();
  });

  test('failed re-analysis keeps the previous unsaved result stale', () async {
    final repo = _ControlledLogRepo();
    final cubit = LogCubit(repo)..descriptionChanged('original meal');
    await cubit.startAnalysis();
    final previousResult = cubit.state.result;
    cubit.descriptionChanged('edited meal draft');
    repo.analysisError = AppError.malformedResponse;

    await expectLater(cubit.reAnalyze(), completes);

    expect(cubit.state.status, LogStatus.result);
    expect(cubit.state.result, same(previousResult));
    expect(cubit.state.description, 'edited meal draft');
    expect(cubit.state.isStale, true);
    expect(cubit.state.error, AppError.malformedResponse);
    expect(repo.analysisCalls, 2);

    repo.analysisError = null;
    await cubit.reAnalyze();
    expect(cubit.state.error, isNull);
    expect(cubit.state.result?.descriptionEcho, 'edited meal draft');
    expect(cubit.state.isStale, false);
    expect(repo.analysisCalls, 3);
    await cubit.close();
  });

  test(
    'failed re-analysis restores a previously saved meal unchanged',
    () async {
      final repo = _ControlledLogRepo();
      final cubit = LogCubit(repo)..descriptionChanged('saved meal');
      await cubit.startAnalysis();
      await cubit.saveMeal();
      final previousResult = cubit.state.result;
      final previousMealId = cubit.state.savedMealId;
      final previousRows = cubit.state.todayMeals;
      cubit.descriptionChanged('new meal draft');
      repo.analysisError = AppError.network;

      await expectLater(cubit.startAnalysis(), completes);

      expect(cubit.state.status, LogStatus.saved);
      expect(cubit.state.savedMealId, previousMealId);
      expect(cubit.state.result, same(previousResult));
      expect(cubit.state.description, 'new meal draft');
      expect(cubit.state.todayMeals, previousRows);
      expect(cubit.state.todayMeals, hasLength(1));
      expect(cubit.state.error, AppError.network);

      repo.analysisError = null;
      await cubit.startAnalysis();
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.savedMealId, isNull);
      expect(cubit.state.result?.descriptionEcho, 'new meal draft');
      expect(cubit.state.todayMeals, hasLength(1));
      expect(cubit.state.todayMeals.single['id'], previousMealId);
      expect(repo.saveCalls, 1);
      await cubit.close();
    },
  );

  test(
    'cancelled re-analysis restores a saved meal and drops its late result',
    () async {
      final repo = _ControlledLogRepo();
      final cubit = LogCubit(repo)..descriptionChanged('saved meal');
      await cubit.startAnalysis();
      await cubit.saveMeal();
      final previousResult = cubit.state.result;
      final previousMealId = cubit.state.savedMealId;
      final previousRows = cubit.state.todayMeals;

      cubit.descriptionChanged('new meal draft');
      final gate = Completer<AnalysisResult>();
      repo.analysisGate = gate;
      final reanalysis = cubit.startAnalysis();
      expect(cubit.state.status, LogStatus.analyzing);

      cubit.cancelAnalysis();
      expect(cubit.state.status, LogStatus.saved);
      expect(cubit.state.savedMealId, previousMealId);
      expect(cubit.state.result, same(previousResult));
      expect(cubit.state.todayMeals, previousRows);
      expect(cubit.state.description, 'new meal draft');

      await cubit.saveMeal();
      expect(repo.saveCalls, 1);
      expect(cubit.state.todayMeals, hasLength(1));

      gate.complete(_result.copyWith(descriptionEcho: 'late result'));
      await reanalysis;
      expect(cubit.state.status, LogStatus.saved);
      expect(cubit.state.savedMealId, previousMealId);
      expect(cubit.state.result, same(previousResult));
      expect(cubit.state.todayMeals, hasLength(1));
      expect(repo.saveCalls, 1);
      await cubit.close();
    },
  );

  test('cancelled re-analysis restores the previous unsaved result', () async {
    final repo = _ControlledLogRepo();
    final cubit = LogCubit(repo)..descriptionChanged('original meal');
    await cubit.startAnalysis();
    final previousResult = cubit.state.result;
    cubit.descriptionChanged('edited meal draft');
    final gate = Completer<AnalysisResult>();
    repo.analysisGate = gate;
    final reanalysis = cubit.startAnalysis();

    cubit.cancelAnalysis();
    expect(cubit.state.status, LogStatus.result);
    expect(cubit.state.savedMealId, isNull);
    expect(cubit.state.result, same(previousResult));
    expect(cubit.state.description, 'edited meal draft');
    expect(cubit.state.isStale, true);

    gate.complete(_result.copyWith(descriptionEcho: 'late result'));
    await reanalysis;
    expect(cubit.state.status, LogStatus.result);
    expect(cubit.state.result, same(previousResult));
    expect(cubit.state.isStale, true);
    await cubit.close();
  });

  test(
    'the same analysis error can be recorded again after it is cleared',
    () async {
      final repo = _ControlledLogRepo()..analysisError = AppError.network;
      final cubit = LogCubit(repo)..descriptionChanged('retry meal');
      final List<AppError?> observed = <AppError?>[];
      final subscription = cubit.stream.listen(
        (state) => observed.add(state.error),
      );

      await cubit.startAnalysis();
      expect(cubit.state.error, AppError.network);
      await cubit.startAnalysis();
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.error, AppError.network);
      expect(
        observed.where((error) => error == AppError.network),
        hasLength(2),
      );
      final int firstError = observed.indexOf(AppError.network);
      expect(observed.indexOf(null, firstError + 1), greaterThan(firstError));
      expect(observed.last, AppError.network);
      expect(repo.analysisCalls, 2);

      await subscription.cancel();
      await cubit.close();
    },
  );

  test(
    'save failure resets isSaving and retry succeeds without data loss',
    () async {
      final repo = _ControlledLogRepo()..saveError = AppError.quotaExceeded;
      final cubit = LogCubit(repo)..descriptionChanged('meal to save');
      await cubit.startAnalysis();
      final previousResult = cubit.state.result;
      final previousDescription = cubit.state.description;

      await expectLater(cubit.saveMeal(), completes);

      expect(cubit.state.isSaving, false);
      expect(cubit.state.result, same(previousResult));
      expect(cubit.state.description, previousDescription);
      expect(cubit.state.todayMeals, isEmpty);
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.error, AppError.quotaExceeded);

      repo.saveError = null;
      await cubit.saveMeal();
      expect(cubit.state.isSaving, false);
      expect(cubit.state.status, LogStatus.saved);
      expect(cubit.state.savedMealId, 'saved-meal-id');
      expect(cubit.state.todayMeals, hasLength(1));
      expect(cubit.state.todayMeals.single['id'], 'saved-meal-id');
      expect(cubit.state.todayMeals.single['sync'], 'ok');
      expect(cubit.state.error, isNull);
      expect(repo.saveCalls, 2);
      await cubit.close();
    },
  );

  test('undo failure preserves saved meal and retry succeeds', () async {
    final repo = _ControlledLogRepo()..undoError = AppError.network;
    final cubit = LogCubit(repo)..descriptionChanged('saved meal');
    await cubit.startAnalysis();
    await cubit.saveMeal();
    cubit.descriptionChanged('draft typed before undo');
    final previousResult = cubit.state.result;
    final previousRows = cubit.state.todayMeals;

    await expectLater(cubit.undoSave(), completes);

    expect(cubit.state.status, LogStatus.saved);
    expect(cubit.state.savedMealId, 'saved-meal-id');
    expect(cubit.state.result, same(previousResult));
    expect(cubit.state.description, 'draft typed before undo');
    expect(cubit.state.todayMeals, previousRows);
    expect(cubit.state.error, AppError.network);

    repo.undoError = null;
    await cubit.undoSave();
    expect(cubit.state.status, LogStatus.result);
    expect(cubit.state.savedMealId, isNull);
    expect(cubit.state.description, 'draft typed before undo');
    expect(cubit.state.todayMeals, isEmpty);
    expect(cubit.state.error, isNull);
    expect(repo.undoCalls, 2);
    await cubit.close();
  });

  test('todayMeals failure preserves previously loaded ledger data', () async {
    final repo = _ControlledLogRepo()
      ..rows = <Map<String, dynamic>>[
        <String, dynamic>{'id': 'existing', 'kcal': 120},
      ]
      ..goal = 1800;
    final cubit = LogCubit(repo);
    await cubit.loadTodayMeals();
    final previousRows = cubit.state.todayMeals;
    repo
      ..rows = <Map<String, dynamic>>[
        <String, dynamic>{'id': 'replacement', 'kcal': 900},
      ]
      ..todayMealsError = AppError.network;

    await expectLater(cubit.loadTodayMeals(), completes);

    expect(cubit.state.todayMeals, previousRows);
    expect(cubit.state.consumedKcal, 120);
    expect(cubit.state.goalKcal, 1800);
    expect(cubit.state.error, AppError.network);
    repo.todayMealsError = null;
    await cubit.loadTodayMeals();
    expect(cubit.state.todayMeals.single['id'], 'replacement');
    expect(cubit.state.error, isNull);
    await cubit.close();
  });

  test('todayGoal failure does not apply fetched rows partially', () async {
    final repo = _ControlledLogRepo()
      ..rows = <Map<String, dynamic>>[
        <String, dynamic>{'id': 'existing', 'kcal': 120},
      ]
      ..goal = 1800;
    final cubit = LogCubit(repo);
    await cubit.loadTodayMeals();
    final previousRows = cubit.state.todayMeals;
    repo
      ..rows = <Map<String, dynamic>>[
        <String, dynamic>{'id': 'replacement', 'kcal': 900},
      ]
      ..goal = 2400
      ..todayGoalError = AppError.timeout;

    await expectLater(cubit.loadTodayMeals(), completes);

    expect(repo.todayMealsCalls, 2);
    expect(repo.todayGoalCalls, 2);
    expect(cubit.state.todayMeals, previousRows);
    expect(cubit.state.consumedKcal, 120);
    expect(cubit.state.goalKcal, 1800);
    expect(cubit.state.error, AppError.timeout);
    repo.todayGoalError = null;
    await cubit.loadTodayMeals();
    expect(cubit.state.todayMeals.single['id'], 'replacement');
    expect(cubit.state.consumedKcal, 900);
    expect(cubit.state.goalKcal, 2400);
    expect(cubit.state.error, isNull);
    await cubit.close();
  });

  test(
    'progress step climbs to 2 at 3s and to 3 at 8s while analyzing',
    () async {
      final cubit = LogCubit(_NeverResolvingLogRepo());
      cubit.descriptionChanged('وجبة انتظار طويل');
      unawaited(cubit.startAnalysis());
      expect(cubit.state.status, LogStatus.analyzing);
      expect(cubit.state.progressStep, 1);
      expect(cubit.state.elapsedSeconds, 0);
      await Future<void>.delayed(const Duration(milliseconds: 3200));
      expect(cubit.state.progressStep, 2);
      expect(cubit.state.elapsedSeconds, 3);
      expect(cubit.state.isTimeout, false);
      await Future<void>.delayed(const Duration(seconds: 5));
      expect(cubit.state.progressStep, 3);
      expect(cubit.state.elapsedSeconds, 8);
      expect(cubit.state.status, LogStatus.analyzing);
      expect(cubit.state.isTimeout, false);
      await cubit.close();
    },
    timeout: Timeout(Duration(minutes: 2)),
  );

  test(
    'timeout at 45s flips isTimeout and keeps the previous result',
    () async {
      final cubit = LogCubit(_HangsOnSecondLogRepo(_result));
      cubit.descriptionChanged('وجبة تتجاوز المهلة');
      await cubit.startAnalysis(); // the first analysis resolves instantly
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.result, same(_result));
      unawaited(cubit.reAnalyze()); // this one hangs forever
      await Future<void>.delayed(const Duration(milliseconds: 3200));
      expect(cubit.state.progressStep, 2); // ticker still alive
      await Future<void>.delayed(const Duration(seconds: 5));
      expect(cubit.state.progressStep, 3);
      await Future<void>.delayed(const Duration(milliseconds: 37300));
      expect(cubit.state.isTimeout, true);
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.elapsedSeconds, 45);
      expect(cubit.state.progressStep, 3);
      expect(cubit.state.result, same(_result)); // the old result stays

      unawaited(cubit.reAnalyze());
      expect(cubit.state.status, LogStatus.analyzing);
      cubit.cancelAnalysis();
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.result, same(_result));
      expect(cubit.state.isTimeout, true);
      expect(cubit.state.elapsedSeconds, 45);
      expect(cubit.state.progressStep, 3);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(cubit.state.elapsedSeconds, 45);
      expect(cubit.state.progressStep, 3);
      await cubit.close();
    },
    timeout: Timeout(Duration(minutes: 2)),
  );

  test('startAnalysis goes analyzing then lands the mock result', () {
    fakeAsync((async) {
      final cubit = _analyzedCubit(async);
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.result?.kcal, 430);
      expect(cubit.state.result?.descriptionEcho, 'بيض وتوست وعصير برتقال');
      expect(cubit.state.result?.items.length, 3);
      expect(cubit.state.showDisclaimer, true); // first result only
      expect(cubit.state.isStale, false);
      expect(cubit.state.isTimeout, false);
      unawaited(cubit.close());
    });
  });

  test('showDisclaimer rides the first result only', () {
    fakeAsync((async) {
      final cubit = _analyzedCubit(async);
      expect(cubit.state.showDisclaimer, true);
      unawaited(cubit.reAnalyze());
      async.elapse(const Duration(milliseconds: 5000));
      expect(cubit.state.showDisclaimer, false);
      unawaited(cubit.close());
    });
  });

  test('cancelAnalysis invalidates the late result through requestId', () {
    fakeAsync((async) {
      final gate = Completer<AnalysisResult>();
      final cubit = LogCubit(_GatedLogRepo(gate));
      cubit.descriptionChanged('وجبة تُلغى');
      unawaited(cubit.startAnalysis());
      expect(cubit.state.status, LogStatus.analyzing);
      cubit.cancelAnalysis();
      expect(cubit.state.status, LogStatus.draft);
      expect(cubit.state.progressStep, 1);
      expect(cubit.state.elapsedSeconds, 0);
      expect(cubit.state.isTimeout, false);
      gate.complete(_result);
      async.flushMicrotasks();
      // the late result is dropped — the request id no longer matches
      expect(cubit.state.status, LogStatus.draft);
      expect(cubit.state.result, isNull);
      expect(cubit.state.isStale, false);
      unawaited(cubit.close());
    });
  });

  test('editing during analysis never cancels the request and lands stale', () {
    fakeAsync((async) {
      final cubit = LogCubit(MockLogRepo());
      const text = 'وجبة اختبار للتحليل';
      cubit.descriptionChanged(text);
      unawaited(cubit.startAnalysis());
      async.elapse(const Duration(milliseconds: 500));
      cubit.descriptionChanged('نص مختلف تمامًا');
      expect(cubit.state.status, LogStatus.analyzing); // request still live
      expect(cubit.state.isStale, false);
      async.elapse(const Duration(milliseconds: 4500));
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.result, isNotNull);
      expect(cubit.state.isStale, true); // arrival compares vs analyzed text
      cubit.descriptionChanged(text);
      expect(cubit.state.isStale, false);
      unawaited(cubit.close());
    });
  });

  test('stale flips off the analyzed echo and keepResult accepts the card', () {
    fakeAsync((async) {
      final cubit = _analyzedCubit(async);
      const text = 'بيض وتوست وعصير برتقال';
      cubit.descriptionChanged('كوب شاي بسكر');
      expect(cubit.state.isStale, true);
      cubit.descriptionChanged(text);
      expect(cubit.state.isStale, false);
      cubit.descriptionChanged('كوب شاي بسكر');
      expect(cubit.state.isStale, true);
      cubit.keepResult();
      expect(cubit.state.isStale, false);
      unawaited(cubit.close());
    });
  });

  test('loadTodayMeals seeds the ledger rows and consumed kcal', () {
    fakeAsync((async) {
      MockTodayDataSource.instance.reset();
      final cubit = LogCubit(MockLogRepo());
      expect(cubit.state.consumedKcal, 0);
      unawaited(cubit.loadTodayMeals());
      async.flushMicrotasks();
      expect(cubit.state.todayMeals.length, 4);
      expect(cubit.state.todayMeals[0]['id'], 'mock_meal_101');
      expect(cubit.state.consumedKcal, 1240);
      expect(cubit.state.goalKcal, 0); // CD-06 — nothing fabricated
      unawaited(cubit.close());
    });
  });

  test('saveMeal appends the meal row and resets the composer', () {
    fakeAsync((async) {
      MockTodayDataSource.instance.reset();
      final cubit = LogCubit(MockLogRepo());
      unawaited(cubit.loadTodayMeals());
      async.flushMicrotasks();
      expect(cubit.state.consumedKcal, 1240);
      cubit.descriptionChanged('بيض وتوست وعصير برتقال');
      unawaited(cubit.startAnalysis());
      async.elapse(const Duration(milliseconds: 5000));
      unawaited(cubit.saveMeal());
      expect(cubit.state.isSaving, true); // button disabled while writing
      async.elapse(const Duration(milliseconds: 400));
      expect(cubit.state.status, LogStatus.saved);
      expect(cubit.state.savedMealId, 'mock_meal_001');
      expect(cubit.state.todayMeals.length, 5);
      expect(cubit.state.todayMeals.first['id'], 'mock_meal_001');
      expect(cubit.state.todayMeals.first['name'], 'بيض وتوست وعصير برتقال');
      expect(cubit.state.todayMeals.first['kcal'], 430);
      expect(
        cubit.state.todayMeals.first['time'],
        matches(RegExp(r'^\d{2}:\d{2}$')),
      );
      expect(cubit.state.consumedKcal, 1670);
      expect(cubit.state.description, '');
      expect(cubit.state.isSaving, false);
      expect(cubit.state.isStale, false);
      unawaited(cubit.close());
    });
  });

  test('double save is guarded and leaves the ledger untouched', () {
    fakeAsync((async) {
      final cubit = LogCubit(MockLogRepo());
      cubit.descriptionChanged('بيض وتوست وعصير برتقال');
      unawaited(cubit.startAnalysis());
      async.elapse(const Duration(milliseconds: 5000));
      unawaited(cubit.saveMeal());
      async.elapse(const Duration(milliseconds: 400));
      expect(cubit.state.status, LogStatus.saved);
      unawaited(cubit.saveMeal()); // second press on the same meal is ignored
      expect(cubit.state.isSaving, false);
      async.elapse(const Duration(milliseconds: 400));
      expect(cubit.state.isSaving, false);
      expect(cubit.state.savedMealId, 'mock_meal_001');
      expect(cubit.state.todayMeals.length, 1); // no duplicate row
      expect(cubit.state.consumedKcal, 430);
      unawaited(cubit.close());
    });
  });

  test('undoSave removes the same mealId and restores the result card', () {
    fakeAsync((async) {
      MockTodayDataSource.instance.reset();
      final cubit = LogCubit(MockLogRepo());
      unawaited(cubit.loadTodayMeals());
      async.flushMicrotasks();
      cubit.descriptionChanged('بيض وتوست وعصير برتقال');
      unawaited(cubit.startAnalysis());
      async.elapse(const Duration(milliseconds: 5000));
      unawaited(cubit.saveMeal());
      async.elapse(const Duration(milliseconds: 400));
      expect(cubit.state.todayMeals.length, 5);
      unawaited(cubit.undoSave());
      async.flushMicrotasks();
      expect(cubit.state.status, LogStatus.result);
      expect(cubit.state.savedMealId, isNull);
      expect(cubit.state.todayMeals.length, 4);
      expect(
        cubit.state.todayMeals.any((row) => row['id'] == 'mock_meal_001'),
        false,
      );
      expect(cubit.state.consumedKcal, 1240);
      expect(cubit.state.description, 'بيض وتوست وعصير برتقال');
      expect(cubit.state.isStale, false);
      unawaited(cubit.close());
    });
  });

  test('applyItemCorrection swaps the item and recalculates meal kcal', () {
    final cubit = LogCubit(MockLogRepo());
    cubit.resultArrived(_result);
    final corrected = _result.items[0].copyWith(kcal: 300, isEdited: true);
    cubit.applyItemCorrection(0, corrected);
    expect(cubit.state.result?.kcal, 574); // 300 + 150 + 124
    expect(cubit.state.result?.items[0], same(corrected));
    expect(cubit.state.result?.items[0].isEdited, true);
    // macros scale with the meal ratio 574/430
    expect(cubit.state.result?.proteinGrams, closeTo(22 * 574 / 430, 0.01));
    expect(cubit.state.result?.carbsGrams, closeTo(55 * 574 / 430, 0.01));
    expect(cubit.state.result?.fatGrams, closeTo(13 * 574 / 430, 0.01));
    unawaited(cubit.close());
  });

  test('applyItemCorrection with an out-of-range index is a no-op', () {
    final cubit = LogCubit(MockLogRepo());
    cubit.resultArrived(_result);
    const stranger = MealItem(
      name: 'أرز أبيض',
      quantityMultiplier: 1,
      unit: MealUnit.cup,
      kcal: 999,
    );
    cubit.applyItemCorrection(99, stranger);
    expect(cubit.state.result?.kcal, 430);
    expect(cubit.state.result?.items.length, 3);
    unawaited(cubit.close());
  });

  test('removeItem deletes instantly and undoRemoveItem restores the slot', () {
    final cubit = LogCubit(MockLogRepo());
    cubit.resultArrived(_result);
    final toast = _result.items[1];
    cubit.removeItem(1); // toast rides index 1
    expect(cubit.state.result?.kcal, 280); // 156 + 124
    expect(cubit.state.result?.items.map((item) => item.name).toList(), [
      'بيض مسلوق',
      'عصير برتقال',
    ]);
    cubit.undoRemoveItem();
    expect(cubit.state.result?.items.length, 3);
    expect(cubit.state.result?.items[1], same(toast)); // exact old slot
    expect(cubit.state.result?.items[1].isLowConfidence, true);
    expect(cubit.state.result?.kcal, 430);
    cubit.undoRemoveItem(); // nothing left to restore
    expect(cubit.state.result?.items.length, 3);
    unawaited(cubit.close());
  });

  test('toggleDetailsExpanded flips the flag in state', () {
    final cubit = LogCubit(MockLogRepo());
    expect(cubit.state.isDetailsExpanded, false);
    cubit.toggleDetailsExpanded();
    expect(cubit.state.isDetailsExpanded, true);
    cubit.toggleDetailsExpanded();
    expect(cubit.state.isDetailsExpanded, false);
    unawaited(cubit.close());
  });
  test(
    'loadTodayMeals on a closed cubit does nothing instead of throwing',
    () async {
      final LogCubit cubit = LogCubit(MockLogRepo());
      await cubit.close();

      await cubit.loadTodayMeals();

      expect(cubit.isClosed, isTrue);
    },
  );

  test('closing while a load is in flight does not emit afterwards', () async {
    final _SlowLogRepo repo = _SlowLogRepo();
    final LogCubit cubit = LogCubit(repo);

    final Future<void> load = cubit.loadTodayMeals();
    await cubit.close();
    repo.finish();

    await load;
    expect(cubit.isClosed, isTrue);
  });
}
