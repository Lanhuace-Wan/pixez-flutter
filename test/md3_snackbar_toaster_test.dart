import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/app_theme.dart';

Widget _buildTestApp({
  required Brightness brightness,
  bool isAmoled = false,
  Size surfaceSize = const Size(400, 800),
  EdgeInsets viewPadding = const EdgeInsets.only(bottom: 24),
  Widget? floatingActionButton,
  bool includeNavBar = true,
}) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: brightness,
  );
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      brightness: brightness,
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: brightness == Brightness.dark && isAmoled
          ? Colors.black
          : colorScheme.surface,
      snackBarTheme: buildMd3SnackBarTheme(colorScheme),
    ),
    home: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        padding: viewPadding,
        viewPadding: viewPadding,
      ),
      child: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context)!;
          if (!includeNavBar) {
            return Scaffold(
              floatingActionButton: floatingActionButton,
              body: const Center(child: Text('Body')),
            );
          }
          return Scaffold(
            floatingActionButton: floatingActionButton,
            bottomNavigationBar: NavigationBar(
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.explore_outlined),
                  selectedIcon: const Icon(Icons.explore),
                  label: l10n.home,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.leaderboard_outlined),
                  selectedIcon: const Icon(Icons.leaderboard),
                  label: l10n.rank,
                ),
              ],
            ),
            body: const Center(child: Text('Body')),
          );
        },
      ),
    ),
  );
}

void main() {
  group('Static codebase audit', () {
    test('Zero non-fluent BotToast.showText or BotToast.showCustomText remain', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      final violations = <String>[];
      var loadingCount = 0;
      var closeLoadingCount = 0;

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (!path.endsWith('.dart')) continue;
        if (path.startsWith('lib/fluent/') || path == 'lib/er/fluent_leader.dart') {
          continue;
        }
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.contains('BotToast.showText') ||
              line.contains('BotToast.showCustomText')) {
            violations.add('$path:${i + 1}: ${line.trim()}');
          }
          if (line.contains('BotToast.showLoading')) {
            loadingCount++;
          }
          if (line.contains('BotToast.closeAllLoading')) {
            closeLoadingCount++;
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason: 'Unexpected non-fluent BotToast text calls:\n${violations.join('\n')}',
      );
      // Guardrail: preserve blocking loading overlays during this phase.
      expect(loadingCount, 4);
      expect(closeLoadingCount, 3);
    });

    test('lib/main.dart registers scaffoldMessengerKey and AppTheme wires MD3 SnackBarThemeData', () {
      final mainContent = File('lib/main.dart').readAsStringSync();
      final appThemeContent = File('lib/utils/app_theme.dart').readAsStringSync();
      expect(mainContent, contains('scaffoldMessengerKey: Toaster.messengerKey'));
      expect(mainContent, contains('theme: AppTheme.buildTheme(colorScheme: lightColorScheme)'));
      expect(mainContent, contains('darkTheme: AppTheme.buildTheme('));
      expect(
        appThemeContent,
        contains('snackBarTheme: buildMd3SnackBarTheme(effectiveScheme)'),
      );
      for (final brightness in Brightness.values) {
        final scheme = ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: brightness,
        );
        final built = AppTheme.buildTheme(
          colorScheme: scheme,
          isAMOLED: brightness == Brightness.dark,
        );
        expect(built.snackBarTheme, buildMd3SnackBarTheme(built.colorScheme));
      }
      // Guardrail: BotToastInit wiring remains intact for showLoading.
      expect(mainContent, contains('BotToastInit()'));
      expect(mainContent, contains('BotToastNavigatorObserver()'));
    });

    test('lib/store/save_store.dart removes dead Icons.info button', () {
      final saveStoreContent = File('lib/store/save_store.dart').readAsStringSync();
      expect(saveStoreContent, isNot(contains('Icons.info')));
      expect(saveStoreContent, isNot(contains('BotToast')));
      expect(saveStoreContent, contains('Toaster.downloadOk'));
      expect(saveStoreContent, contains('Toaster.showAction'));
    });
  });

  group('MD3 SnackBarThemeData & Toaster service', () {
    test('buildMd3SnackBarTheme maps MD3 inverse color roles and 4dp corners', () {
      for (final brightness in Brightness.values) {
        final scheme = ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: brightness,
        );
        final theme = buildMd3SnackBarTheme(scheme);
        expect(theme.behavior, SnackBarBehavior.floating);
        expect(theme.backgroundColor, scheme.inverseSurface);
        expect(theme.contentTextStyle?.color, scheme.onInverseSurface);
        expect(theme.actionTextColor, scheme.inversePrimary);
        expect(theme.closeIconColor, scheme.onInverseSurface);
        expect(
          theme.shape,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        );
      }
    });

    test('Toaster.clampDuration enforces 4s to 10s MD3 bounds', () {
      expect(
        Toaster.clampDuration(const Duration(seconds: 1)),
        const Duration(seconds: 4),
      );
      expect(
        Toaster.clampDuration(const Duration(seconds: 2)),
        const Duration(seconds: 4),
      );
      expect(
        Toaster.clampDuration(const Duration(seconds: 6)),
        const Duration(seconds: 6),
      );
      expect(
        Toaster.clampDuration(const Duration(seconds: 30)),
        const Duration(seconds: 10),
      );
    });

    test('Toaster methods are safe when scaffoldMessengerKey.currentState is null', () {
      expect(Toaster.messengerKey.currentState, isNull);
      expect(Toaster.showText('Startup toast'), isNull);
      expect(
        Toaster.showAction(
          'Queued',
          actionLabel: 'Job',
          onAction: () {},
        ),
        isNull,
      );
      expect(Toaster.downloadOk('Saved'), isNull);
    });

    testWidgets(
      'Toaster.showText replaces active snackbar, supports horizontal swipe, and has live-region semantics',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(_buildTestApp(brightness: Brightness.light));
          await tester.pumpAndSettle();

          Toaster.showText('First alert');
          await tester.pumpAndSettle();
          expect(find.text('First alert'), findsOneWidget);

          // Verify live-region semantics for TalkBack / VoiceOver announcement.
          final semanticsNode = tester.getSemantics(find.text('First alert'));
          expect(semanticsNode.label, contains('First alert'));
          var hasLiveRegion = false;
          SemanticsNode? cursor = semanticsNode;
          while (cursor != null) {
            if (cursor.flagsCollection.isLiveRegion) {
              hasLiveRegion = true;
              break;
            }
            cursor = cursor.parent;
          }
          expect(hasLiveRegion, isTrue);

          // Showing a second alert hides the current one immediately.
          Toaster.showText('Second alert');
          await tester.pumpAndSettle();
          expect(find.text('First alert'), findsNothing);
          expect(find.text('Second alert'), findsOneWidget);

          // Verify 4s default duration.
          final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
          expect(snackBar.duration, const Duration(seconds: 4));
          expect(snackBar.dismissDirection, DismissDirection.horizontal);

          // Horizontal swipe dismisses the snackbar.
          await tester.drag(find.byType(SnackBar), const Offset(500, 0));
          await tester.pumpAndSettle();
          expect(find.text('Second alert'), findsNothing);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'Toaster.showAction uses 6s duration and invokes action callback',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildTestApp(brightness: Brightness.dark));
        await tester.pumpAndSettle();

        var actionTapped = false;
        Toaster.showAction(
          'Added to queue',
          actionLabel: 'Job',
          onAction: () {
            actionTapped = true;
          },
        );
        await tester.pumpAndSettle();

        final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snackBar.duration, const Duration(seconds: 6));
        expect(find.text('Added to queue'), findsOneWidget);
        expect(find.text('Job'), findsOneWidget);

        await tester.tap(find.text('Job'));
        await tester.pumpAndSettle();
        expect(actionTapped, isTrue);
      },
    );

    testWidgets(
      'Toaster.downloadOk clips long artwork titles without overflow and uses theme inversePrimary icon',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _buildTestApp(
            brightness: Brightness.dark,
            isAmoled: true,
            surfaceSize: const Size(360, 800),
          ),
        );
        await tester.pumpAndSettle();

        const longTitle =
            'Very Long Illustration Title That Previously Caused Horizontal RenderFlex Overflow In PixEz Download Toast (p0) Saved';
        Toaster.downloadOk(longTitle);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final textWidget = tester.widget<Text>(find.text(longTitle));
        expect(textWidget.overflow, TextOverflow.ellipsis);

        final iconWidget = tester.widget<Icon>(find.byIcon(Icons.check_circle));
        final scheme = Theme.of(
          tester.element(find.byType(SnackBar)),
        ).colorScheme;
        expect(iconWidget.color, scheme.inversePrimary);
      },
    );

    testWidgets(
      'Floating SnackBar clears NavigationBar and FloatingActionButton on phone and tablet',
      (WidgetTester tester) async {
        for (final size in const [Size(400, 800), Size(900, 800)]) {
          await tester.binding.setSurfaceSize(size);

          await tester.pumpWidget(
            _buildTestApp(
              brightness: Brightness.light,
              surfaceSize: size,
              floatingActionButton: FloatingActionButton(
                onPressed: () {},
                child: const Icon(Icons.add),
              ),
            ),
          );
          await tester.pumpAndSettle();

          Toaster.showAction(
            'Already saved',
            actionLabel: 'Retry',
            onAction: () {},
          );
          await tester.pumpAndSettle();

          final snackBarRect = tester.getRect(find.byType(SnackBar));
          final navBarRect = tester.getRect(find.byType(NavigationBar));
          final fabRect = tester.getRect(find.byType(FloatingActionButton));

          // SnackBar bottom must sit at or above NavigationBar top and FAB top.
          expect(snackBarRect.bottom, lessThanOrEqualTo(navBarRect.top));
          expect(snackBarRect.bottom, lessThanOrEqualTo(fabRect.top));
        }
        await tester.binding.setSurfaceSize(null);
      },
    );
  });
}
