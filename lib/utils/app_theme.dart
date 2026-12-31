import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/theme/app_bottom_sheet_theme.dart';
import 'package:pixez/utils/motion_util.dart';

class AppTheme {
  static const Color _amoledPureBlack = Color(0xFF000000); // md3-color-allow: AMOLED pure-black surface base

  static const PageTransitionsTheme pageTransitionsTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: ReducedMotionPageTransitionsBuilder(
        delegate: ZoomPageTransitionsBuilder(),
      ),
      TargetPlatform.iOS: ReducedMotionPageTransitionsBuilder(
        delegate: CupertinoPageTransitionsBuilder(),
      ),
      TargetPlatform.linux: ReducedMotionPageTransitionsBuilder(
        delegate: ZoomPageTransitionsBuilder(),
      ),
      TargetPlatform.macOS: ReducedMotionPageTransitionsBuilder(
        delegate: CupertinoPageTransitionsBuilder(),
      ),
      TargetPlatform.windows: ReducedMotionPageTransitionsBuilder(
        delegate: ZoomPageTransitionsBuilder(),
      ),
    },
  );

  /// Adapts a dark [ColorScheme] for AMOLED displays by anchoring [surface] and
  /// [surfaceContainerLowest] to pure black and stepping container roles upward
  /// in dark tonal increments while preserving the scheme's neutral hue tint.
  static ColorScheme adaptAmoledColorScheme(ColorScheme base) {
    if (base.brightness != Brightness.dark) {
      return base;
    }
    return base.copyWith(
      surface: _amoledPureBlack,
      surfaceContainerLowest: _amoledPureBlack,
      surfaceContainerLow:
          Color.lerp(_amoledPureBlack, base.surfaceContainerLow, 0.45)!,
      surfaceContainer:
          Color.lerp(_amoledPureBlack, base.surfaceContainer, 0.60)!,
      surfaceContainerHigh:
          Color.lerp(_amoledPureBlack, base.surfaceContainerHigh, 0.72)!,
      surfaceContainerHighest:
          Color.lerp(_amoledPureBlack, base.surfaceContainerHighest, 0.82)!,
    );
  }

  static const RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12.0)),
  );

  /// Builds the shared Material Design 3 [TabBarThemeData] from [colorScheme].
  static TabBarThemeData buildTabBarTheme(ColorScheme colorScheme) {
    return TabBarThemeData(
      indicatorSize: TabBarIndicatorSize.label,
      indicatorColor: colorScheme.primary,
      labelColor: colorScheme.primary,
      unselectedLabelColor: colorScheme.onSurfaceVariant,
      dividerColor: colorScheme.outlineVariant,
    );
  }

  /// Builds a Material Design 3 high-contrast [ColorScheme] (`contrastLevel: 1.0`)
  /// from [dynamicScheme]'s primary seed (when dynamic color is active) or
  /// [seedColor].
  static ColorScheme buildHighContrastColorScheme({
    required Color seedColor,
    required Brightness brightness,
    ColorScheme? dynamicScheme,
  }) {
    return ColorScheme.fromSeed(
      seedColor: dynamicScheme?.primary ?? seedColor,
      brightness: brightness,
      contrastLevel: 1.0,
    );
  }

  /// Builds a unified Material Design 3 [ThemeData] for light, dark, AMOLED,
  /// and high-contrast modes with identical component theme configurations.
  static ThemeData buildTheme({
    required ColorScheme colorScheme,
    bool isAMOLED = false,
    bool highContrast = false,
  }) {
    final baseScheme = highContrast
        ? ColorScheme.fromSeed(
            seedColor: colorScheme.primary,
            brightness: colorScheme.brightness,
            contrastLevel: 1.0,
          )
        : colorScheme;
    final effectiveScheme =
        baseScheme.brightness == Brightness.dark && isAMOLED
        ? adaptAmoledColorScheme(baseScheme)
        : baseScheme;

    return ThemeData(
      brightness: effectiveScheme.brightness,
      useMaterial3: true,
      colorScheme: effectiveScheme,
      scaffoldBackgroundColor: effectiveScheme.surface,
      pageTransitionsTheme: pageTransitionsTheme,
      cardTheme: CardThemeData(
        clipBehavior: Clip.antiAlias,
        elevation: 1.0,
        shape: cardShape,
        color: effectiveScheme.surfaceContainerLow,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: effectiveScheme.surface,
        foregroundColor: effectiveScheme.onSurface,
        elevation: 0.0,
        scrolledUnderElevation: 3.0,
        surfaceTintColor: effectiveScheme.surfaceTint,
      ),
      tabBarTheme: buildTabBarTheme(effectiveScheme),
      chipTheme: ChipThemeData(
        backgroundColor: effectiveScheme.surfaceContainerLow,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: effectiveScheme.surfaceContainerHigh,
      ),
      bottomSheetTheme: buildAppBottomSheetTheme(effectiveScheme),
      snackBarTheme: buildMd3SnackBarTheme(effectiveScheme),
    );
  }
}
