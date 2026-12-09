import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const Color testSeed = Color(0xFF42A5F5);

  group('AppThemeBuilder', () {
    test('builds symmetric Light and Dark MD3 Baseline themes', () {
      final light = AppThemeBuilder.build(
        brightness: Brightness.light,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: false,
        variant: DynamicSchemeVariant.tonalSpot,
      );
      final dark = AppThemeBuilder.build(
        brightness: Brightness.dark,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: false,
        variant: DynamicSchemeVariant.tonalSpot,
      );

      for (final theme in <ThemeData>[light, dark]) {
        expect(theme.useMaterial3, isTrue);
        expect(theme.scaffoldBackgroundColor, equals(theme.colorScheme.surface));
        expect(theme.extension<AppTokens>(), isNotNull);
        expect(theme.appBarTheme.centerTitle, isFalse);
        expect(theme.appBarTheme.scrolledUnderElevation, equals(3));
        expect(
          theme.cardTheme.color,
          equals(theme.colorScheme.surfaceContainerLow),
        );
        expect(theme.cardTheme.elevation, equals(0));
        expect(theme.cardTheme.clipBehavior, equals(Clip.antiAlias));
        expect(
          theme.dialogTheme.backgroundColor,
          equals(theme.colorScheme.surfaceContainerHigh),
        );
        expect(theme.bottomSheetTheme.showDragHandle, isTrue);
        expect(
          theme.bottomSheetTheme.backgroundColor,
          equals(theme.colorScheme.surfaceContainerLow),
        );
        expect(theme.snackBarTheme.behavior, equals(SnackBarBehavior.floating));
        expect(
          theme.snackBarTheme.backgroundColor,
          equals(theme.colorScheme.inverseSurface),
        );
        expect(
          theme.navigationBarTheme.backgroundColor,
          equals(theme.colorScheme.surfaceContainer),
        );
        expect(
          theme.navigationBarTheme.indicatorColor,
          equals(theme.colorScheme.secondaryContainer),
        );
        expect(
          theme.navigationRailTheme.labelType,
          equals(NavigationRailLabelType.all),
        );
        expect(
          theme.tabBarTheme.dividerColor,
          equals(theme.colorScheme.outlineVariant),
        );
        expect(
          theme.pageTransitionsTheme.builders[TargetPlatform.android],
          isA<FadeForwardsPageTransitionsBuilder>(),
        );
        expect(
          theme.pageTransitionsTheme.builders[TargetPlatform.iOS],
          isA<CupertinoPageTransitionsBuilder>(),
        );
      }

      expect(light.brightness, equals(Brightness.light));
      expect(dark.brightness, equals(Brightness.dark));
    });

    test('sets contrast-accurate SystemUiOverlayStyle icon brightness', () {
      final lightScheme = ColorScheme.fromSeed(
        seedColor: testSeed,
        brightness: Brightness.light,
      );
      final darkScheme = ColorScheme.fromSeed(
        seedColor: testSeed,
        brightness: Brightness.dark,
      );

      final lightOverlay = AppThemeBuilder.systemOverlayStyle(lightScheme);
      final darkOverlay = AppThemeBuilder.systemOverlayStyle(darkScheme);

      expect(lightOverlay.statusBarIconBrightness, equals(Brightness.dark));
      expect(
        lightOverlay.systemNavigationBarIconBrightness,
        equals(Brightness.dark),
      );
      expect(lightOverlay.statusBarColor, equals(Colors.transparent));
      expect(lightOverlay.systemNavigationBarColor, equals(Colors.transparent));

      expect(darkOverlay.statusBarIconBrightness, equals(Brightness.light));
      expect(
        darkOverlay.systemNavigationBarIconBrightness,
        equals(Brightness.light),
      );
      expect(darkOverlay.statusBarColor, equals(Colors.transparent));
      expect(darkOverlay.systemNavigationBarColor, equals(Colors.transparent));
    });

    test('AMOLED dark uses pure black surface with stepped tonal containers', () {
      final amoled = AppThemeBuilder.build(
        brightness: Brightness.dark,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: true,
        variant: DynamicSchemeVariant.tonalSpot,
      );
      final scheme = amoled.colorScheme;

      expect(scheme.surface, equals(const Color(0xFF000000)));
      expect(scheme.surfaceContainerLowest, equals(const Color(0xFF000000)));
      expect(amoled.scaffoldBackgroundColor, equals(const Color(0xFF000000)));
      expect(scheme.surfaceContainerLow, isNot(equals(scheme.surface)));
      expect(
        scheme.surfaceContainerLow.computeLuminance(),
        greaterThan(scheme.surface.computeLuminance()),
      );
      expect(
        scheme.surfaceContainer.computeLuminance(),
        greaterThan(scheme.surfaceContainerLow.computeLuminance()),
      );
      expect(
        scheme.surfaceContainerHigh.computeLuminance(),
        greaterThan(scheme.surfaceContainer.computeLuminance()),
      );
      expect(
        scheme.surfaceContainerHighest.computeLuminance(),
        greaterThan(scheme.surfaceContainerHigh.computeLuminance()),
      );

      // AMOLED must not darken Light mode.
      final lightWithAmoledFlag = AppThemeBuilder.build(
        brightness: Brightness.light,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: true,
        variant: DynamicSchemeVariant.tonalSpot,
      );
      expect(
        lightWithAmoledFlag.colorScheme.surface,
        isNot(equals(const Color(0xFF000000))),
      );
      expect(
        lightWithAmoledFlag.colorScheme.surface.computeLuminance(),
        greaterThan(0.8),
      );
    });

    test('uses DynamicColor scheme when enabled and falls back when null', () {
      final dynamicLight = ColorScheme.fromSeed(
        seedColor: const Color(0xFF2E7D32),
        brightness: Brightness.light,
      );
      final withDynamic = AppThemeBuilder.build(
        brightness: Brightness.light,
        seedColor: testSeed,
        useDynamicColor: true,
        dynamicScheme: dynamicLight,
        isAmoled: false,
        variant: DynamicSchemeVariant.tonalSpot,
      );
      final withoutDynamic = AppThemeBuilder.build(
        brightness: Brightness.light,
        seedColor: testSeed,
        useDynamicColor: true,
        dynamicScheme: null,
        isAmoled: false,
        variant: DynamicSchemeVariant.tonalSpot,
      );

      expect(withDynamic.colorScheme.primary, equals(dynamicLight.primary));
      expect(
        withoutDynamic.colorScheme.primary,
        isNot(equals(dynamicLight.primary)),
      );
    });

    test('supports all curated DynamicSchemeVariant values in Light and Dark', () {
      expect(AppThemeBuilder.supportedSchemeVariants.length, equals(6));

      for (final variant in AppThemeBuilder.supportedSchemeVariants) {
        final light = AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          variant: variant,
        );
        final dark = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          variant: variant,
        );

        expect(light.colorScheme.brightness, equals(Brightness.light));
        expect(dark.colorScheme.brightness, equals(Brightness.dark));
        expect(AppThemeBuilder.schemeVariantLabel(variant), isNotEmpty);
      }

      // Bounds safety for persisted indices
      expect(AppThemeBuilder.normalizeSchemeVariantIndex(-1), equals(0));
      expect(AppThemeBuilder.normalizeSchemeVariantIndex(999), equals(0));
      expect(
        AppThemeBuilder.schemeVariantFromIndex(-1),
        equals(DynamicSchemeVariant.tonalSpot),
      );
      expect(
        AppThemeBuilder.schemeVariantFromIndex(999),
        equals(DynamicSchemeVariant.tonalSpot),
      );
    });
  });

  group('AppTokens & Fluent-safe fallback', () {
    test('copyWith and lerp behave predictably', () {
      final a = AppTokens.fallback;
      final b = a.copyWith(spacingMd: 20, radiusMd: 16);
      final mid = a.lerp(b, 0.5);

      expect(mid.spacingMd, closeTo(16.0, 0.001));
      expect(mid.radiusMd, closeTo(14.0, 0.001));
      expect(a.lerp(null, 0.5), equals(a));
    });

    testWidgets('returns fallback cleanly inside FluentApp without Material Theme', (
      tester,
    ) async {
      AppTokens? resolved;

      await tester.pumpWidget(
        fluent.FluentApp(
          home: Builder(
            builder: (context) {
              resolved = AppTokens.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved, equals(AppTokens.fallback));
    });

    testWidgets('returns theme extension inside MaterialApp', (tester) async {
      AppTokens? resolved;
      final theme = AppThemeBuilder.build(
        brightness: Brightness.dark,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: true,
        variant: DynamicSchemeVariant.vibrant,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              resolved = AppTokens.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolved, equals(theme.extension<AppTokens>()));
    });
  });

  group('AppFeedback', () {
    testWidgets('shows floating SnackBar via rootScaffoldMessengerKey', (
      tester,
    ) async {
      final theme = AppThemeBuilder.build(
        brightness: Brightness.light,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          scaffoldMessengerKey: rootScaffoldMessengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      AppFeedback.showMessage('Saved to gallery');
      await tester.pump();
      expect(find.text('Saved to gallery'), findsOneWidget);

      AppFeedback.showError('Network error');
      await tester.pump();
      expect(find.text('Network error'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar).last);
      expect(snackBar.backgroundColor, equals(theme.colorScheme.errorContainer));
      expect(snackBar.behavior, equals(SnackBarBehavior.floating));
    });

    testWidgets('falls back cleanly without throwing inside FluentApp', (
      tester,
    ) async {
      BuildContext? capturedContext;

      await tester.pumpWidget(
        fluent.FluentApp(
          home: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(
        () => AppFeedback.showMessage('Fluent toast', context: capturedContext),
        returnsNormally,
      );
      expect(
        () => AppFeedback.showError('Fluent error', context: capturedContext),
        returnsNormally,
      );
    });
  });

  group('ThemePage & ColorPickPage', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      userSetting.prefs = await SharedPreferences.getInstance();
      userSetting.themeMode = ThemeMode.system;
      userSetting.isAMOLED = false;
      userSetting.isEInkMode = false;
      userSetting.useDynamicColor = false;
      userSetting.schemeVariantIndex = 0;
      userSetting.seedColor = testSeed;
    });

    Widget wrapMaterial(Widget child, {ThemeData? theme}) {
      return MaterialApp(
        theme:
            theme ??
            AppThemeBuilder.build(
              brightness: Brightness.light,
              seedColor: testSeed,
              useDynamicColor: false,
              dynamicScheme: null,
              isAmoled: false,
            ),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: child,
      );
    }

    testWidgets('ThemePage renders cleanly at narrow and wide viewports', (
      tester,
    ) async {
      for (final size in const <Size>[Size(360, 800), Size(1024, 768)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(wrapMaterial(const ThemePage()));
        await tester.pumpAndSettle();

        expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
        expect(find.byType(SwitchListTile), findsNWidgets(5));
        if (find.byType(ChoiceChip).evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            find.widgetWithText(ChoiceChip, 'Tonal Spot'),
            250,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
        }
        expect(
          find.byType(ChoiceChip),
          findsNWidgets(AppThemeBuilder.supportedSchemeVariants.length),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'ColorPickPage hex dialog handles cancel and #RRGGBB input without crashing',
      (tester) async {
        await tester.pumpWidget(
          wrapMaterial(const ColorPickPage(initialColor: testSeed)),
        );
        await tester.pumpAndSettle();

        // Open HEX dialog and cancel -> must not crash with null cast error.
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Open HEX dialog again and enter 7-char #FF5722 -> must parse cleanly.
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '#FF5722');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
