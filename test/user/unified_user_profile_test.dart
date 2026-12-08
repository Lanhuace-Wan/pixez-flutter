import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:file/file.dart' show File;
import 'package:file/memory.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painer_card.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart'
    show accountStore, muteStore, novelHistoryStore, userSetting;
import 'package:pixez/models/account.dart';
import 'package:pixez/models/illust.dart' as illust_model;
import 'package:pixez/models/novel_persist.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/history/novel_history_page.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/user/novel_user_bookmark_page.dart';
import 'package:pixez/page/novel/user/novel_user_work_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<int> _kTransparent1x1Png = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

class _OfflineTestCacheManager implements CacheManager {
  _OfflineTestCacheManager() {
    final fs = MemoryFileSystem();
    _pngFile = fs.file('/test_unified_1x1.png')
      ..writeAsBytesSync(_kTransparent1x1Png);
  }

  late final File _pngFile;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    return Stream<FileResponse>.value(
      FileInfo(
        _pngFile,
        FileSource.Cache,
        DateTime.now().add(const Duration(days: 1)),
        url,
      ),
    );
  }

  @override
  Future<FileInfo?> getFileFromCache(
    String key, {
    bool ignoreMemCache = false,
  }) async {
    return FileInfo(
      _pngFile,
      FileSource.Cache,
      DateTime.now().add(const Duration(days: 1)),
      key,
    );
  }

  @override
  Future<void> removeFile(String key) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnifiedMockApiAdapter implements HttpClientAdapter {
  _UnifiedMockApiAdapter({
    this.novelsPayload = const <Map<String, Object?>>[],
    this.privateNovelsPayload,
    this.failNovels = false,
    this.detailTotalIllusts = 2,
    this.detailTotalManga = 1,
    this.detailTotalNovels = 3,
    this.illustGate,
    this.publicNovelBookmarkGate,
  });

  final List<Map<String, Object?>> novelsPayload;
  final List<Map<String, Object?>>? privateNovelsPayload;
  final bool failNovels;
  final int detailTotalIllusts;
  final int detailTotalManga;
  final int detailTotalNovels;
  final Completer<void>? illustGate;
  final Completer<void>? publicNovelBookmarkGate;
  final List<String> requestedPaths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedPaths.add(options.uri.toString());
    if (options.path.contains('/v1/user/illusts') &&
        options.queryParameters['type'] == 'illust' &&
        illustGate != null &&
        !illustGate!.isCompleted) {
      await illustGate!.future;
    }
    if (options.path.contains('/v1/user/bookmarks/novel') &&
        options.queryParameters['restrict'] == 'public' &&
        publicNovelBookmarkGate != null &&
        !publicNovelBookmarkGate!.isCompleted) {
      await publicNovelBookmarkGate!.future;
    }
    if (options.path.contains('/v1/user/detail')) {
      final rawId = options.queryParameters['user_id'];
      final userId = int.tryParse('$rawId') ?? 42;
      return ResponseBody.fromString(
        jsonEncode(<String, Object?>{
          'user': <String, Object?>{
            'id': userId,
            'name': 'User $userId',
            'account': 'user_$userId',
            'profile_image_urls': <String, String>{'medium': ''},
            'comment': 'Mock user detail',
            'is_followed': false,
          },
          'profile': <String, Object?>{
            'webpage': null,
            'gender': '',
            'birth': '',
            'birth_day': '',
            'birth_year': null,
            'region': '',
            'address_id': null,
            'country_code': '',
            'job': '',
            'job_id': null,
            'total_follow_users': 5,
            'total_mypixiv_users': 1,
            'total_illusts': detailTotalIllusts,
            'total_manga': detailTotalManga,
            'total_novels': detailTotalNovels,
            'total_illust_bookmarks_public': 0,
            'total_illust_series': 0,
            'total_novel_series': 0,
            'background_image_url': null,
            'twitter_account': null,
            'twitter_url': null,
            'pawoo_url': null,
            'is_premium': false,
            'is_using_custom_profile_image': false,
          },
          'profile_publicity': <String, Object?>{
            'gender': 'public',
            'region': 'public',
            'birth_day': 'public',
            'birth_year': 'public',
            'job': 'public',
            'pawoo': false,
          },
          'workspace': <String, Object?>{
            'pc': '',
            'monitor': '',
            'tool': '',
            'scanner': '',
            'tablet': '',
            'mouse': '',
            'printer': '',
            'desktop': '',
            'music': '',
            'desk': '',
            'chair': '',
            'comment': '',
          },
        }),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }
    if (options.path.contains('/v1/user/novels') ||
        options.path.contains('/v1/user/bookmarks/novel')) {
      if (failNovels) {
        return ResponseBody.fromString(
          jsonEncode(<String, Object?>{'error': 'novel fetch failed'}),
          500,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      }
      final payload =
          options.path.contains('/v1/user/bookmarks/novel') &&
              options.queryParameters['restrict'] == 'private' &&
              privateNovelsPayload != null
          ? privateNovelsPayload!
          : novelsPayload;
      return ResponseBody.fromString(
        jsonEncode(<String, Object?>{
          'novels': payload,
          'next_url': null,
        }),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{
        'illusts': const <Object>[],
        'novels': const <Object>[],
        'user_previews': const <Object>[],
        'next_url': null,
      }),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _StubUserStore extends UserStore {
  _StubUserStore(super.id, super.userDetail, super.user);

  @override
  Future<void> firstFetch() async {
    // No-op in widget tests to avoid live network calls.
  }
}

AccountPersist _makeTestAccount({String userId = '999999'}) {
  return AccountPersist(
    id: 1,
    userId: userId,
    userImage: '',
    accessToken: 'test_access_token',
    refreshToken: 'test_refresh_token',
    deviceToken: '',
    passWord: '',
    name: 'Test Viewer',
    account: 'test_viewer',
    mailAddress: 'viewer@example.com',
    isPremium: 0,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

Map<String, Object?> _makeNovelJson({
  int id = 7001,
  String title = 'Starlight Anthology',
}) {
  return <String, Object?>{
    'id': id,
    'title': title,
    'caption': 'Test novel caption',
    'restrict': 0,
    'x_restrict': 0,
    'is_original': true,
    'image_urls': <String, String>{
      'square_medium': 'https://example.com/sq.jpg',
      'medium': 'https://example.com/m.jpg',
      'large': 'https://example.com/l.jpg',
    },
    'create_date': '2026-02-01T00:00:00+09:00',
    'tags': <Map<String, Object?>>[
      <String, Object?>{
        'name': 'Fantasy',
        'translated_name': 'Fantasy',
        'added_by_uploaded_user': false,
      },
    ],
    'page_count': 1,
    'text_length': 2400,
    'user': <String, Object?>{
      'id': 42,
      'name': 'Novel Author',
      'account': 'novel_author',
      'profile_image_urls': <String, String>{'medium': ''},
      'is_followed': false,
    },
    'series': <String, Object?>{'id': null, 'title': null},
    'is_bookmarked': false,
    'total_bookmarks': 88,
    'total_view': 320,
    'visible': true,
    'total_comments': 2,
    'is_muted': false,
    'is_mypixiv_only': false,
    'is_x_restricted': false,
    'novel_ai_type': 1,
  };
}

UserDetail _makeUserDetail({
  int id = 42,
  String name = 'Unified Author',
  int totalIllusts = 0,
  int totalManga = 0,
  int totalNovels = 5,
}) {
  final user = illust_model.User(
    id: id,
    name: name,
    account: 'unified_author',
    profileImageUrls: illust_model.ProfileImageUrls(medium: ''),
    isFollowed: false,
    comment: 'Unified profile bio.',
  );
  return UserDetail(
    user: user,
    profile: Profile(
      webpage: null,
      gender: '',
      birth: '',
      birth_day: '',
      birth_year: null,
      region: '',
      address_id: null,
      country_code: '',
      job: '',
      job_id: null,
      total_follow_users: 12,
      total_mypixiv_users: 3,
      total_illusts: totalIllusts,
      total_manga: totalManga,
      total_novels: totalNovels,
      total_illust_bookmarks_public: 0,
      total_illust_series: 0,
      total_novel_series: 1,
      background_image_url: null,
      twitter_account: null,
      twitter_url: null,
      pawoo_url: null,
      is_premium: false,
      is_using_custom_profile_image: false,
    ),
    profile_publicity: Profile_publicity(
      gender: 'public',
      region: 'public',
      birth_day: 'public',
      birth_year: 'public',
      job: 'public',
      pawoo: false,
    ),
    workspace: Workspace(
      pc: '',
      monitor: '',
      tool: '',
      scanner: '',
      tablet: '',
      mouse: '',
      printer: '',
      desktop: '',
      music: '',
      desk: '',
      chair: '',
      comment: '',
    ),
  );
}

Widget _wrapTestApp(
  Widget child, {
  EdgeInsets padding = EdgeInsets.zero,
  Size size = const Size(420, 800),
  bool isEInk = false,
}) {
  return MaterialApp(
    theme: AppThemeBuilder.build(
      brightness: Brightness.light,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: false,
      isEInk: isEInk,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    builder: (context, inner) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(size: size, padding: padding, viewPadding: padding),
        child: inner ?? const SizedBox.shrink(),
      );
    },
    home: child,
  );
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    userSetting.prefs = prefs;
    await Prefer.init();
    userSetting.hapticFeedback = false;
    accountStore.now = _makeTestAccount();
    muteStore.banUserIds.clear();
    muteStore.banTags.clear();
    muteStore.banillusts.clear();
    novelHistoryStore.data.clear();
    pixivCacheManager = _OfflineTestCacheManager();
    Leader.debugOverrideIsFluent = false;
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _UnifiedMockApiAdapter();
  });

  tearDown(() {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    Leader.debugOverrideIsFluent = null;
    accountStore.now = null;
    novelHistoryStore.data.clear();
  });

  group('UsersPage unified Illust / Manga / Novel profile', () {
    testWidgets(
      'shows 3 segments (Illust, Manga, Novel), auto-selects Novel for novel-only author, and switches cleanly between all 3',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _UnifiedMockApiAdapter(
          novelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7001, title: 'Auto-Picked Novel Chronicle'),
          ],
        );
        apiClient.httpClient.httpClientAdapter = adapter;

        final detail = _makeUserDetail(
          id: 42,
          totalIllusts: 0,
          totalManga: 0,
          totalNovels: 5,
        );
        final store = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: store),
            size: viewportSize,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 3 segments are shown: Illust, Manga, Novel.
        final sortGroupFinder = find.byType(SortGroup);
        expect(sortGroupFinder, findsOneWidget);
        final sortGroup = tester.widget<SortGroup>(sortGroupFinder);
        expect(sortGroup.children, equals(<String>['Illust', 'Manga', 'Novel']));
        // Auto-selected Novel (index 2) for novel-only author.
        expect(sortGroup.initIndex, equals(2));
        expect(find.byType(NovelCard), findsOneWidget);
        expect(find.text('Auto-Picked Novel Chronicle'), findsOneWidget);
        expect(
          adapter.requestedPaths.any((p) => p.contains('/v1/user/novels')),
          isTrue,
        );

        // Switch to Illust (index 0).
        await tester.tap(find.text('Illust'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(0),
        );
        expect(find.byType(NovelCard), findsNothing);
        expect(tester.takeException(), isNull);

        // Switch to Manga (index 1).
        await tester.tap(find.text('Manga'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(1),
        );
        expect(tester.takeException(), isNull);

        // Switch back to Novel (index 2).
        await tester.tap(find.text('Novel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(2),
        );
        expect(find.byType(NovelCard), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'auto-selects Manga when illusts == 0 and manga > 0, and handles async userDetail arrival',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final detail = _makeUserDetail(
          id: 46,
          totalIllusts: 0,
          totalManga: 4,
          totalNovels: 0,
        );
        // Start with user populated, userDetail null (simulating async fetch).
        final store = _StubUserStore(detail.user.id, null, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: store),
            size: viewportSize,
          ),
        );
        await tester.pump();
        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(0),
        );

        // Deliver userDetail asynchronously.
        store.userDetail = detail;
        await tester.pumpAndSettle();
        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(1),
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'shows AppEmptyState when novel works return empty and AppErrorState on novel error',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Empty novel works.
        apiClient.httpClient.httpClientAdapter = _UnifiedMockApiAdapter(
          novelsPayload: const <Map<String, Object?>>[],
        );
        final detail = _makeUserDetail(
          id: 43,
          totalIllusts: 0,
          totalManga: 0,
          totalNovels: 2,
        );
        final emptyStore = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: emptyStore),
            size: viewportSize,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Error on novel works.
        apiClient.httpClient.httpClientAdapter = _UnifiedMockApiAdapter(
          failNovels: true,
        );
        final errStore = _StubUserStore(44, detail, detail.user);
        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(
              key: const ValueKey('err_users'),
              id: 44,
              userStore: errStore,
              initialWorkType: 'novel',
            ),
            size: viewportSize,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'Bookmark tab exposes Illust/Novel switcher for non-self profiles and UserDetailPage renders work counts',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _UnifiedMockApiAdapter(
          novelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7009, title: 'Bookmarked Novel Tale'),
          ],
        );
        apiClient.httpClient.httpClientAdapter = adapter;

        final detail = _makeUserDetail(
          id: 45,
          totalIllusts: 11,
          totalManga: 4,
          totalNovels: 7,
        );
        final store = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: store),
            size: viewportSize,
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Collections (Bookmark) tab.
        await tester.tap(find.text('Collections'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final bookmarkSwitcher = find.byKey(
          const ValueKey('bookmark_type_switcher'),
        );
        expect(bookmarkSwitcher, findsOneWidget);

        // Switch Bookmark tab to Novel.
        await tester.tap(
          find.descendant(of: bookmarkSwitcher, matching: find.text('Novel')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Bookmarked Novel Tale'), findsOneWidget);

        // Switch to User info tab and verify illust/manga/novel counts.
        await tester.tap(find.text('User info'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(UserDetailPage), findsOneWidget);
        expect(find.text('11'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);
        expect(find.text('7'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  group('NovelUsersPage delegation & landscape 840x400 cutout', () {
    testWidgets(
      'delegates to UsersPage(initialWorkType: novel) and clears 840x400 cutout & renders AppErrorState',
      (tester) async {
        const viewportSize = Size(840, 400);
        const cutoutPadding = EdgeInsets.fromLTRB(44, 40, 24, 34);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final detail = _makeUserDetail(
          id: 50,
          totalIllusts: 10,
          totalManga: 0,
          totalNovels: 3,
        );
        final store = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            NovelUsersPage(id: detail.user.id, userStore: store),
            padding: cutoutPadding,
            size: viewportSize,
          ),
        );
        await tester.pump();

        // Delegates directly to UsersPage with initialWorkType: 'novel'.
        final usersPage = tester.widget<UsersPage>(find.byType(UsersPage));
        expect(usersPage.initialWorkType, equals('novel'));

        final sliverAppBar = tester.widget<SliverAppBar>(
          find.byType(SliverAppBar),
        );
        expect(
          sliverAppBar.expandedHeight,
          greaterThanOrEqualTo(cutoutPadding.top + kToolbarHeight),
        );

        final avatarRect = tester.getRect(find.byType(PainterAvatar));
        expect(
          avatarRect.top,
          greaterThanOrEqualTo(cutoutPadding.top + kToolbarHeight),
        );
        expect(avatarRect.left, greaterThanOrEqualTo(cutoutPadding.left));

        final followBtnFinder = find.byType(FilledButton);
        expect(followBtnFinder, findsOneWidget);
        final followRect = tester.getRect(followBtnFinder);
        expect(
          followRect.right,
          lessThanOrEqualTo(viewportSize.width - cutoutPadding.right),
        );
        expect(tester.takeException(), isNull);

        // Verify AppErrorState message matches directly (no 'Http error\n' prefix).
        final loadingStore = _StubUserStore(50, null, null);
        await tester.pumpWidget(
          _wrapTestApp(
            NovelUsersPage(
              key: const ValueKey('novel_error_check'),
              id: 50,
              userStore: loadingStore,
            ),
            size: const Size(360, 800),
          ),
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        loadingStore.errorMessage = 'Network timeout';
        await tester.pump();
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('Network timeout'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  group('PainterCard cross-type preview & E-Ink border', () {
    testWidgets(
      'renders novel title instead of blank boxes when isNovel is false, illusts is empty, and novels is non-empty',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final preview = UserPreviews(
          user: illust_model.User(
            id: 77,
            name: 'Novel Only Writer',
            account: 'novel_writer',
            profileImageUrls: illust_model.ProfileImageUrls(medium: ''),
            isFollowed: false,
          ),
          illusts: <illust_model.Illusts>[],
          novels: <UserPreviewsNovel>[
            UserPreviewsNovel(
              id: 8001,
              title: 'Moonlit Sonata Novel',
              caption: '',
              imageUrls: illust_model.ImageUrls(
                squareMedium: 'https://example.com/sq.jpg',
                medium: 'https://example.com/m.jpg',
                large: 'https://example.com/l.jpg',
              ),
            ),
          ],
          is_muted: false,
        );

        await tester.pumpWidget(
          _wrapTestApp(
            Scaffold(
              body: ListView(
                children: [PainterCard(user: preview, isNovel: false)],
              ),
            ),
            size: viewportSize,
            isEInk: true,
          ),
        );
        await tester.pump();

        expect(find.text('Moonlit Sonata Novel'), findsOneWidget);
        expect(find.text('Novel Only Writer'), findsOneWidget);

        // E-Ink Card border is preserved from cardTheme.shape.
        final card = tester.widget<Card>(find.byType(Card));
        final shape = card.shape as RoundedRectangleBorder?;
        expect(shape, isNotNull);
        expect(shape!.side, isNot(equals(BorderSide.none)));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Leader.pushWithUri & NovelHistoryBody author navigation', () {
    testWidgets(
      'routes /users/:id/novels, /users/:id/manga, and /tags/:tag/novels to unified targets',
      (tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          _wrapTestApp(
            Builder(
              builder: (context) {
                capturedContext = context;
                return const Scaffold(body: SizedBox.shrink());
              },
            ),
          ),
        );

        final handledNovelUser = await Leader.pushWithUri(
          capturedContext,
          Uri.parse('https://www.pixiv.net/users/12345/novels'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(handledNovelUser, isTrue);
        final novelUsers = tester.widget<UsersPage>(find.byType(UsersPage));
        expect(novelUsers.id, equals(12345));
        expect(novelUsers.initialWorkType, equals('novel'));

        Navigator.of(capturedContext, rootNavigator: true).pop();
        await tester.pumpAndSettle();

        final handledMangaUser = await Leader.pushWithUri(
          capturedContext,
          Uri.parse('https://www.pixiv.net/en/users/54321/manga'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(handledMangaUser, isTrue);
        final mangaUsers = tester.widget<UsersPage>(find.byType(UsersPage));
        expect(mangaUsers.id, equals(54321));
        expect(mangaUsers.initialWorkType, equals('manga'));

        Navigator.of(capturedContext, rootNavigator: true).pop();
        await tester.pumpAndSettle();

        final handledNovelTag = await Leader.pushWithUri(
          capturedContext,
          Uri.parse('https://www.pixiv.net/tags/Fantasy/novels'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(handledNovelTag, isTrue);
        final novelResult = tester.widget<NovelResultPage>(
          find.byType(NovelResultPage),
        );
        expect(novelResult.word, equals('Fantasy'));

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'NovelHistoryBody author name opens UsersPage with initialWorkType novel when userId > 0',
      (tester) async {
        novelHistoryStore.data.add(
          NovelPersist(
            novelId: 9001,
            userId: 808,
            pictureUrl: '',
            time: 1700000000000,
            title: 'History Novel Title',
            userName: 'History Author Link',
          ),
        );

        await tester.pumpWidget(
          _wrapTestApp(const Scaffold(body: NovelHistoryBody(autoFetch: false))),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('History Author Link'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final pushed = tester.widget<UsersPage>(find.byType(UsersPage));
        expect(pushed.id, equals(808));
        expect(pushed.initialWorkType, equals('novel'));

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'ResultPage and NovelResultPage expose 3 cross-type tabs and switch between them without exception',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _UnifiedMockApiAdapter();
        apiClient.httpClient.httpClientAdapter = adapter;

        await tester.pumpWidget(
          _wrapTestApp(const ResultPage(word: 'Sky'), size: viewportSize),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Illust'), findsOneWidget);
        expect(find.text('Novel'), findsOneWidget);
        expect(tester.widgetList<Tab>(find.byType(Tab)).length, equals(3));

        // Tap Novel tab inside ResultPage.
        await tester.tap(find.text('Novel'));
        await tester.pump();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(NovelResultList), findsOneWidget);
        expect(
          adapter.requestedPaths.any((p) => p.contains('/v1/search/novel')),
          isTrue,
        );
        expect(tester.takeException(), isNull);

        adapter.requestedPaths.clear();
        await tester.pumpWidget(
          _wrapTestApp(const NovelResultPage(word: 'Sky'), size: viewportSize),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Novel'), findsOneWidget);
        expect(find.text('Illust'), findsOneWidget);
        expect(tester.widgetList<Tab>(find.byType(Tab)).length, equals(3));

        // Tap Illust tab inside NovelResultPage.
        await tester.tap(find.text('Illust'));
        await tester.pump();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(ResultIllustList), findsOneWidget);
        expect(
          adapter.requestedPaths.any((p) => p.contains('/v1/search/illust')),
          isTrue,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  group('Regression tests for race conditions, overflow menu, self bookmarks & standalone novel pages', () {
    testWidgets(
      'async firstFetch on novel-only author picks Novel immediately without wasting an illust request',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _UnifiedMockApiAdapter(
          detailTotalIllusts: 0,
          detailTotalManga: 0,
          detailTotalNovels: 5,
          novelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7101, title: 'Direct FirstFetch Novel'),
          ],
        );
        apiClient.httpClient.httpClientAdapter = adapter;

        await tester.pumpWidget(
          _wrapTestApp(const UsersPage(id: 101), size: viewportSize),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(2),
        );
        expect(find.text('Direct FirstFetch Novel'), findsOneWidget);
        expect(
          adapter.requestedPaths.any((p) => p.contains('/v1/user/illusts')),
          isFalse,
        );
        expect(
          adapter.requestedPaths.any((p) => p.contains('/v1/user/novels')),
          isTrue,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'WorksPage executes Manga fetch even if Illust fetch is still in-flight, and late userDetail does not overwrite manual choice',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illustGate = Completer<void>();
        final adapter = _UnifiedMockApiAdapter(illustGate: illustGate);
        apiClient.httpClient.httpClientAdapter = adapter;

        final detail = _makeUserDetail(
          id: 102,
          totalIllusts: 0,
          totalManga: 0,
          totalNovels: 5,
        );
        final store = _StubUserStore(detail.user.id, null, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: store),
            size: viewportSize,
          ),
        );
        await tester.pump();

        // Tap Manga while Illust request is still in-flight.
        await tester.tap(find.text('Manga'));
        await tester.pump();

        // Deliver novel-only userDetail after manual selection.
        store.userDetail = detail;
        await tester.pump();

        // Release in-flight Illust request; queued Manga fetch must execute.
        illustGate.complete();
        await tester.pumpAndSettle();

        // Manual Manga choice must stay selected (not overridden to Novel).
        expect(
          tester.widget<SortGroup>(find.byType(SortGroup)).initIndex,
          equals(1),
        );
        expect(
          adapter.requestedPaths.any(
            (p) => p.contains('/v1/user/illusts') && p.contains('type=manga'),
          ),
          isTrue,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'UsersPage overflow menu case 4 switches back to Works tab in novel mode without pushing a duplicate profile',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _UnifiedMockApiAdapter(
          novelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7201, title: 'Overflow Menu Novel'),
          ],
        );
        apiClient.httpClient.httpClientAdapter = adapter;

        final detail = _makeUserDetail(
          id: 103,
          totalIllusts: 5,
          totalManga: 2,
          totalNovels: 3,
        );
        final store = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: store),
            size: viewportSize,
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Collections tab (index 1).
        await tester.tap(find.text('Collections'));
        await tester.pumpAndSettle();

        // Open PopupMenuButton and tap "Novel page" (case 4).
        await tester.tap(find.byType(PopupMenuButton<int>));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Novel page'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        // Still a single UsersPage (no duplicate route pushed), now on Works/Novel.
        expect(find.byType(UsersPage), findsOneWidget);
        expect(find.text('Overflow Menu Novel'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'Self-profile BookMarkNestedPage handles Illust/Novel + Public/Private switch even when public novel fetch is in-flight',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final publicGate = Completer<void>();
        final adapter = _UnifiedMockApiAdapter(
          novelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7301, title: 'Public Novel Bookmark'),
          ],
          privateNovelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7302, title: 'Private Novel Bookmark'),
          ],
          publicNovelBookmarkGate: publicGate,
        );
        apiClient.httpClient.httpClientAdapter = adapter;

        accountStore.now = _makeTestAccount(userId: '104');
        final detail = _makeUserDetail(
          id: 104,
          totalIllusts: 3,
          totalManga: 0,
          totalNovels: 2,
        );
        final store = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            UsersPage(id: detail.user.id, userStore: store),
            size: viewportSize,
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Collections tab.
        await tester.tap(find.text('Collections'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('bookmark_type_switcher')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('illust_bookmark_restrict')),
          findsOneWidget,
        );
        expect(find.byType(FilterChip), findsOneWidget);

        // Switch Bookmark tab to Novel (public fetch stays held on publicGate).
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('bookmark_type_switcher')),
            matching: find.text('Novel'),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey('novel_bookmark_restrict')),
          findsOneWidget,
        );
        expect(find.byType(FilterChip), findsNothing);

        // Tap Private while public fetch is still in-flight!
        final privateFinder = find.descendant(
          of: find.byKey(const ValueKey('novel_bookmark_restrict')),
          matching: find.text('Private'),
        );
        await tester.ensureVisible(privateFinder);
        await tester.pump();
        await tester.tap(privateFinder);
        await tester.pump();

        // Release public fetch; queued private fetch must execute and win.
        publicGate.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Private Novel Bookmark'), findsOneWidget);
        expect(find.text('Public Novel Bookmark'), findsNothing);
        expect(
          adapter.requestedPaths.any(
            (p) =>
                p.contains('/v1/user/bookmarks/novel') &&
                p.contains('restrict=private'),
          ),
          isTrue,
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'Standalone NovelUserWorkPage & NovelUserBookmarkPage render cards, opaque chip surface, and switch restrict',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final adapter = _UnifiedMockApiAdapter(
          novelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7401, title: 'Standalone Public Novel'),
          ],
          privateNovelsPayload: <Map<String, Object?>>[
            _makeNovelJson(id: 7402, title: 'Standalone Private Novel'),
          ],
        );
        apiClient.httpClient.httpClientAdapter = adapter;
        accountStore.now = _makeTestAccount(userId: '105');

        final workController = EasyRefreshController(
          controlFinishLoad: true,
          controlFinishRefresh: true,
        );
        final bmController = EasyRefreshController(
          controlFinishLoad: true,
          controlFinishRefresh: true,
        );
        addTearDown(workController.dispose);
        addTearDown(bmController.dispose);

        final workStore = NovelLightingStore(
          () => apiClient.getUserNovels(105),
          workController,
        );
        final bmStore = NovelLightingStore(
          () => apiClient.getUserBookmarkNovel(105, 'public'),
          bmController,
        );

        await tester.pumpWidget(
          _wrapTestApp(
            DefaultTabController(
              length: 2,
              child: Scaffold(
                body: NestedScrollView(
                  headerSliverBuilder: (context, _) => [
                    SliverOverlapAbsorber(
                      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                        context,
                      ),
                      sliver: const SliverAppBar(
                        pinned: true,
                        bottom: TabBar(
                          tabs: [Tab(text: 'Works'), Tab(text: 'Bookmarks')],
                        ),
                      ),
                    ),
                  ],
                  body: TabBarView(
                    children: [
                      NovelUserWorkPage(id: 105, store: workStore),
                      NovelUserBookmarkPage(id: 105, store: bmStore),
                    ],
                  ),
                ),
              ),
            ),
            size: viewportSize,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Standalone Public Novel'), findsOneWidget);

        // Switch to Bookmarks tab.
        await tester.tap(find.text('Bookmarks'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(ChoiceChip), findsNWidgets(2));
        expect(find.text('Standalone Public Novel'), findsOneWidget);

        // Verify opaque Material(color: colorScheme.surface) wraps ChoiceChip row.
        final chipMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.byType(ChoiceChip).first,
                matching: find.byType(Material),
              )
              .at(1),
        );
        expect(chipMaterial.color, isNotNull);
        expect(chipMaterial.color!.a, equals(1.0));

        // Switch to Private.
        await tester.tap(find.text('Private'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Standalone Private Novel'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'PainterCard reverse fallback (isNovel true, empty novels, non-empty illusts) and tap navigation work',
      (tester) async {
        const viewportSize = Size(420, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illustOnlyUser = illust_model.User(
          id: 88,
          name: 'Illust Only Artist',
          account: 'illust_only',
          profileImageUrls: illust_model.ProfileImageUrls(medium: ''),
          isFollowed: false,
        );
        final preview = UserPreviews(
          user: illustOnlyUser,
          illusts: <illust_model.Illusts>[
            illust_model.Illusts(
              id: 5001,
              title: 'Sample Artwork',
              type: 'illust',
              imageUrls: illust_model.ImageUrls(
                squareMedium: 'https://example.com/illust_sq.jpg',
                medium: 'https://example.com/illust_m.jpg',
                large: 'https://example.com/illust_l.jpg',
              ),
              caption: '',
              restrict: 0,
              user: illustOnlyUser,
              tags: const <illust_model.Tags>[],
              tools: const <String>[],
              createDate: '2026-02-01T00:00:00+09:00',
              pageCount: 1,
              width: 800,
              height: 800,
              sanityLevel: 2,
              xRestrict: 0,
              metaSinglePage: illust_model.MetaSinglePage(
                originalImageUrl: 'https://example.com/orig.jpg',
              ),
              metaPages: const <illust_model.MetaPages>[],
              totalView: 10,
              totalBookmarks: 5,
              isBookmarked: false,
              visible: true,
              isMuted: false,
              totalComments: 0,
              illustAIType: 1,
            ),
          ],
          novels: <UserPreviewsNovel>[],
          is_muted: false,
        );

        await tester.pumpWidget(
          _wrapTestApp(
            Scaffold(
              body: ListView(
                children: [PainterCard(user: preview, isNovel: true)],
              ),
            ),
            size: viewportSize,
          ),
        );
        await tester.pump();

        // Renders PixivImage for the illust instead of blank boxes.
        expect(find.byType(PixivImage), findsOneWidget);

        // Tap card -> navigates to UsersPage(initialWorkType: null).
        await tester.tap(find.text('Illust Only Artist'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        final pushed = tester.widget<UsersPage>(find.byType(UsersPage));
        expect(pushed.id, equals(88));
        expect(pushed.initialWorkType, isNull);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });
}
