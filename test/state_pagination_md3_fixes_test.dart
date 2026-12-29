import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_badge.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_watch_list_model.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/models/watchlist_manga_model.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/new/novel_watch_list.dart';
import 'package:pixez/page/series/illust_series_notifier.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/page/watchlist/watchlist.dart';
import 'package:pixez/page/watchlist/watchlist_notifier.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

final _pngBytes = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _FakePathProviderPlatform extends PathProviderPlatform {
  final String path;
  _FakePathProviderPlatform(this.path);

  @override
  Future<String?> getTemporaryPath() async => path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  Future<ResponseBody> Function(RequestOptions options)? handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.endsWith('.jpg') || options.path.endsWith('.png')) {
      return ResponseBody.fromBytes(
        _pngBytes,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      );
    }
    if (handler != null) {
      return handler!(options);
    }
    return _jsonResponse({});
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

class _TestTaskPersistProvider extends TaskPersistProvider {
  final String dbPath;
  final List<({int page, int status, bool asc})> queryLog = [];

  _TestTaskPersistProvider(this.dbPath);

  @override
  Future open({String? path}) => super.open(path: path ?? dbPath);

  @override
  Future<List<TaskPersist>> getDownloadTask(
    int page,
    int status,
    bool asc,
  ) async {
    queryLog.add((page: page, status: status, asc: asc));
    return super.getDownloadTask(page, status, asc);
  }

  Future<void> close() async {
    await db.close();
  }
}

class _RecordingEasyRefreshController extends EasyRefreshController {
  final List<IndicatorResult> loadResults = [];
  final List<IndicatorResult> refreshResults = [];
  int resetFooterCalls = 0;

  _RecordingEasyRefreshController()
      : super(controlFinishLoad: true, controlFinishRefresh: true);

  @override
  void finishLoad([
    IndicatorResult result = IndicatorResult.success,
    bool force = false,
  ]) {
    loadResults.add(result);
    super.finishLoad(result, force);
  }

  @override
  void finishRefresh([
    IndicatorResult result = IndicatorResult.success,
    bool force = false,
  ]) {
    refreshResults.add(result);
    super.finishRefresh(result, force);
  }

  @override
  void resetFooter() {
    resetFooterCalls++;
    super.resetFooter();
  }
}

Map<String, dynamic> _sampleIllustJson(int id, {int pageCount = 1}) {
  return {
    'id': id,
    'title': 'Illust #$id',
    'type': 'illust',
    'image_urls': {
      'square_medium': 'https://example.com/${id}_sq.jpg',
      'medium': 'https://example.com/${id}_m.jpg',
      'large': 'https://example.com/${id}_l.jpg',
    },
    'caption': '',
    'restrict': 0,
    'user': {
      'id': 100 + id,
      'name': 'Artist $id',
      'account': 'artist_$id',
      'profile_image_urls': {'medium': 'https://example.com/u_$id.jpg'},
      'is_followed': false,
    },
    'tags': [],
    'tools': [],
    'create_date': '2026-01-01T00:00:00+09:00',
    'page_count': pageCount,
    'width': 800,
    'height': 800,
    'sanity_level': 2,
    'x_restrict': 0,
    'series': null,
    'meta_single_page': {
      'original_image_url': 'https://example.com/${id}_orig.jpg',
    },
    'meta_pages': [
      if (pageCount > 1)
        for (var i = 0; i < pageCount; i++)
          {
            'image_urls': {
              'square_medium': 'https://example.com/${id}_p${i}_sq.jpg',
              'medium': 'https://example.com/${id}_p${i}_m.jpg',
              'large': 'https://example.com/${id}_p${i}_l.jpg',
              'original': 'https://example.com/${id}_p${i}_orig.jpg',
            },
          },
    ],
    'total_view': 100,
    'total_bookmarks': 20,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'illust_ai_type': 1,
    'total_comments': 0,
  };
}

Map<String, dynamic> _sampleSeriesResponse({
  int id = 42,
  String title = 'My Manga Series',
  String caption = 'Real series caption text',
  String? coverUrl,
  bool watchlistAdded = false,
  List<Map<String, dynamic>> illusts = const [],
  String? nextUrl,
}) {
  return {
    'illust_series_detail': {
      'id': id,
      'title': title,
      'caption': caption,
      'cover_image_urls': {'medium': coverUrl},
      'series_work_count': illusts.length,
      'create_date': '2026-01-01T00:00:00+09:00',
      'width': 800,
      'height': 600,
      'user': {
        'id': 501,
        'name': 'Series Author',
        'account': 'series_author',
        'profile_image_urls': {'medium': 'https://example.com/author.jpg'},
        'is_followed': false,
      },
      'watchlist_added': watchlistAdded,
    },
    'illust_series_first_illust': illusts.isNotEmpty ? illusts.first : null,
    'illusts': illusts,
    'next_url': nextUrl,
  };
}

Map<String, dynamic> _sampleMangaWatchlistSeries(int id, {int count = 7}) {
  return {
    'id': id,
    'user': {
      'id': 200 + id,
      'name': 'Manga Author $id',
      'account': 'manga_author_$id',
      'profile_image_urls': {'medium': 'https://example.com/mu_$id.jpg'},
    },
    'title': 'Manga Series $id',
    'url': 'https://example.com/manga_$id.jpg',
    'mask_text': null,
    'published_content_count': count,
    'last_published_content_datetime': '2026-01-01T12:00:00+09:00',
    'latest_content_id': 9000 + id,
  };
}

Widget _buildApp(Widget home, {ThemeData? theme}) {
  return ProviderScope(
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme ??
          ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
          ),
      home: home,
    ),
  );
}

Future<void> _settleDb(WidgetTester tester, {int ticks = 6}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 35)),
    );
    await tester.pump();
  }
}

Future<void> _cleanupCacheTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 11));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late _FakeHttpClientAdapter httpAdapter;
  late PathProviderPlatform originalPathProvider;
  var dbCounter = 0;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_state_md3_test_');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    await databaseFactory.setDatabasesPath(tempDir.path);

    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });

    httpAdapter = _FakeHttpClientAdapter();
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = httpAdapter;
    PixivCacheManager.initialize(Dio()..httpClientAdapter = httpAdapter);
  });

  tearDownAll(() async {
    PathProviderPlatform.instance = originalPathProvider;
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  String nextDbPath() {
    dbCounter++;
    return p.join(tempDir.path, 'job_state_$dbCounter.db');
  }

  group('JobPage sorting, pagination reset, filtering, compact AppBar, sheet, and SnackBar', () {
    setUp(() {
      fetcher.queue.clear();
      fetcher.urlPool.clear();
      fetcher.jobMaps.clear();
    });

    testWidgets(
      'displays rows in exact SQL order without double reversal and resets page to 0 on sort toggle after pagination',
      (tester) async {
        final provider = _TestTaskPersistProvider(nextDbPath());
        await tester.runAsync(() async {
          await provider.open();
          for (var i = 1; i <= 20; i++) {
            await provider.insert(
              TaskPersist(
                userName: 'Artist $i',
                title: 'Job $i',
                url: 'https://example.com/job_$i.jpg',
                userId: 100 + i,
                illustId: i,
                fileName: 'job_$i.jpg',
                status: 2,
              ),
            );
          }
        });
        addTearDown(() => tester.runAsync(() => provider.close()));

        await tester.pumpWidget(
          _buildApp(JobPage(taskPersistProvider: provider)),
        );
        await _settleDb(tester);

        // Default asc == false -> SQL DESC: Job 20 appears above Job 19.
        expect(find.text('Job 20'), findsOneWidget);
        expect(find.text('Job 19'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Job 20')).dy,
          lessThan(tester.getTopLeft(find.text('Job 19')).dy),
        );

        // Scroll to bottom to trigger page 1 load.
        final listView = find.byType(ListView);
        await tester.drag(listView, const Offset(0, -3000));
        await _settleDb(tester);
        expect(
          provider.queryLog.any((q) => q.page == 1 && q.asc == false),
          isTrue,
        );

        // Toggle sort to ascending: must reset to page 0 and show Job 1 above Job 2 (no double reversal).
        await tester.tap(find.byTooltip('Sort order'));
        await _settleDb(tester);

        expect(provider.queryLog.last.page, equals(0));
        expect(provider.queryLog.last.asc, isTrue);
        expect(find.text('Job 1'), findsOneWidget);
        expect(find.text('Job 2'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Job 1')).dy,
          lessThan(tester.getTopLeft(find.text('Job 2')).dy),
        );
      },
    );

    testWidgets(
      'filters status-mismatched rows before ListView and renders AppEmptyView instead of "[ ]"',
      (tester) async {
        final provider = _TestTaskPersistProvider(nextDbPath());
        await tester.runAsync(() async {
          await provider.open();
          await provider.insert(
            TaskPersist(
              userName: 'Artist 1',
              title: 'Completed Job',
              url: 'https://example.com/done.jpg',
              userId: 1,
              illustId: 1,
              fileName: 'done.jpg',
              status: 2,
            ),
          );
        });
        addTearDown(() => tester.runAsync(() => provider.close()));

        await tester.pumpWidget(
          _buildApp(JobPage(taskPersistProvider: provider)),
        );
        await _settleDb(tester);

        expect(find.text('Completed Job'), findsOneWidget);
        expect(find.text('[ ]'), findsNothing);

        // Switch to Failed tab (zero matching items) -> AppEmptyView, no "[ ]" and no Visibility(visible: false).
        await tester.tap(find.text('Failed'));
        await _settleDb(tester);

        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('[ ]'), findsNothing);
        expect(find.byType(Visibility), findsNothing);
      },
    );

    testWidgets(
      'compact AppBar has <= 3 trailing actions with tooltips, drag-handled sheet with header, and SnackBar feedback',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final provider = _TestTaskPersistProvider(nextDbPath());
        await tester.runAsync(() async {
          await provider.open();
          await provider.insert(
            TaskPersist(
              userName: 'Artist 1',
              title: 'Failed Job 1',
              url: 'https://example.com/fail1.jpg',
              userId: 1,
              illustId: 1,
              fileName: 'fail1.jpg',
              status: 3,
            ),
          );
          await provider.insert(
            TaskPersist(
              userName: 'Artist 2',
              title: 'Done Job 2',
              url: 'https://example.com/done2.jpg',
              userId: 2,
              illustId: 2,
              fileName: 'done2.jpg',
              status: 2,
            ),
          );
        });
        addTearDown(() => tester.runAsync(() => provider.close()));

        await tester.pumpWidget(
          _buildApp(JobPage(taskPersistProvider: provider)),
        );
        await _settleDb(tester);

        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.actions!.length, lessThanOrEqualTo(3));

        // Every IconButton in AppBar has a non-empty tooltip.
        final appBarIconButtons = tester.widgetList<IconButton>(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(IconButton),
          ),
        );
        expect(appBarIconButtons.length, equals(3));
        for (final btn in appBarIconButtons) {
          expect(btn.tooltip, isNotNull);
          expect(btn.tooltip!.isNotEmpty, isTrue);
        }

        // Open overflow sheet: shows drag handle, header, and compact actions (Manual refresh + Show).
        await tester.tap(find.byTooltip('More'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(sheet.showDragHandle, isTrue);
        expect(find.text('Manual refresh'), findsOneWidget);
        expect(find.text('Show'), findsOneWidget);
        expect(find.text('Retry failed tasks'), findsOneWidget);
        expect(find.text('Clear completed tasks'), findsOneWidget);

        // Batch clear completed tasks -> confirm -> SnackBar feedback.
        await tester.tap(find.text('Clear completed tasks'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text('Clear'));
        await _settleDb(tester);
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.textContaining('Clear completed tasks'), findsOneWidget);

        // Single-item retry -> SnackBar feedback.
        await tester.tap(find.byTooltip('Retry').first);
        await _settleDb(tester);
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.textContaining('Failed Job 1'), findsOneWidget);
      },
    );
  });

  group('IllustSeriesStore pagination and watchlist error handling', () {
    test(
      'loadMore checks newly fetched model.nextUrl and emits noMore on final page',
      () async {
        httpAdapter.handler = (options) async {
          if (options.uri.toString().contains('offset=1')) {
            return _jsonResponse(
              _sampleSeriesResponse(
                illusts: [_sampleIllustJson(2)],
                nextUrl: null,
              ),
            );
          }
          if (options.path.contains('/v1/illust/series')) {
            return _jsonResponse(
              _sampleSeriesResponse(
                illusts: [_sampleIllustJson(1)],
                nextUrl: 'https://app-api.pixiv.net/v1/illust/series?offset=1',
              ),
            );
          }
          return _jsonResponse({});
        };

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final sub = container.listen(
          illustSeriesStoreProvider(42),
          (_, __) {},
        );
        addTearDown(sub.close);

        final notifier = container.read(illustSeriesStoreProvider(42).notifier);
        final recordingController = _RecordingEasyRefreshController();
        notifier.controller = recordingController;

        await notifier.fetch();
        expect(container.read(illustSeriesStoreProvider(42)).illusts.length, 1);
        expect(recordingController.resetFooterCalls, 1);

        await notifier.loadMore();
        expect(container.read(illustSeriesStoreProvider(42)).illusts.length, 2);
        expect(recordingController.loadResults.last, IndicatorResult.noMore);
      },
    );

    test(
      'addWatchlist and removeWatchlist expose watchlistLoading and watchlistError instead of swallowing errors',
      () async {
        httpAdapter.handler = (options) async {
          if (options.path.contains('/v1/watchlist/manga/add')) {
            return _jsonResponse({'error': 'server error'}, statusCode: 500);
          }
          if (options.path.contains('/v1/watchlist/manga/delete')) {
            return _jsonResponse({'error': 'server error'}, statusCode: 500);
          }
          return _jsonResponse({});
        };

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final sub = container.listen(
          illustSeriesStoreProvider(99),
          (_, __) {},
        );
        addTearDown(sub.close);

        final notifier = container.read(illustSeriesStoreProvider(99).notifier);
        final addOk = await notifier.addWatchlist();
        expect(addOk, isFalse);
        final stateAfterAdd = container.read(illustSeriesStoreProvider(99));
        expect(stateAfterAdd.watchlistLoading, isFalse);
        expect(stateAfterAdd.watchlistAdded, isFalse);
        expect(stateAfterAdd.watchlistError, isNotNull);

        final removeOk = await notifier.removeWatchlist();
        expect(removeOk, isFalse);
        final stateAfterRemove = container.read(illustSeriesStoreProvider(99));
        expect(stateAfterRemove.watchlistLoading, isFalse);
        expect(stateAfterRemove.watchlistError, isNotNull);
      },
    );
  });

  group('IllustSeriesPage UI, states, adaptive grid, badges, and watchlist feedback', () {
    testWidgets(
      'renders AppLoadingView, AppErrorView, AppEmptyView, real caption, AppBar title & share tooltip, collapsed null cover, Md3Badge, adaptive columns, and watchlist error SnackBar',
      (tester) async {
        final firstCompleter = Completer<ResponseBody>();
        var fetchCall = 0;

        httpAdapter.handler = (options) async {
          if (options.path.contains('/v1/illust/series')) {
            fetchCall++;
            if (fetchCall == 1) {
              return firstCompleter.future;
            }
            if (fetchCall == 2) {
              return _jsonResponse(
                _sampleSeriesResponse(
                  title: 'Test Series Title',
                  caption: 'Genuine series caption',
                  coverUrl: null,
                  illusts: const [],
                ),
              );
            }
            return _jsonResponse(
              _sampleSeriesResponse(
                title: 'Test Series Title',
                caption: 'Genuine series caption',
                coverUrl: null,
                illusts: [
                  _sampleIllustJson(10, pageCount: 3),
                  _sampleIllustJson(11, pageCount: 1),
                ],
              ),
            );
          }
          if (options.path.contains('/v1/watchlist/manga/add')) {
            return _jsonResponse({'error': 'failed'}, statusCode: 500);
          }
          return _jsonResponse({});
        };

        tester.view.physicalSize = const Size(900, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_buildApp(const IllustSeriesPage(id: 77)));
        await tester.pump();
        await tester.pump(Duration.zero);

        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(find.byTooltip('Share'), findsOneWidget);

        // Fail initial load -> AppErrorView (no ':(').
        firstCompleter.completeError(
          DioException(
            requestOptions: RequestOptions(path: '/v1/illust/series'),
            error: 'SocketException: connection refused',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.text(':('), findsNothing);

        // Retry -> empty illusts -> AppEmptyView + real caption (no debug gibberish) + AppBar title.
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AppEmptyView), findsOneWidget);
        expect(find.text('Genuine series caption'), findsOneWidget);
        expect(
          find.text('wfaefafawefawfewaefaweewafawefaweffwafewfwafwafwafwfe'),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Test Series Title'),
          ),
          findsOneWidget,
        );

        // Tap Refresh on AppEmptyView -> loads 2 illusts, adaptive grid (>2 cols at 900dp), Md3Badge for page count.
        await tester.tap(find.text('Refresh'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(Md3Badge), findsOneWidget);
        expect(find.text('3'), findsOneWidget);

        final waterfall = tester.widget<SliverWaterfallFlow>(
          find.byType(SliverWaterfallFlow),
        );
        final delegate = waterfall.gridDelegate
            as SliverWaterfallFlowDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisCount, greaterThan(2));

        // Tap Add to watchlist -> API fails -> SnackBar feedback is shown.
        await tester.tap(find.text('Add to watchlist'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(SnackBar), findsOneWidget);

        await _cleanupCacheTimers(tester);
      },
    );
  });

  group('WatchlistStore pagination and WatchlistPage / NovelWatchList MD3 UI', () {
    test(
      'WatchlistStore.fetch stores model, clears errorMessage, resets footer, and loadMore fetches page 2',
      () async {
        var call = 0;
        httpAdapter.handler = (options) async {
          if (options.uri.toString().contains('offset=1')) {
            return _jsonResponse({
              'series': [_sampleMangaWatchlistSeries(2, count: 9)],
              'next_url': null,
            });
          }
          if (options.path.contains('/v1/watchlist/manga')) {
            call++;
            if (call == 1) {
              return _jsonResponse({'error': 'boom'}, statusCode: 500);
            }
            return _jsonResponse({
              'series': [_sampleMangaWatchlistSeries(1, count: 5)],
              'next_url': 'https://app-api.pixiv.net/v1/watchlist/manga?offset=1',
            });
          }
          return _jsonResponse({});
        };

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final sub = container.listen(watchlistStoreProvider, (_, __) {});
        addTearDown(sub.close);

        final notifier = container.read(watchlistStoreProvider.notifier);
        final recordingController = _RecordingEasyRefreshController();
        notifier.controller = recordingController;

        // First fetch fails -> sets errorMessage.
        await notifier.fetch();
        expect(container.read(watchlistStoreProvider).errorMessage, isNotNull);

        // Second fetch succeeds -> clears errorMessage, stores model, resets footer.
        await notifier.fetch();
        final stateAfterFetch = container.read(watchlistStoreProvider);
        expect(stateAfterFetch.errorMessage, isNull);
        expect(stateAfterFetch.model, isNotNull);
        expect(stateAfterFetch.model!.nextUrl, isNotNull);
        expect(stateAfterFetch.mangaSeries.length, 1);
        expect(recordingController.resetFooterCalls, 1);

        // loadMore fetches page 2 and ends cleanly with noMore.
        await notifier.loadMore();
        final stateAfterLoad = container.read(watchlistStoreProvider);
        expect(stateAfterLoad.mangaSeries.length, 2);
        expect(recordingController.loadResults.last, IndicatorResult.noMore);
      },
    );

    testWidgets(
      'WatchlistPage renders AppLoadingView, AppErrorView, and AppEmptyView',
      (tester) async {
        final firstCompleter = Completer<ResponseBody>();
        var callCount = 0;

        httpAdapter.handler = (options) async {
          if (options.path.contains('/v1/watchlist/manga')) {
            callCount++;
            if (callCount == 1) {
              return firstCompleter.future;
            }
            return _jsonResponse({'series': [], 'next_url': null});
          }
          return _jsonResponse({});
        };

        await tester.pumpWidget(
          _buildApp(const Scaffold(body: WatchlistPage())),
        );
        await tester.pump();
        await tester.pump(Duration.zero);

        expect(find.byType(AppLoadingView), findsOneWidget);

        firstCompleter.completeError(
          DioException(
            requestOptions: RequestOptions(path: '/v1/watchlist/manga'),
            error: 'SocketException: connection refused',
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(AppErrorView), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(AppErrorView), findsNothing);
        expect(find.byType(AppEmptyView), findsOneWidget);
      },
    );

    testWidgets(
      'MangaSeriesItem and NovelSeriesItem render cover counts with Md3Badge and use InkWell',
      (tester) async {
        final mangaItem = MangaSeriesModel(
          id: 1,
          user: MangaSeriesUser(
            id: 10,
            name: 'Manga Author',
            account: 'manga_author',
            profileImageUrls: null,
          ),
          title: 'Manga Title',
          url: 'https://example.com/m1.jpg',
          maskText: null,
          publishedContentCount: 12,
          lastPublishedContentDatetime: '2026-01-01T12:00:00+09:00',
          latestContentId: 1001,
        );
        final novelItem = NovelSeriesModel(
          id: 2,
          user: NovelSeriesUser(
            id: 20,
            name: 'Novel Author',
            account: 'novel_author',
            profileImageUrls: null,
            isAcceptRequest: false,
          ),
          title: 'Novel Title',
          url: 'https://example.com/n1.jpg',
          maskText: null,
          publishedContentCount: 34,
          lastPublishedContentDatetime: '2026-01-01T12:00:00+09:00',
          latestContentId: 2002,
        );

        await tester.pumpWidget(
          _buildApp(
            Scaffold(
              body: ListView(
                children: [
                  MangaSeriesItem(data: mangaItem),
                  NovelSeriesItem(data: novelItem),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(Md3Badge), findsNWidgets(2));
        expect(find.text('12'), findsOneWidget);
        expect(find.text('34'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(MangaSeriesItem),
            matching: find.byType(InkWell),
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: find.byType(NovelSeriesItem),
            matching: find.byType(InkWell),
          ),
          findsWidgets,
        );

        await _cleanupCacheTimers(tester);
      },
    );
  });
}
