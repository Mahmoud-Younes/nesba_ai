import 'package:flutter/material.dart';
import 'package:nesba_ai/core/extensions/context_extension.dart';
import 'package:nesba_ai/core/language/lang_keys.dart';
import 'package:nesba_ai/core/widgets/feedback/empty_state.dart';

/// S08/S09 empty states:
/// 1) Default when no meal/suggestions exist yet.
/// 2) When stored alternatives exist but every candidate is excluded by the
///    user's restrictions (`allFilteredOut == true`), offering navigation to
///    Person 1's restrictions screen without mutating the profile.
class SwapsEmpties extends StatelessWidget {
  const SwapsEmpties({
    this.onCta,
    this.allFilteredOut = false,
    this.onEditRestrictions,
    super.key,
  });

  final VoidCallback? onCta;
  final bool allFilteredOut;
  final VoidCallback? onEditRestrictions;

  @override
  Widget build(BuildContext context) {
    if (allFilteredOut) {
      return EmptyState(
        title: context.translate(LangKeys.swapNoMatch),
        body: context.translate(LangKeys.disclaimerAllergen),
        ctaLabel: context.translate(LangKeys.restrictionsEdit),
        onCta: onEditRestrictions,
      );
    }
    return EmptyState(
      title: context.translate(LangKeys.emptyNoSuggestionsTitle),
      body: context.translate(LangKeys.emptyNoSuggestionsBody),
      ctaLabel: context.translate(LangKeys.emptyNoSuggestionsCta),
      onCta: onCta,
    );
  }
}
