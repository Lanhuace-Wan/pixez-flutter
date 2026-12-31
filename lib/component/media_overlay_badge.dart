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
 *
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_badge.dart';

/// A contrast-safe Material Design 3 pill badge for overlaying metadata
/// (such as AI indicators, page counts, and watchlist counts) on top of
/// full-bleed artwork.
///
/// By default, renders white text on `colorScheme.scrim` at [scrimAlpha]
/// (clamped to at least [minScrimAlpha] = `0.72`), achieving >= 9.2:1 contrast
/// even over pure `#FFFFFF` artwork in light, dark, and AMOLED themes per
/// WCAG 2.2 SC 1.4.3 (Technique G18).
class MediaOverlayBadge extends StatelessWidget {
  /// Minimum scrim opacity guaranteeing >= 4.5:1 contrast for white text over
  /// `#FFFFFF` artwork (0.72 alpha yields ~9.29:1).
  static const double minScrimAlpha = 0.72;

  /// Default scrim opacity used when [backgroundColor] is omitted.
  static const double defaultScrimAlpha = 0.76;

  final String label;
  final EdgeInsetsGeometry padding;
  final BorderRadiusGeometry borderRadius;
  final TextStyle? textStyle;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final double scrimAlpha;

  const MediaOverlayBadge({
    super.key,
    required this.label,
    this.padding = const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
    this.borderRadius = const BorderRadius.all(Radius.circular(8.0)),
    this.textStyle,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.scrimAlpha = defaultScrimAlpha,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveAlpha = scrimAlpha.clamp(minScrimAlpha, 1.0);
    final resolvedBackground =
        backgroundColor ?? colorScheme.scrim.withValues(alpha: effectiveAlpha);
    final resolvedForeground =
        foregroundColor ??
        Colors.white; // md3-color-allow: white text on >=0.72 alpha media scrim badge
    final resolvedBorder = borderColor ?? Colors.transparent;

    return Md3Badge(
      label: label,
      padding: padding,
      borderRadius: borderRadius,
      textStyle: textStyle,
      backgroundColor: resolvedBackground,
      foregroundColor: resolvedForeground,
      borderColor: resolvedBorder,
    );
  }
}
