import 'dart:io';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:pixez/utils/system_ui_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppTheme shared factory', () {
    test('builds light, dark, and AMOLED themes with matching component themes', () {
      final lightScheme = ColorScheme.fromSeed(seedColor: Colors.blue);
      final darkScheme = ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      );

      final lightTheme = AppTheme.buildTheme(colorScheme: lightScheme);
      final darkTheme = AppTheme.buildTheme(colorScheme: darkScheme);
      final amoledTheme = AppTheme.buildTheme(
        colorScheme: darkScheme,
        isAMOLED: true,
      );

      for (final theme in [lightTheme, darkTheme, amoledTheme]) {
        expect(theme.useMaterial3, isTrue);
        expect(theme.scaffoldBackgroundColor, theme.colorScheme.surface);
        expect(theme.pageTransitionsTheme, AppTheme.pageTransitionsTheme);
        expect(
          theme.tabBarTheme,
          AppTheme.buildTabBarTheme(theme.colorScheme),
        );
        expect(
          theme.chipTheme.backgroundColor,
          theme.colorScheme.surfaceContainerLow,
        );
        expect(
          theme.dialogTheme.backgroundColor,
          theme.colorScheme.surfaceContainerHigh,
        );
      }

      expect(lightTheme.brightness, Brightness.light);
      expect(darkTheme.brightness, Brightness.dark);
      expect(amoledTheme.brightness, Brightness.dark);
    });

    test('adapts AMOLED ColorScheme surface roles from pure black upward', () {
      final darkScheme = ColorScheme.fromSeed(
        seedColor: const Color(0xFFFB7299),
        brightness: Brightness.dark,
      );
      final amoled = AppTheme.adaptAmoledColorScheme(darkScheme);

      expect(amoled.surface, const Color(0xFF000000));
      expect(amoled.surfaceContainerLowest, const Color(0xFF000000));
      expect(
        amoled.surfaceContainerLow.computeLuminance(),
        greaterThan(amoled.surfaceContainerLowest.computeLuminance()),
      );
      expect(
        amoled.surfaceContainer.computeLuminance(),
        greaterThan(amoled.surfaceContainerLow.computeLuminance()),
      );
      expect(
        amoled.surfaceContainerHigh.computeLuminance(),
        greaterThan(amoled.surfaceContainer.computeLuminance()),
      );
      expect(
        amoled.surfaceContainerHighest.computeLuminance(),
        greaterThan(amoled.surfaceContainerHigh.computeLuminance()),
      );
      expect(amoled.onSurface, darkScheme.onSurface);
      expect(amoled.primary, darkScheme.primary);
    });

    test('adaptAmoledColorScheme leaves light schemes unchanged', () {
      final lightScheme = ColorScheme.fromSeed(seedColor: Colors.cyan);
      expect(AppTheme.adaptAmoledColorScheme(lightScheme), lightScheme);
    });

    test('preserves dynamic color harmonization across light, dark, and AMOLED', () {
      final lightDynamic = ColorScheme.fromSeed(seedColor: Colors.green)
          .harmonized();
      final darkDynamic = ColorScheme.fromSeed(
        seedColor: Colors.green,
        brightness: Brightness.dark,
      ).harmonized();

      final lightTheme = AppTheme.buildTheme(colorScheme: lightDynamic);
      final darkTheme = AppTheme.buildTheme(colorScheme: darkDynamic);
      final amoledTheme = AppTheme.buildTheme(
        colorScheme: darkDynamic,
        isAMOLED: true,
      );

      expect(lightTheme.colorScheme.primary, lightDynamic.primary);
      expect(darkTheme.colorScheme.primary, darkDynamic.primary);
      expect(amoledTheme.colorScheme.primary, darkDynamic.primary);
      expect(amoledTheme.colorScheme.surface, const Color(0xFF000000));
    });

    testWidgets('AMOLED theme renders pure-black scaffold and tonal containers', (
      WidgetTester tester,
    ) async {
      final darkScheme = ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      );
      final amoledTheme = AppTheme.buildTheme(
        colorScheme: darkScheme,
        isAMOLED: true,
      );

      late ColorScheme resolvedScheme;
      await tester.pumpWidget(
        MaterialApp(
          theme: amoledTheme,
          home: DefaultTabController(
            length: 2,
            child: Builder(
              builder: (context) {
                resolvedScheme = Theme.of(context).colorScheme;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiHelper.edgeToEdgeOverlayStyle(
                    Theme.of(context).brightness,
                  ),
                  child: Scaffold(
                    appBar: AppBar(
                      bottom: const TabBar(
                        tabs: [Tab(text: 'Works'), Tab(text: 'Bookmark')],
                      ),
                    ),
                    body: Column(
                      children: [
                        Container(
                          key: const ValueKey('profile_header'),
                          color: resolvedScheme.surface,
                          child: const Text('Artist'),
                        ),
                        const Chip(label: Text('Tag')),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, isNull);
      expect(resolvedScheme.surface, const Color(0xFF000000));

      final header = tester.widget<Container>(
        find.byKey(const ValueKey('profile_header')),
      );
      expect(header.color, const Color(0xFF000000));

      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
      );
      expect(region.value.statusBarIconBrightness, Brightness.light);
      expect(region.value.systemNavigationBarIconBrightness, Brightness.light);
      expect(region.value.statusBarBrightness, Brightness.dark);
    });
  });

  group('SystemUiHelper', () {
    final List<MethodCall> platformCalls = <MethodCall>[];

    setUp(() {
      platformCalls.clear();
      SystemUiHelper.resetStateForTest();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            platformCalls.add(call);
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    test('resolves brightness from ThemeMode and platformBrightness', () {
      expect(
        SystemUiHelper.resolveBrightness(ThemeMode.light, Brightness.dark),
        Brightness.light,
      );
      expect(
        SystemUiHelper.resolveBrightness(ThemeMode.dark, Brightness.light),
        Brightness.dark,
      );
      expect(
        SystemUiHelper.resolveBrightness(ThemeMode.system, Brightness.dark),
        Brightness.dark,
      );
      expect(
        SystemUiHelper.resolveBrightness(ThemeMode.system, Brightness.light),
        Brightness.light,
      );
    });

    test('binds icon brightness inversely to theme brightness for Android and iOS', () {
      final lightOverlay = SystemUiHelper.edgeToEdgeOverlayStyle(
        Brightness.light,
      );
      expect(lightOverlay.statusBarColor, Colors.transparent);
      expect(lightOverlay.systemNavigationBarColor, Colors.transparent);
      expect(lightOverlay.systemNavigationBarDividerColor, Colors.transparent);
      expect(lightOverlay.systemNavigationBarContrastEnforced, isFalse);
      expect(lightOverlay.statusBarBrightness, Brightness.light);
      expect(lightOverlay.statusBarIconBrightness, Brightness.dark);
      expect(lightOverlay.systemNavigationBarIconBrightness, Brightness.dark);

      final darkOverlay = SystemUiHelper.edgeToEdgeOverlayStyle(
        Brightness.dark,
      );
      expect(darkOverlay.statusBarBrightness, Brightness.dark);
      expect(darkOverlay.statusBarIconBrightness, Brightness.light);
      expect(darkOverlay.systemNavigationBarIconBrightness, Brightness.light);
    });

    testWidgets('avoids redundant setEnabledSystemUIMode calls unless forced or after fullscreen', (
      WidgetTester tester,
    ) async {
      await SystemUiHelper.restoreEdgeToEdge();
      await SystemUiHelper.restoreEdgeToEdge();

      final modeCalls = platformCalls
          .where((c) => c.method == 'SystemChrome.setEnabledSystemUIMode')
          .toList();
      expect(modeCalls.length, 1);
      expect(modeCalls.single.arguments, 'SystemUiMode.edgeToEdge');

      await SystemUiHelper.enterFullscreen();
      await SystemUiHelper.restoreEdgeToEdge(
        brightness: Brightness.light,
        force: true,
      );
      await tester.pump();

      final allModeCalls = platformCalls
          .where((c) => c.method == 'SystemChrome.setEnabledSystemUIMode')
          .toList();
      expect(allModeCalls.length, 2);
      expect(allModeCalls[0].arguments, 'SystemUiMode.edgeToEdge');
      expect(allModeCalls[1].arguments, 'SystemUiMode.edgeToEdge');

      final overlayCalls = platformCalls
          .where((c) => c.method == 'SystemChrome.setEnabledSystemUIOverlays')
          .toList();
      expect(overlayCalls.length, 1);
      expect(overlayCalls.single.arguments, isEmpty);

      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
      expect(
        SystemChrome.latestStyle?.systemNavigationBarIconBrightness,
        Brightness.dark,
      );
      expect(
        SystemChrome.latestStyle?.statusBarBrightness,
        Brightness.light,
      );

      await SystemUiHelper.restoreEdgeToEdge(brightness: Brightness.dark);
      await tester.pump();
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );
      expect(
        SystemChrome.latestStyle?.systemNavigationBarIconBrightness,
        Brightness.light,
      );
      expect(
        SystemChrome.latestStyle?.statusBarBrightness,
        Brightness.dark,
      );
    });
  });

  group('Codebase surface & theme invariants', () {
    test('zero legacy cardColor, canvasColor, or primaryColor lookups remain outside lib/fluent/', () {
      final libDir = Directory('lib');
      final legacyPattern = RegExp(
        r'Theme\.of\(context\)\.(cardColor|canvasColor|primaryColor)\b',
      );
      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized.startsWith('lib/fluent/')) continue;
        final content = entity.readAsStringSync();
        if (legacyPattern.hasMatch(content)) {
          violations.add(normalized);
        }
      }

      expect(violations, isEmpty);
    });

    test('theme_page.dart skinList stores plain Color entries instead of ThemeData', () {
      final content = File('lib/page/theme/theme_page.dart').readAsStringSync();
      expect(content, contains('List<Color> skinList'));
      expect(content, isNot(contains(RegExp(r'\bThemeData\s*\('))));
    });

    test('photo_zoom_page.dart restores edge-to-edge via SystemUiHelper instead of SystemUiMode.manual', () {
      final content = File(
        'lib/page/zoom/photo_zoom_page.dart',
      ).readAsStringSync();
      expect(content, isNot(contains('SystemUiMode.manual')));
      expect(content, contains('SystemUiHelper.enterFullscreen()'));
      expect(
        RegExp(r'SystemUiHelper\.restoreEdgeToEdge\(')
            .allMatches(content)
            .length,
        2,
      );
    });
  });
}
