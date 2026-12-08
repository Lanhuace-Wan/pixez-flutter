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

import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Material Design 3 Baseline design tokens for PixEz.
///
/// Always retrieve tokens via [AppTokens.of] rather than force-unwrapping
/// `Theme.of(context).extension<AppTokens>()!` so widgets shared with the
/// desktop `FluentApp` tree never crash when no Material [Theme] is mounted.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    this.spacingXs = 4.0,
    this.spacingSm = 8.0,
    this.spacingMd = 12.0,
    this.spacingLg = 16.0,
    this.spacingXl = 24.0,
    this.radiusSm = 8.0,
    this.radiusMd = 12.0,
    this.radiusLg = 16.0,
    this.radiusXl = 28.0,
    this.radiusFull = 999.0,
    required this.scrimDark,
    required this.badgeContainer,
    required this.badgeOnContainer,
    required this.favoriteActive,
    required this.r18Badge,
    this.onR18Badge = const Color(0xFFFFFFFF),
    required this.aiBadge,
    this.onAiBadge = const Color(0xFFFFFFFF),
  });

  // Spacing scale (dp)
  final double spacingXs;
  final double spacingSm;
  final double spacingMd;
  final double spacingLg;
  final double spacingXl;

  // MD3 Baseline corner radii (dp)
  final double radiusSm;
  final double radiusMd;
  final double radiusLg;
  final double radiusXl;
  final double radiusFull;

  // Semantic gallery / media colors
  final Color scrimDark;
  final Color badgeContainer;
  final Color badgeOnContainer;
  final Color favoriteActive;
  final Color r18Badge;
  final Color onR18Badge;
  final Color aiBadge;
  final Color onAiBadge;

  /// Safe fallback used when no [AppTokens] extension is present in the widget
  /// tree (for example, inside `lib/fluent/` under `FluentApp`).
  static const AppTokens fallback = AppTokens(
    scrimDark: Color(0x99000000),
    badgeContainer: Color(0xB3000000),
    badgeOnContainer: Color(0xFFFFFFFF),
    favoriteActive: Color(0xFFE53955),
    r18Badge: Color(0xFFD32F2F),
    onR18Badge: Color(0xFFFFFFFF),
    aiBadge: Color(0xFF6750A4),
    onAiBadge: Color(0xFFFFFFFF),
  );

  /// Derives semantic tokens aligned with the active MD3 [ColorScheme].
  factory AppTokens.fromColorScheme(ColorScheme scheme, {bool isEInk = false}) {
    final isDark = scheme.brightness == Brightness.dark;
    if (isEInk) {
      return AppTokens(
        scrimDark: const Color(0xCC000000),
        badgeContainer: isDark
            ? const Color(0xFF1A1A1A)
            : const Color(0xFF111111),
        badgeOnContainer: const Color(0xFFFFFFFF),
        favoriteActive: scheme.primary,
        r18Badge: scheme.primary,
        onR18Badge: scheme.onPrimary,
        aiBadge: scheme.secondary,
        onAiBadge: scheme.onSecondary,
      );
    }
    return AppTokens(
      scrimDark: const Color(0x99000000),
      badgeContainer: isDark
          ? const Color(0xCC121216)
          : const Color(0xB3000000),
      badgeOnContainer: const Color(0xFFFFFFFF),
      favoriteActive: isDark
          ? const Color(0xFFFF5A79)
          : const Color(0xFFE53955),
      r18Badge: isDark ? const Color(0xFFFF6B6B) : const Color(0xFFD32F2F),
      onR18Badge: const Color(0xFFFFFFFF),
      aiBadge: scheme.tertiary,
      onAiBadge: const Color(0xFFFFFFFF),
    );
  }

  /// Fluent-safe token lookup. Never throws even outside a Material [Theme]
  /// (`Theme.of` returns a fallback [ThemeData] with empty extensions).
  static AppTokens of(BuildContext context) {
    return Theme.of(context).extension<AppTokens>() ?? fallback;
  }

  @override
  AppTokens copyWith({
    double? spacingXs,
    double? spacingSm,
    double? spacingMd,
    double? spacingLg,
    double? spacingXl,
    double? radiusSm,
    double? radiusMd,
    double? radiusLg,
    double? radiusXl,
    double? radiusFull,
    Color? scrimDark,
    Color? badgeContainer,
    Color? badgeOnContainer,
    Color? favoriteActive,
    Color? r18Badge,
    Color? onR18Badge,
    Color? aiBadge,
    Color? onAiBadge,
  }) {
    return AppTokens(
      spacingXs: spacingXs ?? this.spacingXs,
      spacingSm: spacingSm ?? this.spacingSm,
      spacingMd: spacingMd ?? this.spacingMd,
      spacingLg: spacingLg ?? this.spacingLg,
      spacingXl: spacingXl ?? this.spacingXl,
      radiusSm: radiusSm ?? this.radiusSm,
      radiusMd: radiusMd ?? this.radiusMd,
      radiusLg: radiusLg ?? this.radiusLg,
      radiusXl: radiusXl ?? this.radiusXl,
      radiusFull: radiusFull ?? this.radiusFull,
      scrimDark: scrimDark ?? this.scrimDark,
      badgeContainer: badgeContainer ?? this.badgeContainer,
      badgeOnContainer: badgeOnContainer ?? this.badgeOnContainer,
      favoriteActive: favoriteActive ?? this.favoriteActive,
      r18Badge: r18Badge ?? this.r18Badge,
      onR18Badge: onR18Badge ?? this.onR18Badge,
      aiBadge: aiBadge ?? this.aiBadge,
      onAiBadge: onAiBadge ?? this.onAiBadge,
    );
  }

  @override
  AppTokens lerp(covariant ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) {
      return this;
    }
    return AppTokens(
      spacingXs: lerpDouble(spacingXs, other.spacingXs, t) ?? spacingXs,
      spacingSm: lerpDouble(spacingSm, other.spacingSm, t) ?? spacingSm,
      spacingMd: lerpDouble(spacingMd, other.spacingMd, t) ?? spacingMd,
      spacingLg: lerpDouble(spacingLg, other.spacingLg, t) ?? spacingLg,
      spacingXl: lerpDouble(spacingXl, other.spacingXl, t) ?? spacingXl,
      radiusSm: lerpDouble(radiusSm, other.radiusSm, t) ?? radiusSm,
      radiusMd: lerpDouble(radiusMd, other.radiusMd, t) ?? radiusMd,
      radiusLg: lerpDouble(radiusLg, other.radiusLg, t) ?? radiusLg,
      radiusXl: lerpDouble(radiusXl, other.radiusXl, t) ?? radiusXl,
      radiusFull: lerpDouble(radiusFull, other.radiusFull, t) ?? radiusFull,
      scrimDark: Color.lerp(scrimDark, other.scrimDark, t) ?? scrimDark,
      badgeContainer:
          Color.lerp(badgeContainer, other.badgeContainer, t) ?? badgeContainer,
      badgeOnContainer:
          Color.lerp(badgeOnContainer, other.badgeOnContainer, t) ??
          badgeOnContainer,
      favoriteActive:
          Color.lerp(favoriteActive, other.favoriteActive, t) ?? favoriteActive,
      r18Badge: Color.lerp(r18Badge, other.r18Badge, t) ?? r18Badge,
      onR18Badge: Color.lerp(onR18Badge, other.onR18Badge, t) ?? onR18Badge,
      aiBadge: Color.lerp(aiBadge, other.aiBadge, t) ?? aiBadge,
      onAiBadge: Color.lerp(onAiBadge, other.onAiBadge, t) ?? onAiBadge,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppTokens &&
        other.spacingXs == spacingXs &&
        other.spacingSm == spacingSm &&
        other.spacingMd == spacingMd &&
        other.spacingLg == spacingLg &&
        other.spacingXl == spacingXl &&
        other.radiusSm == radiusSm &&
        other.radiusMd == radiusMd &&
        other.radiusLg == radiusLg &&
        other.radiusXl == radiusXl &&
        other.radiusFull == radiusFull &&
        other.scrimDark == scrimDark &&
        other.badgeContainer == badgeContainer &&
        other.badgeOnContainer == badgeOnContainer &&
        other.favoriteActive == favoriteActive &&
        other.r18Badge == r18Badge &&
        other.onR18Badge == onR18Badge &&
        other.aiBadge == aiBadge &&
        other.onAiBadge == onAiBadge;
  }

  @override
  int get hashCode => Object.hash(
    spacingXs,
    spacingSm,
    spacingMd,
    spacingLg,
    spacingXl,
    radiusSm,
    radiusMd,
    radiusLg,
    radiusXl,
    radiusFull,
    scrimDark,
    badgeContainer,
    badgeOnContainer,
    favoriteActive,
    r18Badge,
    onR18Badge,
    aiBadge,
    onAiBadge,
  );
}
