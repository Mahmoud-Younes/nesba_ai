import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/style/theme/app_radius.dart';

/// The three onboarding photographs, one per page.
///
/// Centred subjects on 1200px crops, so the hero can be cut to any
/// height without the bowls drifting out of frame. JPEG rather than
/// PNG: they are photographs with no transparency, and the same three
/// images as PNG weigh seven megabytes against this set's three
/// quarters of one.
abstract final class OnboardImages {
  static const String base = 'assets/images/onboarding';

  /// Page 1 — a single breakfast bowl: one meal, described in a sentence.
  static const String describe = '$base/onboard_describe.jpg';

  /// Page 2 — a bowl mid-assembly, portions still being adjusted.
  static const String adjust = '$base/onboard_adjust.jpg';

  /// Page 3 — three meals in a row: a whole day at a glance.
  static const String day = '$base/onboard_day.jpg';
}

/// Onboarding hero — a full-bleed photograph that melts into the page.
///
/// The photographs are bright and hard-edged, so two things stop them
/// reading as a rectangle pasted onto the screen: the bottom corners are
/// cut on the hero radius, and the lower third fades into
/// [ColorScheme.surface] so the seam disappears in either theme.
///
/// [FilterQuality.high] rather than the default: the crops are larger
/// than the band they are drawn into on every phone, so every device
/// downsamples, and the cheap filter shimmers on the fine detail these
/// photographs are full of.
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
