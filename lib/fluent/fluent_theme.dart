import 'package:fluent_ui/fluent_ui.dart';
import 'package:material_ui/material_ui.dart' as material_ui show ColorScheme;
import 'package:pixez/utils/app_theme.dart';

/// Builds a [FluentThemeData] for [brightness], adapting colors, opaque
/// surfaces, typography, and focus borders when OS [highContrast] mode is
/// enabled (e.g. via `MediaQuery.highContrastOf(context)`).
FluentThemeData buildFluentThemeData({
  required Brightness brightness,
  required material_ui.ColorScheme colorScheme,
  required bool isAMOLED,
  required bool highContrast,
  required FocusThemeData focusTheme,
  required Duration fasterAnimationDuration,
  required Duration fastAnimationDuration,
  required Duration mediumAnimationDuration,
  required Duration slowAnimationDuration,
  bool hasWindowEffect = false,
}) {
  final isDark = brightness == Brightness.dark;
  final effectiveScheme = highContrast
      ? AppTheme.buildHighContrastColorScheme(
          seedColor: colorScheme.primary,
          brightness: brightness,
          dynamicScheme: colorScheme,
        )
      : colorScheme;
  final base = isDark ? FluentThemeData.dark() : FluentThemeData.light();
  final effectiveFocusTheme = highContrast
      ? FocusThemeData(
          glowFactor: focusTheme.glowFactor,
          primaryBorder: BorderSide(
            color: effectiveScheme.onSurface,
            width: 2.0,
          ),
        )
      : focusTheme;
  final Color? scaffoldBg;
  if (highContrast) {
    scaffoldBg = isDark ? Colors.black : Colors.white;
  } else if (isAMOLED) {
    scaffoldBg = isDark ? Colors.black : Colors.white;
  } else {
    scaffoldBg = null;
  }

  return base.copyWith(
    visualDensity: VisualDensity.standard,
    fasterAnimationDuration: fasterAnimationDuration,
    fastAnimationDuration: fastAnimationDuration,
    mediumAnimationDuration: mediumAnimationDuration,
    slowAnimationDuration: slowAnimationDuration,
    accentColor: effectiveScheme.primary.toAccentColor(),
    scaffoldBackgroundColor: scaffoldBg,
    micaBackgroundColor: highContrast
        ? (isDark ? Colors.black : Colors.white)
        : Colors.transparent,
    cardColor: effectiveScheme.surfaceContainer,
    inactiveColor: highContrast ? effectiveScheme.onSurface : null,
    typography: highContrast
        ? Typography.fromBrightness(
            brightness: brightness,
            color: effectiveScheme.onSurface,
          )
        : null,
    focusTheme: effectiveFocusTheme,
    navigationPaneTheme: hasWindowEffect && !highContrast
        ? NavigationPaneThemeData(
            highlightColor: effectiveScheme.primary,
            backgroundColor: Colors.transparent,
          )
        : (highContrast
            ? NavigationPaneThemeData(
                highlightColor: effectiveScheme.primary,
                backgroundColor: isDark ? Colors.black : Colors.white,
              )
            : null),
  );
}
