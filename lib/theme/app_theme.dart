/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/theme/app_tokens.dart';

/// Single source of truth for PixEz's Material Design 3 Baseline [ThemeData].
class AppThemeBuilder {
  AppThemeBuilder._();

  /// Curated MD3 [DynamicSchemeVariant] presets exposed in Theme settings.
  static const List<DynamicSchemeVariant> supportedSchemeVariants =
      <DynamicSchemeVariant>[
        DynamicSchemeVariant.tonalSpot,
        DynamicSchemeVariant.neutral,
        DynamicSchemeVariant.vibrant,
        DynamicSchemeVariant.expressive,
        DynamicSchemeVariant.monochrome,
        DynamicSchemeVariant.fidelity,
      ];

  /// Curated MD3 Baseline seed color presets for quick selection.
  static const List<Color> seedColorPresets = <Color>[
    Color(0xFF42A5F5), // PixEz Blue (default)
    Color(0xFF00ACC1), // Cyan
    Color(0xFF009688), // Teal
    Color(0xFF43A047), // Forest Green
    Color(0xFFF9A825), // Amber
    Color(0xFFFB7299), // Sakura Pink
    Color(0xFFE91E63), // Rose
    Color(0xFF8E24AA), // Purple
    Color(0xFF5C6BC0), // Indigo
    Color(0xFF607D8B), // Slate
  ];

  /// Clamps a persisted index into [supportedSchemeVariants].
  static int normalizeSchemeVariantIndex(int index) {
    if (index < 0 || index >= supportedSchemeVariants.length) {
      return 0;
    }
    return index;
  }

  /// Resolves a persisted index to its corresponding [DynamicSchemeVariant].
  static DynamicSchemeVariant schemeVariantFromIndex(int index) {
    return supportedSchemeVariants[normalizeSchemeVariantIndex(index)];
  }

  /// Human-readable label for a [DynamicSchemeVariant].
  static String schemeVariantLabel(DynamicSchemeVariant variant) {
    switch (variant) {
      case DynamicSchemeVariant.tonalSpot:
        return 'Tonal Spot';
      case DynamicSchemeVariant.neutral:
        return 'Neutral';
      case DynamicSchemeVariant.vibrant:
        return 'Vibrant';
      case DynamicSchemeVariant.expressive:
        return 'Expressive';
      case DynamicSchemeVariant.monochrome:
        return 'Monochrome';
      case DynamicSchemeVariant.fidelity:
        return 'Fidelity';
      case DynamicSchemeVariant.content:
        return 'Content';
      case DynamicSchemeVariant.rainbow:
        return 'Rainbow';
      case DynamicSchemeVariant.fruitSalad:
        return 'Fruit Salad';
    }
  }

  /// Builds a symmetric Material Design 3 Baseline [ThemeData] for Light, Dark,
  /// AMOLED Dark, and high-contrast monochrome E-Ink configurations.
  static ThemeData build({
    required Brightness brightness,
    required Color seedColor,
    required bool useDynamicColor,
    required ColorScheme? dynamicScheme,
    required bool isAmoled,
    DynamicSchemeVariant variant = DynamicSchemeVariant.tonalSpot,
    bool isEInk = false,
    bool disableAnimations = false,
  }) {
    final ColorScheme colorScheme;
    if (isEInk) {
      colorScheme = _buildEInkColorScheme(brightness);
    } else {
      final ColorScheme baseScheme = _resolveColorScheme(
        brightness: brightness,
        seedColor: seedColor,
        useDynamicColor: useDynamicColor,
        dynamicScheme: dynamicScheme,
        variant: variant,
      );
      colorScheme = (brightness == Brightness.dark && isAmoled)
          ? _applyAmoledSurfaces(
              baseScheme,
              tintSeed: useDynamicColor && dynamicScheme != null
                  ? dynamicScheme.primary
                  : seedColor,
              variant: variant,
            )
          : baseScheme;
    }

    final AppTokens tokens = AppTokens.fromColorScheme(
      colorScheme,
      isEInk: isEInk,
    );
    final SystemUiOverlayStyle overlayStyle = systemOverlayStyle(colorScheme);
    final bool suppressSplash = isEInk || disableAnimations;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      canvasColor: colorScheme.surface,
      dividerColor: colorScheme.outlineVariant,
      splashFactory: suppressSplash ? NoSplash.splashFactory : null,
      splashColor: suppressSplash ? Colors.transparent : null,
      highlightColor: suppressSplash ? Colors.transparent : null,
      extensions: <ThemeExtension<dynamic>>[tokens],
      pageTransitionsTheme: disableAnimations
          ? const PageTransitionsTheme(
              builders: <TargetPlatform, PageTransitionsBuilder>{
                TargetPlatform.android: _NoTransitionsBuilder(),
                TargetPlatform.iOS: _NoTransitionsBuilder(),
                TargetPlatform.linux: _NoTransitionsBuilder(),
                TargetPlatform.macOS: _NoTransitionsBuilder(),
                TargetPlatform.windows: _NoTransitionsBuilder(),
                TargetPlatform.fuchsia: _NoTransitionsBuilder(),
              },
            )
          : const PageTransitionsTheme(
              builders: <TargetPlatform, PageTransitionsBuilder>{
                TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
                TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
                TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
              },
            ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: isEInk ? 0 : 3,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: isEInk ? Colors.transparent : colorScheme.surfaceTint,
        systemOverlayStyle: overlayStyle,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        elevation: 0,
        backgroundColor: colorScheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.secondaryContainer,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? colorScheme.onSurface
                : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surface,
        indicatorColor: colorScheme.secondaryContainer,
        selectedIconTheme: IconThemeData(
          color: colorScheme.onSecondaryContainer,
        ),
        unselectedIconTheme: IconThemeData(color: colorScheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurfaceVariant,
        ),
        labelType: NavigationRailLabelType.all,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          side: isEInk
              ? BorderSide(color: colorScheme.outlineVariant, width: 1)
              : BorderSide.none,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusXl),
          side: isEInk
              ? BorderSide(color: colorScheme.outline, width: 1)
              : BorderSide.none,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(tokens.radiusXl),
          ),
          side: isEInk
              ? BorderSide(color: colorScheme.outline, width: 1)
              : BorderSide.none,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: colorScheme.secondaryContainer,
        side: BorderSide(color: colorScheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusSm),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colorScheme.inverseSurface,
        contentTextStyle: TextStyle(color: colorScheme.onInverseSurface),
        actionTextColor: colorScheme.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusSm),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        dividerColor: colorScheme.outlineVariant,
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        indicatorColor: colorScheme.primary,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.onSurfaceVariant,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return colorScheme.onSurface.withValues(alpha: 0.38);
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return colorScheme.surfaceContainerHighest.withValues(alpha: 0.12);
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return colorScheme.outline;
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: const StadiumBorder()),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          side: BorderSide(color: colorScheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: const StadiumBorder()),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.secondaryContainer;
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.onSecondaryContainer;
            }
            return colorScheme.onSurface;
          }),
          side: WidgetStatePropertyAll<BorderSide>(
            BorderSide(color: colorScheme.outline),
          ),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
    );
  }

  /// Returns edge-to-edge [SystemUiOverlayStyle] with contrast-appropriate
  /// status bar and navigation bar icon brightness for [scheme].
  static SystemUiOverlayStyle systemOverlayStyle(ColorScheme scheme) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final Brightness iconBrightness = isDark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: iconBrightness,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: iconBrightness,
      systemNavigationBarContrastEnforced: false,
    );
  }

  static ColorScheme _resolveColorScheme({
    required Brightness brightness,
    required Color seedColor,
    required bool useDynamicColor,
    required ColorScheme? dynamicScheme,
    required DynamicSchemeVariant variant,
  }) {
    if (useDynamicColor && dynamicScheme != null) {
      if (variant == DynamicSchemeVariant.tonalSpot &&
          dynamicScheme.brightness == brightness) {
        return dynamicScheme.harmonized();
      }
      return ColorScheme.fromSeed(
        seedColor: dynamicScheme.primary,
        brightness: brightness,
        dynamicSchemeVariant: variant,
      );
    }

    return ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
      dynamicSchemeVariant: variant,
    );
  }

  static ColorScheme _applyAmoledSurfaces(
    ColorScheme scheme, {
    required Color tintSeed,
    required DynamicSchemeVariant variant,
  }) {
    final double tintFactor = variant == DynamicSchemeVariant.monochrome
        ? 0.0
        : 0.025;
    Color tintStep(Color base) {
      return Color.lerp(base, tintSeed, tintFactor) ?? base;
    }

    return scheme.copyWith(
      surface: const Color(0xFF000000),
      surfaceContainerLowest: const Color(0xFF000000),
      surfaceContainerLow: tintStep(const Color(0xFF0C0C0E)),
      surfaceContainer: tintStep(const Color(0xFF141417)),
      surfaceContainerHigh: tintStep(const Color(0xFF1C1C20)),
      surfaceContainerHighest: tintStep(const Color(0xFF25252A)),
    );
  }

  /// High-contrast monochrome [ColorScheme] tuned for 16-level grayscale E-Ink
  /// screens: pure white paper / pure black ink in Light mode, inverted pure
  /// black / white in Dark mode, with crisp luminance steps and strong borders.
  static ColorScheme _buildEInkColorScheme(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return const ColorScheme(
        brightness: Brightness.dark,
        primary: Color(0xFFFFFFFF),
        onPrimary: Color(0xFF000000),
        primaryContainer: Color(0xFF333333),
        onPrimaryContainer: Color(0xFFFFFFFF),
        secondary: Color(0xFFE0E0E0),
        onSecondary: Color(0xFF000000),
        secondaryContainer: Color(0xFF3A3A3A),
        onSecondaryContainer: Color(0xFFFFFFFF),
        tertiary: Color(0xFFCCCCCC),
        onTertiary: Color(0xFF000000),
        tertiaryContainer: Color(0xFF2B2B2B),
        onTertiaryContainer: Color(0xFFFFFFFF),
        error: Color(0xFFFFFFFF),
        onError: Color(0xFF000000),
        errorContainer: Color(0xFF3A3A3A),
        onErrorContainer: Color(0xFFFFFFFF),
        surface: Color(0xFF000000),
        onSurface: Color(0xFFFFFFFF),
        surfaceDim: Color(0xFF000000),
        surfaceBright: Color(0xFF242424),
        surfaceContainerLowest: Color(0xFF000000),
        surfaceContainerLow: Color(0xFF101010),
        surfaceContainer: Color(0xFF1A1A1A),
        surfaceContainerHigh: Color(0xFF242424),
        surfaceContainerHighest: Color(0xFF2E2E2E),
        onSurfaceVariant: Color(0xFFDEDEDE),
        outline: Color(0xFFD4D4D4),
        outlineVariant: Color(0xFF8C8C8C),
        shadow: Color(0xFF000000),
        scrim: Color(0xFF000000),
        inverseSurface: Color(0xFFFFFFFF),
        onInverseSurface: Color(0xFF000000),
        inversePrimary: Color(0xFF222222),
        surfaceTint: Colors.transparent,
      );
    }

    return const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF000000),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFE0E0E0),
      onPrimaryContainer: Color(0xFF000000),
      secondary: Color(0xFF1F1F1F),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFDCDCDC),
      onSecondaryContainer: Color(0xFF000000),
      tertiary: Color(0xFF333333),
      onTertiary: Color(0xFFFFFFFF),
      tertiaryContainer: Color(0xFFE8E8E8),
      onTertiaryContainer: Color(0xFF000000),
      error: Color(0xFF000000),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFE0E0E0),
      onErrorContainer: Color(0xFF000000),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF000000),
      surfaceDim: Color(0xFFE8E8E8),
      surfaceBright: Color(0xFFFFFFFF),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFF7F7F7),
      surfaceContainer: Color(0xFFEEEEEE),
      surfaceContainerHigh: Color(0xFFE4E4E4),
      surfaceContainerHighest: Color(0xFFDADADA),
      onSurfaceVariant: Color(0xFF262626),
      outline: Color(0xFF222222),
      outlineVariant: Color(0xFF757575),
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      inverseSurface: Color(0xFF111111),
      onInverseSurface: Color(0xFFFFFFFF),
      inversePrimary: Color(0xFFE0E0E0),
      surfaceTint: Colors.transparent,
    );
  }
}

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
