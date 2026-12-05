import 'package:nesba_ai/core/firebase/profile_repo.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/features/onboarding/logic/profile_cubit.dart';

/// Shows the stats form once, the first time an account reaches the home
/// shell. Whatever way the form is left — saved, skipped or backed out of —
/// the account is not asked again; the form stays reachable from Settings.
///
/// Returns true when the form was shown, so the caller can refresh anything
/// that depends on the answers. Never throws: the profile is optional, so a
/// failed read only means no prompt this time.
Future<bool> runFirstLoginProfilePrompt({
  required ProfileRepository profiles,
  required Future<void> Function() openForm,
  required Future<void> Function() markSkipped,
}) async {
  bool shown = false;
  try {
    if (!shouldPromptProfile(await profiles.read())) return false;
    shown = true;
    await openForm();
    // Backing out, or saving without any measurement, leaves the profile
    // looking untouched; record the answer so it is not asked again.
    if (shouldPromptProfile(await profiles.read())) await markSkipped();
  } on Object catch (error) {
    appLog('profile prompt skipped: $error', level: AppLogLevel.warning);
  }
  return shown;
}
