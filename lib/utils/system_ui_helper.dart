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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class SystemUiHelper {
  static bool? _isEdgeToEdgeActive;
  static Brightness? _lastAppliedBrightness;

  static Brightness resolveThemeBrightness(
    ThemeMode themeMode,
    Brightness platformBrightness,
  ) {
    switch (themeMode) {
      case ThemeMode.light:
        return Brightness.light;
      case ThemeMode.dark:
        return Brightness.dark;
      case ThemeMode.system:
        return platformBrightness;
    }
  }

  static SystemUiOverlayStyle edgeToEdgeOverlayStyle(Brightness brightness) {
    final iconBrightness = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: iconBrightness,
      statusBarBrightness: brightness,
      systemNavigationBarIconBrightness: iconBrightness,
    );
  }

  static Future<void> applyEdgeToEdge({
    Brightness? brightness,
    bool force = false,
  }) async {
    if (force || _isEdgeToEdgeActive != true) {
      _isEdgeToEdgeActive = true;
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (brightness != null && (force || _lastAppliedBrightness != brightness)) {
      _lastAppliedBrightness = brightness;
      SystemChrome.setSystemUIOverlayStyle(edgeToEdgeOverlayStyle(brightness));
    }
  }

  static Future<void> enterFullscreen() async {
    _isEdgeToEdgeActive = false;
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: const <SystemUiOverlay>[],
    );
  }

  static Future<void> exitFullscreen({Brightness? brightness}) async {
    await applyEdgeToEdge(brightness: brightness, force: true);
  }

  @visibleForTesting
  static void resetForTesting() {
    _isEdgeToEdgeActive = null;
    _lastAppliedBrightness = null;
  }
}
