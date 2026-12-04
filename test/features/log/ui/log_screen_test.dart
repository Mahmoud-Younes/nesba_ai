import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/widgets/chips/sync_badge.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/repos/log_repo.dart';
import 'package:nesba_ai/features/log/logic/log_cubit.dart';
import 'package:nesba_ai/features/log/ui/log_screen.dart';

import '../../../helpers/pump_app.dart';

class _UiLogRepo implements LogRepo {
  Object? analysisError;
  Completer<AnalysisResult>? analysisGate;
  int saveCalls = 0;

  @override
  Future<AnalysisResult> analyzeMeal(String description) async {
    if (analysisGate != null) return analysisGate!.future;
    if (analysisError case final Object error) throw error;
    return AnalysisResult(
      descriptionEcho: description,
      kcal: 400,
      verdict: VerdictLevel.balanced,
      proteinGrams: 20,
      carbsGrams: 40,
      fatGrams: 10,
      items: const [],
      advice: '',
      verdictWhy: '',
    );
  }

  @override
  Future<String> saveMeal(AnalysisResult result) async {
    saveCalls++;
    return 'ui-saved-id';
  }

  @override
  Future<void> undoSave(String mealId) async {}

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async => const [];

  @override
  Future<int> todayGoal() async => 0;
}

class _UiProfileRepo implements ProfileRepository {
  @override
  Future<UserProfile?> read() async => null;

  @override
  Stream<UserProfile> watch() => const Stream<UserProfile>.empty();
}

void main() {
  late _UiLogRepo repo;
  late LogCubit cubit;

  setUp(() async {
    await sl.reset();
    repo = _UiLogRepo();
    cubit = LogCubit(repo);
    sl
      ..registerSingleton<LogCubit>(cubit)
      ..registerSingleton<ProfileRepository>(_UiProfileRepo());
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets('shows translated failure once despite unrelated state changes', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(
      tester,
      const LogScreen(),
      locale: const Locale('en'),
    );
    final String expected = tester
        .element(find.byType(LogScreen))
        .translate(AppError.network.copyKey);
    cubit.descriptionChanged('meal description');
    repo.analysisError = AppError.network;

    await expectLater(cubit.startAnalysis(), completes);
    await tester.pump();
    expect(find.text(expected), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);

    cubit.toggleDetailsExpanded();
    await tester.pump();
    expect(find.text(expected), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('shows the same failure again after it is cleared and recurs', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(
      tester,
      const LogScreen(),
      locale: const Locale('en'),
    );
    final String expected = tester
        .element(find.byType(LogScreen))
        .translate(AppError.network.copyKey);
    cubit.descriptionChanged('meal description');
    repo.analysisError = AppError.network;

    await cubit.startAnalysis();
    await tester.pump();
    expect(find.text(expected), findsOneWidget);

    await cubit.startAnalysis();
    await tester.pumpAndSettle();
    expect(find.text(expected), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('shows the Arabic translation for a network failure', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(
      tester,
      const LogScreen(),
      locale: const Locale('ar'),
    );
    const String expected = 'اكتب وصفك الآن — وسيبقى نصك حتى تعود الشبكة';
    expect(
      tester
          .element(find.byType(LogScreen))
          .translate(AppError.network.copyKey),
      expected,
    );

    cubit.descriptionChanged('meal description');
    repo.analysisError = AppError.network;
    await cubit.startAnalysis();
    await tester.pump();

    expect(find.text(expected), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets(
    'cancelled saved-meal re-analysis keeps draft without save toast',
    (WidgetTester tester) async {
      await pumpNesbaWidget(tester, const LogScreen());
      cubit.descriptionChanged('saved meal');
      await cubit.startAnalysis();
      await tester.pump();
      await cubit.saveMeal();
      await tester.pump();
      expect(cubit.state.status, LogStatus.saved);
      expect(repo.saveCalls, 1);
      expect(
        tester.widget<SyncBadge>(find.byType(SyncBadge)).status,
        SyncStatus.ok,
      );

      final BuildContext context = tester.element(find.byType(LogScreen));
      final String saveMessage = context.translate(LangKeys.saveSnackbar);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'draft during analysis',
      );
      final Completer<AnalysisResult> gate = Completer<AnalysisResult>();
      repo.analysisGate = gate;
      final Future<void> analysis = cubit.startAnalysis();
      await tester.pump();
      cubit.cancelAnalysis();
      await tester.pump();
      gate.complete(
        AnalysisResult(
          descriptionEcho: 'late result',
          kcal: 1,
          verdict: VerdictLevel.balanced,
          proteinGrams: 1,
          carbsGrams: 1,
          fatGrams: 1,
          items: const [],
          advice: '',
          verdictWhy: '',
        ),
      );
      await analysis;
      await tester.pumpAndSettle();

      expect(cubit.state.status, LogStatus.saved);
      expect(cubit.state.savedMealId, 'ui-saved-id');
      expect(cubit.state.description, 'draft during analysis');
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        'draft during analysis',
      );
      expect(find.text(saveMessage), findsNothing);
      expect(repo.saveCalls, 1);
    },
  );

  testWidgets('failed saved-meal re-analysis keeps draft without save toast', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(tester, const LogScreen());
    cubit.descriptionChanged('saved meal');
    await cubit.startAnalysis();
    await tester.pump();
    await cubit.saveMeal();
    await tester.pump();

    final BuildContext context = tester.element(find.byType(LogScreen));
    final String saveMessage = context.translate(LangKeys.saveSnackbar);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'draft after failure');
    repo.analysisError = AppError.network;

    await cubit.startAnalysis();
    await tester.pump();

    expect(cubit.state.status, LogStatus.saved);
    expect(cubit.state.savedMealId, 'ui-saved-id');
    expect(cubit.state.description, 'draft after failure');
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'draft after failure',
    );
    expect(find.text(saveMessage), findsNothing);
    expect(repo.saveCalls, 1);
  });

  testWidgets('successful save shows one save message and clears draft field', (
    WidgetTester tester,
  ) async {
    await pumpNesbaWidget(tester, const LogScreen());
    cubit.descriptionChanged('meal to save');
    await cubit.startAnalysis();
    await tester.pump();
    final String saveMessage = tester
        .element(find.byType(LogScreen))
        .translate(LangKeys.saveSnackbar);

    await cubit.saveMeal();
    await tester.pump();

    expect(cubit.state.status, LogStatus.saved);
    expect(repo.saveCalls, 1);
    expect(find.text(saveMessage), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      isEmpty,
    );
  });
}
