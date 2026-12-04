import 'package:flutter/material.dart';

/// Two layers of depth: cards lift gently off the page, and the labels
/// sitting on them lift a step further.
abstract final class AppElevation {
  /// A soft ambient shadow plus a faint contact one. Dark surfaces swallow
  /// shadow, so it is drawn stronger there.
  static List<BoxShadow> card(ColorScheme scheme) => _shadows(
    scheme,
    ambient: (light: 0.07, dark: 0.40, blur: 10, y: 3),
    contact: (light: 0.04, dark: 0.25, blur: 3, y: 1),
  );

  /// For small filled labels on a card (sync, fit, verdict, edited): tight
  /// and a little darker, so it reads at chip size.
  static List<BoxShadow> label(ColorScheme scheme) => _shadows(
    scheme,
    ambient: (light: 0.14, dark: 0.50, blur: 5, y: 2),
    contact: (light: 0.10, dark: 0.35, blur: 1.5, y: 1),
  );

  static List<BoxShadow> _shadows(
    ColorScheme scheme, {
    required ({double light, double dark, double blur, double y}) ambient,
    required ({double light, double dark, double blur, double y}) contact,
  }) {
    final bool isDark = scheme.brightness == Brightness.dark;
    return <BoxShadow>[
      for (final ({double light, double dark, double blur, double y}) layer
          in <({double light, double dark, double blur, double y})>[
            ambient,
            contact,
          ])
        BoxShadow(
          color: scheme.shadow.withValues(
            alpha: isDark ? layer.dark : layer.light,
          ),
          blurRadius: layer.blur,
          offset: Offset(0, layer.y),
        ),
    ];
  }
}
