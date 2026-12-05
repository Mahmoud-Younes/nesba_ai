import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/common/animations/animate_do.dart';
import 'package:nesba_ai/core/helpers/spacing.dart';
import 'package:nesba_ai/core/widgets/nes_page_header.dart';
import 'package:nesba_ai/core/widgets/nes_screen_body.dart';
import 'package:nesba_ai/features/onboarding/widgets/onboard_illustration.dart';

/// One onboarding page — a full-bleed photograph over the centred copy.
///
/// The text block is [NesPageHeader], so the first screen a user ever sees
/// is set in the same type as the sign-in screen that follows it.
class OnboardPage extends StatelessWidget {
  const OnboardPage({
    required this.title,
    required this.body,
    required this.asset,
    super.key,
  });

  final String title;
  final String body;

  /// One of the [OnboardImages] paths.
  final String asset;

  /// The share of the page the photograph takes.
  ///
  /// Half: enough for the photo to carry the page, while the copy and
  /// the call to action still read as the screen rather than a caption.
  static const double _heroFraction = 0.5;

  /// Below [_heroMin] the photo is too small to carry the page; above
  /// [_heroMax] it swamps the copy on a tablet.
  static const double _heroMin = 200;
  static const double _heroMax = 420;

  // Skips the entrance when the OS asks for reduced motion.
  Widget _fadeIn(BuildContext context, int duration, Widget child) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : CustomFadeInUp(duration: duration, child: child);

  @override
  Widget build(BuildContext context) {
    // 200% accommodation (states §5.2): the page scrolls and the
    // photograph steps aside once text scale crosses 1.6, so the copy
    // keeps the whole screen rather than being pushed off it.
    final bool largeText =
        MediaQuery.textScalerOf(context).scale(14) >= 1.6 * 14;

    // Always scrollable, so copy that outgrows its share at any text
    // scale can still be reached rather than clipped.
    final Widget copy = SingleChildScrollView(
      child: Padding(
        // The photo bleeds to both edges; only the copy is inset.
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.screenEdge.w,
          vertical: AppSpacing.s8.h,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: NesScreenBody.maxContentWidth.w,
            ),
            child: _fadeIn(
              context,
              500,
              NesPageHeader(title: title, subtitle: body, centered: true),
            ),
          ),
        ),
      ),
    );

    if (largeText) return Center(child: copy);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double heroHeight = (constraints.maxHeight * _heroFraction).clamp(
          _heroMin,
          _heroMax,
        );

        return Column(
          children: <Widget>[
            _fadeIn(
              context,
              350,
              OnboardIllustration(asset: asset, height: heroHeight),
            ),
            // The copy takes everything the photo leaves and sits
            // centred in it, so there is no dead band between the
            // words and the buttons under them.
            Expanded(child: Center(child: copy)),
          ],
        );
      },
    );
  }
}
