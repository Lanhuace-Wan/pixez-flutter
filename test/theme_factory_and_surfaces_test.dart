import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:pixez/utils/system_ui_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Shared ThemeData factory and AMOLED surface adaptation', () {
    test('produces symmetric component themes for light, dark, and AMOLED', () {
      const seed = Color(0xFF4C6EF5);
      final lightScheme = ColorScheme.fromSeed(seedColor: seed);
      final darkScheme = ColorScheme.fromSeed(
        seedColor: seed,
        brightness: Brightness.dark,
      );

      final lightTheme = buildAppTheme(colorScheme: lightScheme);
      final darkTheme = buildAppTheme(colorScheme: darkScheme);
      final amoledTheme = buildAppTheme(
        colorScheme: darkScheme,
        isAMOLED: true,
      );

      for (final theme in [lightTheme, darkTheme, amoledTheme]) {
        expect(theme.useMaterial3, isTrue);
        expect(theme.tabBarTheme.dividerColor, Colors.transparent);
        expect(theme.scaffoldBackgroundColor, theme.colorScheme.surface);
        expect(
          theme.chipTheme.backgroundColor,
          theme.colorScheme.surfaceContainerLow,
        );
        expect(
          theme.dialogTheme.backgroundColor,
          theme.colorScheme.surfaceContainerHigh,
        );
        expect(
          theme.pageTransitionsTheme.builders.keys,
          containsAll([
            TargetPlatform.android,
            TargetPlatform.iOS,
            TargetPlatform.linux,
            TargetPlatform.macOS,
            TargetPlatform.windows,
          ]),
        );
      }

      expect(lightTheme.brightness, Brightness.light);
      expect(darkTheme.brightness, Brightness.dark);
      expect(amoledTheme.brightness, Brightness.dark);
    });

    test(
      'adapts AMOLED ColorScheme from pure black up to dark tonal steps',
      () {
        final darkScheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFFFB7299),
          brightness: Brightness.dark,
        );
        final amoled = adaptAmoledColorScheme(darkScheme);

        expect(amoled.surface, const Color(0xFF000000));
        expect(amoled.surfaceContainerLowest, const Color(0xFF000000));

        final lLow = amoled.surfaceContainerLow.computeLuminance();
        final lMid = amoled.surfaceContainer.computeLuminance();
        final lHigh = amoled.surfaceContainerHigh.computeLuminance();
        final lHighest = amoled.surfaceContainerHighest.computeLuminance();

        expect(lLow, greaterThan(0.0));
        expect(lMid, greaterThan(lLow));
        expect(lHigh, greaterThan(lMid));
        expect(lHighest, greaterThan(lHigh));
        expect(
          lHighest,
          lessThan(darkScheme.surfaceContainerHighest.computeLuminance()),
        );
      },
    );

    test('does not alter light ColorScheme when isAMOLED is true', () {
      final lightScheme = ColorScheme.fromSeed(seedColor: Colors.cyan);
      final lightTheme = buildAppTheme(
        colorScheme: lightScheme,
        isAMOLED: true,
      );
      expect(lightTheme.colorScheme.surface, lightScheme.surface);
      expect(lightTheme.scaffoldBackgroundColor, lightScheme.surface);
    });

    testWidgets(
      'AMOLED scaffold, profile surface, and TabBar render pure black surface tokens',
      (tester) async {
        final amoledTheme = buildAppTheme(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
          isAMOLED: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: amoledTheme,
            home: DefaultTabController(
              length: 2,
              child: Builder(
                builder: (context) {
                  return Scaffold(
                    body: Column(
                      children: [
                        Container(
                          key: const Key('profile_header'),
                          height: 48,
                          color: Theme.of(context).colorScheme.surface,
                        ),
                        Container(
                          key: const Key('tab_bar_container'),
                          color: Theme.of(context).colorScheme.surface,
                          child: const TabBar(
                            tabs: [
                              Tab(text: 'Works'),
                              Tab(text: 'Bookmarks'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final header = tester.widget<Container>(
          find.byKey(const Key('profile_header')),
        );
        final tabBarContainer = tester.widget<Container>(
          find.byKey(const Key('tab_bar_container')),
        );
        expect(header.color, const Color(0xFF000000));
        expect(tabBarContainer.color, const Color(0xFF000000));
        expect(amoledTheme.scaffoldBackgroundColor, const Color(0xFF000000));
      },
    );
  });

  group('SystemUiHelper edge-to-edge and fullscreen restoration', () {
    late List<MethodCall> platformCalls;

    setUp(() {
      SystemUiHelper.resetForTesting();
      platformCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            platformCalls.add(call);
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
      SystemUiHelper.resetForTesting();
    });

    test(
      'resolves theme brightness from ThemeMode and platform brightness',
      () {
        expect(
          SystemUiHelper.resolveThemeBrightness(
            ThemeMode.light,
            Brightness.dark,
          ),
          Brightness.light,
        );
        expect(
          SystemUiHelper.resolveThemeBrightness(
            ThemeMode.dark,
            Brightness.light,
          ),
          Brightness.dark,
        );
        expect(
          SystemUiHelper.resolveThemeBrightness(
            ThemeMode.system,
            Brightness.dark,
          ),
          Brightness.dark,
        );
        expect(
          SystemUiHelper.resolveThemeBrightness(
            ThemeMode.system,
            Brightness.light,
          ),
          Brightness.light,
        );
      },
    );

    test(
      'binds status and navigation bar icon brightness to theme brightness',
      () {
        final lightStyle = SystemUiHelper.edgeToEdgeOverlayStyle(
          Brightness.light,
        );
        expect(lightStyle.statusBarColor, Colors.transparent);
        expect(lightStyle.systemNavigationBarColor, Colors.transparent);
        expect(lightStyle.systemNavigationBarContrastEnforced, isFalse);
        expect(lightStyle.statusBarIconBrightness, Brightness.dark);
        expect(lightStyle.statusBarBrightness, Brightness.light);
        expect(lightStyle.systemNavigationBarIconBrightness, Brightness.dark);

        final darkStyle = SystemUiHelper.edgeToEdgeOverlayStyle(
          Brightness.dark,
        );
        expect(darkStyle.statusBarIconBrightness, Brightness.light);
        expect(darkStyle.statusBarBrightness, Brightness.dark);
        expect(darkStyle.systemNavigationBarIconBrightness, Brightness.light);
      },
    );

    test(
      'deduplicates setEnabledSystemUIMode across repeated rebuilds',
      () async {
        await SystemUiHelper.applyEdgeToEdge(brightness: Brightness.light);
        await SystemUiHelper.applyEdgeToEdge(brightness: Brightness.light);
        await SystemUiHelper.applyEdgeToEdge(brightness: Brightness.dark);

        final uiModeCalls = platformCalls
            .where((c) => c.method == 'SystemChrome.setEnabledSystemUIMode')
            .toList();
        final overlayCalls = platformCalls
            .where((c) => c.method == 'SystemChrome.setSystemUIOverlayStyle')
            .toList();

        expect(uiModeCalls.length, 1);
        expect(uiModeCalls.single.arguments, 'SystemUiMode.edgeToEdge');
        expect(overlayCalls.length, 2);
      },
    );

    test(
      'enterFullscreen and exitFullscreen restore SystemUiMode.edgeToEdge',
      () async {
        await SystemUiHelper.applyEdgeToEdge(brightness: Brightness.dark);
        platformCalls.clear();

        await SystemUiHelper.enterFullscreen();
        await SystemUiHelper.exitFullscreen(brightness: Brightness.dark);

        final overlayHideCalls = platformCalls
            .where((c) => c.method == 'SystemChrome.setEnabledSystemUIOverlays')
            .toList();
        final uiModeCalls = platformCalls
            .where((c) => c.method == 'SystemChrome.setEnabledSystemUIMode')
            .toList();
        expect(overlayHideCalls.length, 1);
        expect(overlayHideCalls.single.arguments, isEmpty);
        expect(uiModeCalls.length, 1);
        expect(uiModeCalls.single.arguments, 'SystemUiMode.edgeToEdge');
      },
    );
  });

  group('Static MD3 theme and surface migration guards', () {
    test('no Material UI file under lib/ uses Theme.of(context).cardColor/canvasColor/primaryColor', () {
      final libDir = Directory('lib');
      final legacyPattern = RegExp(
        r'Theme\.of\(context\)\.(cardColor|canvasColor|primaryColor)\b',
      );
      final violations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (normalized.startsWith('lib/fluent/') ||
            normalized.startsWith('lib/generated/') ||
            normalized.startsWith('lib/src/generated/')) {
          continue;
        }
        final content = entity.readAsStringSync();
        for (final match in legacyPattern.allMatches(content)) {
          violations.add('$normalized: ${match.group(0)}');
        }
      }

      expect(violations, isEmpty);
    });

    test('theme_page.dart stores plain Color presets instead of ThemeData', () {
      final content = File('lib/page/theme/theme_page.dart').readAsStringSync();
      expect(content, contains('List<Color> skinList'));
      expect(content, isNot(contains(RegExp(r'\bThemeData\('))));
    });

    test('photo_zoom_page.dart restores edge-to-edge via SystemUiHelper', () {
      final content = File('lib/page/zoom/photo_zoom_page.dart')
          .readAsStringSync();
      expect(content, contains('SystemUiHelper.exitFullscreen'));
      expect(content, contains('SystemUiHelper.enterFullscreen'));
      expect(content, isNot(contains('SystemUiMode.manual')));
    });
  });
}
