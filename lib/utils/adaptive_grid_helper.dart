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

import 'dart:math';

import 'package:pixez/utils/window_size_class.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

/// Shared helper that computes waterfall grid column counts from container width
/// using Material Design 3 [WindowSizeClass] instead of device orientation.
///
/// Compact (`< 600dp`) maps to [crossCount] / [crossAdapt] / [crossAdapterWidth].
/// Medium & Expanded (`>= 600dp`) map to [hCrossCount] / [hCrossAdapt] / [hCrossAdapterWidth].
class AdaptiveGridHelper {
  static const double minAdaptItemWidth = 50.0;
  static const double maxAdaptItemWidth = 2160.0;

  static int computeCrossAxisCount(
    double containerWidth, {
    int crossCount = 2,
    int hCrossCount = 4,
    bool crossAdapt = false,
    bool hCrossAdapt = false,
    int crossAdapterWidth = 100,
    int hCrossAdapterWidth = 100,
  }) {
    final sizeClass = WindowSizeClass.fromWidth(containerWidth);
    final isCompact = sizeClass.isCompact;

    final bool useAdapt = isCompact ? crossAdapt : hCrossAdapt;

    if (useAdapt) {
      final rawWidth =
          (isCompact ? crossAdapterWidth : hCrossAdapterWidth).toDouble();
      final adaptWidth =
          min(max(rawWidth, minAdaptItemWidth), maxAdaptItemWidth);
      return max((containerWidth / adaptWidth).floor(), 1);
    }

    final count = isCompact ? crossCount : hCrossCount;
    return max(count, 1);
  }

  static SliverWaterfallFlowDelegate buildGridDelegate(
    double containerWidth, {
    int crossCount = 2,
    int hCrossCount = 4,
    bool crossAdapt = false,
    bool hCrossAdapt = false,
    int crossAdapterWidth = 100,
    int hCrossAdapterWidth = 100,
  }) {
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: computeCrossAxisCount(
        containerWidth,
        crossCount: crossCount,
        hCrossCount: hCrossCount,
        crossAdapt: crossAdapt,
        hCrossAdapt: hCrossAdapt,
        crossAdapterWidth: crossAdapterWidth,
        hCrossAdapterWidth: hCrossAdapterWidth,
      ),
    );
  }
}
