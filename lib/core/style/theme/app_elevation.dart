import 'package:flutter/material.dart';

/// One definition of how far a card lifts off the page.
abstract final class AppElevation {
  /// A soft ambient shadow plus a tight contact one. Dark surfaces swallow
  /// shadow, so it is drawn stronger there.
  static List<BoxShadow> card(ColorScheme scheme) {
    final bool dark = scheme.brightness == Brightness.dark;
    return <BoxShadow>[
      BoxShadow(
        color: scheme.shadow.withValues(alpha: dark ? 0.50 : 0.10),
        blurRadius: 16,
        offset: const Offset(0, 6),
      ),
      BoxShadow(
        color: scheme.shadow.withValues(alpha: dark ? 0.35 : 0.07),
        blurRadius: 4,
        offset: const Offset(0, 1),
      ),
    ];
  }
}
