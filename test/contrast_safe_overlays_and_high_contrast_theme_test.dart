import 'dart:io';
import 'dart:math' as math;

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/md3_badge.dart';
import 'package:pixez/component/media_gradient_scrim.dart';
import 'package:pixez/component/media_overlay_badge.dart';
import 'package:pixez/component/new_version_chip.dart' as material_chip;
import 'package:pixez/fluent/component/new_version_chip.dart' as fluent_chip;
import 'package:pixez/fluent/fluent_theme.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:pixez/utils/system_ui_helper.dart';

/// Alpha-composites [foreground] over opaque [background] in sRGB.
Color _compositeOver(Color foreground, Color background) {
  final a = foreground.a;
  final r = foreground.r * a + background.r * (1.0 - a);
  final g = foreground.g * a + background.g * (1.0 - a);
  final b = foreground.b * a + background.b * (1.0 - a);
  return Color.from(alpha: 1.0, red: r, green: g, blue: b);
}

/// Computes WCAG 2.2 relative contrast ratio between two opaque colors.
double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

List<({String name, ThemeData theme})> _allThemes() {
  const seed = Color(0xFF42A5F5);
  final lightScheme = ColorScheme.fromSeed(seedColor: seed);
  final darkScheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: Brightness.dark,
  );
  return [
    (name: 'light', theme: AppTheme.buildTheme(colorScheme: lightScheme)),
    (name: 'dark', theme: AppTheme.buildTheme(colorScheme: darkScheme)),
    (
      name: 'amoled',
      theme: AppTheme.buildTheme(colorScheme: darkScheme, isAMOLED: true),
    ),
    (
      name: 'highContrastLight',
      theme: AppTheme.buildTheme(colorScheme: lightScheme, highContrast: true),
    ),
    (
      name: 'highContrastDarkAmoled',
      theme: AppTheme.buildTheme(
        colorScheme: darkScheme,
        isAMOLED: true,
        highContrast: true,
      ),
    ),
  ];
}

Widget _wrapMaterial(Widget child, {required ThemeData theme}) {
  return MaterialApp(
    theme: theme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('MediaOverlayBadge contrast', () {
    testWidgets(
      'meets >= 4.5:1 contrast over pure #FFFFFF artwork across light, dark, AMOLED, and high-contrast themes',
      (tester) async {
        const whiteArtwork = Color(0xFFFFFFFF);
        for (final entry in _allThemes()) {
          await tester.pumpWidget(
            _wrapMaterial(
              const MediaOverlayBadge(label: '12'),
              theme: entry.theme,
            ),
          );
          await tester.pump();

          final badge = tester.widget<Md3Badge>(find.byType(Md3Badge));
          expect(badge.backgroundColor, isNotNull);
          expect(badge.foregroundColor, isNotNull);
          expect(
            badge.backgroundColor!.a,
            greaterThanOrEqualTo(MediaOverlayBadge.minScrimAlpha),
            reason: '${entry.name} scrim alpha must be >= 0.72',
          );

          final compositedBg = _compositeOver(
            badge.backgroundColor!,
            whiteArtwork,
          );
          final ratio = _contrastRatio(badge.foregroundColor!, compositedBg);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason:
                '${entry.name} MediaOverlayBadge contrast ($ratio) must be >= 4.5:1 over #FFFFFF',
          );
        }
      },
    );

    testWidgets('clamps scrimAlpha below 0.72 up to 0.72', (tester) async {
      await tester.pumpWidget(
        _wrapMaterial(
          const MediaOverlayBadge(label: 'AI', scrimAlpha: 0.25),
          theme: _allThemes().first.theme,
        ),
      );
      await tester.pump();

      final badge = tester.widget<Md3Badge>(find.byType(Md3Badge));
      expect(badge.backgroundColor!.a, closeTo(0.72, 0.005));
    });
  });

  group('MediaGradientScrim contrast', () {
    testWidgets(
      'reaches >= 0.72 alpha behind the full text area and guarantees >= 4.5:1 over #FFFFFF across themes',
      (tester) async {
        const whiteArtwork = Color(0xFFFFFFFF);
        for (final entry in _allThemes()) {
          await tester.pumpWidget(
            _wrapMaterial(
              const SizedBox(
                width: 240,
                height: 160,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: MediaGradientScrim(
                    minScrimAlpha: 0.3, // intentionally low to verify clamping
                    child: Text(
                      'Spotlight Title',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
              theme: entry.theme,
            ),
          );
          await tester.pump();

          final decoratedBox = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byType(MediaGradientScrim),
              matching: find.byType(DecoratedBox),
            ),
          );
          final decoration = decoratedBox.decoration as BoxDecoration;
          final gradient = decoration.gradient! as LinearGradient;
          expect(gradient.colors.length, 3);
          expect(gradient.colors[1].a, closeTo(0.72, 0.005));
          expect(gradient.colors[2].a, greaterThanOrEqualTo(0.72));

          final compositedMid = _compositeOver(gradient.colors[1], whiteArtwork);
          final compositedEnd = _compositeOver(gradient.colors[2], whiteArtwork);
          expect(
            _contrastRatio(Colors.white, compositedMid),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.name} mid-scrim contrast must be >= 4.5:1',
          );
          expect(
            _contrastRatio(Colors.white, compositedEnd),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.name} bottom-scrim contrast must be >= 4.5:1',
          );
        }
      },
    );
  });

  group('NewVersionChip contrast (Material & Fluent)', () {
    testWidgets(
      'Material NewVersionChip uses colorScheme.error/onError with >= 4.5:1 contrast across all themes',
      (tester) async {
        for (final entry in _allThemes()) {
          await tester.pumpWidget(
            _wrapMaterial(
              const material_chip.NewVersionChip(),
              theme: entry.theme,
            ),
          );
          await tester.pumpAndSettle();

          final badge = tester.widget<Md3Badge>(find.byType(Md3Badge));
          final cs = entry.theme.colorScheme;
          expect(badge.backgroundColor, cs.error);
          expect(badge.foregroundColor, cs.onError);
          expect(
            _contrastRatio(badge.foregroundColor!, badge.backgroundColor!),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.name} NewVersionChip contrast must be >= 4.5:1',
          );
        }
      },
    );

    testWidgets(
      'Fluent NewVersionChip uses accessible dark red background achieving >= 4.5:1 with white text',
      (tester) async {
        await tester.pumpWidget(
          fluent.FluentApp(
            home: const fluent.ScaffoldPage(
              content: Center(child: fluent_chip.NewVersionChip()),
            ),
          ),
        );
        await tester.pump();

        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(fluent_chip.NewVersionChip),
            matching: find.byType(Container),
          ),
        );
        final decoration = container.decoration! as BoxDecoration;
        final bg = decoration.color!;
        final text = tester.widget<Text>(
          find.descendant(
            of: find.byType(fluent_chip.NewVersionChip),
            matching: find.byType(Text),
          ),
        );
        final fg = text.style!.color!;
        expect(bg, fluent_chip.NewVersionChip.accessibleBackgroundColor);
        expect(_contrastRatio(fg, bg), greaterThanOrEqualTo(4.5));
      },
    );
  });

  group('UserBookmarkTagPage input border contrast (WCAG SC 1.4.11)', () {
    testWidgets(
      'OutlineInputBorder with colorScheme.outline and colorScheme.primary meets >= 3:1 against surface',
      (tester) async {
        for (final entry in _allThemes()) {
          final cs = entry.theme.colorScheme;
          final enabledBorder = OutlineInputBorder(
            borderRadius: const BorderRadius.all(Radius.circular(10.0)),
            borderSide: BorderSide(color: cs.outline),
          );
          final focusedBorder = OutlineInputBorder(
            borderRadius: const BorderRadius.all(Radius.circular(10.0)),
            borderSide: BorderSide(color: cs.primary, width: 2.0),
          );

          await tester.pumpWidget(
            _wrapMaterial(
              PixezTextFormField(
                labelText: 'Tag',
                compact: true,
                border: enabledBorder,
                enabledBorder: enabledBorder,
                focusedBorder: focusedBorder,
              ),
              theme: entry.theme,
            ),
          );
          await tester.pump();

          final textField = tester.widget<TextField>(find.byType(TextField));
          final decoration = textField.decoration!;
          expect(decoration.enabledBorder, isA<OutlineInputBorder>());
          expect(decoration.focusedBorder, isA<OutlineInputBorder>());

          final outlineColor =
              (decoration.enabledBorder! as OutlineInputBorder).borderSide.color;
          final focusedColor =
              (decoration.focusedBorder! as OutlineInputBorder).borderSide.color;
          expect(outlineColor, cs.outline);
          expect(focusedColor, cs.primary);

          expect(
            _contrastRatio(outlineColor, cs.surface),
            greaterThanOrEqualTo(3.0),
            reason: '${entry.name} outline border contrast must be >= 3:1',
          );
          expect(
            _contrastRatio(focusedColor, cs.surface),
            greaterThanOrEqualTo(3.0),
            reason: '${entry.name} focused border contrast must be >= 3:1',
          );
        }
      },
    );

    test(
      'UserBookmarkTagPage source adopts MD3 OutlineInputBorder without 0.4 alpha border',
      () {
        final source = File(
          'lib/page/user/bookmark/tag/user_bookmark_tag_page.dart',
        ).readAsStringSync();
        expect(source, contains('OutlineInputBorder'));
        expect(source, contains('colorScheme.outline'));
        expect(source, contains('colorScheme.primary'));
        expect(source, isNot(contains('withValues(alpha: 0.4)')));
      },
    );
  });

  group('High-contrast themes & navigation bar contrast enforcement', () {
    testWidgets(
      'MaterialApp activates highContrastTheme and highContrastDarkTheme when MediaQuery highContrast is true',
      (tester) async {
        const seed = Color(0xFF42A5F5);
        final lightScheme = ColorScheme.fromSeed(seedColor: seed);
        final darkScheme = ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        );
        final lightHc = AppTheme.buildHighContrastColorScheme(
          seedColor: seed,
          brightness: Brightness.light,
        );
        final darkHc = AppTheme.buildHighContrastColorScheme(
          seedColor: seed,
          brightness: Brightness.dark,
        );

        late ColorScheme resolvedLight;
        late ColorScheme resolvedDark;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              highContrast: true,
              platformBrightness: Brightness.light,
            ),
            child: MaterialApp(
              themeMode: ThemeMode.light,
              theme: AppTheme.buildTheme(colorScheme: lightScheme),
              darkTheme: AppTheme.buildTheme(colorScheme: darkScheme),
              highContrastTheme: AppTheme.buildTheme(
                colorScheme: lightHc,
              ),
              highContrastDarkTheme: AppTheme.buildTheme(
                colorScheme: darkHc,
                isAMOLED: true,
              ),
              home: Builder(
                builder: (context) {
                  resolvedLight = Theme.of(context).colorScheme;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(resolvedLight.primary, lightHc.primary);
        expect(resolvedLight.outline, lightHc.outline);
        expect(
          _contrastRatio(resolvedLight.onSurface, resolvedLight.surface),
          greaterThanOrEqualTo(7.0),
        );

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              highContrast: true,
              platformBrightness: Brightness.dark,
            ),
            child: MaterialApp(
              themeMode: ThemeMode.dark,
              theme: AppTheme.buildTheme(colorScheme: lightScheme),
              darkTheme: AppTheme.buildTheme(
                colorScheme: darkScheme,
                isAMOLED: true,
              ),
              highContrastTheme: AppTheme.buildTheme(
                colorScheme: lightHc,
              ),
              highContrastDarkTheme: AppTheme.buildTheme(
                colorScheme: darkHc,
                isAMOLED: true,
              ),
              home: Builder(
                builder: (context) {
                  resolvedDark = Theme.of(context).colorScheme;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(resolvedDark.surface, const Color(0xFF000000));
        expect(resolvedDark.primary, darkHc.primary);
        expect(
          _contrastRatio(resolvedDark.onSurface, resolvedDark.surface),
          greaterThanOrEqualTo(15.0),
        );
      },
    );

    testWidgets(
      'FluentApp reacts to MediaQuery.highContrastOf(context) with high-contrast opaque theme',
      (tester) async {
        const seed = Color(0xFF42A5F5);
        final lightScheme = ColorScheme.fromSeed(seedColor: seed);
        final darkScheme = ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        );
        const zeroDuration = Duration.zero;
        const focusTheme = fluent.FocusThemeData(glowFactor: 0.0);

        late fluent.FluentThemeData standardTheme;
        late fluent.FluentThemeData highContrastTheme;

        Widget buildHarness({required bool highContrast}) {
          return MediaQuery(
            data: MediaQueryData(highContrast: highContrast),
            child: Builder(
              builder: (context) {
                final hc = MediaQuery.highContrastOf(context);
                return fluent.FluentApp(
                  themeMode: fluent.ThemeMode.dark,
                  theme: buildFluentThemeData(
                    brightness: Brightness.light,
                    colorScheme: lightScheme,
                    isAMOLED: false,
                    highContrast: hc,
                    focusTheme: focusTheme,
                    fasterAnimationDuration: zeroDuration,
                    fastAnimationDuration: zeroDuration,
                    mediumAnimationDuration: zeroDuration,
                    slowAnimationDuration: zeroDuration,
                    hasWindowEffect: true,
                  ),
                  darkTheme: buildFluentThemeData(
                    brightness: Brightness.dark,
                    colorScheme: darkScheme,
                    isAMOLED: false,
                    highContrast: hc,
                    focusTheme: focusTheme,
                    fasterAnimationDuration: zeroDuration,
                    fastAnimationDuration: zeroDuration,
                    mediumAnimationDuration: zeroDuration,
                    slowAnimationDuration: zeroDuration,
                    hasWindowEffect: true,
                  ),
                  home: Builder(
                    builder: (context) {
                      final theme = fluent.FluentTheme.of(context);
                      if (highContrast) {
                        highContrastTheme = theme;
                      } else {
                        standardTheme = theme;
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                );
              },
            ),
          );
        }

        await tester.pumpWidget(buildHarness(highContrast: false));
        await tester.pumpAndSettle();

        await tester.pumpWidget(buildHarness(highContrast: true));
        await tester.pumpAndSettle();

        expect(standardTheme.micaBackgroundColor, fluent.Colors.transparent);
        expect(highContrastTheme.micaBackgroundColor, fluent.Colors.black);
        expect(highContrastTheme.scaffoldBackgroundColor, fluent.Colors.black);
        expect(
          highContrastTheme.accentColor.normal,
          isNot(equals(standardTheme.accentColor.normal)),
        );
        expect(highContrastTheme.focusTheme.primaryBorder?.width, 2.0);
      },
    );

    test(
      'SystemUiHelper, main.dart, fluentui.dart, and fluent spotlight satisfy static invariants',
      () {
        final lightOverlay = SystemUiHelper.edgeToEdgeOverlayStyle(
          Brightness.light,
        );
        final darkOverlay = SystemUiHelper.edgeToEdgeOverlayStyle(
          Brightness.dark,
        );
        expect(lightOverlay.systemNavigationBarContrastEnforced, isTrue);
        expect(darkOverlay.systemNavigationBarContrastEnforced, isTrue);

        final mainSource = File('lib/main.dart').readAsStringSync();
        expect(mainSource, contains('highContrastTheme:'));
        expect(mainSource, contains('highContrastDarkTheme:'));

        final fluentUiSource = File('lib/fluent/fluentui.dart').readAsStringSync();
        expect(fluentUiSource, contains('MediaQuery.highContrastOf(context)'));
        expect(
          fluentUiSource,
          isNot(contains('systemNavigationBarContrastEnforced: false')),
        );

        final fluentSpotlightSource = File(
          'lib/fluent/page/hello/recom/recom_spotlight_page.dart',
        ).readAsStringSync();
        expect(fluentSpotlightSource, isNot(contains('255 *')));
      },
    );
  });
}
