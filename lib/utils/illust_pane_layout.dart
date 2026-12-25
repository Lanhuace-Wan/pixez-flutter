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

import 'package:pixez/utils/window_size_class.dart';

/// Shared Material Design 3 supporting-pane layout rules for illustration detail views.
///
/// Guarantees at least [minArtworkPaneWidth] (`360dp`) for the artwork pane and
/// [minDetailPaneWidth] (`320dp`) for the detail pane when in two-pane mode.
class IllustPaneLayout {
  static const double minArtworkPaneWidth = 360.0;
  static const double minDetailPaneWidth = 320.0;
  static const double minTwoPaneWidth =
      minArtworkPaneWidth + minDetailPaneWidth;

  /// Whether [totalWidth] can satisfy both minimum pane widths.
  static bool canShowTwoPane(double totalWidth) {
    return totalWidth >= minTwoPaneWidth;
  }

  /// Resolves whether two-pane (`IllustRowPage`) should be used for [totalWidth]
  /// and stored [padMode] (`0`: Auto, `1`: Single pane, `2`: Split pane).
  static bool shouldUseTwoPane(double totalWidth, {required int padMode}) {
    switch (padMode) {
      case 0:
        final sizeClass = WindowSizeClass.fromWidth(totalWidth);
        return !sizeClass.isCompact && canShowTwoPane(totalWidth);
      case 1:
        return false;
      case 2:
        return canShowTwoPane(totalWidth);
      default:
        return false;
    }
  }

  /// Computes a clamped artwork pane width preserving both [minArtworkPaneWidth]
  /// and [minDetailPaneWidth]. Requires [totalWidth] >= [minTwoPaneWidth].
  static double computeArtworkPaneWidth(double totalWidth, double dragOffset) {
    final maxArtworkWidth = totalWidth - minDetailPaneWidth;
    final rawWidth = totalWidth * 0.7 + dragOffset;
    return rawWidth.clamp(minArtworkPaneWidth, maxArtworkWidth).toDouble();
  }
}
