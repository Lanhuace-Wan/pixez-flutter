import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/theme/app_bottom_sheet_theme.dart';
import 'package:pixez/utils/app_theme.dart';

void main() {
  group('buildAppBottomSheetTheme', () {
    test('defines MD3 specs for light, dark, and AMOLED themes', () {
      const seed = Colors.blue;
      final lightScheme = ColorScheme.fromSeed(seedColor: seed);
      final darkScheme = ColorScheme.fromSeed(
        seedColor: seed,
        brightness: Brightness.dark,
      );

      for (final scheme in [lightScheme, darkScheme]) {
        final theme = buildAppBottomSheetTheme(scheme);
        expect(theme.showDragHandle, isTrue);
        expect(theme.clipBehavior, Clip.antiAlias);
        expect(theme.backgroundColor, scheme.surfaceContainerLow);
        expect(theme.constraints, const BoxConstraints(maxWidth: 640));
        expect(
          theme.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        );
      }

      // AMOLED dark mode uses Colors.black for scaffoldBackgroundColor;
      // surfaceContainerLow must maintain visible tonal separation.
      final darkTheme = buildAppBottomSheetTheme(darkScheme);
      expect(darkTheme.backgroundColor, isNot(equals(Colors.black)));
    });
  });

  group('ModalBottomSheet MD3 layout & constraints', () {
    testWidgets(
      'centers and constrains sheet to 640dp max width on wide tablet viewports',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: scheme,
              bottomSheetTheme: buildAppBottomSheetTheme(scheme),
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      builder: (_) => const SafeArea(
                        top: false,
                        child: SizedBox(
                          width: double.infinity,
                          height: 200,
                          child: Center(child: Text('Sheet Body')),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Sheet Body'), findsOneWidget);
        final sheetFinder = find.byType(BottomSheet);
        expect(sheetFinder, findsOneWidget);

        final sheetSurfaceFinder = find.descendant(
          of: sheetFinder,
          matching: find.byType(Material),
        ).first;
        final sheetRect = tester.getRect(sheetSurfaceFinder);
        expect(sheetRect.width, 640.0);
        // Centered horizontally within 1024dp viewport: (1024 - 640) / 2 = 192
        expect(sheetRect.left, closeTo(192.0, 0.5));

        final bottomSheet = tester.widget<BottomSheet>(sheetFinder);
        expect(bottomSheet.showDragHandle, isTrue);
      },
    );

    testWidgets(
      'clears transparent bottom navigation bar via SafeArea(top: false) in AMOLED mode',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        tester.view.viewPadding = const FakeViewPadding(
          top: 44,
          bottom: 34,
        );
        tester.view.padding = const FakeViewPadding(
          top: 44,
          bottom: 34,
        );
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetViewPadding();
          tester.view.resetPadding();
        });

        final scheme = ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              brightness: Brightness.dark,
              colorScheme: scheme,
              scaffoldBackgroundColor: Colors.black,
              bottomSheetTheme: buildAppBottomSheetTheme(scheme),
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      builder: (_) => const SafeArea(
                        top: false,
                        child: SizedBox(
                          height: 120,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Text('Bottom Action'),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final textRect = tester.getRect(find.text('Bottom Action'));
        // Content bottom must stay above the 34dp system navigation bar (844 - 34 = 810).
        expect(textRect.bottom, lessThanOrEqualTo(810.0));
      },
    );

    testWidgets(
      'supports explicit showDragHandle: false opt-out while keeping 28dp clip',
      (tester) async {
        final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: scheme,
              bottomSheetTheme: buildAppBottomSheetTheme(scheme),
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      useSafeArea: true,
                      showDragHandle: false,
                      builder: (_) => const SafeArea(
                        top: false,
                        child: SizedBox(
                          height: 180,
                          width: double.infinity,
                          child: ColoredBox(color: Colors.amber),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open Media'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Media'));
        await tester.pumpAndSettle();

        final bottomSheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(bottomSheet.showDragHandle, isFalse);
        expect(bottomSheet.clipBehavior, isNull); // inherits Clip.antiAlias from theme
        expect(bottomSheet.shape, isNull); // inherits 28dp top corners from theme
      },
    );
  });

  group('Static audit across all 21 showModalBottomSheet call sites', () {
    test('all 21 call sites use global theme and useSafeArea: true', () {
      final libDir = Directory('lib');
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();

      int totalCallSites = 0;
      final callSitePattern = RegExp(r'showModalBottomSheet(?:<[^>]+>)?\s*\(');

      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        final matches = callSitePattern.allMatches(content).toList();
        for (final match in matches) {
          totalCallSites++;
          // Inspect the call arguments up to the builder parameter.
          final start = match.start;
          final builderIdx = content.indexOf('builder:', start);
          expect(
            builderIdx,
            greaterThan(start),
            reason: 'Expected builder: parameter in ${file.path}',
          );
          final argsSlice = content.substring(start, builderIdx);

          expect(
            argsSlice,
            contains('useSafeArea: true'),
            reason: 'Missing useSafeArea: true in ${file.path}',
          );
          expect(
            argsSlice,
            isNot(contains('shape:')),
            reason: 'Legacy shape override still present in ${file.path}',
          );
          expect(
            argsSlice,
            isNot(contains('clipBehavior:')),
            reason: 'Redundant clipBehavior override still present in ${file.path}',
          );
        }
      }

      expect(totalCallSites, 21);

      // Verify AppTheme.buildTheme wires buildAppBottomSheetTheme for light,
      // dark, and AMOLED themes and main.dart delegates to AppTheme.buildTheme.
      final lightBuilt = AppTheme.buildTheme(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      );
      final darkBuilt = AppTheme.buildTheme(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
      );
      final amoledBuilt = AppTheme.buildTheme(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        isAMOLED: true,
      );
      for (final built in [lightBuilt, darkBuilt, amoledBuilt]) {
        expect(
          built.bottomSheetTheme,
          buildAppBottomSheetTheme(built.colorScheme),
        );
      }
      expect(
        amoledBuilt.bottomSheetTheme.backgroundColor,
        isNot(equals(Colors.black)),
      );

      final mainSource = File('lib/main.dart').readAsStringSync();
      expect(mainSource, contains('AppTheme.buildTheme('));

      // Verify SauceNaoModal removed its hand-drawn 36x4dp handle.
      final sauceNaoSource =
          File('lib/page/saucenao/sauce_nao_modal.dart').readAsStringSync();
      expect(sauceNaoSource, isNot(contains('width: 36,')));

      // Verify TagForIllustPage replaced embedded AppBar and adds viewInsets.bottom padding.
      final tagPageSource =
          File('lib/page/picture/tag_for_illust_page.dart').readAsStringSync();
      expect(tagPageSource, isNot(contains('AppBar(')));
      expect(tagPageSource, contains('MediaQuery.viewInsetsOf(context).bottom'));

      // Verify job_page.dart has mainAxisSize: MainAxisSize.min on its sheet Column.
      final jobPageSource =
          File('lib/page/task/job_page.dart').readAsStringSync();
      final jobSheetStart = jobPageSource.indexOf('showModalBottomSheet');
      final jobSheetSlice =
          jobPageSource.substring(jobSheetStart, jobSheetStart + 400);
      expect(jobSheetSlice, contains('mainAxisSize: MainAxisSize.min'));

      // Verify novel_result_list.dart removed the no-op filter TextButton.
      final novelSearchSource =
          File('lib/page/novel/search/novel_result_list.dart').readAsStringSync();
      final novelSheetStart = novelSearchSource.indexOf('showModalBottomSheet');
      final novelSheetSlice =
          novelSearchSource.substring(novelSheetStart, novelSheetStart + 900);
      expect(novelSheetSlice, isNot(contains('onPressed: () {}')));
    });
  });
}
