import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class SystemUiHelper {
  static bool _edgeToEdgeApplied = false;

  /// Resolves the effective [Brightness] from [themeMode] and
  /// [platformBrightness].
  static Brightness resolveBrightness(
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

  /// Returns a transparent edge-to-edge [SystemUiOverlayStyle] whose status bar
  /// and navigation bar icons contrast with [brightness].
  static SystemUiOverlayStyle edgeToEdgeOverlayStyle(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final iconBrightness = isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: iconBrightness,
      systemNavigationBarIconBrightness: iconBrightness,
    );
  }

  /// Enables [SystemUiMode.edgeToEdge] without redundant calls across rebuilds
  /// unless [force] is true (e.g. when restoring from fullscreen mode).
  static Future<void> restoreEdgeToEdge({
    Brightness? brightness,
    bool force = false,
  }) async {
    if (force || !_edgeToEdgeApplied) {
      _edgeToEdgeApplied = true;
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (brightness != null) {
      SystemChrome.setSystemUIOverlayStyle(edgeToEdgeOverlayStyle(brightness));
    }
  }

  /// Hides system bars for fullscreen media viewing.
  static Future<void> enterFullscreen() async {
    _edgeToEdgeApplied = false;
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: const [],
    );
  }

  @visibleForTesting
  static void resetStateForTest() {
    _edgeToEdgeApplied = false;
  }
}
