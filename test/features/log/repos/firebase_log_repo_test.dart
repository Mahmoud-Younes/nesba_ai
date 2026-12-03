import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/firebase/app_error.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/firestore_schema.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/firebase/meal_alternatives.dart';
import 'package:nesba_ai/core/firebase/meal_row.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/firebase/restriction_category.dart';
import 'package:nesba_ai/core/firebase/user_profile.dart';
import 'package:nesba_ai/features/log/data/ai/gemini_meal_analyzer.dart';
import 'package:nesba_ai/features/log/data/models/analysis_result.dart';
import 'package:nesba_ai/features/log/data/models/meal_item.dart';
import 'package:nesba_ai/features/log/data/repos/firebase_log_repo.dart';
import '../../../helpers/fakes/fake_repos.dart';
import '../../../helpers/fakes/test_injector.dart';

class _FirebaseAuthDouble implements FirebaseAuth {
  _FirebaseAuthDouble(this.uid);

  String? uid;
  int currentUserReads = 0;

  @override
  User? get currentUser {
    currentUserReads++;
    final String? currentUid = uid;
    return currentUid == null ? null : _UserDouble(currentUid);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UserDouble implements User {
  _UserDouble(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MealsRepo implements MealsRepo {
  List<MealRow> rows = <MealRow>[];
  MealRow? writtenMeal;
  String? returnedId;
  String? undoneId;
  Object? saveError;
  Object? undoError;
  final List<String> calls = <String>[];

  @override
  Stream<List<MealRow>> watchTodayMeals() {
    calls.add('watchTodayMeals');
    return Stream<List<MealRow>>.value(rows);
  }

  // Added when watchMealsForDays joined MealsRepo. The log track does not
  // read a week, so this only keeps the double a complete implementation
  // of the interface; it filters by key so it still behaves honestly if a
  // later test does reach for it.
  @override
  Stream<List<MealRow>> watchMealsForDays(List<String> dayKeys) {
    calls.add('watchMealsForDays');
    return Stream<List<MealRow>>.value(
      rows.where((MealRow row) => dayKeys.contains(row.dayKey)).toList(),
    );
  }

  @override
  Future<String> saveMeal(MealRow meal) async {
    calls.add('saveMeal');
    if (saveError case final Object error) throw error;
    writtenMeal = meal;
    return returnedId ?? meal.id;
  }

  @override
  Future<void> undoSave(String mealId) async {
    calls.add('undoSave');
    if (undoError case final Object error) throw error;
    undoneId = mealId;
  }

  @override
  Future<void> removeMeal(String mealId) async => throw UnimplementedError();

  @override
  Future<void> restoreMeal(String mealId) async => throw UnimplementedError();

  @override
  Future<void> retryWrite(String mealId) async => throw UnimplementedError();

  @override
  Stream<List<RawAlternative>> watchAlternatives(String mealId) =>
      throw UnimplementedError();

  @override
  Future<void> saveAlternatives(
    String mealId,
    List<RawAlternative> alternatives,
  ) async {
    calls.add('saveAlternatives');
  }
}

class _GoalRepo implements GoalRepo {
  GoalValue goal = const GoalValue();
  Object? readError;

  @override
  Future<GoalValue> readGoal() async {
    if (readError case final Object error) throw error;
    return goal;
  }

  @override
  Stream<GoalValue> watchGoal() => Stream<GoalValue>.value(goal);

  @override
  Future<void> writeGoal(GoalValue goal) async => throw UnimplementedError();
}

class _ProfileRepo implements ProfileRepository {
  UserProfile? profile;
  Object? readError;
  int reads = 0;
  int watches = 0;

  @override
  Future<UserProfile?> read() async {
    reads++;
    if (readError case final Object error) throw error;
    return profile;
  }

  @override
  Stream<UserProfile> watch() {
    watches++;
    final UserProfile? current = profile;
    return current == null
        ? const Stream<UserProfile>.empty()
        : Stream<UserProfile>.value(current);
  }
}

const AnalysisResult _result = AnalysisResult(
  descriptionEcho: 'دجاج وأرز',
  kcal: 520,
  verdict: VerdictLevel.acceptable,
  proteinGrams: 32.4,
  carbsGrams: 60.6,
  fatGrams: 12.5,
  items: <MealItem>[],
  advice: '',
  verdictWhy: '',
  alternatives: <RawAlternative>[
    RawAlternative(
      name: 'First',
      type: 'lunch',
      kcal: 400,
      protein: 21,
      contains: [],
    ),
    RawAlternative(
      name: 'Second',
      type: 'snack',
      kcal: 200,
      protein: 14,
      contains: <RestrictionCategory>[RestrictionCategory.dairy],
    ),
    RawAlternative(
      name: 'Third',
      type: 'dinner',
      kcal: 500,
      protein: 30,
      contains: <RestrictionCategory>[RestrictionCategory.soy],
    ),
  ],
);

class _FixedGenerator implements GeminiContentGenerator {
  _FixedGenerator(this.response);

  String response;
  Object? error;
  int calls = 0;
  String? prompt;

  @override
  Future<String?> generate(String value) async {
    calls++;
    prompt = value;
    if (error case final Object failure) throw failure;
    return response;
  }
}

const String _analysisJson = '''
{"kcal":520,"verdict":"acceptable","proteinGrams":32,"carbsGrams":60,"fatGrams":12,"items":[],"advice":"","verdictWhy":"","alternatives":[{"name":"First","type":"lunch","kcal":400,"protein":20,"contains":[]},{"name":"Second","type":"snack","kcal":200,"protein":0,"contains":["dairy"]},{"name":"Third","type":"dinner","kcal":500,"protein":0,"contains":["soy"]}]}
''';

void main() {
  late _MealsRepo mealsRepo;
  late _GoalRepo goalRepo;
  late _ProfileRepo profileRepo;
  late _FirebaseAuthDouble firebaseAuth;
  late FirebaseLogRepo repo;
  late _FixedGenerator generator;

  setUp(() {
    mealsRepo = _MealsRepo();
    goalRepo = _GoalRepo();
    profileRepo = _ProfileRepo()
      ..profile = const UserProfile(
        restrictions: <RestrictionCategory>[
          RestrictionCategory.gluten,
          RestrictionCategory.dairy,
        ],
        preferenceText: 'prefer mild flavors',
      );
    firebaseAuth = _FirebaseAuthDouble('user-1');
    generator = _FixedGenerator(_analysisJson);
    repo = FirebaseLogRepo(
      authSession: AuthSession(firebaseAuth),
      mealsRepo: mealsRepo,
      goalRepo: goalRepo,
      profileRepository: profileRepo,
      analyzer: GeminiMealAnalyzer(
        generator: generator,
        languageCode: () => 'ar',
      ),
      generateMealId: () => 'generated-meal-id',
      now: () => DateTime(2026, 11, 29, 12, 30),
    );
  });

  test('reads and maps today meals through the shared mapper', () async {
    final DateTime now = DateTime.now();
    final DateTime loggedAt = DateTime(now.year, now.month, now.day, 8, 15);
    mealsRepo.rows = <MealRow>[
      MealRow(
        id: 'meal-1',
        name: 'فطور',
        type: 'breakfast',
        kcal: 350,
        loggedAt: loggedAt,
        dayKey: MealRow.dayKeyFor(loggedAt),
        timeText: '08:15',
        sync: 'ok',
      ),
    ];

    final List<Map<String, dynamic>> rows = await repo.todayMeals();

    expect(mealsRepo.calls, <String>['watchTodayMeals']);
    expect(rows.single, <String, dynamic>{
      'id': 'meal-1',
      'name': 'فطور',
      'type': 'breakfast',
      'kcal': 350,
      'time': '08:15',
      'loggedAt': loggedAt,
      'protein': 0,
      'carbs': 0,
      'fat': 0,
      'items': <Map<String, dynamic>>[],
      'verdict': null,
      'advice': null,
      'verdictWhy': null,
      'sync': 'ok',
      'groupKey': 'today',
    });
    expect(firebaseAuth.currentUserReads, 1);
  });

  test('saves macros and raw alternatives with the meal in one call', () async {
    await sl.reset();
    setupTestFakes();
    addTearDown(sl.reset);
    final FakeMealsRepo sharedMealsRepo = sl<MealsRepo>() as FakeMealsRepo;
    final List<List<RawAlternative>> alternativeWrites =
        <List<RawAlternative>>[];
    final StreamSubscription<List<RawAlternative>> alternativesSubscription =
        sharedMealsRepo
            .watchAlternatives('generated-meal-id')
            .listen(alternativeWrites.add);
    addTearDown(alternativesSubscription.cancel);
    repo = FirebaseLogRepo(
      authSession: AuthSession(firebaseAuth),
      mealsRepo: sharedMealsRepo,
      goalRepo: goalRepo,
      profileRepository: profileRepo,
      analyzer: GeminiMealAnalyzer(
        generator: generator,
        languageCode: () => 'ar',
      ),
      generateMealId: () => 'generated-meal-id',
      now: () => DateTime(2026, 11, 29, 12, 30),
    );

    final String id = await repo.saveMeal(_result);

    expect(id, 'generated-meal-id');
    expect(sharedMealsRepo.rows, hasLength(1));
    final MealRow savedMeal = sharedMealsRepo.rows.single;
    expect(savedMeal.id, id);
    expect(savedMeal.name, _result.descriptionEcho);
    expect(savedMeal.kcal, _result.kcal);
    expect(savedMeal.dayKey, '2026-11-29');
    expect(savedMeal.loggedAt, DateTime(2026, 11, 29, 12, 30));
    expect(savedMeal.timeText, '12:30');
    expect(savedMeal.sync, FirestoreSchema.syncPending);
    // 12:30 and 520 kcal: estimated from the clock, not hardcoded.
    expect(savedMeal.type, 'lunch');
    expect(savedMeal.proteinG, 32);
    expect(savedMeal.carbsG, 61);
    expect(savedMeal.fatG, 13);
    final List<RawAlternative> savedAlternatives = savedMeal.alternatives;
    expect(savedAlternatives, same(_result.alternatives));
    expect(savedAlternatives, hasLength(3));
    expect(savedAlternatives[0].name, 'First');
    expect(savedAlternatives[0].protein, 21);
    expect(savedAlternatives[0].contains, isEmpty);
    expect(savedAlternatives[1].name, 'Second');
    expect(savedAlternatives[1].type, 'snack');
    expect(savedAlternatives[1].kcal, 200);
    expect(savedAlternatives[1].protein, 14);
    expect(savedAlternatives[1].contains, <RestrictionCategory>[
      RestrictionCategory.dairy,
    ]);
    expect(savedAlternatives[2].name, 'Third');
    expect(savedAlternatives[2].type, 'dinner');
    expect(savedAlternatives[2].kcal, 500);
    expect(savedAlternatives[2].protein, 30);
    expect(savedAlternatives[2].contains, <RestrictionCategory>[
      RestrictionCategory.soy,
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(alternativeWrites, isEmpty);
    expect(firebaseAuth.currentUserReads, 1);
  });

  test('saves an empty alternatives list with the meal in one call', () async {
    final String id = await repo.saveMeal(
      _result.copyWith(alternatives: <RawAlternative>[]),
    );

    expect(id, 'generated-meal-id');
    expect(mealsRepo.writtenMeal?.id, id);
    expect(mealsRepo.writtenMeal?.alternatives, isEmpty);
    expect(mealsRepo.calls, <String>['saveMeal']);
  });

  test(
    'rejects a MealsRepo result that differs from the supplied ID',
    () async {
      mealsRepo.returnedId = 'different-id';

      await expectLater(repo.saveMeal(_result), throwsA(AppError.unknown));
      expect(mealsRepo.writtenMeal?.id, 'generated-meal-id');
    },
  );

  test('undo uses the exact ID returned from the successful save', () async {
    final String savedId = await repo.saveMeal(_result);
    await repo.undoSave(savedId);

    expect(mealsRepo.undoneId, 'generated-meal-id');
    expect(firebaseAuth.currentUserReads, 2);
  });

  test(
    'reads an unset goal as zero and a configured goal as its calories',
    () async {
      expect(await repo.todayGoal(), 0);
      goalRepo.goal = const GoalValue(kcal: 1900, source: GoalSource.manual);
      expect(await repo.todayGoal(), 1900);
      expect(firebaseAuth.currentUserReads, 2);
    },
  );

  test('resolves the signed-in user for each public operation', () async {
    await repo.todayMeals();
    firebaseAuth.uid = null;

    await expectLater(repo.todayGoal(), throwsA(AppError.invalidCredentials));
    expect(firebaseAuth.currentUserReads, 2);
    expect(mealsRepo.calls, <String>['watchTodayMeals']);
  });

  test('analysis requires a user and makes one Gemini request', () async {
    final AnalysisResult result = await repo.analyzeMeal('meal');
    expect(result.descriptionEcho, 'meal');
    expect(result.alternatives, hasLength(3));
    expect(generator.calls, 1);
    expect(generator.prompt, contains('Arabic'));
    expect(generator.prompt, contains('gluten, dairy'));
    expect(generator.prompt, contains('prefer mild flavors'));
    expect(generator.prompt, contains('unverified'));
    expect(profileRepo.reads, 1);
    expect(profileRepo.watches, 0);
    expect(firebaseAuth.currentUserReads, 1);

    firebaseAuth.uid = null;
    await expectLater(
      repo.analyzeMeal('meal'),
      throwsA(AppError.invalidCredentials),
    );
    expect(firebaseAuth.currentUserReads, 2);
    expect(profileRepo.reads, 1);
    expect(generator.calls, 1);
  });

  test(
    'a missing profile contributes empty restriction and preference context',
    () async {
      profileRepo.profile = null;

      await repo.analyzeMeal('meal');

      expect(generator.prompt, contains('categories are: none'));
      expect(generator.prompt, contains('preference is: None.'));
      expect(profileRepo.reads, 1);
    },
  );

  test('maps profile read failures safely before calling Gemini', () async {
    profileRepo.readError = StateError('private profile detail');

    await expectLater(repo.analyzeMeal('meal'), throwsA(AppError.unknown));

    expect(generator.calls, 0);
    expect(profileRepo.reads, 1);
  });

  test('maps Firestore profile read codes with the shared converter', () async {
    const List<(String, AppError)> cases = <(String, AppError)>[
      ('permission-denied', AppError.permissionDenied),
      ('unavailable', AppError.network),
      ('deadline-exceeded', AppError.timeout),
      ('resource-exhausted', AppError.quotaExceeded),
    ];

    for (final (String code, AppError expected) in cases) {
      profileRepo.readError = FirebaseException(
        plugin: 'cloud_firestore',
        code: code,
      );

      await expectLater(repo.analyzeMeal('meal'), throwsA(expected));
      expect(generator.calls, 0);
    }
    expect(profileRepo.reads, cases.length);
  });

  test('preserves AppError thrown by profile read', () async {
    profileRepo.readError = AppError.permissionDenied;

    await expectLater(
      repo.analyzeMeal('meal'),
      throwsA(AppError.permissionDenied),
    );

    expect(profileRepo.reads, 1);
    expect(generator.calls, 0);
  });

  test('maps repository failures to safe shared errors', () async {
    mealsRepo.saveError = TimeoutException('private detail');

    await expectLater(repo.saveMeal(_result), throwsA(AppError.timeout));
    expect('$AppError.timeout'.contains('private detail'), isFalse);
    expect(mealsRepo.calls, <String>['saveMeal']);
    expect(mealsRepo.writtenMeal, isNull);
  });

  test(
    'maps Gemini failures without retrying and preserves AppError',
    () async {
      final List<(Object, AppError)> cases = <(Object, AppError)>[
        (QuotaExceeded('private detail'), AppError.quotaExceeded),
        (const FormatException('private detail'), AppError.malformedResponse),
        (TimeoutException('private detail'), AppError.timeout),
        (const SocketException('private detail'), AppError.network),
        (InvalidApiKey('private detail'), AppError.unknown),
        (ServiceApiNotEnabled('projects/test-project'), AppError.unknown),
        (UnsupportedUserLocation(), AppError.unknown),
        (ServerException('private detail'), AppError.unknown),
        (FirebaseAIException('private detail'), AppError.unknown),
        (FirebaseAISdkException('private detail'), AppError.unknown),
        (
          FirebaseException(plugin: 'firebase_ai', code: 'unavailable'),
          AppError.unknown,
        ),
        (AppError.timeout, AppError.timeout),
      ];

      for (var index = 0; index < cases.length; index++) {
        final (Object error, AppError expected) = cases[index];
        generator.error = error;

        await expectLater(repo.analyzeMeal('meal'), throwsA(expected));
        expect(generator.calls, index + 1);
      }
      expect(profileRepo.reads, cases.length);
    },
  );

  test(
    'maps malformed JSON and non-finite numbers to malformedResponse',
    () async {
      generator.response = '{not-json';
      await expectLater(
        repo.analyzeMeal('meal'),
        throwsA(AppError.malformedResponse),
      );
      expect(generator.calls, 1);

      generator.response = _analysisJson.replaceFirst(
        '"proteinGrams":32',
        '"proteinGrams":1e999',
      );
      await expectLater(
        repo.analyzeMeal('meal'),
        throwsA(AppError.malformedResponse),
      );
      expect(generator.calls, 2);
    },
  );
}
