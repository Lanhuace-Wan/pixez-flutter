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

import 'package:flutter/widgets.dart';

/// Material Design 3 Window Size Classes based on available width in logical pixels (dp).
///
/// - [compact]: `< 600dp`
/// - [medium]: `600dp - 839dp`
/// - [expanded]: `>= 840dp`
enum WindowSizeClass {
  compact,
  medium,
  expanded;

  static const double mediumBreakpoint = 600.0;
  static const double expandedBreakpoint = 840.0;

  static WindowSizeClass fromWidth(double width) {
    if (width >= expandedBreakpoint) {
      return WindowSizeClass.expanded;
    }
    if (width >= mediumBreakpoint) {
      return WindowSizeClass.medium;
    }
    return WindowSizeClass.compact;
  }

  static WindowSizeClass fromConstraints(BoxConstraints constraints) {
    return fromWidth(constraints.maxWidth);
  }

  static WindowSizeClass of(BuildContext context) {
    return fromWidth(MediaQuery.sizeOf(context).width);
  }

  bool get isCompact => this == WindowSizeClass.compact;
  bool get isMedium => this == WindowSizeClass.medium;
  bool get isExpanded => this == WindowSizeClass.expanded;

  /// True for [medium] and [expanded] widths (`>= 600dp`).
  bool get isWide => !isCompact;
}
