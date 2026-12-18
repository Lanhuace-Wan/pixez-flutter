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

import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';

/// Reading mode for [NovelViewerPage].
enum NovelReadingMode {
  scroll, // Continuous vertical ListView reader (default)
  paged, // Paginated book reader
}

/// Page transition style when [NovelReadingMode.paged] is active.
enum NovelPageTransitionMode {
  curl, // Interactive page-curl simulation
  slide, // Horizontal page slide transition
  eInk, // Zero-duration instant swap for e-ink displays
}

/// Two-page spread behavior on wide / foldable displays.
enum NovelSpreadLayoutMode {
  auto, // Single on compact/medium; spread on unfolded foldable or >= 840dp
  single, // Always single page
  spread, // Force two-page spread when width >= 600dp or vertical hinge present
}

/// Reading surface theme preset.
enum ReaderSurfacePreset { system, sepia, sage, softDark, amoled }

/// Reading font family preset.
enum ReaderFontPreset { system, serif, monospace }

/// Canonical preference keys and persistence helpers for the novel reader.
class NovelReaderPrefs {
  NovelReaderPrefs._();

  static const String modeKey = 'novel_reader_mode';
  static const String pageTransitionKey = 'novel_reader_page_transition';
  static const String lastAnimatedTransitionKey =
      'novel_reader_last_animated_transition';
  static const String spreadModeKey = 'novel_reader_spread_mode';
  static const String lineHeightX10Key = 'novel_reader_line_height_x10';
  static const String surfacePresetKey = 'novel_reader_surface_preset';
  static const String fontPresetKey = 'novel_reader_font_preset';

  static NovelReadingMode loadReadingMode() {
    final index = Prefer.getInt(modeKey) ?? userSetting.novelReadingMode;
    return NovelReadingMode.values[index.clamp(
      0,
      NovelReadingMode.values.length - 1,
    )];
  }

  static Future<void> saveReadingMode(NovelReadingMode mode) async {
    await Prefer.setInt(modeKey, mode.index);
    runInAction(() {
      userSetting.novelReadingMode = mode.index;
    });
  }

  static NovelPageTransitionMode loadPageTransition() {
    final index = Prefer.getInt(pageTransitionKey) ?? 0;
    return NovelPageTransitionMode.values[index.clamp(
      0,
      NovelPageTransitionMode.values.length - 1,
    )];
  }

  static NovelPageTransitionMode loadLastAnimatedTransition() {
    final index = Prefer.getInt(lastAnimatedTransitionKey) ?? 0;
    final candidate = NovelPageTransitionMode.values[index.clamp(
      0,
      NovelPageTransitionMode.values.length - 1,
    )];
    return candidate == NovelPageTransitionMode.eInk
        ? NovelPageTransitionMode.curl
        : candidate;
  }

  static Future<void> savePageTransition(NovelPageTransitionMode mode) async {
    await Prefer.setInt(pageTransitionKey, mode.index);
    if (mode != NovelPageTransitionMode.eInk) {
      await Prefer.setInt(lastAnimatedTransitionKey, mode.index);
    }
  }

  static NovelSpreadLayoutMode loadSpreadLayout() {
    final index = Prefer.getInt(spreadModeKey) ?? 0;
    return NovelSpreadLayoutMode.values[index.clamp(
      0,
      NovelSpreadLayoutMode.values.length - 1,
    )];
  }

  static Future<void> saveSpreadLayout(NovelSpreadLayoutMode mode) async {
    await Prefer.setInt(spreadModeKey, mode.index);
  }

  static double loadFontSize() {
    return userSetting.novelFontsize.clamp(12.0, 32.0);
  }

  static Future<void> saveFontSize(double fontSize) async {
    await userSetting.setNovelFontsize(fontSize.clamp(12.0, 32.0));
  }

  static double loadLineHeight() {
    final saved = Prefer.getInt(lineHeightX10Key);
    if (saved == null) return 1.7;
    return (saved / 10.0).clamp(1.2, 2.4);
  }

  static Future<void> saveLineHeight(double lineHeight) async {
    final clamped = (lineHeight.clamp(1.2, 2.4) * 10).round();
    await Prefer.setInt(lineHeightX10Key, clamped);
  }

  static ReaderSurfacePreset loadSurfacePreset() {
    final index = Prefer.getInt(surfacePresetKey) ?? 0;
    return ReaderSurfacePreset.values[index.clamp(
      0,
      ReaderSurfacePreset.values.length - 1,
    )];
  }

  static Future<void> saveSurfacePreset(ReaderSurfacePreset preset) async {
    await Prefer.setInt(surfacePresetKey, preset.index);
  }

  static ReaderFontPreset loadFontPreset() {
    final index = Prefer.getInt(fontPresetKey) ?? 0;
    return ReaderFontPreset.values[index.clamp(
      0,
      ReaderFontPreset.values.length - 1,
    )];
  }

  static Future<void> saveFontPreset(ReaderFontPreset preset) async {
    await Prefer.setInt(fontPresetKey, preset.index);
  }
}

/// Immutable snapshot of all novel reader settings.
@immutable
class NovelReaderSettings {
  const NovelReaderSettings({
    this.readingMode = NovelReadingMode.scroll,
    this.pageTransition = NovelPageTransitionMode.curl,
    this.lastAnimatedTransition = NovelPageTransitionMode.curl,
    this.spreadLayout = NovelSpreadLayoutMode.auto,
    this.fontSize = 16.0,
    this.lineHeight = 1.7,
    this.surfacePreset = ReaderSurfacePreset.system,
    this.fontPreset = ReaderFontPreset.system,
  });

  final NovelReadingMode readingMode;
  final NovelPageTransitionMode pageTransition;
  final NovelPageTransitionMode lastAnimatedTransition;
  final NovelSpreadLayoutMode spreadLayout;
  final double fontSize;
  final double lineHeight;
  final ReaderSurfacePreset surfacePreset;
  final ReaderFontPreset fontPreset;

  bool get isEInkMode => pageTransition == NovelPageTransitionMode.eInk;

  String? get resolvedFontFamily {
    return switch (fontPreset) {
      ReaderFontPreset.system => null,
      ReaderFontPreset.serif => 'serif',
      ReaderFontPreset.monospace => 'monospace',
    };
  }

  static NovelReaderSettings load() {
    return NovelReaderSettings(
      readingMode: NovelReaderPrefs.loadReadingMode(),
      pageTransition: NovelReaderPrefs.loadPageTransition(),
      lastAnimatedTransition: NovelReaderPrefs.loadLastAnimatedTransition(),
      spreadLayout: NovelReaderPrefs.loadSpreadLayout(),
      fontSize: NovelReaderPrefs.loadFontSize(),
      lineHeight: NovelReaderPrefs.loadLineHeight(),
      surfacePreset: NovelReaderPrefs.loadSurfacePreset(),
      fontPreset: NovelReaderPrefs.loadFontPreset(),
    );
  }

  NovelReaderSettings copyWith({
    NovelReadingMode? readingMode,
    NovelPageTransitionMode? pageTransition,
    NovelPageTransitionMode? lastAnimatedTransition,
    NovelSpreadLayoutMode? spreadLayout,
    double? fontSize,
    double? lineHeight,
    ReaderSurfacePreset? surfacePreset,
    ReaderFontPreset? fontPreset,
  }) {
    return NovelReaderSettings(
      readingMode: readingMode ?? this.readingMode,
      pageTransition: pageTransition ?? this.pageTransition,
      lastAnimatedTransition:
          lastAnimatedTransition ?? this.lastAnimatedTransition,
      spreadLayout: spreadLayout ?? this.spreadLayout,
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      surfacePreset: surfacePreset ?? this.surfacePreset,
      fontPreset: fontPreset ?? this.fontPreset,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovelReaderSettings &&
        other.readingMode == readingMode &&
        other.pageTransition == pageTransition &&
        other.lastAnimatedTransition == lastAnimatedTransition &&
        other.spreadLayout == spreadLayout &&
        other.fontSize == fontSize &&
        other.lineHeight == lineHeight &&
        other.surfacePreset == surfacePreset &&
        other.fontPreset == fontPreset;
  }

  @override
  int get hashCode => Object.hash(
    readingMode,
    pageTransition,
    lastAnimatedTransition,
    spreadLayout,
    fontSize,
    lineHeight,
    surfacePreset,
    fontPreset,
  );
}

/// Resolved color palette for the novel reader surface & overlays.
@immutable
class NovelReaderPalette {
  const NovelReaderPalette({
    required this.background,
    required this.foreground,
    required this.mutedForeground,
    required this.cardSurface,
    required this.divider,
    required this.accent,
    required this.backfaceColor,
    required this.shadowColor,
    required this.brightness,
  });

  final Color background;
  final Color foreground;
  final Color mutedForeground;
  final Color cardSurface;
  final Color divider;
  final Color accent;
  final Color backfaceColor;
  final Color shadowColor;
  final Brightness brightness;

  /// System status/navigation bar overlay style matched to the active paper
  /// brightness rather than the host app theme brightness.
  SystemUiOverlayStyle get systemOverlayStyle {
    final isLightPaper = brightness == Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isLightPaper
          ? Brightness.dark
          : Brightness.light,
      statusBarBrightness: isLightPaper ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: isLightPaper
          ? Brightness.dark
          : Brightness.light,
    );
  }

  static ThemeData? _maybeThemeOf(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppTokens>() != null ? theme : null;
  }

  static NovelReaderPalette resolve(
    BuildContext context,
    ReaderSurfacePreset preset,
  ) {
    final theme = _maybeThemeOf(context);
    final colorScheme = theme?.colorScheme;
    final brightness = _resolveViewerBrightness(context);
    final isDark = brightness == Brightness.dark;
    final isEInk = userSetting.isEInkMode;
    final shadow = colorScheme?.shadow ?? Colors.black;

    return switch (preset) {
      ReaderSurfacePreset.sepia => NovelReaderPalette(
        background: const Color(0xFFF5EFE0),
        foreground: const Color(0xFF3B2F23),
        mutedForeground: const Color(0xFF6E5D4F),
        cardSurface: const Color(0xFFEBE2CE),
        divider: const Color(0xFFD8CCB4),
        accent: isEInk ? const Color(0xFF000000) : const Color(0xFF7A4419),
        backfaceColor: const Color(0xFFE9E0CB),
        shadowColor: shadow,
        brightness: Brightness.light,
      ),
      ReaderSurfacePreset.sage => NovelReaderPalette(
        background: const Color(0xFFE8F0E5),
        foreground: const Color(0xFF233325),
        mutedForeground: const Color(0xFF526654),
        cardSurface: const Color(0xFFDCE7D8),
        divider: const Color(0xFFC5D5C0),
        accent: isEInk ? const Color(0xFF000000) : const Color(0xFF1F5E3B),
        backfaceColor: const Color(0xFFDDE7D9),
        shadowColor: shadow,
        brightness: Brightness.light,
      ),
      ReaderSurfacePreset.softDark => NovelReaderPalette(
        background: const Color(0xFF18191D),
        foreground: const Color(0xFFDDDDE2),
        mutedForeground: const Color(0xFFA0A1AC),
        cardSurface: const Color(0xFF22242A),
        divider: const Color(0xFF343740),
        accent: isEInk ? const Color(0xFFFFFFFF) : const Color(0xFF8AB4F8),
        backfaceColor: const Color(0xFF202228),
        shadowColor: shadow,
        brightness: Brightness.dark,
      ),
      ReaderSurfacePreset.amoled => NovelReaderPalette(
        background: const Color(0xFF000000),
        foreground: const Color(0xFFC8C8CE),
        mutedForeground: const Color(0xFF8E8E96),
        cardSurface: const Color(0xFF121216),
        divider: const Color(0xFF26262C),
        accent: isEInk ? const Color(0xFFFFFFFF) : const Color(0xFF9EC5FE),
        backfaceColor: const Color(0xFF0E0E12),
        shadowColor: shadow,
        brightness: Brightness.dark,
      ),
      ReaderSurfacePreset.system => () {
        final surface =
            colorScheme?.surface ??
            (isDark ? const Color(0xFF141218) : const Color(0xFFFEF7FF));
        final isDarkSurface = surface.computeLuminance() < 0.5;
        final isAmoledSurface =
            isDark && surface.toARGB32() == 0xFF000000 && !isEInk;
        final fg = isAmoledSurface
            ? const Color(0xFFD4D4DA)
            : (colorScheme?.onSurface ??
                  (isDark ? const Color(0xFFE6E0E9) : const Color(0xFF1D1B20)));
        final muted =
            colorScheme?.onSurfaceVariant ??
            (isDark ? const Color(0xFFCAC4D0) : const Color(0xFF49454F));
        final card =
            colorScheme?.surfaceContainerLow ??
            (isAmoledSurface
                ? const Color(0xFF101014)
                : (isDark ? const Color(0xFF1D1B20) : const Color(0xFFF7F2FA)));
        final div =
            colorScheme?.outlineVariant ??
            (isDark ? const Color(0xFF49454F) : const Color(0xFFCAC4D0));
        final backface = isAmoledSurface
            ? const Color(0xFF0F0F13)
            : (colorScheme?.surfaceContainer ??
                  (isDark ? const Color(0xFF211F26) : const Color(0xFFF3EDF7)));
        final systemAccent = isEInk
            ? (isDarkSurface
                  ? const Color(0xFFFFFFFF)
                  : const Color(0xFF000000))
            : (isDarkSurface
                  ? const Color(0xFF8AB4F8)
                  : const Color(0xFF1A56A8));
        return NovelReaderPalette(
          background: surface,
          foreground: fg,
          mutedForeground: muted,
          cardSurface: card,
          divider: div,
          accent: systemAccent,
          backfaceColor: backface,
          shadowColor: shadow,
          brightness: brightness,
        );
      }(),
    };
  }

  TextStyle buildBodyTextStyle(
    BuildContext context, {
    required double fontSize,
    required double lineHeight,
    required ReaderFontPreset fontPreset,
  }) {
    final base = _maybeThemeOf(context)?.textTheme.bodyLarge ?? const TextStyle();
    final fontFamily = switch (fontPreset) {
      ReaderFontPreset.system => null,
      ReaderFontPreset.serif => 'serif',
      ReaderFontPreset.monospace => 'monospace',
    };
    return base.copyWith(
      fontSize: fontSize,
      height: lineHeight,
      fontFamily: fontFamily,
      color: foreground,
    );
  }
}

Brightness _resolveViewerBrightness(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.extension<AppTokens>() != null) {
    return theme.brightness;
  }
  final defaultColor = DefaultTextStyle.of(context).style.color;
  if (defaultColor != null) {
    return defaultColor.computeLuminance() > 0.5
        ? Brightness.dark
        : Brightness.light;
  }
  return switch (userSetting.themeMode) {
    ThemeMode.dark => Brightness.dark,
    ThemeMode.light => Brightness.light,
    ThemeMode.system =>
      MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light,
  };
}

/// Ensures [child] has both a Material [Theme] (with [AppTokens]) and
/// [MaterialLocalizations] (plus [AppLocalizations] when missing), so Material
/// widgets, sheets, and dialogs pushed from inside `FluentApp` never crash or
/// inherit `FluentApp`'s legacy swatch `Theme`.
Widget ensureMaterialViewerContext(
  BuildContext context,
  Widget child, {
  BuildContext? hintContext,
}) {
  final hasTheme = Theme.of(context).extension<AppTokens>() != null;
  final hasMaterialL10n =
      Localizations.of<MaterialLocalizations>(
        context,
        MaterialLocalizations,
      ) !=
      null;
  final hasAppL10n = AppLocalizations.of(context) != null;

  if (hasTheme && hasMaterialL10n && hasAppL10n) {
    return child;
  }

  final sourceContext = hintContext ?? context;
  Widget result = child;

  if (!hasTheme) {
    final brightness = _resolveViewerBrightness(sourceContext);
    final themeData = AppThemeBuilder.build(
      brightness: brightness,
      seedColor: userSetting.seedColor,
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: userSetting.isAMOLED,
      variant: userSetting.schemeVariant,
      isEInk: userSetting.isEInkMode,
      disableAnimations: userSetting.disableAnimations,
    );
    result = Theme(data: themeData, child: result);
  }

  if (!hasMaterialL10n || !hasAppL10n) {
    final targetLocale = Localizations.maybeLocaleOf(context);
    final hintLocale = Localizations.maybeLocaleOf(sourceContext);
    final resolvedLocale = hintLocale ?? targetLocale ?? const Locale('en', 'US');
    final canIncludeAppL10n =
        !hasAppL10n && AppLocalizations.delegate.isSupported(resolvedLocale);
    final delegates = <LocalizationsDelegate<dynamic>>[
      if (canIncludeAppL10n) AppLocalizations.delegate,
      if (!hasMaterialL10n) ...GlobalMaterialLocalizations.delegates,
    ];
    if (delegates.isNotEmpty) {
      if (targetLocale != null) {
        result = Localizations.override(
          context: context,
          locale: hintLocale != null && hintLocale != targetLocale
              ? hintLocale
              : null,
          delegates: delegates,
          child: result,
        );
      } else {
        result = Localizations(
          locale: resolvedLocale,
          delegates: <LocalizationsDelegate<dynamic>>[
            if (AppLocalizations.delegate.isSupported(resolvedLocale))
              AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          child: result,
        );
      }
    }
  }

  return result;
}

/// Reading position anchor used across page turns, re-pagination, and mode
/// switches.
@immutable
class NovelProgressAnchor {
  const NovelProgressAnchor({
    required this.spanIndex,
    required this.charOffset,
    required this.fraction,
  });

  /// Index into `NovelStore.spans` (`-1` = cover/intro, `spans.length` = end page).
  final int spanIndex;

  /// Global UTF-16 offset within normalized novel body text (`>= 0`).
  final int charOffset;

  /// Normalized `[0.0, 1.0]` progress through body content.
  final double fraction;

  Map<String, dynamic> toJson({required int updatedAt}) {
    return <String, dynamic>{
      'spanIndex': spanIndex,
      'charOffset': charOffset,
      'fraction': fraction,
      'updatedAt': updatedAt,
    };
  }

  static NovelProgressAnchor? fromJson(Map<String, dynamic> json) {
    final spanIndex = json['spanIndex'];
    final charOffset = json['charOffset'];
    final fraction = json['fraction'];
    if (spanIndex is! num || charOffset is! num || fraction is! num) {
      return null;
    }
    return NovelProgressAnchor(
      spanIndex: spanIndex.toInt(),
      charOffset: max(0, charOffset.toInt()),
      fraction: fraction.toDouble().clamp(0.0, 1.0),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovelProgressAnchor &&
        other.spanIndex == spanIndex &&
        other.charOffset == charOffset &&
        other.fraction == fraction;
  }

  @override
  int get hashCode => Object.hash(spanIndex, charOffset, fraction);
}

/// Bounded LRU persistence store for cross-mode / paged reading progress
/// backed by [Prefer] under [prefKey].
class NovelReaderProgressStore {
  NovelReaderProgressStore._();

  static const String prefKey = 'novel_reader_progress_v1';
  static const int maxEntries = 200;

  static Map<String, Map<String, dynamic>> _readMap() {
    final raw = Prefer.getString(prefKey);
    if (raw == null || raw.isEmpty) {
      return <String, Map<String, dynamic>>{};
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return <String, Map<String, dynamic>>{};
      }
      final result = <String, Map<String, dynamic>>{};
      for (final entry in decoded.entries) {
        final key = entry.key?.toString();
        final value = entry.value;
        if (key != null && value is Map) {
          result[key] = Map<String, dynamic>.from(value);
        }
      }
      return result;
    } catch (_) {
      return <String, Map<String, dynamic>>{};
    }
  }

  static NovelProgressAnchor? get(int novelId) {
    final map = _readMap();
    final entry = map[novelId.toString()];
    if (entry == null) return null;
    return NovelProgressAnchor.fromJson(entry);
  }

  static Future<void> save(
    int novelId,
    NovelProgressAnchor anchor, {
    int? updatedAtMillis,
  }) async {
    final map = _readMap();
    final timestamp =
        updatedAtMillis ?? DateTime.now().millisecondsSinceEpoch;
    map[novelId.toString()] = anchor.toJson(updatedAt: timestamp);

    if (map.length > maxEntries) {
      final entries = map.entries.toList()
        ..sort((a, b) {
          final aTs = (a.value['updatedAt'] as num?)?.toInt() ?? 0;
          final bTs = (b.value['updatedAt'] as num?)?.toInt() ?? 0;
          return aTs.compareTo(bTs);
        });
      final removeCount = map.length - maxEntries;
      for (var i = 0; i < removeCount; i++) {
        map.remove(entries[i].key);
      }
    }

    await Prefer.setString(prefKey, jsonEncode(map));
  }

  static Future<void> remove(int novelId) async {
    final map = _readMap();
    if (map.remove(novelId.toString()) != null) {
      await Prefer.setString(prefKey, jsonEncode(map));
    }
  }

  static Future<void> clear() async {
    await Prefer.remove(prefKey);
  }

  /// Deterministically estimates total scrollable body height for converting
  /// legacy Scroll mode pixel offsets (`bookedOffset > 0`) into a reading
  /// progress fraction without mutating `NovelViewerPersist`.
  static double estimateScrollHeight(
    List<NovelSpansData> spans,
    TextStyle textStyle,
    double contentWidth, {
    TextScaler textScaler = TextScaler.noScaling,
    Locale? locale,
  }) {
    if (spans.isEmpty) return 0.0;
    final effectiveWidth = max(120.0, contentWidth);
    var totalHeight = 0.0;

    for (final span in spans) {
      switch (span.type) {
        case NovelSpansType.newPage:
          totalHeight += 24.0;
        case NovelSpansType.pixivImage:
        case NovelSpansType.uploadedImage:
          totalHeight += 240.0;
        case NovelSpansType.normal:
        case NovelSpansType.chapter:
        case NovelSpansType.jumpUri:
        case NovelSpansType.rb:
          final painter = TextPainter(
            text: TextSpan(text: span.text, style: textStyle),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
            locale: locale,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToLastDescent: true,
            ),
          )..layout(maxWidth: effectiveWidth);
          totalHeight += painter.height;
          painter.dispose();
      }
    }

    return totalHeight;
  }
}
