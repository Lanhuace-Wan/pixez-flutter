import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show accountStore, novelHistoryStore, userSetting;
import 'package:pixez/models/account.dart';
import 'package:pixez/models/novel_markers_response.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/marker/novel_markers_page.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineCacheManager implements CacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    return Stream<FileResponse>.error(Exception('offline test'));
  }

  @override
  Future<void> removeFile(String key) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordedRequest {
  _RecordedRequest(this.method, this.path, this.data);

  final String method;
  final String path;
  final dynamic data;
}

class _MockPixivAdapter implements HttpClientAdapter {
  _MockPixivAdapter(this.handler);

  final Map<String, dynamic> Function(RequestOptions options) handler;
  final List<_RecordedRequest> requests = <_RecordedRequest>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(_RecordedRequest(options.method, options.path, options.data));
    final payload = handler(options);
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _TestNovelStore extends NovelStore {
  _TestNovelStore(
    super.id,
    super.novel, {
    required NovelWebResponse response,
  }) {
    novelTextResponse = response;
  }

  @override
  Future<void> fetch() async {}

  @override
  Future<void> fetchOffset() async {}

  @override
  Future<void> bookPosition(double? position) async {
    positionBooked = true;
  }

  @override
  Future<void> deleteBookPosition() async {
    positionBooked = false;
  }
}

Map<String, dynamic> _novelJson({
  required int id,
  required String title,
  bool isBookmarked = false,
}) {
  return <String, dynamic>{
    'id': id,
    'title': title,
    'caption': 'Caption for $title',
    'restrict': 0,
    'x_restrict': 0,
    'is_original': true,
    'image_urls': <String, dynamic>{
      'square_medium': '',
      'medium': '',
      'large': '',
    },
    'create_date': '2026-12-08T00:00:00+09:00',
    'tags': <dynamic>[],
    'page_count': 3,
    'text_length': 1200,
    'user': <String, dynamic>{
      'id': 77,
      'name': 'Author $id',
      'account': 'author_$id',
      'profile_image_urls': <String, dynamic>{'medium': ''},
      'is_followed': false,
    },
    'series': <String, dynamic>{'id': 0, 'title': ''},
    'is_bookmarked': isBookmarked,
    'total_bookmarks': 30,
    'total_view': 949,
    'visible': true,
    'total_comments': 2,
    'is_muted': false,
    'is_mypixiv_only': false,
    'is_x_restricted': false,
    'novel_ai_type': 1,
  };
}

Novel _makeNovel({int id = 5001, bool isBookmarked = false}) {
  return Novel.fromJson(
    _novelJson(id: id, title: 'Maple Chapter Three', isBookmarked: isBookmarked),
  );
}

NovelWebResponse _makeMultiNewpageResponse({dynamic marker}) {
  return NovelWebResponse(
    id: '5001',
    title: 'Maple Chapter Three',
    seriesId: null,
    seriesTitle: null,
    seriesIsWatched: null,
    userId: '77',
    coverUrl: '',
    tags: const ['Original'],
    caption: 'Caption',
    cdate: '2026-12-08T00:00:00+09:00',
    rating: NovelRating(like: 5, bookmark: 30, view: 949),
    text:
        '[chapter:Part One]\nFirst section content.\n[newpage]\n[chapter:Part Two]\nSecond section content after newpage.\n[newpage]\n[chapter:Part Three]\nThird section content after second newpage.',
    marker: marker,
    illusts: null,
    images: null,
    seriesNavigation: null,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

Widget _wrapApp(Widget child, {Locale locale = const Locale('en', 'US')}) {
  return MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    theme: AppThemeBuilder.build(
      brightness: Brightness.light,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: false,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    home: child,
  );
}

void main() {
  late HttpClientAdapter originalAdapter;
  AccountPersist? originalAccount;

  setUp(() async {
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    originalAccount = accountStore.now;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    userSetting.prefs = prefs;
    userSetting.novelFontsize = 16.0;
    userSetting.themeMode = ThemeMode.light;
    userSetting.isAMOLED = false;
    userSetting.seedColor = const Color(0xFF42A5F5);
    userSetting.schemeVariantIndex = 0;
    Constants.type = 1;
    Leader.debugOverrideIsFluent = false;
    accountStore.now = AccountPersist(
      id: 1,
      userId: '77',
      userImage: '',
      passWord: '',
      accessToken: 'test-token',
      deviceToken: '',
      refreshToken: '',
      name: 'Reader',
      account: 'reader',
      mailAddress: '',
      isPremium: 0,
      xRestrict: 0,
      isMailAuthorized: 1,
    );
    NovelPaginator.clearCache();
    pixivCacheManager = _OfflineCacheManager();
    novelHistoryStore.data.clear();
  });

  tearDown(() async {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    accountStore.now = originalAccount;
    NovelPaginator.clearCache();
    novelHistoryStore.data.clear();
    Constants.type = 0;
    Leader.debugOverrideIsFluent = null;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('NovelMarkersResponse & Pixiv [newpage] marker helpers', () {
    test('parses /v2/novel/markers JSON and skips malformed entries safely', () {
      final response = NovelMarkersResponse.fromJson(<String, dynamic>{
        'marked_novels': <dynamic>[
          <String, dynamic>{
            'novel': _novelJson(id: 101, title: 'First Marked'),
            'novel_marker': <String, dynamic>{'page': 3},
          },
          <String, dynamic>{
            'novel': null,
            'novel_marker': <String, dynamic>{'page': 2},
          },
          <String, dynamic>{
            'novel': _novelJson(id: 102, title: 'Invalid Page'),
            'novel_marker': <String, dynamic>{'page': 0},
          },
          <String, dynamic>{
            'novel': _novelJson(id: 103, title: 'Second Marked'),
            'novel_marker': <String, dynamic>{'page': 1},
          },
        ],
        'next_url': 'https://app-api.pixiv.net/v2/novel/markers?offset=30',
      });

      expect(response.markedNovels, hasLength(2));
      expect(response.markedNovels[0].novel.id, equals(101));
      expect(response.markedNovels[0].novelMarker.page, equals(3));
      expect(response.markedNovels[1].novel.id, equals(103));
      expect(response.markedNovels[1].novelMarker.page, equals(1));
      expect(
        response.nextUrl,
        equals('https://app-api.pixiv.net/v2/novel/markers?offset=30'),
      );
    });

    test('maps character offsets to 1-based Pixiv [newpage] pages accurately', () {
      const sample = 'Page1 text\n[newpage]\nPage2 text\n[newpage]\nPage3 text';
      expect(pixivMarkerPageForCharOffset(sample, 0), equals(1));
      expect(pixivMarkerPageForCharOffset(sample, 5), equals(1));
      final p2Offset = charOffsetForPixivMarkerPage(sample, 2);
      expect(sample.substring(p2Offset), startsWith('Page2 text'));
      expect(pixivMarkerPageForCharOffset(sample, p2Offset), equals(2));
      final p3Offset = charOffsetForPixivMarkerPage(sample, 3);
      expect(sample.substring(p3Offset), startsWith('Page3 text'));
      expect(pixivMarkerPageForCharOffset(sample, p3Offset), equals(3));
    });
  });

  group('Official Pixiv alignment: Heart = Collection, Ribbon = Cloud Marker', () {
    testWidgets(
      'NovelBookmarkButton uses Heart (favorite_border -> favorite), never bookmark ribbon',
      (tester) async {
        final adapter = _MockPixivAdapter((_) => <String, dynamic>{});
        apiClient.httpClient.httpClientAdapter = adapter;

        final novel = _makeNovel(id: 5001, isBookmarked: false);
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: Center(
                child: NovelBookmarkButton(novel: novel, animate: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.favorite_border), findsOneWidget);
        expect(find.byIcon(Icons.bookmark_border), findsNothing);
        expect(find.byIcon(Icons.bookmark), findsNothing);

        await tester.tap(find.byIcon(Icons.favorite_border));
        await tester.pumpAndSettle();

        expect(novel.isBookmarked, isTrue);
        expect(find.byIcon(Icons.favorite), findsOneWidget);
        expect(
          adapter.requests.any((r) => r.path == '/v2/novel/bookmark/add'),
          isTrue,
        );
      },
    );

    testWidgets(
      'NovelViewerPage opens directly at initialMarkerPage and syncs cloud marker add/delete via Ribbon icon',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _MockPixivAdapter((_) => <String, dynamic>{});
        apiClient.httpClient.httpClientAdapter = adapter;

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _TestNovelStore(
          5001,
          _makeNovel(id: 5001),
          response: _makeMultiNewpageResponse(),
        );

        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(
              key: UniqueKey(),
              id: 5001,
              novelStore: store,
              initialMarkerPage: 2,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Opened directly at Pixiv [newpage] page 2 ("Part Two"), marked active.
        expect(
          find.descendant(
            of: find.byType(NovelPagedView),
            matching: find.text('Part Two'),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.bookmark), findsOneWidget);

        // Tap Ribbon -> deletes cloud marker via /v1/novel/marker/delete.
        await tester.tap(find.byIcon(Icons.bookmark));
        await tester.pumpAndSettle();

        expect(
          adapter.requests.any((r) => r.path == '/v1/novel/marker/delete'),
          isTrue,
        );
        expect(find.byIcon(Icons.bookmark_border), findsOneWidget);

        // Tap Ribbon again -> saves cloud marker for page 2 via /v1/novel/marker/add.
        await tester.tap(find.byIcon(Icons.bookmark_border));
        await tester.pumpAndSettle();

        final addReq = adapter.requests.firstWhere(
          (r) => r.path == '/v1/novel/marker/add',
        );
        expect(addReq.data['novel_id'], equals(5001));
        expect(addReq.data['page'], equals(2));
        expect(find.byIcon(Icons.bookmark), findsOneWidget);
      },
    );

    testWidgets(
      'NovelMarkersPage fetches /v2/novel/markers, displays Bookmark · Page badge, and removes marker inline',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        accountStore.now = AccountPersist(
          id: 1,
          userId: '77',
          userImage: '',
          passWord: '',
          accessToken: 'test-token',
          deviceToken: '',
          refreshToken: '',
          name: 'Reader',
          account: 'reader',
          mailAddress: '',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );

        final adapter = _MockPixivAdapter((options) {
          if (options.path == '/v2/novel/markers') {
            return <String, dynamic>{
              'marked_novels': <dynamic>[
                <String, dynamic>{
                  'novel': _novelJson(id: 6001, title: 'Cloud Marked Novel'),
                  'novel_marker': <String, dynamic>{'page': 4},
                },
              ],
              'next_url': null,
            };
          }
          return <String, dynamic>{};
        });
        apiClient.httpClient.httpClientAdapter = adapter;

        await tester.pumpWidget(
          _wrapApp(const Scaffold(body: NovelMarkersPage())),
        );
        await tester.pumpAndSettle();

        expect(
          adapter.requests.any((r) => r.path == '/v2/novel/markers'),
          isTrue,
        );
        expect(find.text('Cloud Marked Novel'), findsOneWidget);
        expect(find.text('Bookmark · Page 4'), findsOneWidget);
        // Card collection button is a Heart, distinct from the Ribbon marker badge.
        expect(find.byIcon(Icons.favorite_border), findsOneWidget);
        expect(find.byIcon(Icons.bookmark), findsOneWidget);

        // Tap inline remove marker button -> calls /v1/novel/marker/delete & shows empty state.
        await tester.tap(find.byIcon(Icons.bookmark_remove_outlined));
        await tester.pumpAndSettle();

        expect(
          adapter.requests.any((r) => r.path == '/v1/novel/marker/delete'),
          isTrue,
        );
        expect(find.text('Cloud Marked Novel'), findsNothing);
        expect(find.text('No novel bookmarks yet'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'NovelNewPage exposes separate Collections (收藏) and Bookmarks (书签) tabs',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        accountStore.now = null;
        final adapter = _MockPixivAdapter((_) => <String, dynamic>{
          'novels': <dynamic>[],
          'next_url': null,
        });
        apiClient.httpClient.httpClientAdapter = adapter;

        await tester.pumpWidget(
          _wrapApp(const NovelNewPage(), locale: const Locale('zh', 'CN')),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('收藏'), findsOneWidget);
        expect(find.text('书签'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });
}
