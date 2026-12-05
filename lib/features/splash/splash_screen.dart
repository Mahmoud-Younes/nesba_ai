import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/core/routes/app_routes.dart';
import 'package:nesba_ai/core/service/shared_pref/pref_keys.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/features/splash/ui/widgets/splash_wordmark.dart';

/// Splash — holds the wordmark until the real session is known, then routes.
///
/// It used to route on a fixed 1.2s timer and a local flag, which meant a
/// signed-in user could land on login, or a signed-out one on the home
/// shell, purely on timing. Now the first non-[AuthStatus.unknown] value
/// decides: Firebase emits `unknown` while it restores a persisted
/// session, and nothing is decided until that resolves.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  /// Floor, not a timeout: long enough that the wordmark is read rather
  /// than flashed. The session usually resolves well inside it.
  static const Duration _minimumHold = Duration(milliseconds: 1200);

  /// If the session never resolves — no network on a cold start, say —
  /// the user still gets a screen rather than an indefinite splash.
  static const Duration _decideBy = Duration(seconds: 5);

  StreamSubscription<AuthStatus>? _subscription;
  Timer? _fallback;
  bool _routed = false;

  @override
  void initState() {
    super.initState();
    final Future<void> held = Future<void>.delayed(_minimumHold);

    _subscription = sl<AuthSession>().status.listen((AuthStatus status) async {
      if (status == AuthStatus.unknown) return;
      await held;
      _route(signedIn: status == AuthStatus.signedIn);
    });

    _fallback = Timer(_decideBy, () {
      appLog('session unresolved at splash', level: AppLogLevel.warning);
      _route(signedIn: false);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _fallback?.cancel();
    super.dispose();
  }

  /// Signed in goes straight to the shell. Signed out sees onboarding only
  /// on a genuine first run; afterwards it is the sign-in screen.
  ///
  /// Routing never consults the profile — an account with no profile is a
  /// signed-in account, and the prompt for it belongs on the log gate.
  void _route({required bool signedIn}) {
    if (_routed || !mounted) return;
    _routed = true;
    _subscription?.cancel();
    _fallback?.cancel();

    if (signedIn) {
      appLog('cold start: signed in');
      context.pushReplacementNamed(AppRoutes.home);
      return;
    }
    final bool onboarded =
        SharedPref().getBoolean(PrefKeys.onboardingDone) ?? false;
    appLog('cold start: signed out, onboarded=$onboarded');
    context.pushReplacementNamed(
      onboarded ? AppRoutes.login : AppRoutes.onboarding,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: const Center(child: SplashWordmark()),
    );
  }
}
