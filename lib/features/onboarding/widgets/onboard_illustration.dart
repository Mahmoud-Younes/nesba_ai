import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/style/theme/app_radius.dart';

/// The three onboarding photographs, one per page.
///
/// Square crops so the hero can be cut to any height without the subject
/// drifting out of frame.
abstract final class OnboardImages {
  static const String base = 'assets/images/onboarding';

  /// Page 1 — a single breakfast bowl: one meal, described in a sentence.
  static const String describe = '$base/onboard_describe.png';

  /// Page 2 — a bowl mid-assembly, portions still being adjusted.
  static const String adjust = '$base/onboard_adjust.png';

  /// Page 3 — three meals in a row: a whole day at a glance.
  static const String day = '$base/onboard_day.png';
}

/// Onboarding hero — a full-bleed photograph that melts into the page.
///
/// The photographs are bright and hard-edged, so two things stop them
/// reading as a rectangle pasted onto the screen: the bottom corners are
/// cut on the hero radius, and the lower third fades into
/// [ColorScheme.surface] so the seam disappears in either theme.
///
/// [FilterQuality.high] rather than the default: the shipped files are
/// small, so the resample is doing real work. Dropping larger files in
/// at the same paths sharpens the hero with no change here.
class OnboardIllustration extends StatelessWidget {
  const OnboardIllustration({
    required this.asset,
    required this.height,
    super.key,
  });

  final String asset;

  /// Measured by the page against the space it actually has, rather than
  /// fixed here, so a short screen is not swamped by the photo.
  final double height;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.extraLarge.r),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Shows through while the image decodes, and at the edges on a
            // screen wider than the crop — never a flash of bare surface.
            ColoredBox(color: scheme.primaryContainer),
            Image.asset(
              asset,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              // The title and body carry the meaning; the photo repeats
              // it, so announcing it would only double the page up.
              excludeFromSemantics: true,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const <double>[0.55, 1],
                  colors: <Color>[
                    scheme.surface.withValues(alpha: 0),
                    scheme.surface,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
