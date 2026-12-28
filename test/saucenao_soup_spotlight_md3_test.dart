import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/amwork.dart';
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/hello/recom/spotlight_store.dart';
import 'package:pixez/page/saucenao/photo_picker_preference_dialog.dart';
import 'package:pixez/page/saucenao/sauce_nao_modal.dart';
import 'package:pixez/page/saucenao/sauce_store.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/soup/soup_store.dart';
import 'package:pixez/page/spotlight/spotlight_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockAdapter implements HttpClientAdapter {
  Future<ResponseBody> Function(RequestOptions options) handler;

  _MockAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

Widget _wrapApp(Widget child, {ThemeData? theme}) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    theme: theme ?? ThemeData(useMaterial3: true),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );
}

SpotlightArticle _sampleArticle({int id = 1001, String title = 'Test Spotlight'}) {
  return SpotlightArticle(
    id: id,
    title: title,
    pureTitle: title,
    thumbnail: 'https://i.pximg.net/c/540x540_70/img-master/img/test.jpg',
    articleUrl: 'https://www.pixivision.net/en/a/$id',
    publishDate: DateTime(2026, 1, 1),
  );
}

const String _validPixivisionHtml = '''
<html>
  <body>
    <article>
      <header><p>Featured description</p></header>
      <div class="am__body">
        <div class="am__work illust">
          <img src="https://i.pximg.net/user/avatar.jpg" />
          <p>Artist Name</p>
          <a href="https://www.pixiv.net/en/users/98765">Artist</a>
          <h3>Artwork Title</h3>
          <img src="https://i.pximg.net/img-master/art.jpg" />
          <a href="https://www.pixiv.net/en/artworks/12345">Artwork</a>
        </div>
      </div>
    </article>
  </body>
</html>
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('pixez_md3_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    await userSetting.init();
    PixivCacheManager.initialize(apiClient.httpClient);
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = _MockAdapter(
      (_) async => ResponseBody.fromString(
        jsonEncode({'spotlight_articles': [], 'next_url': null}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('SoupStore & SoupPage', () {
    test('SoupStore records invalid URL, network error, parse error, and success', () async {
      final dio = Dio();
      dio.httpClientAdapter = _MockAdapter((options) async {
        if (options.path.contains('404')) {
          return ResponseBody.fromString('Not Found', 404);
        }
        if (options.path.contains('malformed')) {
          return ResponseBody.fromString('<html><body>no article</body></html>', 200);
        }
        return ResponseBody.fromString(_validPixivisionHtml, 200);
      });

      final store = SoupStore(dio: dio);

      // Invalid URL
      await store.fetch('https://evil.example.com/a/1');
      expect(store.isLoading, isFalse);
      expect(store.error, isA<FormatException>());
      expect(store.amWorks, isEmpty);

      // Network / HTTP error
      await store.fetch('https://www.pixivision.net/en/a/404');
      expect(store.isLoading, isFalse);
      expect(store.error, isA<DioException>());

      // Parse error
      await store.fetch('https://www.pixivision.net/en/a/malformed');
      expect(store.isLoading, isFalse);
      expect(store.error, isNotNull);

      // Success
      await store.fetch('https://www.pixivision.net/en/a/100');
      expect(store.isLoading, isFalse);
      expect(store.error, isNull);
      expect(store.amWorks.length, 1);
      expect(store.amWorks.first.title, 'Artwork Title');
      expect(store.description, contains('Featured description'));
    });

    testWidgets('SoupPage shows AppLoadingView, AppErrorView with retry, scrim, external link, and clipped Card InkWell', (tester) async {
      final completer = Completer<ResponseBody>();
      var shouldFail = true;
      var fetchCount = 0;

      final dio = Dio();
      dio.httpClientAdapter = _MockAdapter((options) async {
        fetchCount++;
        if (fetchCount == 1) {
          return completer.future;
        }
        if (shouldFail) {
          return ResponseBody.fromString('Error', 500);
        }
        return ResponseBody.fromString(_validPixivisionHtml, 200);
      });

      final store = SoupStore(dio: dio);
      await tester.pumpWidget(
        _wrapApp(
          SoupPage(
            url: 'https://www.pixivision.net/en/a/100',
            spotlight: _sampleArticle(title: 'Very Long Pixivision Article Title'),
            store: store,
          ),
        ),
      );
      await tester.pump();

      // Loading state
      expect(find.byType(AppLoadingView), findsOneWidget);
      // Gradient scrim + single-line ellipsis title + open_in_new with tooltip
      expect(find.byKey(const Key('soup_header_scrim')), findsOneWidget);
      expect(find.byIcon(Icons.share), findsNothing);
      final openLinkBtn = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.open_in_new),
      );
      expect(openLinkBtn.tooltip, isNotNull);
      expect(openLinkBtn.tooltip, isNotEmpty);

      final titleText = tester.widget<Text>(
        find.text('Very Long Pixivision Article Title'),
      );
      expect(titleText.maxLines, 1);
      expect(titleText.overflow, TextOverflow.ellipsis);

      // Complete first request with HTTP 500 -> AppErrorView
      completer.complete(ResponseBody.fromString('Server error', 500));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AppErrorView), findsOneWidget);

      // Retry -> success
      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AppErrorView), findsNothing);
      expect(find.text('Artwork Title'), findsOneWidget);

      // Verify InkWell is inside Card(clipBehavior: Clip.antiAlias), not wrapping it
      final cardFinder = find.ancestor(
        of: find.text('Artwork Title'),
        matching: find.byType(Card),
      );
      expect(cardFinder, findsOneWidget);
      final card = tester.widget<Card>(cardFinder);
      expect(card.clipBehavior, Clip.antiAlias);
      expect(card.child, isA<InkWell>());
      expect(
        find.ancestor(of: cardFinder, matching: find.byType(InkWell)),
        findsNothing,
      );
    });

    testWidgets('SoupPage renders pinned fallback SliverAppBar when spotlight is null and handles invalid IDs safely', (tester) async {
      final dio = Dio();
      dio.httpClientAdapter = _MockAdapter((_) async {
        return ResponseBody.fromString(
          '''
          <html><body><article>
            <header><p></p></header>
            <div class="am__body"><div class="am__work text">No artworks</div></div>
          </article></body></html>
          ''',
          200,
        );
      });

      final store = SoupStore(dio: dio);
      await tester.pumpWidget(
        _wrapApp(
          SoupPage(
            url: 'https://www.pixivision.net/en/a/200',
            spotlight: null,
            store: store,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
      expect(appBar.pinned, isTrue);
      expect(find.text('Highlights'), findsOneWidget);
      expect(find.byIcon(Icons.open_in_new), findsOneWidget);
      expect(find.byType(AppEmptyView), findsOneWidget);

      // Add a work with non-numeric links to ensure int.tryParse guard does not throw
      store.amWorks.add(
        AmWork()
          ..title = 'Bad Link Work'
          ..user = 'Artist'
          ..arworkLink = 'https://www.pixiv.net/en/artworks/not-a-number'
          ..userLink = 'https://www.pixiv.net/en/users/not-a-number',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Bad Link Work'), findsOneWidget);
      await tester.tap(find.text('Bad Link Work'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('SpotlightStore & SpotLightPage', () {
    test('SpotlightStore(null) tracks isLoading, hasLoaded, and error cleanly', () async {
      var fail = true;
      final testClient = ApiClient(isBookmark: true);
      testClient.httpClient.interceptors.clear();
      testClient.httpClient.httpClientAdapter = _MockAdapter((_) async {
        if (fail) {
          return ResponseBody.fromString('Boom', 500);
        }
        return ResponseBody.fromString(
          jsonEncode({'spotlight_articles': [], 'next_url': null}),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final store = SpotlightStore(null, client: testClient);
      expect(store.hasLoaded, isFalse);
      expect(store.isLoading, isFalse);

      final firstOk = await store.fetch();
      expect(firstOk, isFalse);
      expect(store.isLoading, isFalse);
      expect(store.hasLoaded, isFalse);
      expect(store.error, isNotNull);

      fail = false;
      final secondOk = await store.fetch();
      expect(secondOk, isTrue);
      expect(store.isLoading, isFalse);
      expect(store.hasLoaded, isTrue);
      expect(store.error, isNull);
    });

    testWidgets('SpotLightPage renders state views, preserves state across rebuilds, and guards scroll-to-top', (tester) async {
      var mode = 'error';
      var fetchCalls = 0;
      final testClient = ApiClient(isBookmark: true);
      testClient.httpClient.interceptors.clear();
      testClient.httpClient.httpClientAdapter = _MockAdapter((_) async {
        fetchCalls++;
        if (mode == 'error') {
          return ResponseBody.fromString('Error', 500);
        }
        if (mode == 'empty') {
          return ResponseBody.fromString(
            jsonEncode({'spotlight_articles': [], 'next_url': null}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'spotlight_articles': [
              {
                'id': 1,
                'title': 'Spotlight One',
                'pure_title': 'Spotlight One',
                'thumbnail': 'https://i.pximg.net/img/1.jpg',
                'article_url': 'https://www.pixivision.net/en/a/1',
                'publish_date': '2026-01-01',
                'category': 'illustration',
                'subcategory_label': 'Illust',
              },
            ],
            'next_url': null,
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final store = SpotlightStore(null, client: testClient);
      final themeNotifier = ValueNotifier<ThemeData>(
        ThemeData(useMaterial3: true, brightness: Brightness.light),
      );

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeData>(
          valueListenable: themeNotifier,
          builder: (context, theme, _) =>
              _wrapApp(SpotLightPage(store: store), theme: theme),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Error state + scroll-to-top tooltip & safe tap with no scroll clients
      expect(find.byType(AppErrorView), findsOneWidget);
      final scrollTopBtn = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.arrow_upward),
      );
      expect(scrollTopBtn.tooltip, isNotNull);
      expect(scrollTopBtn.tooltip, isNotEmpty);
      await tester.tap(find.byIcon(Icons.arrow_upward));
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Retry into empty state
      mode = 'empty';
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AppEmptyView), findsOneWidget);

      // Refresh into loaded state
      mode = 'data';
      await tester.tap(find.text('Refresh'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Spotlight One'), findsAtLeastNWidgets(1));
      final fetchesBeforeRebuild = fetchCalls;

      // Toggle theme to trigger rebuild; StatefulWidget preserves store & does not re-fetch
      themeNotifier.value = ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(fetchCalls, fetchesBeforeRebuild);
      expect(find.text('Spotlight One'), findsAtLeastNWidgets(1));

      // Dispose cleanly
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      themeNotifier.dispose();
    });
  });

  group('SauceNaoModal, PhotoPickerDialog & SauceStore', () {
    testWidgets('SauceNaoModal with initialPath shows AppLoadingView, AppErrorView, AppEmptyView, and results', (tester) async {
      final sampleFile = File('${tempDir.path}/shared_test.jpg');
      await tester.runAsync(() => sampleFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]));

      final firstCompleter = Completer<ResponseBody>();
      var step = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://saucenao.com'));
      dio.httpClientAdapter = _MockAdapter((_) async {
        step++;
        if (step == 1) return firstCompleter.future;
        if (step == 2) {
          return ResponseBody.fromString(
            jsonEncode({'results': []}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({
            'results': [
              {
                'header': {'similarity': '95.4', 'thumbnail': ''},
                'data': {
                  'pixiv_id': 777777,
                  'title': 'Matched Artwork',
                  'member_name': 'Artist A',
                },
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: SauceNaoModal(initialPath: sampleFile.path, dio: dio),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();

      // Loading phase uses AppLoadingView
      expect(find.byType(AppLoadingView), findsOneWidget);

      // Error phase uses AppErrorView
      firstCompleter.complete(ResponseBody.fromString('Service Unavailable', 503));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AppErrorView), findsOneWidget);

      // Retry -> Empty results uses AppEmptyView
      await tester.tap(find.text('Retry'));
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AppEmptyView), findsOneWidget);

      // New modal instance with results
      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: SauceNaoModal(
              key: const ValueKey('results_modal'),
              initialPath: sampleFile.path,
              dio: dio,
            ),
          ),
        ),
      );
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Matched Artwork'), findsOneWidget);
      expect(find.textContaining('95.4%'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });

    testWidgets('ensureAndroidPhotoPickerPreference uses MD3 AlertDialog.actions TextButton with no Divider in content', (tester) async {
      await Prefer.setBool(photoPickerTypeSelectedKey, false);

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ensureAndroidPhotoPickerPreference(
                  context,
                  isAndroidOverride: true,
                ),
                child: const Text('Open Picker Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Picker Dialog'));
      await tester.pumpAndSettle();

      final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
      expect(dialog.actions, isNotNull);
      expect(dialog.actions!.length, 1);
      expect(dialog.actions!.first, isA<TextButton>());
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Divider),
        ),
        findsNothing,
      );

      await tester.tap(find.widgetWithText(TextButton, 'OK'));
      await tester.pumpAndSettle();
      expect(Prefer.getBool(photoPickerTypeSelectedKey), isTrue);
    });

    testWidgets('SauceStore records error observable and shows formatted feedback instead of raw error string', (tester) async {
      final sampleFile = File('${tempDir.path}/sauce_store_err.jpg');
      await tester.runAsync(() => sampleFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]));

      final dio = Dio(BaseOptions(baseUrl: 'https://saucenao.com'));
      dio.httpClientAdapter = _MockAdapter(
        (_) async => ResponseBody.fromString('Gateway Timeout', 504),
      );

      final store = SauceStore(dio: dio);
      late BuildContext capturedContext;
      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      await tester.runAsync(
        () => store.findImage(context: capturedContext, path: sampleFile.path),
      );
      await tester.pump();

      expect(store.error, isA<DioException>());
      expect(find.textContaining('errorDioException'), findsNothing);
      store.dispose();
    });

    test('AndroidHelloPage routes image shares to SauceNaoModal and legacy SauceNaoPage is removed', () {
      final androidHelloSource =
          File('lib/page/hello/android_hello_page.dart').readAsStringSync();
      expect(
        androidHelloSource,
        contains('SauceNaoModal.show(context, initialPath: i.path)'),
      );
      expect(androidHelloSource, contains('SauncenaoWebview(path: i.path)'));
      expect(androidHelloSource, contains('addPostFrameCallback'));
      expect(androidHelloSource, isNot(contains('SauceNaoPage(')));
      expect(File('lib/page/saucenao/saucenao_page.dart').existsSync(), isFalse);
    });
  });
}
