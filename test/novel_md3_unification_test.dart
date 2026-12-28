import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_series_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/new/novel_watch_list.dart';
import 'package:pixez/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_user_bookmark_page.dart';
import 'package:pixez/page/novel/user/novel_user_work_page.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _sampleNovelJson({
  int id = 555,
  String title = 'Starlight Chronicles',
  String authorName = 'Author Name',
  int textLength = 4200,
  int totalBookmarks = 128,
}) {
  return {
    'id': id,
    'title': title,
    'caption': 'Sample novel caption',
    'restrict': 0,
    'x_restrict': 0,
    'is_original': true,
    'image_urls': {
      'square_medium': 'https://example.com/sq.jpg',
      'medium': 'https://example.com/med.jpg',
      'large': 'https://example.com/large.jpg',
    },
    'create_date': '2026-01-01T12:00:00+09:00',
    'tags': [
      {
        'name': 'Fantasy',
        'translated_name': 'Fantasy',
        'added_by_uploaded_user': false,
      },
      {
        'name': 'Original',
        'translated_name': 'Original',
        'added_by_uploaded_user': false,
      },
    ],
    'page_count': 1,
    'text_length': textLength,
    'user': {
      'id': 42,
      'name': authorName,
      'account': 'author',
      'profile_image_urls': {
        'medium': 'https://example.com/avatar.jpg',
      },
      'is_followed': false,
    },
    'series': {'id': 101, 'title': 'Sample Novel Series'},
    'is_bookmarked': false,
    'total_bookmarks': totalBookmarks,
    'total_view': 1000,
    'visible': true,
    'total_comments': 5,
    'is_muted': false,
    'is_mypixiv_only': false,
    'is_x_restricted': false,
    'novel_ai_type': 1,
  };
}

Novel _sampleNovel({
  int id = 555,
  String title = 'Starlight Chronicles',
  String authorName = 'Author Name',
  int textLength = 4200,
  int totalBookmarks = 128,
}) {
  return Novel.fromJson(
    _sampleNovelJson(
      id: id,
      title: title,
      authorName: authorName,
      textLength: textLength,
      totalBookmarks: totalBookmarks,
    ),
  );
}

NovelSeriesDetail _sampleSeriesDetail({
  String authorName = 'Author Name',
  bool watchlistAdded = false,
}) {
  return NovelSeriesDetail(
    101,
    'Sample Novel Series',
    'Series caption',
    true,
    false,
    1,
    1200,
    NovelSeriesUser(
      42,
      authorName,
      'author',
      NovelSeriesProfileImageUrls('https://example.com/avatar.jpg'),
      false,
      false,
    ),
    '1 episode',
    1,
    watchlistAdded,
  );
}

class _ConfigurableNovelHttpAdapter implements HttpClientAdapter {
  Future<ResponseBody> Function(RequestOptions options)? handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (handler != null) {
      return handler!(options);
    }
    return ResponseBody.fromString(
      jsonEncode({'novels': [], 'next_url': null}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

ResponseBody _jsonResponse(Map<String, dynamic> data, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

Widget _buildTestApp({
  required Widget home,
  Size? size,
}) {
  Widget app = MaterialApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    ),
    home: home,
  );
  if (size != null) {
    app = MediaQuery(
      data: MediaQueryData(size: size),
      child: app,
    );
  }
  return ProviderScope(child: app);
}

class _ControlledNovelSeriesNotifier extends NovelSeriesNotifier {
  final NovelSeriesState? initialState;
  int fetchCalls = 0;

  _ControlledNovelSeriesNotifier({this.initialState});

  @override
  NovelSeriesState? build() => initialState;

  @override
  Future<void> fetch(int id) async {
    fetchCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _ConfigurableNovelHttpAdapter httpAdapter;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_novel_md3_test_');
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });

    const sqfliteChannel = MethodChannel('com.tekartik.sqflite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(sqfliteChannel, (call) async {
      if (call.method == 'getDatabasesPath') {
        return tempDir.path;
      }
      return null;
    });

    httpAdapter = _ConfigurableNovelHttpAdapter();
    apiClient.httpClient = Dio()..httpClientAdapter = httpAdapter;
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  setUp(() {
    httpAdapter.handler = null;
    accountStore.now = null;
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Shared MD3 NovelCard', () {
    testWidgets(
      'clips InkWell ripples inside 12dp Card and keeps intrinsic >=48dp bookmark column across compact and expanded widths',
      (tester) async {
        final novel = _sampleNovel(
          title: 'A Very Long Novel Title That Wraps Cleanly Across Lines',
          authorName:
              'AnExtremelyLongAuthorNameThatShouldTruncateWithEllipsisWithoutOverflow',
          textLength: 9876,
          totalBookmarks: 432,
        );
        var tapped = false;
        var authorTapped = false;

        Future<void> pumpAtWidth(double width) async {
          await tester.binding.setSurfaceSize(Size(width, 600));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(
            _buildTestApp(
              home: Scaffold(
                body: ListView(
                  children: [
                    NovelCard(
                      novel: novel,
                      titlePrefix: '#1',
                      showTextLength: true,
                      onTap: () => tapped = true,
                      onAuthorTap: () => authorTapped = true,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
        }

        // Compact phone width (360dp)
        await pumpAtWidth(360);
        expect(tester.takeException(), isNull);

        final cardFinder = find.byType(Card);
        expect(cardFinder, findsOneWidget);
        final card = tester.widget<Card>(cardFinder);
        expect(card.clipBehavior, Clip.antiAlias);
        final shape = card.shape as RoundedRectangleBorder;
        expect(shape.borderRadius, BorderRadius.circular(12.0));

        // InkWell must be inside Card (not wrapping Card)
        expect(
          find.descendant(of: cardFinder, matching: find.byType(InkWell)),
          findsWidgets,
        );
        expect(
          find.ancestor(of: cardFinder, matching: find.byType(InkWell)),
          findsNothing,
        );

        // Title prefix, text length, tags, bookmark count
        expect(
          find.text(
            '#1 A Very Long Novel Title That Wraps Cleanly Across Lines',
          ),
          findsOneWidget,
        );
        expect(find.text('9876'), findsOneWidget);
        expect(find.text('432'), findsOneWidget);
        expect(find.text('Fantasy'), findsOneWidget);

        // Trailing bookmark column keeps >= 48dp width and doesn't stretch on expanded width
        final compactBookmarkWidth =
            tester.getSize(find.byType(NovelBookmarkButton)).width;
        expect(compactBookmarkWidth, greaterThanOrEqualTo(48.0));

        await tester.tap(find.text(novel.user.name));
        await tester.pump();
        expect(authorTapped, isTrue);

        await tester.tap(find.text('Fantasy'));
        await tester.pump();
        expect(tapped, isTrue);

        // Expanded tablet/desktop width (1200dp)
        await pumpAtWidth(1200);
        expect(tester.takeException(), isNull);
        final expandedBookmarkWidth =
            tester.getSize(find.byType(NovelBookmarkButton)).width;
        expect(expandedBookmarkWidth, greaterThanOrEqualTo(48.0));
        expect(expandedBookmarkWidth, lessThan(100.0));
        expect(tester.getSize(cardFinder).width, lessThanOrEqualTo(840.0));
      },
    );
  });

  group('NovelLightingList MD3 state views', () {
    testWidgets(
      'renders AppLoadingView, AppErrorView with retry, AppEmptyView, and NovelCard',
      (tester) async {
        final firstCompleter = Completer<Response>();
        var callCount = 0;

        Future<Response> fakeFutureGet() async {
          callCount++;
          if (callCount == 1) {
            return firstCompleter.future;
          }
          if (callCount == 2) {
            return Response(
              requestOptions: RequestOptions(path: '/v1/novel/test'),
              data: {'novels': [], 'next_url': null},
              statusCode: 200,
            );
          }
          return Response(
            requestOptions: RequestOptions(path: '/v1/novel/test'),
            data: {
              'novels': [_sampleNovelJson(title: 'Loaded Novel')],
              'next_url': null,
            },
            statusCode: 200,
          );
        }

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: NovelLightingList(
                futureGet: fakeFutureGet,
                isNested: true,
              ),
            ),
          ),
        );

        // Initial loading state
        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(find.text(':('), findsNothing);

        // Fail initial request -> AppErrorView
        firstCompleter.completeError(Exception('SocketException: offline'));
        await tester.pumpAndSettle();
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.text(':('), findsNothing);

        // Retry -> empty response -> AppEmptyView
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(find.byType(AppEmptyView), findsOneWidget);

        // Refresh -> populated NovelCard
        await tester.tap(find.text('Refresh'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(NovelCard), findsOneWidget);
        expect(find.text('Loaded Novel'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  group('NovelRecomPage MD3 top app bar and state views', () {
    testWidgets(
      'uses opaque SliverAppBar with titleLarge and renders loading, error, empty, and NovelCard states',
      (tester) async {
        final firstCompleter = Completer<ResponseBody>();
        var callCount = 0;

        httpAdapter.handler = (options) async {
          if (options.path.contains('/v1/novel/recommended')) {
            callCount++;
            if (callCount == 1) {
              return firstCompleter.future;
            }
            if (callCount == 2) {
              return _jsonResponse({'novels': [], 'next_url': null});
            }
            return _jsonResponse({
              'novels': [_sampleNovelJson(title: 'Recommended Novel')],
              'next_url': null,
            });
          }
          return _jsonResponse({});
        };

        await tester.pumpWidget(
          _buildTestApp(home: Scaffold(body: NovelRecomPage())),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // SliverAppBar must NOT use Colors.transparent
        final appBar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
        expect(appBar.backgroundColor, isNot(Colors.transparent));

        // Recommend title uses titleLarge directly
        final titleText = tester.widget<Text>(find.text('Recommended'));
        final theme = Theme.of(tester.element(find.text('Recommended')));
        expect(titleText.style?.fontSize, theme.textTheme.titleLarge?.fontSize);

        // Loading state
        expect(find.byType(AppLoadingView), findsOneWidget);

        // Error state
        firstCompleter.complete(
          _jsonResponse({'error': 'timeout'}, statusCode: 500),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AppErrorView), findsOneWidget);

        // Retry -> empty state
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AppEmptyView), findsOneWidget);

        // Refresh -> populated NovelCard
        await tester.tap(find.text('Refresh'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(NovelCard), findsOneWidget);
        expect(find.text('Recommended Novel'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  group('NovelSeriesPage MD3 state views, empty guard, and AppBar ellipsis', () {
    testWidgets(
      'renders AppLoadingView, AppErrorView with retry, handles empty novels without StateError, and truncates long author name',
      (tester) async {
        // 1. Loading state
        final loadingNotifier = _ControlledNovelSeriesNotifier(
          initialState: const NovelSeriesState.loading(),
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              novelSeriesProvider.overrideWith(() => loadingNotifier),
            ],
            child: MaterialApp(
              locale: const Locale('en', 'US'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                useMaterial3: true,
                colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              ),
              home: const NovelSeriesPage(101),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(AppLoadingView), findsOneWidget);

        // 2. Error state + retry
        final errorNotifier = _ControlledNovelSeriesNotifier(
          initialState: const NovelSeriesState.error('SocketException: failed'),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              novelSeriesProvider.overrideWith(() => errorNotifier),
            ],
            child: MaterialApp(
              locale: const Locale('en', 'US'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                useMaterial3: true,
                colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              ),
              home: const NovelSeriesPage(101),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(AppErrorView), findsOneWidget);
        final callsBeforeRetry = errorNotifier.fetchCalls;
        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(errorNotifier.fetchCalls, greaterThan(callsBeforeRetry));

        // 3. Empty novels + very long author name on narrow screen
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final longAuthor =
            'VeryLongAuthorNameThatWouldDefinitelyOverflowAnUnwrappedAppBarRow';
        final emptyNotifier = _ControlledNovelSeriesNotifier(
          initialState: NovelSeriesState(
            _sampleSeriesDetail(authorName: longAuthor),
            const [],
            const [],
            null,
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              novelSeriesProvider.overrideWith(() => emptyNotifier),
            ],
            child: MaterialApp(
              locale: const Locale('en', 'US'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                useMaterial3: true,
                colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              ),
              home: const NovelSeriesPage(101),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('View the latest'), findsNothing);

        final authorText = tester.widget<Text>(find.text(longAuthor));
        expect(authorText.maxLines, 1);
        expect(authorText.overflow, TextOverflow.ellipsis);
        expect(
          find.ancestor(
            of: find.text(longAuthor),
            matching: find.byType(Expanded),
          ),
          findsOneWidget,
        );

        // 4. Populated series renders #1 prefixed NovelCard and latest button
        final novel = _sampleNovel(title: 'Episode One');
        final populatedNotifier = _ControlledNovelSeriesNotifier(
          initialState: NovelSeriesState(
            _sampleSeriesDetail(),
            [novel],
            [NovelStore(novel.id, novel)],
            null,
          ),
        );
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              novelSeriesProvider.overrideWith(() => populatedNotifier),
            ],
            child: MaterialApp(
              locale: const Locale('en', 'US'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(
                useMaterial3: true,
                colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
              ),
              home: const NovelSeriesPage(101),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(NovelCard), findsOneWidget);
        expect(find.text('#1 Episode One'), findsOneWidget);
        expect(find.text('View the latest'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });

  group('NovelWatchList MD3 state views', () {
    testWidgets(
      'renders AppLoadingView, AppErrorView, clears stale error on retry, and renders AppEmptyView',
      (tester) async {
        final firstCompleter = Completer<ResponseBody>();
        var callCount = 0;

        httpAdapter.handler = (options) async {
          if (options.path.contains('/v1/watchlist/novel')) {
            callCount++;
            if (callCount == 1) {
              return firstCompleter.future;
            }
            return _jsonResponse({'series': [], 'next_url': null});
          }
          return _jsonResponse({});
        };

        await tester.pumpWidget(
          _buildTestApp(home: const Scaffold(body: NovelWatchList())),
        );
        await tester.pump();
        await tester.pump(Duration.zero);

        expect(find.byType(AppLoadingView), findsOneWidget);

        firstCompleter.completeError(
          DioException(
            requestOptions: RequestOptions(path: '/v1/watchlist/novel'),
            error: 'SocketException: connection refused',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppErrorView), findsOneWidget);

        // Retrying clears stale errorMessage and displays AppEmptyView
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(find.byType(AppErrorView), findsNothing);
        expect(find.byType(AppEmptyView), findsOneWidget);
      },
    );
  });

  group('NovelNewPage logged-out prompts', () {
    testWidgets(
      'shows AppEmptyView with Login action on Watchlist and Follow tabs when logged out',
      (tester) async {
        accountStore.now = null;
        await tester.pumpWidget(_buildTestApp(home: NovelNewPage()));
        await tester.pump();

        // Tap Watchlist tab
        await tester.tap(find.text('Watchlist'));
        await tester.pumpAndSettle();
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('Login'), findsOneWidget);

        // Tap Follow tab
        await tester.tap(find.text('Follow'));
        await tester.pumpAndSettle();
        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('Login'), findsOneWidget);
      },
    );
  });

  group('NovelUserWorkPage and NovelUserBookmarkPage', () {
    testWidgets(
      'NovelUserBookmarkPage renders inline SortGroup and MD3 state views for current user',
      (tester) async {
        accountStore.now = AccountPersist(
          userId: '42',
          userImage: 'https://example.com/avatar.jpg',
          accessToken: 'token',
          refreshToken: 'refresh',
          deviceToken: 'device',
          name: 'Me',
          account: 'me',
          mailAddress: 'me@example.com',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
          passWord: '',
        );

        final controller = EasyRefreshController(
          controlFinishLoad: true,
          controlFinishRefresh: true,
        );
        addTearDown(controller.dispose);

        final store = NovelLightingStore(
          () async => Response(
            requestOptions: RequestOptions(path: '/v1/user/bookmarks/novel'),
            data: {'novels': [], 'next_url': null},
            statusCode: 200,
          ),
          controller,
        );

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                    sliver: const SliverAppBar(title: Text('Profile')),
                  ),
                ],
                body: NovelUserBookmarkPage(id: 42, store: store),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SortGroup), findsOneWidget);
        expect(find.text('Public'), findsOneWidget);
        expect(find.text('Private'), findsOneWidget);
        expect(find.byIcon(Icons.list), findsNothing);
        expect(find.byType(AppEmptyView), findsOneWidget);
      },
    );

    testWidgets(
      'NovelUserWorkPage renders AppErrorView on failure and NovelCard on success',
      (tester) async {
        var callCount = 0;
        final controller = EasyRefreshController(
          controlFinishLoad: true,
          controlFinishRefresh: true,
        );
        addTearDown(controller.dispose);

        final store = NovelLightingStore(
          () async {
            callCount++;
            if (callCount == 1) {
              throw Exception('SocketException: offline');
            }
            return Response(
              requestOptions: RequestOptions(path: '/v1/user/novels'),
              data: {
                'novels': [_sampleNovelJson(title: 'User Novel Work')],
                'next_url': null,
              },
              statusCode: 200,
            );
          },
          controller,
        );

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                    sliver: const SliverAppBar(title: Text('Profile')),
                  ),
                ],
                body: NovelUserWorkPage(id: 99, store: store),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorView), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(NovelCard), findsOneWidget);
        expect(find.text('User Novel Work'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  });
}
