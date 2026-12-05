import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:nesba_ai/core/common/widgets/text_app.dart';
import 'package:nesba_ai/core/di/injection_container.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/firebase/auth_session.dart';
import 'package:nesba_ai/core/firebase/goal_cache_key.dart';
import 'package:nesba_ai/core/firebase/goal_repo.dart';
import 'package:nesba_ai/core/firebase/goal_state.dart';
import 'package:nesba_ai/core/firebase/goal_value.dart';
import 'package:nesba_ai/core/helpers/app_logger.dart';
import 'package:nesba_ai/core/helpers/spacing.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/service/shared_pref/shared_pref.dart';
import 'package:nesba_ai/core/style/fonts/app_type_scale.dart';
import 'package:nesba_ai/core/style/fonts/font_weight_helper.dart';
import 'package:nesba_ai/core/widgets/nes_section_card.dart';

/// Daily goal card: displays the current goal estimate, its source
/// (`calculated` or `manual`), and saves explicit manual edits through
/// [GoalRepo]. Cache reads use the per-user key from [goalCacheKey].
class GoalCard extends StatefulWidget {
  const GoalCard({this.goalRepo, this.authSession, super.key});

  final GoalRepo? goalRepo;
  final AuthSession? authSession;

  @override
  State<GoalCard> createState() => GoalCardState();
}

class GoalCardState extends State<GoalCard> {
  late final TextEditingController _controller;
  StreamSubscription<GoalValue>? _goalSub;

  int? _goal;
  GoalSource? _source;

  GoalRepo get _repo => widget.goalRepo ?? sl<GoalRepo>();

  @override
  void initState() {
    super.initState();
    _hydrateFromUserScopedCache();
    _controller = TextEditingController(text: _goal == null ? '' : '$_goal');
    _bindGoal();
  }

  void _hydrateFromUserScopedCache() {
    final AuthSession? session =
        widget.authSession ??
        (sl.isRegistered<AuthSession>() ? sl<AuthSession>() : null);
    final String? uid = session?.uid;
    if (uid == null || uid.isEmpty) return;

    final String? cached = SharedPref().getString(goalCacheKey(uid));
    if (cached == null || cached.isEmpty) return;

    final List<String> parts = cached.split(':');
    final int? kcal = int.tryParse(parts.first);
    if (kcal == null || kcal <= 0) return;

    _goal = kcal;
    _source = parts.length > 1 && parts[1] == 'calculated'
        ? GoalSource.calculated
        : GoalSource.manual;
  }

  void _bindGoal() {
    _goalSub = _repo.watchGoal().listen(
      (GoalValue value) {
        if (!mounted) return;
        final GoalState state = goalStateOf(value);
        setState(() {
          if (state == GoalState.unset) {
            _goal = null;
            _source = null;
            _controller.text = '';
          } else {
            _goal = value.kcal;
            _source = value.source;
            _controller.text = '${value.kcal}';
          }
        });
      },
      onError: (Object error) {
        // Signing out from this screen revokes read access while the listener
        // is still open (permission-denied). Keep the last shown goal instead
        // of letting the error go unhandled.
        appLog('goal stream ended: $error', level: AppLogLevel.warning);
      },
    );
  }

  @override
  void dispose() {
    _goalSub?.cancel();
    _controller.dispose();
    super.dispose();
  }

  bool get _isValidGoal => _goal != null && _goal! > 0;

  void _onChanged(String text) => setState(() => _goal = int.tryParse(text));

  Future<void> _save() async {
    final GoalValue manualGoal = GoalValue(
      kcal: _goal!,
      source: GoalSource.manual,
    );
    await _repo.writeGoal(manualGoal);
    if (!mounted) return;
    setState(() => _source = GoalSource.manual);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(_savedSnackbar(context));
  }

  SnackBar _savedSnackbar(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SnackBar(
      behavior: SnackBarBehavior.fixed,
      backgroundColor: scheme.inverseSurface,
      content: TextApp(
        text: context.translate(LangKeys.settingsGoalSaved),
        theme: context.textStyle.copyWith(
          fontSize: 14.sp,
          fontWeight: FontWeightHelper.regular,
          color: scheme.onInverseSurface,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String? sourceKey = _source == null
        ? null
        : (_source == GoalSource.manual
              ? LangKeys.goalSourceManual
              : LangKeys.goalSourceCalculated);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: NesFieldLabel(
                text: context.translate(LangKeys.settingsDailyGoal),
              ),
            ),
            if (sourceKey != null)
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: TextApp(
                  text: context.translate(sourceKey),
                  theme: context.textStyle.copyWith(
                    fontSize: 12.sp,
                    fontWeight: FontWeightHelper.medium,
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
          ],
        ),
        verticalSpace(AppSpacing.s4),
        TextApp(
          text: context.translate(LangKeys.goalEstimate),
          theme: context.textStyle.copyWith(
            fontSize: 12.sp,
            color: scheme.onSurfaceVariant,
          ),
        ),
        verticalSpace(AppSpacing.s12),
        TextField(
          controller: _controller,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          onChanged: _onChanged,
          decoration: InputDecoration(
            labelText: context.translate(LangKeys.settingsDailyGoal),
          ),
        ),
        verticalSpace(AppSpacing.s16),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _isValidGoal ? _save : null,
            child: TextApp(
              text: context.translate(LangKeys.done),
              theme: context.textStyle.copyWith(
                fontSize: AppTypeScale.labelLarge.sp,
                fontWeight: FontWeightHelper.semiBold,
                color: _isValidGoal
                    ? scheme.onPrimary
                    : scheme.onSurface.withValues(alpha: 0.38),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
