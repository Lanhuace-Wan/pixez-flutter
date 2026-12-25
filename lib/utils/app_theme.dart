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

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/utils/motion_util.dart';

const PageTransitionsTheme appPageTransitionsTheme = PageTransitionsTheme(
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

ColorScheme adaptAmoledColorScheme(ColorScheme darkColorScheme) {
  const pureBlack = Color(
    0xFF000000,
  ); // md3-color-allow: AMOLED pure black surface
  return darkColorScheme.copyWith(
    surface: pureBlack,
    surfaceContainerLowest: pureBlack,
    surfaceContainerLow: Color.lerp(
      pureBlack,
      darkColorScheme.surfaceContainerLow,
      0.5,
    )!,
    surfaceContainer: Color.lerp(
      pureBlack,
      darkColorScheme.surfaceContainer,
      0.6,
    )!,
    surfaceContainerHigh: Color.lerp(
      pureBlack,
      darkColorScheme.surfaceContainerHigh,
      0.7,
    )!,
    surfaceContainerHighest: Color.lerp(
      pureBlack,
      darkColorScheme.surfaceContainerHighest,
      0.8,
    )!,
  );
}

ThemeData buildAppTheme({
  required ColorScheme colorScheme,
  bool isAMOLED = false,
}) {
  final effectiveColorScheme =
      isAMOLED && colorScheme.brightness == Brightness.dark
      ? adaptAmoledColorScheme(colorScheme)
      : colorScheme;
  return ThemeData(
    brightness: effectiveColorScheme.brightness,
    useMaterial3: true,
    colorScheme: effectiveColorScheme,
    scaffoldBackgroundColor: effectiveColorScheme.surface,
    pageTransitionsTheme: appPageTransitionsTheme,
    tabBarTheme: const TabBarThemeData(dividerColor: Colors.transparent),
    chipTheme: ChipThemeData(
      backgroundColor: effectiveColorScheme.surfaceContainerLow,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: effectiveColorScheme.surfaceContainerHigh,
    ),
  );
}
