import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/novel/viewer/novel_web_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestHttpAdapter implements HttpClientAdapter {
  Future<ResponseBody> Function(RequestOptions options)? onFetch;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (onFetch != null) {
      return onFetch!(options);
    }
    final path = options.path;
    if (path.endsWith('.jpg') || path.endsWith('.png')) {
      final pngBytes = Uint8List.fromList(const <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
        0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
        0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
      ]);
      return ResponseBody.fromBytes(
        pngBytes,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _ControllableNovelStore extends NovelStore {
  int fetchCalls = 0;
  final Future<void> Function(_ControllableNovelStore store)? onFetch;

  _ControllableNovelStore({
    required int id,
    Novel? novelData,
    NovelWebResponse? webResponse,
    List<NovelSpansData>? initialSpans,
    String? initialError,
    this.onFetch,
  }) : super(id, novelData) {
    novelTextResponse = webResponse;
    if (initialSpans != null) {
      spans = initialSpans;
    }
    errorMessage = initialError;
  }

  @override
  Future<void> fetch() async {
    fetchCalls++;
    if (onFetch != null) {
      await onFetch!(this);
    }
  }

  @override
  fetchOffset() async {}
}

Novel _makeNovel({int id = 4242, String title = 'Chapter One'}) {
  return Novel(
    id: id,
    title: title,
    caption: '<p>A cozy story.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/cover_sq.jpg',
      medium: 'https://example.com/cover.jpg',
      large: 'https://example.com/cover_lg.jpg',
    ),
    createDate: DateTime.utc(2026, 1, 15),
    tags: [
      Tag(name: 'Fantasy', translatedName: 'ファンタジー', addedByUploadedUser: true),
      Tag(name: 'SliceOfLife', translatedName: null, addedByUploadedUser: true),
    ],
    pageCount: 1,
    textLength: 100,
    user: User(
      id: 77,
      name: 'AuthorName',
      account: 'author_acc',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.jpg',
      ),
      isFollowed: false,
    ),
    series: Series(id: 99, title: 'Starlight Chronicles'),
    isBookmarked: false,
    totalBookmarks: 512,
    totalView: 4096,
    visible: true,
    totalComments: 18,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

NovelWebResponse _makeWebResponse({
  String id = '4242',
  String title = 'Chapter One',
  String text = 'The lantern flickered across the wooden desk.',
  PrevNovel? prevNovel,
  PrevNovel? nextNovel,
}) {
  return NovelWebResponse(
    id: id,
    title: title,
    seriesId: '99',
    seriesTitle: 'Starlight Chronicles',
    seriesIsWatched: false,
    userId: '77',
    coverUrl: 'https://example.com/cover.jpg',
    tags: ['Fantasy', 'SliceOfLife'],
    caption: 'A cozy story.',
    cdate: '2026-01-15',
    rating: NovelRating(like: 100, bookmark: 512, view: 4096),
    text: text,
    marker: null,
    illusts: null,
    images: null,
    seriesNavigation: SeriesNavigation(
      prevNovel: prevNovel,
      nextNovel: nextNovel,
    ),
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

Widget _wrapApp(Widget home, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ??
        ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: home,
  );
}

Future<void> _cleanupTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 11));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _TestHttpAdapter httpAdapter;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null;
    });
    final cacheTempDir = Directory.systemTemp.createTempSync(
      'pixez_novel_bugs_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => cacheTempDir.path,
    );

    httpAdapter = _TestHttpAdapter();
    apiClient.httpClient = Dio(
      BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
    )..httpClientAdapter = httpAdapter;
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  setUp(() async {
    httpAdapter.onFetch = null;
    final prefs = await Prefer.getInstance();
    await prefs.setDouble('novel_font_size', 16.0);
    await userSetting.init();
  });

  group('SAF export null guard and error handling', () {
    test('returns cleanly without throwing when createFile returns null', () async {
      var writeCalled = false;
      final messages = <String>[];

      final exported = await exportNovelTextWithSaf(
        fileName: 'story.txt',
        data: 'Hello world',
        successMessage: 'Export complete',
        failureMessage: 'Export failed',
        createFile: (name, type) async => null,
        writeUri: (uri, bytes) async {
          writeCalled = true;
        },
        showMessage: messages.add,
      );

      expect(exported, isFalse);
      expect(writeCalled, isFalse);
      expect(messages, isEmpty);
    });

    test('writes UTF-8 bytes and reports localized success message', () async {
      String? writtenUri;
      Uint8List? writtenBytes;
      final messages = <String>[];

      final exported = await exportNovelTextWithSaf(
        fileName: 'story.txt',
        data: 'Hello 世界',
        successMessage: 'Export complete',
        failureMessage: 'Export failed',
        createFile: (name, type) async => 'content://test/doc/1',
        writeUri: (uri, bytes) async {
          writtenUri = uri;
          writtenBytes = bytes;
        },
        showMessage: messages.add,
      );

      expect(exported, isTrue);
      expect(writtenUri, 'content://test/doc/1');
      expect(utf8.decode(writtenBytes!), 'Hello 世界');
      expect(messages, ['Export complete']);
    });

    test('catches write errors and reports localized failure message', () async {
      final messages = <String>[];

      final exported = await exportNovelTextWithSaf(
        fileName: 'story.txt',
        data: 'Hello world',
        successMessage: 'Export complete',
        failureMessage: 'Export failed',
        createFile: (name, type) async => 'content://test/doc/1',
        writeUri: (uri, bytes) async {
          throw Exception('Permission denied');
        },
        showMessage: messages.add,
      );

      expect(exported, isFalse);
      expect(messages, ['Export failed']);
    });
  });

  group('Chapter switching from overflow sheet', () {
    testWidgets(
      'pops bottom sheet before replacing NovelViewerPage so back returns to previous page',
      (tester) async {
        final novel = _makeNovel(id: 4242, title: 'Chapter One');
        final webResponse = _makeWebResponse(
          id: '4242',
          title: 'Chapter One',
          nextNovel: PrevNovel(
            id: 4243,
            viewable: true,
            contentOrder: '2',
            title: 'Chapter Two: Dusk',
            coverUrl: 'https://example.com/next.jpg',
          ),
        );
        final store = _ControllableNovelStore(
          id: novel.id,
          novelData: novel,
          webResponse: webResponse,
          initialSpans: NovelSpansGenerator().buildSpans(webResponse),
        );

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => NovelViewerPage(
                          id: novel.id,
                          novelStore: store,
                        ),
                      ),
                    );
                  },
                  child: const Text('Open Reader'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Reader'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(NovelViewerPage), findsOneWidget);
        expect(tester.widget<NovelViewerPage>(find.byType(NovelViewerPage)).id, 4242);

        // Open overflow sheet
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(BottomSheet), findsOneWidget);
        final sheetChapterTile = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Chapter Two: Dusk'),
        );
        expect(sheetChapterTile, findsOneWidget);

        // Tap next chapter in overflow sheet
        await tester.tap(sheetChapterTile);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();

        // Bottom sheet is gone and only the new NovelViewerPage(id: 4243) is on the stack
        expect(find.byType(BottomSheet), findsNothing);
        expect(
          find.byType(NovelViewerPage, skipOffstage: false),
          findsOneWidget,
        );
        expect(tester.widget<NovelViewerPage>(find.byType(NovelViewerPage)).id, 4243);

        // Single back press returns directly to the Home screen ('Open Reader')
        final navState = tester.state<NavigatorState>(find.byType(Navigator));
        navState.pop();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();

        expect(
          find.byType(NovelViewerPage, skipOffstage: false),
          findsNothing,
        );
        expect(find.text('Open Reader'), findsOneWidget);

        await _cleanupTimers(tester);
      },
    );
  });

  group('NovelViewerPage loading and error states', () {
    testWidgets('renders AppLoadingView while loading', (tester) async {
      final store = _ControllableNovelStore(id: 100);

      await tester.pumpWidget(
        _wrapApp(NovelViewerPage(id: 100, novelStore: store)),
      );
      await tester.pump();

      expect(find.byType(AppLoadingView), findsOneWidget);
      await _cleanupTimers(tester);
    });

    testWidgets('renders AppErrorView on error and retries via store.fetch', (tester) async {
      final novel = _makeNovel(id: 101, title: 'Recovered Novel');
      final webResponse = _makeWebResponse(id: '101', title: 'Recovered Novel');
      final store = _ControllableNovelStore(
        id: 101,
        initialError: 'SocketException: Failed host lookup',
        onFetch: (s) async {
          if (s.fetchCalls >= 2) {
            s.errorMessage = null;
            s.novel = novel;
            s.novelTextResponse = webResponse;
            s.spans = NovelSpansGenerator().buildSpans(webResponse);
          }
        },
      );

      await tester.pumpWidget(
        _wrapApp(NovelViewerPage(id: 101, novelStore: store)),
      );
      await tester.pump();

      expect(find.byType(AppErrorView), findsOneWidget);
      expect(find.text(':('), findsNothing);
      expect(store.fetchCalls, 1);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(store.fetchCalls, 2);
      expect(find.byType(AppErrorView), findsNothing);
      expect(find.text('Recovered Novel'), findsWidgets);

      await _cleanupTimers(tester);
    });
  });

  group('NovelWebViewer loading and error states', () {
    testWidgets(
      'renders AppLoadingView while loading and AppErrorView with working retry on error',
      (tester) async {
        var calls = 0;
        final completer1 = Completer<ResponseBody>();
        final completer2 = Completer<ResponseBody>();

        httpAdapter.onFetch = (options) {
          calls++;
          if (calls == 1) {
            return completer1.future;
          }
          return completer2.future;
        };

        await tester.pumpWidget(_wrapApp(const NovelWebViewer(novelId: 555)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(calls, 1);

        // Fail the first request
        completer1.completeError(
          DioException(
            requestOptions: RequestOptions(path: '/webview/v2/novel'),
            message: 'Network error',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(AppErrorView), findsOneWidget);

        // Tap retry -> returns to loading state and issues second request
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(calls, 2);
        expect(find.byType(AppLoadingView), findsOneWidget);

        // Fail second request cleanly before teardown
        completer2.completeError(
          DioException(
            requestOptions: RequestOptions(path: '/webview/v2/novel'),
            message: 'Still offline',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(AppErrorView), findsOneWidget);

        await _cleanupTimers(tester);
      },
    );
  });

  group('MD3 dialogs in tag long-press, UploadedImageSpan, and jumpUri', () {
    testWidgets(
      '_longPressTag uses titled AlertDialog, confirms mute with trailing destructive action, stays in reader, and offers Undo',
      (tester) async {
        final novel = _makeNovel();
        final webResponse = _makeWebResponse();
        final store = _ControllableNovelStore(
          id: novel.id,
          novelData: novel,
          webResponse: webResponse,
          initialSpans: NovelSpansGenerator().buildSpans(webResponse),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: novel.id, novelStore: store)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Long-press the #Fantasy ActionChip
        await tester.longPress(find.byType(ActionChip).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(SimpleDialog), findsNothing);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('#Fantasy'), findsOneWidget);

        // Tap Mute
        await tester.tap(find.text('Mute'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Destructive confirmation dialog appears with Cancel on left and Mute on right
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        final cancelRect = tester.getRect(find.text('Cancel'));
        final confirmMuteFinder = find.descendant(
          of: find.byType(Md3DestructiveConfirmDialog),
          matching: find.widgetWithText(TextButton, 'Mute'),
        );
        final confirmMuteRect = tester.getRect(confirmMuteFinder);
        expect(cancelRect.left, lessThan(confirmMuteRect.left));

        // Confirm mute
        await tester.tap(confirmMuteFinder);
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          if (find.byType(SnackBar).evaluate().isNotEmpty) break;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 200));

        // Reader stays open (not popped!) and SnackBar with Undo is shown
        expect(find.byType(NovelViewerPage), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(muteStore.banTags.any((t) => t.name == 'Fantasy'), isTrue);

        // Undo removes the muted tag
        if (find.text('Undo').evaluate().isNotEmpty) {
          await tester.tap(find.text('Undo'));
          await tester.pump();
          for (var i = 0; i < 20; i++) {
            if (!muteStore.banTags.any((t) => t.name == 'Fantasy')) break;
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)),
            );
            await tester.pump();
          }
          expect(muteStore.banTags.any((t) => t.name == 'Fantasy'), isFalse);
        }

        await _cleanupTimers(tester);
      },
    );

    testWidgets(
      'UploadedImageSpan opens titled AlertDialog with Cancel before Save',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: Text.rich(
                UploadedImageSpan('https://example.com/embedded.jpg'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.longPress(find.byType(GestureDetector).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(SimpleDialog), findsNothing);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Save image'), findsOneWidget);

        final cancelRect = tester.getRect(find.text('Cancel'));
        final saveRect = tester.getRect(find.text('Save'));
        expect(cancelRect.left, lessThan(saveRect.left));

        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(AlertDialog), findsNothing);

        await _cleanupTimers(tester);
      },
    );

    testWidgets(
      'jumpUri opens localized AlertDialog with Cancel before Open',
      (tester) async {
        final generator = NovelSpansGenerator();
        final spanData = NovelSpansData(
          NovelSpansType.jumpUri,
          'https://example.com/docs',
        );

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: Builder(
                builder: (context) => Text.rich(
                  generator.novelSpansDatatoInlineSpan(context, spanData),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byType(RichText));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('External link'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Open'), findsOneWidget);

        final cancelRect = tester.getRect(find.text('Cancel'));
        final openRect = tester.getRect(find.text('Open'));
        expect(cancelRect.left, lessThan(openRect.left));

        await tester.tap(find.text('Cancel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  });

  group('Bottom sheets, settings reset, header series target, and metadata styles', () {
    testWidgets(
      'bottom sheets enable showDragHandle, settings resets font size to 16.0, header series target >= 48dp, and metadata uses labelMedium',
      (tester) async {
        await userSetting.setNovelFontsize(24.0);
        final theme = ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        );
        final novel = _makeNovel();
        final webResponse = _makeWebResponse();
        final store = _ControllableNovelStore(
          id: novel.id,
          novelData: novel,
          webResponse: webResponse,
          initialSpans: NovelSpansGenerator().buildSpans(webResponse),
        );

        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(id: novel.id, novelStore: store),
            theme: theme,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Header series link is localized and meets 48dp minimum touch target
        final seriesTextFinder = find.text('Series: Starlight Chronicles');
        expect(seriesTextFinder, findsOneWidget);
        final seriesInkWell = find.ancestor(
          of: seriesTextFinder,
          matching: find.byType(InkWell),
        );
        final seriesSize = tester.getSize(seriesInkWell);
        expect(seriesSize.height, greaterThanOrEqualTo(48.0));
        expect(seriesSize.width, greaterThanOrEqualTo(48.0));

        // Metadata labels use labelMedium and onSurfaceVariant
        final resolvedTheme = Theme.of(
          tester.element(find.byType(NovelViewerPage)),
        );
        final bookmarkLabel = tester.widget<Text>(find.text('Likes'));
        expect(
          bookmarkLabel.style?.fontSize,
          resolvedTheme.textTheme.labelMedium?.fontSize,
        );
        expect(
          bookmarkLabel.style?.color,
          resolvedTheme.colorScheme.onSurfaceVariant,
        );
        final bookmarkCount = tester.widget<Text>(find.text('512'));
        expect(
          bookmarkCount.style?.fontSize,
          resolvedTheme.textTheme.labelMedium?.fontSize,
        );

        // Open _showMessage overflow sheet
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final messageSheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(messageSheet.showDragHandle, isTrue);

        // Section header in _showMessage uses labelMedium
        final prevHeader = tester.widget<Text>(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('Pre'),
          ),
        );
        expect(
          prevHeader.style?.fontSize,
          resolvedTheme.textTheme.labelMedium?.fontSize,
        );

        // Open _showSettings sheet
        await tester.tap(find.byIcon(Icons.settings));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final settingsSheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(settingsSheet.showDragHandle, isTrue);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Reset to default'), findsOneWidget);
        expect(tester.widget<Slider>(find.byType(Slider)).value, 24.0);

        // Tap Reset to default -> font size resets to kDefaultNovelFontsize (16.0)
        await tester.tap(find.text('Reset to default'));
        await tester.pump();

        expect(userSetting.novelFontsize, kDefaultNovelFontsize);
        expect(
          tester.widget<Slider>(find.byType(Slider)).value,
          kDefaultNovelFontsize,
        );

        await _cleanupTimers(tester);
      },
    );
  });
}
