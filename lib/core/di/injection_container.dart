import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:nesba_ai/core/app/app_cubit/app_cubit.dart';
import 'package:nesba_ai/core/firebase/auth_repo.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/meals_repo.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/features/auth/data/repos/firebase_auth_repo.dart';
import 'package:nesba_ai/features/auth/data/repos/google_auth_strategy.dart';
import 'package:nesba_ai/features/home/data/firebase_meals_repo.dart';
import 'package:nesba_ai/features/log/data/repos/firebase_log_repo.dart';
import 'package:nesba_ai/features/log/data/repos/log_repo.dart';
import 'package:nesba_ai/features/log/logic/log_cubit.dart';
import 'package:nesba_ai/features/login/logic/login_cubit.dart';
import 'package:nesba_ai/features/onboarding/data/firebase_goal_reader.dart';
import 'package:nesba_ai/features/onboarding/data/firebase_profile_repo.dart';
import 'package:nesba_ai/features/onboarding/data/firebase_profile_writer.dart';
import 'package:nesba_ai/features/onboarding/logic/profile_cubit.dart';
import 'package:nesba_ai/features/review/data/repos/firebase_review_repo.dart';
import 'package:nesba_ai/features/review/data/repos/review_repo.dart';
import 'package:nesba_ai/features/review/logic/review_cubit.dart';
import 'package:nesba_ai/features/settings/data/repos/firebase_goal_repo.dart';
import 'package:nesba_ai/features/sign_up/logic/sign_up_cubit.dart';
import 'package:nesba_ai/features/swaps/data/repos/swap_repo.dart';
import 'package:nesba_ai/features/swaps/logic/swap_cubit.dart';

final GetIt sl = GetIt.instance;

Future<void> setupInjector() async {
  await _initCore();
  await _initLog();
  await _initReview();
  await _initSwaps();
  await _initLogin();
  await _initSignUp();
}

Future<void> _initCore() async {
  final navigatorKey = GlobalKey<NavigatorState>();

  sl
    ..registerFactory(AppCubit.new)
    ..registerSingleton<GlobalKey<NavigatorState>>(navigatorKey)
    ..registerLazySingleton<AuthSession>(
          () => AuthSession(FirebaseAuth.instance),
    )
    ..registerLazySingleton<GoogleAuthStrategy>(GoogleAuthStrategy.new)
    ..registerLazySingleton<AuthRepo>(
          () => FirebaseAuthRepo(sl<AuthSession>(), sl<GoogleAuthStrategy>()),
    )
    ..registerLazySingleton<MealsRepo>(
          () => FirebaseMealsRepo(FirebaseFirestore.instance, sl<AuthSession>()),
    )
    ..registerLazySingleton<GoalRepo>(
          () => FirebaseGoalRepo(authSession: sl<AuthSession>()),
    )
    ..registerLazySingleton<ProfileRepository>(
          () => FirebaseProfileRepo(sl<AuthSession>()),
    )
    ..registerLazySingleton<FirebaseProfileWriter>(
          () => FirebaseProfileWriter(sl<AuthSession>()),
    )
    ..registerLazySingleton<FirebaseGoalReader>(
          () => FirebaseGoalReader(sl<AuthSession>()),
    )
    ..registerFactory<ProfileCubit>(
          () => ProfileCubit(
        sl<ProfileRepository>(),
        sl<FirebaseProfileWriter>(),
        sl<FirebaseGoalReader>(),
      ),
    );
}

Future<void> _initLog() async {
  sl
    ..registerLazySingleton<LogRepo>(
          () => FirebaseLogRepo(
        authSession: sl<AuthSession>(),
        mealsRepo: sl<MealsRepo>(),
        goalRepo: sl<GoalRepo>(),
        profileRepository: sl<ProfileRepository>(),
      ),
    )
  // Singletons so the shell can refresh today's data on every gate
  // arrival while the IndexedStack keeps one instance alive.
    ..registerLazySingleton<LogCubit>(() => LogCubit(sl<LogRepo>()));
}

Future<void> _initReview() async {
  sl
    ..registerLazySingleton<ReviewRepo>(
          () => FirebaseReviewRepo(sl<MealsRepo>(), sl<GoalRepo>()),
    )
    ..registerLazySingleton<ReviewCubit>(() {
      final ReviewCubit cubit = ReviewCubit(sl<ReviewRepo>());
      cubit.watchLive();
      return cubit;
    });
}

Future<void> _initSwaps() async {
  sl
    ..registerLazySingleton<SwapRepo>(() => MealsSwapRepo(sl<MealsRepo>()))
    ..registerFactory<SwapCubit>(
      () => SwapCubit(
        sl<SwapRepo>(),
        mealsRepo: sl<MealsRepo>(),
        profileRepo: sl<ProfileRepository>(),
        goalRepo: sl<GoalRepo>(),
      ),
    );
}

Future<void> _initLogin() async {
  sl.registerFactory<LoginCubit>(() => LoginCubit(sl<AuthRepo>()));
}

Future<void> _initSignUp() async {
  sl.registerFactory<SignUpCubit>(() => SignUpCubit(sl<AuthRepo>()));
}