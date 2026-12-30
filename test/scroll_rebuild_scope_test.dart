import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/user_profile_header_sliver.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/lighting/fluent_lighting_page.dart'
    as fluent_lighting;
import 'package:pixez/fluent/page/hello/recom/recom_spotlight_page.dart'
    as fluent_recom;
import 'package:pixez/fluent/page/user/users_page.dart' as fluent_users;
import 'package:pixez/lighting/lighting_page.dart' as material_lighting;
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/hello/recom/recom_spotlight_page.dart'
    as material_recom;
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart' as material_users;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final Uint8List _transparentPng = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

Map<String, dynamic> _illustJson(int id) {
  return {
    'id': id,
    'title': 'Artwork $id',
    'type': 'illust',
    'image_urls': {
      'square_medium': 'https://example.com/sq_$id.png',
      'medium': 'https://example.com/m_$id.png',
      'large': 'https://example.com/l_$id.png',
    },
    'caption': '',
    'restrict': 0,
    'user': {
      'id': 42,
      'name': 'Artist 42',
      'account': 'artist_42',
      'profile_image_urls': {'medium': 'https://example.com/p.png'},
      'is_followed': false,
    },
    'tags': [
      {'name': 'landscape', 'translated_name': 'Landscape'},
    ],
    'tools': [],
    'create_date': '2026-01-01T00:00:00+09:00',
    'page_count': 1,
    'width': 800,
    'height': 1200,
    'sanity_level': 2,
    'x_restrict': 0,
    'meta_single_page': {'original_image_url': 'https://example.com/o_$id.png'},
    'meta_pages': [],
    'total_view': 100,
    'total_bookmarks': 50,
    'total_comments': 0,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'illust_ai_type': 1,
  };
}

List<Map<String, dynamic>> _illustList(int count, {int startId = 1000}) {
  return List.generate(count, (i) => _illustJson(startId + i));
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _ScrollTestHttpAdapter implements HttpClientAdapter {
  final List<String> requestedPaths = [];
  int nextPageRequests = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    requestedPaths.add(path);

    if (path.endsWith('.jpg') || path.endsWith('.png')) {
      return ResponseBody.fromBytes(
        _transparentPng,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      );
    }

    if (path.contains('offset=20')) {
      nextPageRequests++;
      return _jsonResponse({
        'illusts': _illustList(10, startId: 2000),
        'next_url': null,
      });
    }

    if (path.contains('spotlight')) {
      return _jsonResponse({
        'spotlight_articles': [
          {
            'id': 1,
            'title': 'Spotlight One',
            'pure_title': 'Spotlight',
            'thumbnail': 'https://example.com/spot.png',
            'article_url': 'https://www.pixivision.net/en/a/1',
            'publish_date': '2026-01-01',
            'category': 'illustration',
            'subcategory_label': 'Illust',
          },
        ],
      });
    }

    if (path.contains('user/recommended')) {
      return _jsonResponse({'user_previews': []});
    }

    if (path.contains('illust/recommended') ||
        path.contains('user/illusts') ||
        path.contains('user/bookmarks/illust')) {
      return _jsonResponse({
        'illusts': _illustList(24, startId: 1000),
        'next_url': 'https://app-api.pixiv.net/v1/illust/recommended?offset=20',
      });
    }

    return _jsonResponse({
      'illusts': _illustList(24, startId: 1000),
      'user_previews': [],
      'spotlight_articles': [],
      'next_url': null,
    });
  }
}

class _FakeUserStore extends UserStore {
  _FakeUserStore(int id, UserDetail detail) : super(id, detail, detail.user);

  @override
  Future<void> firstFetch() async {}
}

UserDetail _sampleUserDetail({int id = 42, String name = 'Scroll Artist'}) {
  final user = User(
    id: id,
    name: name,
    account: 'scroll_artist_$id',
    profileImageUrls: ProfileImageUrls(
      medium: 'https://example.com/avatar.png',
    ),
    comment: 'Profile bio for scroll rebuild test.',
    isFollowed: false,
  );
  return UserDetail(
    user: user,
    profile: Profile(
      webpage: 'https://example.com',
      gender: 'Secret',
      birth: '',
      birth_day: '',
      birth_year: 0,
      region: 'Tokyo',
      address_id: 1,
      country_code: 'JP',
      job: 'Illustrator',
      job_id: 1,
      total_follow_users: 10,
      total_mypixiv_users: 5,
      total_illusts: 24,
      total_manga: 0,
      total_novels: 0,
      total_illust_bookmarks_public: 12,
      total_illust_series: 0,
      total_novel_series: 0,
      background_image_url: 'https://example.com/banner.png',
      twitter_account: '',
      twitter_url: '',
      pawoo_url: '',
      is_premium: false,
      is_using_custom_profile_image: true,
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
      workspace_image_url: null,
    ),
  );
}

AccountPersist _sampleAccount({String userId = '10001'}) {
  return AccountPersist(
    id: 1,
    userId: userId,
    userImage: 'https://example.com/me.png',
    passWord: '',
    accessToken: 'test-access-token',
    deviceToken: 'test-device-token',
    refreshToken: 'test-refresh-token',
    name: 'Tester',
    account: 'tester',
    mailAddress: 'tester@example.com',
    isPremium: 0,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

class _RebuildTracker {
  final RebuildDirtyWidgetCallback? _previousCallback;
  final Map<Type, int> counts = {};

  _RebuildTracker() : _previousCallback = debugOnRebuildDirtyWidget {
    debugOnRebuildDirtyWidget = (Element element, bool builtOnce) {
      final type = element.widget.runtimeType;
      counts[type] = (counts[type] ?? 0) + 1;
      _previousCallback?.call(element, builtOnce);
    };
  }

  int countOf(Type type) => counts[type] ?? 0;

  void reset() => counts.clear();

  void dispose() {
    debugOnRebuildDirtyWidget = _previousCallback;
  }
}

Widget _wrapMaterialApp(Widget home) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: home,
    ),
  );
}

Widget _wrapFluentApp(Widget home) {
  return ProviderScope(
    child: fluent.FluentApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: home,
    ),
  );
}

Future<void> _pumpBounded(WidgetTester tester, {int ticks = 8}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _unmountAndDrainTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 15));
}

void main() {
  late _ScrollTestHttpAdapter adapter;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (MethodCall call) async {
      return Directory.systemTemp.path;
    });

    const secureStorageChannel =
        MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (MethodCall call) async {
      return null;
    });

    adapter = _ScrollTestHttpAdapter();
    PixivCacheManager.initialize(Dio()..httpClientAdapter = adapter);
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = adapter;
  });

  setUp(() {
    adapter.requestedPaths.clear();
    adapter.nextPageRequests = 0;
    accountStore.now = _sampleAccount();
    muteStore.banUserIds.clear();
    muteStore.banillusts.clear();
    muteStore.banTags.clear();
    userSetting.crossCount = 2;
    userSetting.hCrossCount = 2;
    userSetting.crossAdapt = false;
    userSetting.hCrossAdapt = false;
  });

  group('Zero scroll-triggered full-page rebuilds', () {
    testWidgets(
      'Material LightingList (without header) triggers 0 page rebuilds on scroll-edge transitions and preserves EasyRefresh + AppBar',
      (WidgetTester tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        final source = ApiForceSource(
          futureGet: (_) async => Response(
            requestOptions: RequestOptions(path: '/v1/illust/recommended'),
            statusCode: 200,
            data: {
              'illusts': _illustList(24, startId: 1000),
              'next_url': null,
            },
          ),
        );

        await tester.pumpWidget(
          _wrapMaterialApp(
            Scaffold(
              appBar: AppBar(title: const Text('Feed')),
              body: material_lighting.LightingList(
                source: source,
                scrollController: scrollController,
              ),
            ),
          ),
        );
        await _pumpBounded(tester);

        expect(find.byType(EasyRefresh), findsOneWidget);
        expect(scrollController.hasClients, isTrue);
        expect(scrollController.position.maxScrollExtent, greaterThan(200));

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        // Transition off top edge -> mid -> bottom edge -> back to top edge.
        scrollController.jumpTo(200);
        await tester.pump();
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pump();
        scrollController.jumpTo(150);
        await tester.pump();
        scrollController.jumpTo(0);
        await tester.pump();

        expect(
          tracker.countOf(material_lighting.LightingList),
          0,
          reason:
              'Material LightingList must not rebuild on scroll-edge transitions',
        );

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Material LightingList (with header) triggers 0 page rebuilds on scroll-edge transitions',
      (WidgetTester tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        final source = ApiForceSource(
          futureGet: (_) async => Response(
            requestOptions: RequestOptions(path: '/v1/illust/recommended'),
            statusCode: 200,
            data: {
              'illusts': _illustList(24, startId: 1100),
              'next_url': null,
            },
          ),
        );

        await tester.pumpWidget(
          _wrapMaterialApp(
            Scaffold(
              body: material_lighting.LightingList(
                source: source,
                header: const SizedBox(height: 80, child: Text('Feed Header')),
                scrollController: scrollController,
              ),
            ),
          ),
        );
        await _pumpBounded(tester);

        expect(find.text('Feed Header'), findsOneWidget);
        expect(scrollController.hasClients, isTrue);
        expect(scrollController.position.maxScrollExtent, greaterThan(200));

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        scrollController.jumpTo(250);
        await tester.pump();
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pump();
        scrollController.jumpTo(0);
        await tester.pump();

        expect(
          tracker.countOf(material_lighting.LightingList),
          0,
          reason:
              'Material LightingList with header must not rebuild on scroll-edge transitions',
        );

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Fluent LightingList triggers 0 page rebuilds on scroll-edge transitions and preserves load-more hook',
      (WidgetTester tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        final source = ApiForceSource(
          futureGet: (_) async => Response(
            requestOptions: RequestOptions(path: '/v1/illust/recommended'),
            statusCode: 200,
            data: {
              'illusts': _illustList(24, startId: 1200),
              'next_url':
                  'https://app-api.pixiv.net/v1/illust/recommended?offset=20',
            },
          ),
        );

        await tester.pumpWidget(
          _wrapFluentApp(
            fluent.ScaffoldPage(
              content: fluent_lighting.LightingList(
                source: source,
                scrollController: scrollController,
              ),
            ),
          ),
        );
        await _pumpBounded(tester);

        expect(scrollController.hasClients, isTrue);
        expect(scrollController.position.maxScrollExtent, greaterThan(400));

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        // Scroll off top edge and back without entering the 300px load-more zone.
        scrollController.jumpTo(120);
        await tester.pump();
        scrollController.jumpTo(0);
        await tester.pump();

        expect(
          tracker.countOf(fluent_lighting.LightingList),
          0,
          reason:
              'Fluent LightingList must not rebuild on scroll-edge transitions',
        );

        // Scroll into load-more zone and verify initializeScrollController triggers fetchNext.
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await _pumpBounded(tester, ticks: 4);
        expect(
          adapter.nextPageRequests,
          greaterThanOrEqualTo(1),
          reason:
              'Fluent LightingList must keep initializeScrollController load-more detection intact',
        );

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Fluent LightingList (with header) triggers 0 page rebuilds on scroll-edge transitions',
      (WidgetTester tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        final source = ApiForceSource(
          futureGet: (_) async => Response(
            requestOptions: RequestOptions(path: '/v1/illust/recommended'),
            statusCode: 200,
            data: {
              'illusts': _illustList(24, startId: 1250),
              'next_url': null,
            },
          ),
        );

        await tester.pumpWidget(
          _wrapFluentApp(
            fluent.ScaffoldPage(
              content: fluent_lighting.LightingList(
                source: source,
                header: const SizedBox(height: 80, child: Text('Fluent Header')),
                scrollController: scrollController,
              ),
            ),
          ),
        );
        await _pumpBounded(tester);

        expect(find.text('Fluent Header'), findsOneWidget);
        expect(scrollController.hasClients, isTrue);
        expect(scrollController.position.maxScrollExtent, greaterThan(200));

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        scrollController.jumpTo(200);
        await tester.pump();
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pump();
        scrollController.jumpTo(0);
        await tester.pump();

        expect(
          tracker.countOf(fluent_lighting.LightingList),
          0,
          reason:
              'Fluent LightingList with header must not rebuild on scroll-edge transitions',
        );

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Material RecomSpolightPage triggers 0 page rebuilds on scroll-edge transitions and preserves topStore jump-to-top',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapMaterialApp(
            Scaffold(body: material_recom.RecomSpolightPage()),
          ),
        );
        await _pumpBounded(tester, ticks: 12);

        final scrollView = tester.widget<CustomScrollView>(
          find.byType(CustomScrollView),
        );
        final controller = scrollView.controller!;
        expect(controller.hasClients, isTrue);
        expect(controller.position.maxScrollExtent, greaterThan(200));

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        controller.jumpTo(250);
        await tester.pump();
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        controller.jumpTo(180);
        await tester.pump();

        expect(
          tracker.countOf(material_recom.RecomSpolightPage),
          0,
          reason:
              'Material RecomSpolightPage must not rebuild on scroll-edge transitions',
        );

        // Verify topStore.topStream jump-to-top still works.
        topStore.setTop('100');
        await tester.pump();
        expect(controller.offset, 0.0);
        expect(tracker.countOf(material_recom.RecomSpolightPage), 0);

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Fluent RecomSpolightPage triggers 0 page rebuilds on scroll-edge transitions and preserves topStore jump-to-top',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapFluentApp(
            fluent.ScaffoldPage(content: fluent_recom.RecomSpolightPage()),
          ),
        );
        await _pumpBounded(tester, ticks: 12);

        final scrollView = tester.widget<CustomScrollView>(
          find.byType(CustomScrollView),
        );
        final controller = scrollView.controller!;
        expect(controller.hasClients, isTrue);
        expect(controller.position.maxScrollExtent, greaterThan(400));

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        // Scroll off top edge and back without triggering load-more.
        controller.jumpTo(120);
        await tester.pump();
        controller.jumpTo(0);
        await tester.pump();
        controller.jumpTo(150);
        await tester.pump();

        expect(
          tracker.countOf(fluent_recom.RecomSpolightPage),
          0,
          reason:
              'Fluent RecomSpolightPage must not rebuild on scroll-edge transitions',
        );

        // Verify topStore.topStream jump-to-top still works.
        topStore.setTop('100');
        await tester.pump();
        expect(controller.offset, 0.0);
        expect(tracker.countOf(fluent_recom.RecomSpolightPage), 0);

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Material UsersPage triggers 0 page rebuilds across offset-100 transitions while preserving header collapse',
      (WidgetTester tester) async {
        final store = _FakeUserStore(42, _sampleUserDetail(id: 42));

        await tester.pumpWidget(
          _wrapMaterialApp(
            material_users.UsersPage(id: 42, userStore: store),
          ),
        );
        await _pumpBounded(tester, ticks: 10);

        expect(find.byType(NestedScrollView), findsOneWidget);
        expect(find.byType(UserProfileHeaderSliver), findsOneWidget);

        final nested = tester.widget<NestedScrollView>(
          find.byType(NestedScrollView),
        );
        final controller = nested.controller!;
        expect(controller.hasClients, isTrue);

        final tracker = _RebuildTracker();
        addTearDown(tracker.dispose);
        tracker.reset();

        // Cross the 100px threshold upward and downward repeatedly.
        controller.jumpTo(160);
        await tester.pump();
        controller.jumpTo(40);
        await tester.pump();
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        controller.jumpTo(0);
        await tester.pump();

        expect(
          tracker.countOf(material_users.UsersPage),
          0,
          reason:
              'Material UsersPage must not rebuild when crossing scroll offset 100',
        );
        expect(
          tracker.countOf(NestedScrollView),
          0,
          reason:
              'NestedScrollView must not be rebuilt by UsersPage on scroll offset changes',
        );
        expect(
          tracker.countOf(TabBarView),
          0,
          reason:
              'TabBarView must not be rebuilt by UsersPage on scroll offset changes',
        );

        // Verify UserProfileHeaderSliver still collapses via the bound _scrollController.
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        final collapsedTitleFinder = find.byKey(
          const Key('profile_header_collapsed_title'),
        );
        final collapsedOpacity = tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: collapsedTitleFinder,
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity;
        expect(collapsedOpacity, greaterThan(0.9));

        await _unmountAndDrainTimers(tester);
      },
    );

    testWidgets(
      'Fluent UsersPage renders and disposes cleanly without dead scroll controller',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final store = _FakeUserStore(42, _sampleUserDetail(id: 42));

        await tester.pumpWidget(
          _wrapFluentApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(1280, 900),
                textScaler: TextScaler.linear(0.9),
              ),
              child: fluent_users.UsersPage(id: 42, userStore: store),
            ),
          ),
        );
        await _pumpBounded(tester, ticks: 10);

        expect(find.byType(fluent.NavigationView), findsOneWidget);

        await _unmountAndDrainTimers(tester);
      },
    );
  });

  group('Static dead-state regression guards', () {
    test('zero backToTopVisible references remain anywhere in lib/', () {
      final libDir = Directory('lib');
      final offendingFiles = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final content = entity.readAsStringSync();
          if (content.contains('backToTopVisible')) {
            offendingFiles.add(entity.path);
          }
        }
      }
      expect(
        offendingFiles,
        isEmpty,
        reason: 'Found dead backToTopVisible references in: $offendingFiles',
      );
    });

    test(
      'feed pages no longer wrap scroll views in dead NotificationListener<ScrollNotification> and Fluent UsersPage has no _scrollController',
      () {
        const feedFiles = [
          'lib/lighting/lighting_page.dart',
          'lib/fluent/lighting/fluent_lighting_page.dart',
          'lib/page/hello/recom/recom_spotlight_page.dart',
          'lib/fluent/page/hello/recom/recom_spotlight_page.dart',
        ];
        for (final path in feedFiles) {
          final content = File(path).readAsStringSync();
          expect(
            content.contains('NotificationListener<ScrollNotification>'),
            isFalse,
            reason: '$path should not wrap scroll views in NotificationListener',
          );
        }

        final fluentUsers =
            File('lib/fluent/page/user/users_page.dart').readAsStringSync();
        expect(
          fluentUsers.contains('_scrollController'),
          isFalse,
          reason:
              'Fluent UsersPage should not allocate an unattached _scrollController',
        );
      },
    );
  });
}
