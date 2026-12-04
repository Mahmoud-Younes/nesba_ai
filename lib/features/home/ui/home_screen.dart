import 'package:flutter/material.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/core/routes/app_routes.dart';
import 'package:nesba_ai/core/widgets/nes_navigation_bar.dart';
import 'package:nesba_ai/features/log/logic/log_cubit.dart';
import 'package:nesba_ai/features/log/ui/log_screen.dart';
import 'package:nesba_ai/features/onboarding/data/firebase_profile_writer.dart';
import 'package:nesba_ai/features/onboarding/logic/first_login_profile_prompt.dart';
import 'package:nesba_ai/features/review/logic/review_cubit.dart';
import 'package:nesba_ai/features/review/ui/review_screen.dart';
import 'package:nesba_ai/features/swaps/ui/swaps_screen.dart';

/// Home shell — the three gates ride an IndexedStack behind the nav bar,
/// each keeping its state alive across tab switches; every gate arrival
/// refreshes today's data from the shared source so no gate goes stale.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _promptForStats());
  }

  // First ever login: offer the stats form (save or skip) once. Every way
  // into the shell (splash, sign-in, sign-up) passes through here.
  Future<void> _promptForStats() async {
    if (!mounted) return;
    final bool shown = await runFirstLoginProfilePrompt(
      profiles: sl<ProfileRepository>(),
      openForm: () async {
        if (mounted) await context.pushName(AppRoutes.profile);
      },
      markSkipped: () => sl<FirebaseProfileWriter>().markSkipped(),
    );
    if (!shown || !mounted) return;
    // New stats can set a calorie goal; refresh both gates.
    sl<LogCubit>().loadTodayMeals();
    sl<ReviewCubit>().load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back to the app after midnight: both gates must show the new day.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    sl<ReviewCubit>().refreshIfDayChanged();
    sl<LogCubit>().loadTodayMeals();
  }

  void _goTo(int index) {
    if (index != _currentIndex) {
      appLog('tab changed: ${_tabName(index)}');
    }
    setState(() => _currentIndex = index);
    // Spec §3.1: today's data is one truth — the gate that just surfaced
    // re-reads it (a save on سجّل reaches راجع, a delete reaches back).
    if (index == 0) sl<LogCubit>().loadTodayMeals();
    if (index == 1) sl<ReviewCubit>().refreshIfDayChanged();
  }

  // G-12 «سجّلها تاني» — seed a clean log draft and jump to the gate.
  void _relogMeal(Map<String, dynamic> meal) {
    appLog('relog meal: ${meal['name']}');
    sl<LogCubit>().prefillMeal(meal['name'] as String? ?? '');
    _goTo(0);
  }

  String _tabName(int index) => switch (index) {
        0 => 'log',
        1 => 'review',
        2 => 'swaps',
        _ => 'unknown',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: IndexedStack(
        index: _currentIndex,
        children: <Widget>[
          LogScreen(onGoToReview: () => _goTo(1)),
          ReviewScreen(
            onGoToLog: () => _goTo(0),
            onRelogMeal: _relogMeal,
          ),
          SwapsScreen(onGoToLog: () => _goTo(0)),
        ],
      ),
      bottomNavigationBar: NesNavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _goTo,
      ),
    );
  }
}
