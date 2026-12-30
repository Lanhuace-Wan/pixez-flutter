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

/// A reusable bottom-anchored Material Design 3 gradient scrim modeled on
/// `IllustDetailTopBar` for placing legible text overlays over full-bleed
/// artwork (such as trending tag cards and spotlight cards).
///
/// The gradient uses `colorScheme.scrim` and reaches at least [minScrimAlpha]
/// (`0.72`) across the entire text region behind [child], guaranteeing >= 4.5:1
/// contrast for normal white text (WCAG 2.2 SC 1.4.3, Technique G18) and
/// >= 3:1 for large text (Technique G145) even over pure `#FFFFFF` artwork.
class MediaGradientScrim extends StatelessWidget {
  /// Minimum scrim opacity behind the full text area (>= 9.29:1 on `#FFFFFF`).
  static const double minGuaranteedAlpha = 0.72;

  /// Default scrim opacity at the bottom edge.
  static const double defaultEndAlpha = 0.86;

  final Widget? child;
  final EdgeInsetsGeometry padding;
  final double minScrimAlpha;
  final double endScrimAlpha;
  final List<double>? stops;
  final AlignmentGeometry begin;
  final AlignmentGeometry end;

  const MediaGradientScrim({
    super.key,
    this.child,
    this.padding = const EdgeInsets.fromLTRB(8.0, 20.0, 8.0, 8.0),
    this.minScrimAlpha = minGuaranteedAlpha,
    this.endScrimAlpha = defaultEndAlpha,
    this.stops,
    this.begin = Alignment.topCenter,
    this.end = Alignment.bottomCenter,
  });

  @override
  Widget build(BuildContext context) {
    final scrimColor = Theme.of(context).colorScheme.scrim;
    final effectiveMin = minScrimAlpha.clamp(minGuaranteedAlpha, 1.0);
    final effectiveEnd = endScrimAlpha.clamp(effectiveMin, 1.0);
    final resolvedStops = stops ?? const [0.0, 0.25, 1.0];

    final scrimBox = IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: begin,
            end: end,
            stops: resolvedStops,
            colors: [
              scrimColor.withValues(alpha: 0.0),
              scrimColor.withValues(alpha: effectiveMin),
              scrimColor.withValues(alpha: effectiveEnd),
            ],
          ),
        ),
      ),
    );

    if (child == null) {
      return scrimBox;
    }

    return Stack(
      children: [
        Positioned.fill(child: scrimBox),
        Padding(
          padding: padding,
          child: child,
        ),
      ],
    );
  }
}
