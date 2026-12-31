import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/fluent/component/fluent_toast_host.dart';
import 'package:pixez/fluent/page/comment/comment_page.dart' as fluent_comment;
import 'package:pixez/fluent/page/report/report_items_page.dart' as fluent_report;
import 'package:pixez/fluent/page/shield/shield_page.dart' as fluent_shield;
import 'package:pixez/fluent/page/shield/user_show_ai_setting.dart' as fluent_ai;
import 'package:pixez/fluent/page/task/job_page.dart' as fluent_job;
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/setting/save_eval_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/save_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockApiAdapter implements HttpClientAdapter {
  int getAiCalls = 0;
  int postAiCalls = 0;
  int postCommentCalls = 0;
  Completer<ResponseBody>? pendingGetAi;
  Completer<ResponseBody>? pendingPostAi;
  Completer<ResponseBody>? pendingPostComment;
  bool failNextGetAi = false;
  bool failNextPostAi = false;
  bool failNextPostComment = false;

  @override
  void close({bool force = false}) {}

  ResponseBody _json(Map<String, dynamic> data, int statusCode) {
    return ResponseBody.fromString(
      jsonEncode(data),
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
      postAiCalls++;
      if (pendingPostAi != null) {
        final c = pendingPostAi!;
        pendingPostAi = null;
        return c.future;
      }
      if (failNextPostAi) {
        failNextPostAi = false;
        return _json({'error': 'fail'}, 500);
      }
      return _json({'show_ai': false}, 200);
    }
    if (path.contains('/v1/user/ai-show-settings')) {
      getAiCalls++;
      if (pendingGetAi != null) {
        final c = pendingGetAi!;
        pendingGetAi = null;
        return c.future;
      }
      if (failNextGetAi) {
        failNextGetAi = false;
        return _json({'error': 'fail'}, 500);
      }
      return _json({'show_ai': true}, 200);
    }
    if (path.contains('/v1/illust/comment/add')) {
      postCommentCalls++;
      if (pendingPostComment != null) {
        final c = pendingPostComment!;
        pendingPostComment = null;
        return c.future;
      }
      if (failNextPostComment) {
        failNextPostComment = false;
        return _json({'error': 'fail'}, 500);
      }
      return _json({'comment': {}}, 200);
    }
    if (path.contains('/v3/illust/comments')) {
      return _json({'comments': [], 'next_url': null}, 200);
    }
    return _json({}, 200);
  }
}

Widget _buildFluentTestApp({required Widget home}) {
  return fluent.FluentApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: const [
      fluent.FluentLocalizations.delegate,
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => Directionality(
      textDirection: TextDirection.ltr,
      child: FluentToastHost(child: child ?? const SizedBox.shrink()),
    ),
    home: home,
  );
}

Widget _buildMaterialTestApp({required Widget home}) {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      snackBarTheme: buildMd3SnackBarTheme(scheme),
    ),
    home: home,
  );
}

Illusts _sampleIllust() {
  return Illusts(
    id: 42,
    title: 'Sunset Sketch',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 1,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    tags: [],
    tools: [],
    createDate: '2025-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 100,
    height: 100,
    sanityLevel: 2,
    xRestrict: 0,
    metaPages: [],
    totalView: 10,
    totalComments: 0,
    totalBookmarks: 5,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 0,
  );
}

bool _hasLiveRegionAncestor(SemanticsNode node) {
  SemanticsNode? cursor = node;
  while (cursor != null) {
    if (cursor.flagsCollection.isLiveRegion) {
      return true;
    }
    cursor = cursor.parent;
  }
  return false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockApiAdapter adapter;
  late Directory tempDbDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDbDir = Directory.systemTemp.createTempSync('pixez_fluent_toaster_');
    await databaseFactory.setDatabasesPath(tempDbDir.path);

    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDbDir.path;
    });

    adapter = _MockApiAdapter();
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = adapter;
  });

  tearDownAll(() {
    if (tempDbDir.existsSync()) {
      tempDbDir.deleteSync(recursive: true);
    }
  });

  setUp(() {
    adapter.getAiCalls = 0;
    adapter.postAiCalls = 0;
    adapter.postCommentCalls = 0;
    adapter.pendingGetAi = null;
    adapter.pendingPostAi = null;
    adapter.pendingPostComment = null;
    adapter.failNextGetAi = false;
    adapter.failNextPostAi = false;
    adapter.failNextPostComment = false;
  });

  group('Toaster routing: Material SnackBar vs Fluent InfoBar host', () {
    testWidgets('routes to ScaffoldMessenger SnackBar in Material mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildMaterialTestApp(
          home: const Scaffold(body: Center(child: Text('Material Home'))),
        ),
      );
      await tester.pumpAndSettle();

      Toaster.showText('Material status');
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byType(fluent.InfoBar), findsNothing);
      expect(find.text('Material status'), findsOneWidget);
    });

    testWidgets(
      'routes to Fluent InfoBar with liveRegion, SemanticsService announcement assertiveness, and preserves keyboard focus',
      (tester) async {
        final announcements = <Map<dynamic, dynamic>>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              (dynamic message) async {
                if (message is Map) {
                  announcements.add(message);
                }
                return null;
              },
            );
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockDecodedMessageHandler<dynamic>(
                SystemChannels.accessibility,
                null,
              );
        });

        final semanticsHandle = tester.ensureSemantics();
        final focusNode = FocusNode();
        try {
          await tester.pumpWidget(
            _buildFluentTestApp(
              home: fluent.ScaffoldPage(
                content: Center(
                  child: fluent.Button(
                    focusNode: focusNode,
                    autofocus: true,
                    onPressed: () {},
                    child: const Text('Focusable Trigger'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(focusNode.hasFocus, isTrue);

          // Polite status announcement (success).
          Toaster.showText('Copied to clipboard', severity: ToastSeverity.success);
          await tester.pump();

          expect(find.byType(SnackBar), findsNothing);
          final infoBar = tester.widget<fluent.InfoBar>(
            find.byType(fluent.InfoBar),
          );
          expect(infoBar.severity, fluent.InfoBarSeverity.success);
          expect(find.text('Copied to clipboard'), findsOneWidget);
          expect(focusNode.hasFocus, isTrue);

          // Verify live-region semantics on the banner text.
          final semNode = tester.getSemantics(find.text('Copied to clipboard'));
          expect(_hasLiveRegionAncestor(semNode), isTrue);

          // Verify polite announcement (AnnounceSemanticsEvent omits assertiveness when polite).
          expect(announcements, isNotEmpty);
          expect(announcements.last['type'], 'announce');
          expect(announcements.last['data']['message'], 'Copied to clipboard');
          expect(announcements.last['data']['assertiveness'], isNull);

          // Assertive error announcement replaces previous InfoBar immediately.
          Toaster.showText('Network error', severity: ToastSeverity.error);
          await tester.pump();

          expect(find.text('Copied to clipboard'), findsNothing);
          expect(find.text('Network error'), findsOneWidget);
          final errorBar = tester.widget<fluent.InfoBar>(
            find.byType(fluent.InfoBar),
          );
          expect(errorBar.severity, fluent.InfoBarSeverity.error);
          expect(focusNode.hasFocus, isTrue);

          // Verify assertive announcement (assertiveness 1).
          expect(announcements.last['data']['message'], 'Network error');
          expect(announcements.last['data']['assertiveness'], 1);

          // Let timer expire cleanly.
          await tester.pump(const Duration(seconds: 4));
          expect(find.byType(fluent.InfoBar), findsNothing);
        } finally {
          focusNode.dispose();
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'clamps Fluent InfoBar duration to >=4s plain and >=6s actionable and invokes action',
      (tester) async {
        await tester.pumpWidget(
          _buildFluentTestApp(
            home: const fluent.ScaffoldPage(content: Center(child: Text('Body'))),
          ),
        );
        await tester.pump();

        // Plain notice requested for 1s is clamped to 4s.
        Toaster.showText('Short plain', duration: const Duration(seconds: 1));
        await tester.pump();
        expect(find.text('Short plain'), findsOneWidget);

        await tester.pump(const Duration(seconds: 3, milliseconds: 500));
        expect(find.text('Short plain'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Short plain'), findsNothing);

        // Actionable notice requested for 2s is clamped to 6s.
        var actionFired = false;
        Toaster.showAction(
          'Queued item',
          actionLabel: 'Open',
          duration: const Duration(seconds: 2),
          onAction: () {
            actionFired = true;
          },
        );
        await tester.pump();
        expect(find.text('Queued item'), findsOneWidget);
        expect(find.text('Open'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5, milliseconds: 500));
        expect(find.text('Queued item'), findsOneWidget);

        await tester.tap(find.text('Open'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(actionFired, isTrue);
        expect(find.byType(fluent.InfoBar), findsNothing);
      },
    );
  });

  group('SaveStore.listenBehavior in Fluent desktop mode', () {
    testWidgets(
      'displays accessible Fluent InfoBar for SUCCESS, JOIN (opening Fluent JobPage), and INQUEUE',
      (tester) async {
        final store = SaveStore();
        addTearDown(() {
          store.dispose();
        });

        await tester.pumpWidget(
          _buildFluentTestApp(
            home: fluent.ScaffoldPage(
              content: Builder(
                builder: (context) {
                  store.ctx = context;
                  return const Center(child: Text('Fluent Home'));
                },
              ),
            ),
          ),
        );
        await tester.pump();

        // SaveState.SUCCESS -> success InfoBar.
        store.listenBehavior(
          SaveStream(SaveState.SUCCESS, _sampleIllust(), index: 0),
        );
        await tester.pump();
        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(
          tester.widget<fluent.InfoBar>(find.byType(fluent.InfoBar)).severity,
          fluent.InfoBarSeverity.success,
        );
        expect(find.textContaining('Sunset Sketch (p0)'), findsOneWidget);

        // SaveState.INQUEUE -> InfoBar with Job action.
        store.listenBehavior(
          SaveStream(SaveState.INQUEUE, _sampleIllust(), index: 0),
        );
        await tester.pump();
        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(find.text('Job'), findsOneWidget);

        // SaveState.JOIN -> InfoBar with Job action that opens Fluent JobPage dialog.
        store.listenBehavior(
          SaveStream(SaveState.JOIN, _sampleIllust(), index: 0),
        );
        await tester.pump();
        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(find.text('Job'), findsOneWidget);

        await tester.tap(find.text('Job'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(fluent_job.JobPage), findsOneWidget);

        // Dismiss dialog and clear timers.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 7));
      },
    );
  });

  group('Fluent loading flows use inline ProgressRing and Toaster', () {
    testWidgets(
      'Fluent ReportItemsPage shows inline ProgressRing, blocks duplicate submit, and announces result',
      (tester) async {
        final completer = Completer<void>();
        var submitCount = 0;

        await tester.pumpWidget(
          _buildFluentTestApp(
            home: Builder(
              builder: (context) => fluent.ScaffoldPage(
                content: Center(
                  child: fluent.FilledButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        fluent.FluentPageRoute(
                          builder: (_) => fluent_report.ReportItemsPage(
                            onSubmit: () {
                              submitCount++;
                              return completer.future;
                            },
                          ),
                        ),
                      );
                    },
                    child: const Text('Open Report'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.text('Open Report'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(fluent_report.ReportItemsPage), findsOneWidget);

        await tester.tap(find.byType(fluent.FilledButton));
        await tester.pump();

        expect(submitCount, 1);
        expect(find.byType(fluent.ProgressRing), findsOneWidget);
        expect(
          tester.widget<fluent.FilledButton>(find.byType(fluent.FilledButton)).onPressed,
          isNull,
        );

        // Duplicate tap ignored.
        await tester.tap(find.byType(fluent.FilledButton), warnIfMissed: false);
        await tester.pump();
        expect(submitCount, 1);

        completer.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(fluent_report.ReportItemsPage), findsNothing);
        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(find.text('Thanks for your feedback'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets(
      'Fluent ShieldPage shows inline ProgressRing while loading AI settings and Toaster retry on failure',
      (tester) async {
        final completer = Completer<ResponseBody>();
        adapter.pendingGetAi = completer;

        await tester.pumpWidget(
          _buildFluentTestApp(home: fluent_shield.ShieldPage()),
        );
        await tester.pump(const Duration(milliseconds: 100));

        final aiTile = find.widgetWithText(
          fluent.ListTile,
          'AI generated works display settings',
        );
        expect(aiTile, findsOneWidget);

        await tester.tap(aiTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(adapter.getAiCalls, 1);
        expect(find.byType(fluent.ProgressRing), findsOneWidget);
        expect(tester.widget<fluent.ListTile>(aiTile).onPressed, isNull);

        // Duplicate tap ignored.
        await tester.tap(aiTile, warnIfMissed: false);
        await tester.pump();
        expect(adapter.getAiCalls, 1);

        // Complete with server error -> shows error InfoBar with Retry.
        completer.complete(
          ResponseBody.fromString(
            jsonEncode({'error': 'fail'}),
            500,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(fluent.ProgressRing), findsNothing);
        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        await tester.pump(const Duration(seconds: 7));
      },
    );

    testWidgets(
      'Fluent UserShowAISetting shows inline ProgressRing, disables tiles, and announces error with Retry',
      (tester) async {
        final completer = Completer<ResponseBody>();
        adapter.pendingPostAi = completer;

        await tester.pumpWidget(
          _buildFluentTestApp(
            home: const fluent_ai.UserShowAISetting(showAI: true),
          ),
        );
        await tester.pump();

        final hiddenTile = find.widgetWithText(
          fluent.ListTile,
          'Partially hidden',
        );
        final showTile = find.widgetWithText(fluent.ListTile, 'Show');

        await tester.tap(hiddenTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(adapter.postAiCalls, 1);
        expect(find.byType(fluent.ProgressRing), findsOneWidget);
        expect(tester.widget<fluent.ListTile>(showTile).onPressed, isNull);
        expect(tester.widget<fluent.ListTile>(hiddenTile).onPressed, isNull);

        completer.complete(
          ResponseBody.fromString(
            jsonEncode({'error': 'fail'}),
            500,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(fluent.ProgressRing), findsNothing);
        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);

        // Retry succeeds.
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(adapter.postAiCalls, 2);

        await tester.pump(const Duration(seconds: 7));
      },
    );

    testWidgets(
      'Fluent CommentPage shows inline ProgressRing while sending and announces failure via Toaster',
      (tester) async {
        final completer = Completer<ResponseBody>();
        adapter.pendingPostComment = completer;

        await tester.pumpWidget(
          _buildFluentTestApp(
            home: const fluent_comment.CommentPage(id: 12345),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await tester.enterText(find.byType(fluent.TextFormBox), 'Nice art!');
        await tester.pump();

        await tester.tap(find.byIcon(fluent.FluentIcons.reply));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(adapter.postCommentCalls, 1);
        expect(find.byType(fluent.ProgressRing), findsOneWidget);

        // Fail request -> shows error InfoBar via Toaster.
        completer.complete(
          ResponseBody.fromString(
            jsonEncode({'error': 'fail'}),
            500,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(fluent.InfoBar), findsOneWidget);
        expect(
          tester.widget<fluent.InfoBar>(find.byType(fluent.InfoBar)).severity,
          fluent.InfoBarSeverity.error,
        );

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      },
    );
  });

  group('Material SaveEvalPage clipboard notice live region', () {
    testWidgets(
      'announces loaded and invalid clipboard notices via liveRegion and Toaster',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          String clipboardText = 'pixez://eval?code=invalid!!!';
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.getData') {
              return <String, dynamic>{'text': clipboardText};
            }
            return null;
          });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(SystemChannels.platform, null);
          });

          await tester.pumpWidget(
            _buildMaterialTestApp(home: const SaveEvalPage()),
          );
          await tester.pumpAndSettle();

          // Trigger invalid clipboard link.
          await tester.tap(find.byIcon(Icons.read_more));
          await tester.pumpAndSettle();

          expect(find.byType(SnackBar), findsOneWidget);
          final invalidBannerText = find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.textContaining('Invalid'),
          );
          expect(invalidBannerText, findsOneWidget);
          expect(
            _hasLiveRegionAncestor(tester.getSemantics(invalidBannerText)),
            isTrue,
          );

          // Trigger valid clipboard link.
          final validCode = base64Encode(
            utf8.encode(
              'function eval(illust, index, mime) { return "a.png"; }',
            ),
          );
          clipboardText = 'pixez://eval?code=$validCode';
          await tester.tap(find.byIcon(Icons.read_more));
          await tester.pumpAndSettle();

          expect(find.byType(SnackBar), findsOneWidget);
          final loadedBannerText = find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.textContaining('Script loaded from clipboard'),
          );
          expect(loadedBannerText, findsOneWidget);
          expect(
            _hasLiveRegionAncestor(tester.getSemantics(loadedBannerText)),
            isTrue,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });
}
