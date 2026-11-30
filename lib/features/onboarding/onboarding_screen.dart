import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/common/animations/animate_do.dart';
import 'package:nesba_ai/core/common/widgets/text_app.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/helpers/spacing.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/routes/app_routes.dart';
import 'package:nesba_ai/core/service/shared_pref/pref_keys.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/core/style/fonts/app_type_scale.dart';
import 'package:nesba_ai/core/style/fonts/font_weight_helper.dart';
import 'package:nesba_ai/core/widgets/nes_screen_body.dart';
import 'package:nesba_ai/features/onboarding/widgets/onboard_page.dart';

/// Onboarding — three swiped pages, dots + skip/start pinned at the bottom.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _pageCount = 3;

  // viewportFraction 1 — no peeking neighbor pages.
  final PageController _controller = PageController(viewportFraction: 1);
  int _current = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _current == _pageCount - 1;

  /// Advances one page, matching what a swipe would do so the two ways
  /// through the carousel cannot disagree. On the last page there is
  /// nowhere further to go, so it finishes instead.
  Future<void> _next() async {
    if (_isLast) return _finishOnboarding();
    await _controller.nextPage(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  /// Marks first-run done, then lands where the session says it should.
  ///
  /// Not always login: someone who is already signed in and reinstalls,
  /// or clears the flag, would otherwise be sent to a sign-in screen for
  /// an account they are already in.
  Future<void> _finishOnboarding() async {
    await SharedPref().setBoolean(PrefKeys.onboardingDone, true);
    if (!mounted) return;
    final bool signedIn = sl<AuthSession>().uid != null;
    context.pushReplacementNamed(signedIn ? AppRoutes.home : AppRoutes.login);
  }

  // Skips the entrance when the OS asks for reduced motion.
  Widget _fadeIn(BuildContext context, int duration, Widget child) =>
      MediaQuery.disableAnimationsOf(context)
      ? child
      : CustomFadeInUp(duration: duration, child: child);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _pages(context)),
            _fadeIn(context, 700, _bottom(context)),
          ],
        ),
      ),
    );
  }

  // Swipe-only navigation — no programmatic page animation.
  Widget _pages(BuildContext context) {
    return PageView.builder(
      controller: _controller,
      itemCount: _pageCount,
      onPageChanged: (int index) => setState(() => _current = index),
      itemBuilder: (BuildContext context, int index) {
        final (:icon, :title, :body) = _pageContent(context, index);
        return OnboardPage(icon: icon, title: title, body: body);
      },
    );
  }

  // Page copy — onboard_title_1..3 · onboard_body_1..3.
  ({IconData icon, String title, String body}) _pageContent(
    BuildContext context,
    int index,
  ) => switch (index) {
    0 => (
      icon: Icons.restaurant_menu,
      title: context.translate(LangKeys.onboardTitle1),
      body: context.translate(LangKeys.onboardBody1),
    ),
    1 => (
      icon: Icons.edit_note,
      title: context.translate(LangKeys.onboardTitle2),
      body: context.translate(LangKeys.onboardBody2),
    ),
    _ => (
      icon: Icons.donut_large,
      title: context.translate(LangKeys.onboardTitle3),
      body: context.translate(LangKeys.onboardBody3),
    ),
  };

  // Dots + actions under the pages, on the same measure as the pages so
  // the CTA does not stretch the full width of a tablet.
  Widget _bottom(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenEdge.w,
        AppSpacing.s8.h,
        AppSpacing.screenEdge.w,
        AppSpacing.screenEdge.h,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: NesScreenBody.maxContentWidth.w,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _dots(context),
              verticalSpace(AppSpacing.s16),
              _actions(context),
            ],
          ),
        ),
      ),
    );
  }

  // Active dot paints primary, the rest outlineVariant.
  Widget _dots(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Duration duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    return Semantics(
      label: context
          .translate(LangKeys.onboardPageSemantics)
          .replaceAll('{index}', '${_current + 1}')
          .replaceAll('{count}', '$_pageCount'),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          for (int i = 0; i < _pageCount; i++)
            AnimatedContainer(
              duration: duration,
              width: 8.w,
              height: 8.w,
              margin: EdgeInsets.symmetric(horizontal: 4.w),
              decoration: BoxDecoration(
                color: i == _current ? scheme.primary : scheme.outlineVariant,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }

  /// Skip beside a primary button that advances.
  ///
  /// Skip stays on every page, including the last: leaving should not
  /// become harder the further in you are. The primary button reads
  /// "Next" while there is a page to go to and "Get started" on the
  /// last, so its label always matches what pressing it does.
  Widget _actions(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        TextButton(
          key: const ValueKey<String>('onboard-skip'),
          onPressed: _finishOnboarding,
          style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
          child: TextApp(
            text: context.translate(LangKeys.onboardSkip),
            theme: context.textStyle.copyWith(
              fontSize: AppTypeScale.labelLarge.sp,
              fontWeight: FontWeightHelper.semiBold,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        horizontalSpace(AppSpacing.s12),
        Expanded(
          // Intrinsic height with the theme's 48dp floor — no tight box
          // clipping at 200% text scale (states §5.2).
          child: FilledButton(
            key: const ValueKey<String>('onboard-next'),
            onPressed: _next,
            style: FilledButton.styleFrom(shape: const StadiumBorder()),
            child: TextApp(
              text: context.translate(
                _isLast ? LangKeys.onboardCta : LangKeys.onboardNext,
              ),
              theme: context.textStyle.copyWith(
                fontSize: AppTypeScale.labelLarge.sp,
                fontWeight: FontWeightHelper.semiBold,
                color: scheme.onPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
