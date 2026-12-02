import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_meal_mapper.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';
import 'package:nesba_ai/features/log/data/ai/gemini_meal_analyzer.dart';
import 'package:nesba_ai/features/log/data/repos/log_repo.dart';

/// Adapts the shared Firebase contracts to the log feature's existing API.
class FirebaseLogRepo implements LogRepo {
  factory FirebaseLogRepo({
    required AuthSession authSession,
    required MealsRepo mealsRepo,
    required GoalRepo goalRepo,
    required ProfileRepository profileRepository,
    GeminiMealAnalyzer? analyzer,
    String Function()? generateMealId,
    DateTime Function()? now,
  }) => FirebaseLogRepo._(
    authSession,
    mealsRepo,
    goalRepo,
    profileRepository,
    analyzer,
    generateMealId: generateMealId,
    now: now,
  );

  FirebaseLogRepo._(
    this._authSession,
    this._mealsRepo,
    this._goalRepo,
    this._profileRepository,
    this._analyzer, {
    String Function()? generateMealId,
    DateTime Function()? now,
  }) : _generateMealId = generateMealId ?? _newMealId,
       _now = now ?? DateTime.now;

  final AuthSession _authSession;
  final MealsRepo _mealsRepo;
  final GoalRepo _goalRepo;
  final ProfileRepository _profileRepository;
  final GeminiMealAnalyzer? _analyzer;
  final String Function() _generateMealId;
  final DateTime Function() _now;

  @override
  Future<AnalysisResult> analyzeMeal(String description) async {
    _requireSignedInUser();

    final profile = await _readAnalysisProfile();
    try {
      return await (_analyzer ?? GeminiMealAnalyzer()).analyze(
        description,
        restrictions: profile?.restrictions ?? const [],
        preferenceText: profile?.preferenceText ?? '',
      );
    } on AppError {
      rethrow;
    } on Object catch (error, stack) {
      appLog(
        'analysis failed: ${error.runtimeType}: $error\n$stack',
        level: AppLogLevel.error,
      );
      throw _asAnalysisAppError(error);
    }
  }

  Future<UserProfile?> _readAnalysisProfile() async {
    try {
      return await _profileRepository.read();
    } on AppError {
      rethrow;
    } on FirebaseException catch (error) {
      throw appErrorFromFirestoreCode(error.code);
    } on Object catch (error) {
      throw _asAppError(error);
    }
  }

  @override
  Future<String> saveMeal(AnalysisResult result) async {
    _requireSignedInUser();
    final DateTime loggedAt = _now();
    final String mealId = _generateMealId();
    final MealRow meal = MealRow(
      id: mealId,
      name: result.descriptionEcho,
      type: result.mealType ?? MealRow.typeFor(loggedAt, result.kcal),
      kcal: result.kcal,
      loggedAt: loggedAt,
      dayKey: MealRow.dayKeyFor(loggedAt),
      timeText: DateFormat('HH:mm').format(loggedAt),
      sync: FirestoreSchema.syncPending,
      proteinG: result.proteinGrams.round(),
      carbsG: result.carbsGrams.round(),
      fatG: result.fatGrams.round(),
      alternatives: result.alternatives,
      items: result.items
          .map((MealItem item) => item.toMap())
          .toList(growable: false),
      verdict: result.verdict.name,
      advice: result.advice,
      verdictWhy: result.verdictWhy,
    );

    try {
      final String savedId = await _mealsRepo.saveMeal(meal);
      if (savedId != mealId) throw AppError.unknown;
      return mealId;
    } on Object catch (error) {
      throw _asAppError(error);
    }
  }

  @override
  Future<void> undoSave(String mealId) async {
    _requireSignedInUser();
    try {
      await _mealsRepo.undoSave(mealId);
    } on Object catch (error) {
      throw _asAppError(error);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> todayMeals() async {
    _requireSignedInUser();
    try {
      final List<MealRow> meals = await _mealsRepo.watchTodayMeals().first;
      return meals.map(FirestoreMealMapper.toUiRow).toList();
    } on Object catch (error) {
      throw _asAppError(error);
    }
  }

  @override
  Future<int> todayGoal() async {
    _requireSignedInUser();
    try {
      final goal = await _goalRepo.readGoal();
      return goal.isUnset ? 0 : goal.kcal!;
    } on Object catch (error) {
      throw _asAppError(error);
    }
  }

  void _requireSignedInUser() {
    final String? uid = _authSession.uid;
    if (uid == null || uid.isEmpty) throw AppError.invalidCredentials;
  }

  static String _newMealId() {
    const String alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final Random random = Random.secure();
    return List<String>.generate(
      20,
      (_) => alphabet[random.nextInt(alphabet.length)],
      growable: false,
    ).join();
  }

  static AppError _asAppError(Object error) {
    if (error is AppError) return error;
    if (error is QuotaExceeded) return AppError.quotaExceeded;
    if (error is FormatException) return AppError.malformedResponse;
    if (error is FirebaseAIException) return AppError.unknown;
    if (error is FirebaseException) {
      return appErrorFromFirestoreCode(error.code);
    }
    if (error is TimeoutException) return AppError.timeout;
    if (error is SocketException) return AppError.network;
    return AppError.unknown;
  }

  static AppError _asAnalysisAppError(Object error) {
    if (error is AppError) return error;
    if (error is QuotaExceeded) return AppError.quotaExceeded;
    if (error is FormatException) return AppError.malformedResponse;
    if (error is TimeoutException) return AppError.timeout;
    if (error is SocketException) return AppError.network;
    if (error is InvalidApiKey ||
        error is ServiceApiNotEnabled ||
        error is UnsupportedUserLocation ||
        error is ServerException ||
        error is FirebaseAIException ||
        error is FirebaseAISdkException ||
        error is FirebaseException) {
      return AppError.unknown;
    }
    return AppError.unknown;
  }
}
