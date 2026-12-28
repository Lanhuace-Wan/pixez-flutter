import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/page/shield/user_show_ai_setting.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ControllableAiSettingsAdapter implements HttpClientAdapter {
  int getCalls = 0;
  int postCalls = 0;
  Completer<ResponseBody>? pendingGet;
  Completer<ResponseBody>? pendingPost;
  bool failNextGet = false;
  bool failNextPost = false;
  bool getShowAIResult = true;
  bool postShowAIResult = false;

  @override
  void close({bool force = false}) {}

  ResponseBody _jsonResponse(Map<String, dynamic> body, int statusCode) {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.contains('/v1/user/ai-show-settings/edit')) {
      postCalls++;
      if (pendingPost != null) {
        final completer = pendingPost!;
        pendingPost = null;
        return completer.future;
      }
      if (failNextPost) {
        failNextPost = false;
        return _jsonResponse({'error': 'update failed'}, 500);
      }
      return _jsonResponse({'show_ai': postShowAIResult}, 200);
    }

    if (path.contains('/v1/user/ai-show-settings')) {
      getCalls++;
      if (pendingGet != null) {
        final completer = pendingGet!;
        pendingGet = null;
        return completer.future;
      }
      if (failNextGet) {
        failNextGet = false;
        return _jsonResponse({'error': 'fetch failed'}, 500);
      }
      return _jsonResponse({'show_ai': getShowAIResult}, 200);
    }

    return _jsonResponse({}, 200);
  }
}

Widget _buildMaterialTestApp({required Widget home}) {
  final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      snackBarTheme: buildMd3SnackBarTheme(colorScheme),
    ),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _ControllableAiSettingsAdapter adapter;
  late Directory tempDbDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDbDir = Directory.systemTemp.createTempSync('pixez_inline_progress_');
    await databaseFactory.setDatabasesPath(tempDbDir.path);

    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDbDir.path;
    });

    adapter = _ControllableAiSettingsAdapter();
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = adapter;
  });

  tearDownAll(() {
    if (tempDbDir.existsSync()) {
      tempDbDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    adapter.getCalls = 0;
    adapter.postCalls = 0;
    adapter.pendingGet = null;
    adapter.pendingPost = null;
    adapter.failNextGet = false;
    adapter.failNextPost = false;
    adapter.getShowAIResult = true;
    adapter.postShowAIResult = false;
  });

  group('Static BotToast isolation audit', () {
    test('Material code has zero BotToast references while Fluent retains BotToast', () {
      final libDir = Directory('lib');
      final materialViolations = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (!path.endsWith('.dart')) continue;
        if (path.startsWith('lib/fluent/') || path == 'lib/er/fluent_leader.dart') {
          continue;
        }
        final content = entity.readAsStringSync();
        if (content.contains('BotToast') || content.contains('bot_toast')) {
          materialViolations.add(path);
        }
      }

      expect(materialViolations, isEmpty);

      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('bot_toast:'));

      final fluentUi = File('lib/fluent/fluentui.dart').readAsStringSync();
      expect(fluentUi, contains('BotToastInit()'));
      expect(fluentUi, contains('BotToastNavigatorObserver()'));
    });
  });

  group('ReportItemsPage inline MD3 progress and layout', () {
    testWidgets(
      'keeps all 9 items above the docked FilledButton on short screens and uses secondaryContainer selection',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 480));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _buildMaterialTestApp(
            home: ReportItemsPage(onSubmit: () async {}),
          ),
        );
        await tester.pumpAndSettle();

        final listRect = tester.getRect(find.byType(ListView));
        final buttonRect = tester.getRect(find.byType(FilledButton));
        expect(listRect.bottom, lessThanOrEqualTo(buttonRect.top));

        final context = tester.element(find.byType(ReportItemsPage));
        final scheme = Theme.of(context).colorScheme;

        // First item is selected by default with MD3 secondaryContainer tokens.
        final firstTile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Sexual Content and Profanity'),
        );
        expect(firstTile.selected, isTrue);
        expect(firstTile.selectedTileColor, equals(scheme.secondaryContainer));
        expect(firstTile.selectedColor, equals(scheme.onSecondaryContainer));

        // Scroll to the 9th item and select it without overlap from the button.
        await tester.scrollUntilVisible(
          find.text('Tobacco and Alcohol'),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        final ninthTileFinder = find.widgetWithText(
          ListTile,
          'Tobacco and Alcohol',
        );
        final ninthRect = tester.getRect(ninthTileFinder);
        expect(ninthRect.bottom, lessThanOrEqualTo(buttonRect.top));

        await tester.tap(ninthTileFinder);
        await tester.pump();
        expect(tester.widget<ListTile>(ninthTileFinder).selected, isTrue);
      },
    );

    testWidgets(
      'shows inline progress while submitting, disables taps, pops on success, and shows snackbar',
      (tester) async {
        final completer = Completer<void>();
        var submitCount = 0;

        await tester.pumpWidget(
          _buildMaterialTestApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () {
                      Reporter.show(context, () {
                        submitCount++;
                        return completer.future;
                      });
                    },
                    child: const Text('Open Report'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Report'));
        await tester.pumpAndSettle();
        expect(find.byType(ReportItemsPage), findsOneWidget);

        await tester.tap(find.byType(FilledButton));
        await tester.pump();

        // While submitting: indicator is shown, button and tiles are disabled.
        expect(submitCount, equals(1));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        final tile = tester.widget<ListTile>(
          find.widgetWithText(ListTile, 'Hate Speech'),
        );
        expect(tile.enabled, isFalse);

        // Repeat tap does not trigger a second submission.
        await tester.tap(find.byType(FilledButton), warnIfMissed: false);
        await tester.pump();
        expect(submitCount, equals(1));

        // Completing succeeds: pops page and shows thanks snackbar.
        completer.complete();
        await tester.pumpAndSettle();

        expect(find.byType(ReportItemsPage), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Thanks for your feedback'), findsOneWidget);
      },
    );

    testWidgets(
      'recovers from onSubmit exception without popping and shows Failed snackbar',
      (tester) async {
        await tester.pumpWidget(
          _buildMaterialTestApp(
            home: ReportItemsPage(
              onSubmit: () async {
                throw StateError('database write failed');
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(ReportItemsPage), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull,
        );
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
      },
    );
  });

  group('ShieldPage inline AI settings loading and error recovery', () {
    testWidgets(
      'shows trailing CircularProgressIndicator, blocks duplicate taps, and navigates on success',
      (tester) async {
        final completer = Completer<ResponseBody>();
        adapter.pendingGet = completer;

        await tester.pumpWidget(_buildMaterialTestApp(home: ShieldPage()));
        await tester.pump(const Duration(milliseconds: 100));

        final aiTileFinder = find.widgetWithText(
          ListTile,
          'AI generated works display settings',
        );
        expect(find.byIcon(Icons.chevron_right), findsOneWidget);

        await tester.tap(aiTileFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(adapter.getCalls, equals(1));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right), findsNothing);
        expect(tester.widget<ListTile>(aiTileFinder).onTap, isNull);

        // Duplicate tap while loading is ignored.
        await tester.tap(aiTileFinder);
        await tester.pump();
        expect(adapter.getCalls, equals(1));

        // Complete request -> pushes UserShowAISetting.
        completer.complete(
          ResponseBody.fromString(
            jsonEncode({'show_ai': true}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(UserShowAISetting), findsOneWidget);
        final showTile = find.widgetWithText(ListTile, 'Show');
        expect(
          find.descendant(of: showTile, matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'restores chevron and shows Failed snackbar with Retry on AI settings error',
      (tester) async {
        adapter.failNextGet = true;
        adapter.getShowAIResult = false;

        await tester.pumpWidget(_buildMaterialTestApp(home: ShieldPage()));
        await tester.pump(const Duration(milliseconds: 100));

        final aiTileFinder = find.widgetWithText(
          ListTile,
          'AI generated works display settings',
        );
        await tester.tap(aiTileFinder);
        await tester.pumpAndSettle();

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byIcon(Icons.chevron_right), findsOneWidget);
        expect(tester.widget<ListTile>(aiTileFinder).onTap, isNotNull);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        // Tapping Retry triggers a second request and navigates on success.
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        expect(adapter.getCalls, equals(2));
        expect(find.byType(UserShowAISetting), findsOneWidget);
      },
    );
  });

  group('UserShowAISetting inline LinearProgressIndicator and error handling', () {
    testWidgets(
      'shows LinearProgressIndicator, disables both tiles while updating, and moves checkmark on success',
      (tester) async {
        final completer = Completer<ResponseBody>();
        adapter.pendingPost = completer;

        await tester.pumpWidget(
          _buildMaterialTestApp(home: const UserShowAISetting(showAI: true)),
        );
        await tester.pumpAndSettle();

        final showTileFinder = find.widgetWithText(ListTile, 'Show');
        final hiddenTileFinder = find.widgetWithText(
          ListTile,
          'Partially hidden',
        );

        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(
          find.descendant(of: showTileFinder, matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );

        await tester.tap(hiddenTileFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(adapter.postCalls, equals(1));
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        expect(tester.widget<ListTile>(showTileFinder).enabled, isFalse);
        expect(tester.widget<ListTile>(hiddenTileFinder).enabled, isFalse);
        expect(tester.widget<ListTile>(showTileFinder).onTap, isNull);
        expect(tester.widget<ListTile>(hiddenTileFinder).onTap, isNull);

        // Concurrent tap is ignored.
        await tester.tap(hiddenTileFinder);
        await tester.pump();
        expect(adapter.postCalls, equals(1));

        completer.complete(
          ResponseBody.fromString(
            jsonEncode({'show_ai': false}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(tester.widget<ListTile>(showTileFinder).enabled, isTrue);
        expect(tester.widget<ListTile>(hiddenTileFinder).enabled, isTrue);
        expect(
          find.descendant(
            of: hiddenTileFinder,
            matching: find.byIcon(Icons.check),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: showTileFinder, matching: find.byIcon(Icons.check)),
          findsNothing,
        );
      },
    );

    testWidgets(
      'preserves selection, hides progress, and shows Failed snackbar with Retry on error',
      (tester) async {
        adapter.failNextPost = true;
        adapter.postShowAIResult = false;

        await tester.pumpWidget(
          _buildMaterialTestApp(home: const UserShowAISetting(showAI: true)),
        );
        await tester.pumpAndSettle();

        final showTileFinder = find.widgetWithText(ListTile, 'Show');
        final hiddenTileFinder = find.widgetWithText(
          ListTile,
          'Partially hidden',
        );

        await tester.tap(hiddenTileFinder);
        await tester.pumpAndSettle();

        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(tester.widget<ListTile>(showTileFinder).enabled, isTrue);
        expect(tester.widget<ListTile>(hiddenTileFinder).enabled, isTrue);
        expect(
          find.descendant(of: showTileFinder, matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        // Retry succeeds and updates checkmark.
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        expect(adapter.postCalls, equals(2));
        expect(
          find.descendant(
            of: hiddenTileFinder,
            matching: find.byIcon(Icons.check),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
