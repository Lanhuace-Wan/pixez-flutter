import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/new_version_chip.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

/// Finds all balanced parenthesized calls matching [prefix] whose body contains
/// [bodyPattern]. Returns a list of `"relativePath:line: snippet"` violations.
List<String> findTypographyViolations(
  String content,
  String relativePath, {
  required RegExp prefix,
  required RegExp bodyPattern,
}) {
  final violations = <String>[];
  for (final match in prefix.allMatches(content)) {
    final openParen = content.indexOf('(', match.start);
    if (openParen == -1) continue;
    var depth = 0;
    var i = openParen;
    while (i < content.length) {
      final ch = content[i];
      if (ch == '(') {
        depth++;
      } else if (ch == ')') {
        depth--;
        if (depth == 0) {
          final callText = content.substring(match.start, i + 1);
          if (bodyPattern.hasMatch(callText)) {
            final line =
                '\n'.allMatches(content.substring(0, match.start)).length + 1;
            final compact = callText.replaceAll(RegExp(r'\s+'), ' ');
            violations.add('$relativePath:$line: $compact');
          }
          break;
        }
      }
      i++;
    }
  }
  return violations;
}

List<File> _materialUiDartFiles() {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    throw StateError('Expected lib/ directory in current working directory.');
  }
  return libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) {
        final normalized = file.path.replaceAll('\\', '/');
        if (!normalized.endsWith('.dart')) return false;
        if (normalized.endsWith('.g.dart') ||
            normalized.endsWith('.freezed.dart')) {
          return false;
        }
        // Desktop Fluent UI uses a separate design system.
        if (normalized.startsWith('lib/fluent/') ||
            normalized.contains('/fluent/')) {
          return false;
        }
        return true;
      })
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

Widget _wrapWithMaterialApp({
  required Widget child,
  required Brightness brightness,
  double textScale = 1.0,
}) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: brightness,
  );
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
    ),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(360, 800),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('MD3 typography static analysis guard', () {
    final rawTextStylePrefix = RegExp(r'\bTextStyle\s*\(');
    final copyWithPrefix = RegExp(r'\.copyWith\s*\(');
    final anyFontSize = RegExp(r'\bfontSize\s*:');
    final numericFontSize = RegExp(r'\bfontSize\s*:\s*\d');

    test('validator flags synthetic raw TextStyle(fontSize:) declarations', () {
      const sample = '''
      Widget build(BuildContext context) {
        return Text('Hello', style: TextStyle(color: Colors.red, fontSize: 14));
      }
      ''';
      final hits = findTypographyViolations(
        sample,
        'lib/fake.dart',
        prefix: rawTextStylePrefix,
        bodyPattern: anyFontSize,
      );
      expect(hits, hasLength(1));
      expect(hits.first, contains('fontSize: 14'));
    });

    test('validator flags synthetic hardcoded .copyWith(fontSize:) overrides',
        () {
      const sample = '''
      Widget build(BuildContext context) {
        return Text('Title', style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 18));
      }
      ''';
      final hits = findTypographyViolations(
        sample,
        'lib/fake.dart',
        prefix: copyWithPrefix,
        bodyPattern: numericFontSize,
      );
      expect(hits, hasLength(1));
      expect(hits.first, contains('fontSize: 18'));
    });

    test('no raw TextStyle(fontSize:) exists in Material UI files under lib/',
        () {
      final violations = <String>[];
      for (final file in _materialUiDartFiles()) {
        final normalized = file.path.replaceAll('\\', '/');
        final content = file.readAsStringSync();
        violations.addAll(
          findTypographyViolations(
            content,
            normalized,
            prefix: rawTextStylePrefix,
            bodyPattern: anyFontSize,
          ),
        );
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Found raw TextStyle(fontSize:) in Material UI files. Use Theme.of(context).textTheme roles instead:\n${violations.join('\n')}',
      );
    });

    test(
        'no hardcoded numeric .copyWith(fontSize:) overrides exist in Material UI files under lib/',
        () {
      final violations = <String>[];
      for (final file in _materialUiDartFiles()) {
        final normalized = file.path.replaceAll('\\', '/');
        final content = file.readAsStringSync();
        violations.addAll(
          findTypographyViolations(
            content,
            normalized,
            prefix: copyWithPrefix,
            bodyPattern: numericFontSize,
          ),
        );
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Found hardcoded .copyWith(fontSize:) in Material UI files. Map to native MD3 TextTheme roles instead:\n${violations.join('\n')}',
      );
    });

    test(
        'audited search and spotlight screens contain no null-asserted textTheme.*.color lookups',
        () {
      const auditedFiles = [
        'lib/page/search/search_bar.dart',
        'lib/page/search/search_page.dart',
        'lib/page/hello/recom/recom_spotlight_page.dart',
      ];
      final pattern = RegExp(r'textTheme\.[a-zA-Z0-9_]+!\.color');
      final violations = <String>[];
      for (final path in auditedFiles) {
        final content = File(path).readAsStringSync();
        for (final match in pattern.allMatches(content)) {
          final line =
              '\n'.allMatches(content.substring(0, match.start)).length + 1;
          violations.add('$path:$line: ${match.group(0)}');
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Found null-asserted textTheme.*.color lookups:\n${violations.join('\n')}',
      );
    });

    test('core screens use expected MD3 TextTheme roles and ColorScheme tokens',
        () {
      final searchBar =
          File('lib/page/search/search_bar.dart').readAsStringSync();
      expect(searchBar, matches(RegExp(r'textTheme\s*\.\s*bodyLarge')));
      expect(searchBar, matches(RegExp(r'colorScheme\s*\.\s*onSurfaceVariant')));

      final searchPage =
          File('lib/page/search/search_page.dart').readAsStringSync();
      expect(searchPage, matches(RegExp(r'textTheme\s*\.\s*headlineMedium')));
      expect(searchPage, matches(RegExp(r'textTheme\s*\.\s*titleMedium')));
      expect(searchPage, matches(RegExp(r'textTheme\s*\.\s*labelMedium')));
      expect(searchPage, matches(RegExp(r'textTheme\s*\.\s*labelSmall')));
      expect(searchPage, contains('TextOverflow.ellipsis'));

      final followButton =
          File('lib/page/picture/user_follow_button.dart').readAsStringSync();
      expect(followButton, matches(RegExp(r'textTheme\s*\.\s*labelLarge')));
      expect(followButton, matches(RegExp(r'colorScheme\s*\.\s*secondary')));
      expect(followButton, matches(RegExp(r'colorScheme\s*\.\s*onSecondary')));

      final spotlightPage =
          File('lib/page/hello/recom/recom_spotlight_page.dart')
              .readAsStringSync();
      expect(spotlightPage, matches(RegExp(r'textTheme\s*\.\s*headlineSmall')));
    });
  });

  group('MD3 typography widget layout & theme checks', () {
    testWidgets(
      'NewVersionChip uses MD3 labelMedium without overflow at 1.3x scale',
      (tester) async {
        await tester.pumpWidget(
          _wrapWithMaterialApp(
            brightness: Brightness.dark,
            textScale: 1.3,
            child: NewVersionChip(),
          ),
        );
        await tester.pumpAndSettle();

        final textWidget = tester.widget<Text>(find.text('New'));
        final ctx = tester.element(find.byType(NewVersionChip));
        final expected = Theme.of(ctx).textTheme.labelMedium;

        expect(textWidget.style?.fontSize, expected?.fontSize);
        expect(textWidget.style?.color, Colors.white);
        expect(tester.takeException(), isNull);
      },
    );

    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets(
          'MD3 role styles render without overflow on 360dp viewport ($brightness, ${scale}x)',
          (tester) async {
            tester.view.physicalSize = const Size(360, 800);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);

            await tester.pumpWidget(
              _wrapWithMaterialApp(
                brightness: brightness,
                textScale: scale,
                child: Builder(
                  builder: (context) {
                    final theme = Theme.of(context);
                    return SizedBox(
                      width: 360,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Search screen title (headlineMedium)
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 16.0,
                                bottom: 10.0,
                              ),
                              child: Text(
                                'Search',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                            // Search bar hint (bodyLarge + onSurfaceVariant)
                            Container(
                              margin: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 16,
                              ),
                              height: 48,
                              alignment: Alignment.centerLeft,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                color: Colors.grey.withValues(alpha: 0.4),
                              ),
                              child: Text(
                                'Search keywords or ID',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            // Follow buttons (labelLarge + secondary / onSecondary)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      color: theme.colorScheme.secondary,
                                    ),
                                    child: Text(
                                      'Follow',
                                      style:
                                          theme.textTheme.labelLarge?.copyWith(
                                        color: theme.colorScheme.onSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: theme.colorScheme.secondary,
                                      ),
                                    ),
                                    child: Text(
                                      'Followed',
                                      style:
                                          theme.textTheme.labelLarge?.copyWith(
                                        color: theme.colorScheme.secondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // 3-column trend tag cards (labelMedium + labelSmall)
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(8.0),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                              ),
                              itemCount: 3,
                              itemBuilder: (context, index) {
                                return Card(
                                  clipBehavior: Clip.antiAlias,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.all(Radius.circular(8.0)),
                                  ),
                                  child: Stack(
                                    children: [
                                      Container(color: Colors.blueGrey),
                                      Opacity(
                                        opacity: 0.4,
                                        child: Container(color: Colors.black),
                                      ),
                                      Align(
                                        alignment: Alignment.bottomCenter,
                                        child: Padding(
                                          padding: const EdgeInsets.all(2.0),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                '#OriginalLandscapeTag',
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme.labelMedium
                                                    ?.copyWith(
                                                  color: Colors.white,
                                                ),
                                              ),
                                              Text(
                                                'Translated Landscape Tag',
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme.labelSmall
                                                    ?.copyWith(
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();

            final tagText =
                tester.widget<Text>(find.text('#OriginalLandscapeTag').first);
            final translatedText = tester
                .widget<Text>(find.text('Translated Landscape Tag').first);
            final followText = tester.widget<Text>(find.text('Follow'));
            final followedText = tester.widget<Text>(find.text('Followed'));

            expect(tagText.style?.fontSize, 12.0);
            expect(translatedText.style?.fontSize, 11.0);
            expect(followText.style?.fontSize, 14.0);
            expect(followText.style?.fontWeight, FontWeight.w500);
            expect(followedText.style?.fontSize, 14.0);
            expect(followedText.style?.fontWeight, FontWeight.w500);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });
}
