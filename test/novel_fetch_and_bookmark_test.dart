import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_viewer_persist.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _sampleWebviewHtml(int id, {String text = 'First page.[newpage]Second page.'}) {
  final novelJson = jsonEncode({
    'id': '$id',
    'title': 'Novel $id',
    'seriesId': null,
    'seriesTitle': null,
    'seriesIsWatched': null,
    'userId': '77',
    'coverUrl': 'https://example.com/cover_$id.jpg',
    'tags': ['Fantasy'],
    'caption': 'Caption $id',
    'cdate': '2026-01-15',
    'rating': {'like': 10, 'bookmark': 20, 'view': 30},
    'text': text,
    'marker': null,
    'illusts': null,
    'images': null,
    'seriesNavigation': null,
    'glossaryItems': null,
    'replaceableItemIds': null,
    'aiType': 0,
    'isOriginal': true,
  });
  return '<html><head><script>var pixiv = { novel: $novelJson };</script></head><body></body></html>';
}

Map<String, dynamic> _sampleNovelDetailPayload(int id) {
  return {
    'novel': {
      'id': id,
      'title': 'Novel $id',
      'caption': 'Caption $id',
      'restrict': 0,
      'x_restrict': 0,
      'is_original': true,
      'image_urls': {
        'square_medium': 'https://example.com/sq_$id.jpg',
        'medium': 'https://example.com/med_$id.jpg',
        'large': 'https://example.com/lg_$id.jpg',
      },
      'create_date': '2026-01-15T00:00:00+00:00',
      'tags': [
        {
          'name': 'Fantasy',
          'translated_name': null,
          'added_by_uploaded_user': true,
        },
      ],
      'page_count': 2,
      'text_length': 120,
      'user': {
        'id': 77,
        'name': 'Author 77',
        'account': 'author_77',
        'profile_image_urls': {
          'medium': 'https://example.com/u77.jpg',
        },
        'is_followed': false,
      },
      'series': <String, dynamic>{},
      'is_bookmarked': false,
      'total_bookmarks': 20,
      'total_view': 30,
      'visible': true,
      'total_comments': 0,
      'is_muted': false,
      'is_mypixiv_only': false,
      'is_x_restricted': false,
      'novel_ai_type': 0,
    },
  };
}

Novel _sampleNovel(int id) => Novel.fromJson(_sampleNovelDetailPayload(id)['novel'] as Map<String, dynamic>);

class _FakeApiClient extends ApiClient {
  final Future<Response> Function(int novelId) onWebviewNovel;
  final Future<Response> Function(int novelId) onGetNovelDetail;

  int webviewCalls = 0;
  int detailCalls = 0;

  _FakeApiClient({
    required this.onWebviewNovel,
    required this.onGetNovelDetail,
  }) : super(isBookmark: true);

  @override
  Future<Response> webviewNovel(int novel_id) {
    webviewCalls++;
    return onWebviewNovel(novel_id);
  }

  @override
  Future<Response> getNovelDetail(int id) {
    detailCalls++;
    return onGetNovelDetail(id);
  }
}

class _ScopedPersistProvider extends NovelViewerPersistProvider {
  final String dbPath;
  int openCalls = 0;
  final void Function()? onOpenCalled;

  _ScopedPersistProvider(
    this.dbPath, {
    this.onOpenCalled,
  });

  @override
  Future<void> open({String? path}) {
    openCalls++;
    onOpenCalled?.call();
    return super.open(path: path ?? dbPath);
  }
}

class _FailingOpenPersistProvider extends NovelViewerPersistProvider {
  @override
  Future<void> open({String? path}) async {
    throw StateError('failed to open bookmark database');
  }
}

class _InMemoryPersistProvider extends NovelViewerPersistProvider {
  final Map<int, double> offsets;

  _InMemoryPersistProvider([Map<int, double>? initial])
      : offsets = Map<int, double>.from(initial ?? const {});

  @override
  Future<void> open({String? path}) async {}

  @override
  Future<NovelViewerPersist?> getNovelPersistById(int Novel_id) async {
    final offset = offsets[Novel_id];
    if (offset == null) return null;
    return NovelViewerPersist(id: 1, novelId: Novel_id, offset: offset);
  }

  @override
  Future<NovelViewerPersist> insert(NovelViewerPersist todo) async {
    offsets[todo.novelId] = todo.offset;
    return todo;
  }

  @override
  Future<int> delete(int id) async {
    return offsets.remove(id) != null ? 1 : 0;
  }

  @override
  Future<void> close() async {}
}

class _FakeImageHttpClientAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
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
}

Future<List<String>> _explainPlan(
  Database db,
  String sql, [
  List<Object?>? args,
]) async {
  final rows = await db.rawQuery('EXPLAIN QUERY PLAN $sql', args);
  return rows
      .map((row) => (row['detail'] ?? row.values.last).toString())
      .toList();
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_novel_fetch_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String tempDbPath(String name) => p.join(tempDir.path, name);

  group('NovelStore.fetch parallelization', () {
    test('overlaps webviewNovel, getNovelDetail, and fetchOffset when novel == null', () async {
      final dbPath = tempDbPath('parallel_overlap.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();
      await persist.insert(NovelViewerPersist(novelId: 101, offset: 320.5));

      final webviewGate = Completer<void>();
      final detailGate = Completer<void>();
      final events = <String>[];
      var detailStartedBeforeWebviewEnded = false;
      var offsetStartedBeforeWebviewEnded = false;
      var webviewCompleted = false;

      final api = _FakeApiClient(
        onWebviewNovel: (id) async {
          events.add('webview_start');
          await webviewGate.future;
          webviewCompleted = true;
          events.add('webview_end');
          return Response(
            requestOptions: RequestOptions(path: '/webview/v2/novel'),
            data: _sampleWebviewHtml(id),
          );
        },
        onGetNovelDetail: (id) async {
          events.add('detail_start');
          detailStartedBeforeWebviewEnded = !webviewCompleted;
          await detailGate.future;
          events.add('detail_end');
          return Response(
            requestOptions: RequestOptions(path: '/v2/novel/detail'),
            data: _sampleNovelDetailPayload(id),
          );
        },
      );

      final trackedPersist = _ScopedPersistProvider(
        dbPath,
        onOpenCalled: () {
          events.add('offset_open');
          offsetStartedBeforeWebviewEnded = !webviewCompleted;
        },
      );

      final insertedNovels = <Novel>[];
      final store = NovelStore(
        101,
        null,
        client: api,
        persistProvider: trackedPersist,
        insertHistory: (novel) async {
          insertedNovels.add(novel);
        },
      );

      final fetchFuture = store.fetch();
      // Allow microtasks to launch all parallel work.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(api.webviewCalls, 1);
      expect(api.detailCalls, 1);
      expect(detailStartedBeforeWebviewEnded, isTrue);
      expect(offsetStartedBeforeWebviewEnded, isTrue);
      // Offset lookup should already have completed while network is still in flight.
      expect(store.positionBooked, isTrue);
      expect(store.bookedOffset, 320.5);
      // Neither novel nor text should be committed yet.
      expect(store.novel, isNull);
      expect(store.novelTextResponse, isNull);

      webviewGate.complete();
      detailGate.complete();
      await fetchFuture;

      expect(store.errorMessage, isNull);
      expect(store.novel?.id, 101);
      expect(store.novelTextResponse?.id, '101');
      expect(store.spans, isNotEmpty);
      expect(insertedNovels.map((n) => n.id), [101]);

      await persist.close();
      await trackedPersist.close();
    });

    test('starts buildSpans as soon as webviewNovel returns while getNovelDetail is still in flight', () async {
      final dbPath = tempDbPath('spans_overlap.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();
      final detailGate = Completer<void>();
      final spansComputed = Completer<void>();
      var spansRanWhileDetailInFlight = false;
      var detailCompleted = false;

      final api = _FakeApiClient(
        onWebviewNovel: (id) async {
          return Response(
            requestOptions: RequestOptions(path: '/webview/v2/novel'),
            data: _sampleWebviewHtml(id),
          );
        },
        onGetNovelDetail: (id) async {
          await detailGate.future;
          detailCompleted = true;
          return Response(
            requestOptions: RequestOptions(path: '/v2/novel/detail'),
            data: _sampleNovelDetailPayload(id),
          );
        },
      );

      final store = NovelStore(
        202,
        null,
        client: api,
        persistProvider: persist,
        insertHistory: (_) async {},
        computeSpans: (parsed) async {
          spansRanWhileDetailInFlight = !detailCompleted;
          final result = buildSpans(parsed);
          spansComputed.complete();
          return result;
        },
      );

      final fetchFuture = store.fetch();
      await spansComputed.future.timeout(const Duration(seconds: 2));

      expect(spansRanWhileDetailInFlight, isTrue);
      // Render-gated state must NOT be committed until detail also completes.
      expect(store.novelTextResponse, isNull);
      expect(store.novel, isNull);

      detailGate.complete();
      await fetchFuture;

      expect(store.novelTextResponse?.id, '202');
      expect(store.novel?.id, 202);
      expect(store.spans, isNotEmpty);

      await persist.close();
    });

    test('skips getNovelDetail when novel != null', () async {
      final dbPath = tempDbPath('preloaded_novel.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();
      final preloaded = _sampleNovel(303);

      final api = _FakeApiClient(
        onWebviewNovel: (id) async => Response(
          requestOptions: RequestOptions(path: '/webview/v2/novel'),
          data: _sampleWebviewHtml(id),
        ),
        onGetNovelDetail: (id) async {
          fail('getNovelDetail should not be called when novel is preloaded');
        },
      );

      final inserted = <Novel>[];
      final store = NovelStore(
        303,
        preloaded,
        client: api,
        persistProvider: persist,
        insertHistory: (n) async => inserted.add(n),
      );

      await store.fetch();

      expect(api.webviewCalls, 1);
      expect(api.detailCalls, 0);
      expect(store.errorMessage, isNull);
      expect(identical(store.novel, preloaded), isTrue);
      expect(store.novelTextResponse?.id, '303');
      expect(store.spans, isNotEmpty);
      expect(inserted.map((n) => n.id), [303]);

      await persist.close();
    });

    test('bookmark read failures in fetchOffset remain non-fatal', () async {
      final failingPersist = _FailingOpenPersistProvider();
      final api = _FakeApiClient(
        onWebviewNovel: (id) async => Response(
          requestOptions: RequestOptions(path: '/webview/v2/novel'),
          data: _sampleWebviewHtml(id),
        ),
        onGetNovelDetail: (id) async => Response(
          requestOptions: RequestOptions(path: '/v2/novel/detail'),
          data: _sampleNovelDetailPayload(id),
        ),
      );

      final store = NovelStore(
        404,
        null,
        client: api,
        persistProvider: failingPersist,
        insertHistory: (_) async {},
      );

      await store.fetch();

      expect(store.errorMessage, isNull);
      expect(store.novel?.id, 404);
      expect(store.novelTextResponse?.id, '404');
      expect(store.bookedOffset, 0.0);
      expect(store.positionBooked, isFalse);
    });

    test('prevents unhandled async exceptions when both parallel requests fail at different times', () async {
      final dbPath = tempDbPath('dual_failure.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();
      final unhandledErrors = <Object>[];

      await runZonedGuarded(
        () async {
          // Case 1: webview fails immediately, detail fails later.
          final detailLaterFail = Completer<Response>();
          var insertedCount = 0;
          final api1 = _FakeApiClient(
            onWebviewNovel: (_) async => throw DioException(
              requestOptions: RequestOptions(path: '/webview/v2/novel'),
              message: 'webview failed first',
            ),
            onGetNovelDetail: (_) => detailLaterFail.future,
          );
          final store1 = NovelStore(
            501,
            null,
            client: api1,
            persistProvider: persist,
            insertHistory: (_) async => insertedCount++,
          );

          await store1.fetch();
          expect(store1.errorMessage, isNotNull);
          expect(store1.novel, isNull);
          expect(store1.novelTextResponse, isNull);
          expect(insertedCount, 0);

          detailLaterFail.completeError(
            DioException(
              requestOptions: RequestOptions(path: '/v2/novel/detail'),
              message: 'detail failed later',
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));

          // Case 2: detail fails immediately, webview fails later.
          final webviewLaterFail = Completer<Response>();
          final api2 = _FakeApiClient(
            onWebviewNovel: (_) => webviewLaterFail.future,
            onGetNovelDetail: (_) async => throw DioException(
              requestOptions: RequestOptions(path: '/v2/novel/detail'),
              message: 'detail failed first',
            ),
          );
          final store2 = NovelStore(
            502,
            null,
            client: api2,
            persistProvider: persist,
            insertHistory: (_) async => insertedCount++,
          );

          await store2.fetch();
          expect(store2.errorMessage, isNotNull);
          expect(store2.novel, isNull);
          expect(store2.novelTextResponse, isNull);
          expect(insertedCount, 0);

          webviewLaterFail.completeError(
            DioException(
              requestOptions: RequestOptions(path: '/webview/v2/novel'),
              message: 'webview failed later',
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 20));
        },
        (error, stack) {
          unhandledErrors.add(error);
        },
      );

      expect(unhandledErrors, isEmpty);
      await persist.close();
    });

    test('parseNovelHtmlAndSpans parses valid HTML and throws FormatException on missing novel JSON', () {
      final html = _sampleWebviewHtml(
        701,
        text: '序章[newpage][[rb:東京>とうきょう]]',
      );
      final result = parseNovelHtmlAndSpans(html);
      expect(result.textResponse.id, '701');
      expect(result.textResponse.title, 'Novel 701');
      expect(result.spans.length, 3);
      expect(result.spans[0].text, '序章');
      expect(result.spans[2].text, '東京(とうきょう)');

      expect(
        () => parseNovelHtmlAndSpans('<html><body><script>var x = 1;</script></body></html>'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Unable to parse novel data from Pixiv HTML',
          ),
        ),
      );
    });

    test('fetch via default compute path propagates FormatException on missing novel JSON', () async {
      final dbPath = tempDbPath('missing_novel_json.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();

      final api = _FakeApiClient(
        onWebviewNovel: (_) async => Response(
          requestOptions: RequestOptions(path: '/webview/v2/novel'),
          data: '<html><head><script>var other = {};</script></head><body></body></html>',
        ),
        onGetNovelDetail: (id) async => Response(
          requestOptions: RequestOptions(path: '/v2/novel/detail'),
          data: _sampleNovelDetailPayload(id),
        ),
      );

      final store = NovelStore(
        702,
        _sampleNovel(702),
        client: api,
        persistProvider: persist,
        insertHistory: (_) async {},
      );

      await store.fetch();

      expect(store.novelTextResponse, isNull);
      expect(store.spans, isEmpty);
      expect(
        store.errorMessage,
        contains('Unable to parse novel data from Pixiv HTML'),
      );

      await persist.close();
    });

    test('fetch via default compute path handles non-string response.data cleanly', () async {
      final dbPath = tempDbPath('non_string_data.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();

      final api = _FakeApiClient(
        onWebviewNovel: (_) async => Response(
          requestOptions: RequestOptions(path: '/webview/v2/novel'),
          data: {'unexpected': 'map'},
        ),
        onGetNovelDetail: (id) async => Response(
          requestOptions: RequestOptions(path: '/v2/novel/detail'),
          data: _sampleNovelDetailPayload(id),
        ),
      );

      final store = NovelStore(
        703,
        _sampleNovel(703),
        client: api,
        persistProvider: persist,
        insertHistory: (_) async {},
      );

      await store.fetch();

      expect(store.novelTextResponse, isNull);
      expect(store.spans, isEmpty);
      expect(store.errorMessage, isNotNull);

      await persist.close();
    });
  });

  group('NovelViewerPersistProvider handle caching and indexing', () {
    test('reuses a single open Database handle across sequential and concurrent open() calls', () async {
      final dbPath = tempDbPath('cached_handle.db');
      final provider = NovelViewerPersistProvider();

      // Concurrent open calls should share the single in-flight future.
      await Future.wait([
        provider.open(path: dbPath),
        provider.open(path: dbPath),
        provider.open(path: dbPath),
      ]);
      final firstHandle = provider.db;
      expect(firstHandle.isOpen, isTrue);

      // Subsequent open call should reuse the same open handle.
      await provider.open(path: dbPath);
      expect(identical(provider.db, firstHandle), isTrue);

      // After close(), open() should open a fresh handle cleanly.
      await provider.close();
      expect(firstHandle.isOpen, isFalse);

      await provider.open(path: dbPath);
      expect(provider.db.isOpen, isTrue);
      expect(identical(provider.db, firstHandle), isFalse);

      await provider.close();
    });

    test('fresh v2 database indexes novel_id and EXPLAIN QUERY PLAN uses the index for lookup, insert, and delete', () async {
      final dbPath = tempDbPath('fresh_v2.db');
      final provider = NovelViewerPersistProvider();
      await provider.open(path: dbPath);

      await provider.insert(NovelViewerPersist(novelId: 1001, offset: 150.0));
      await provider.insert(NovelViewerPersist(novelId: 1002, offset: 420.5));
      // Updating existing novelId replaces offset.
      await provider.insert(NovelViewerPersist(novelId: 1001, offset: 275.0));

      final fetched = await provider.getNovelPersistById(1001);
      expect(fetched?.offset, 275.0);

      // Verify EXPLAIN QUERY PLAN for getNovelPersistById() / insert()'s lookup.
      final selectPlan = await _explainPlan(
        provider.db,
        'SELECT $cid, $cNovel_id, $cOffset FROM $tableNovelViewerPersist WHERE $cNovel_id = ?',
        [1001],
      );
      expect(
        selectPlan.any(
          (line) =>
              line.contains('USING INDEX') &&
              line.contains(NovelViewerPersistProvider.novelIdIndexName),
        ),
        isTrue,
        reason: 'Expected index usage in SELECT plan, got: $selectPlan',
      );

      // Verify EXPLAIN QUERY PLAN for delete().
      final deletePlan = await _explainPlan(
        provider.db,
        'DELETE FROM $tableNovelViewerPersist WHERE $cNovel_id = ?',
        [1001],
      );
      expect(
        deletePlan.any(
          (line) =>
              line.contains('USING INDEX') &&
              line.contains(NovelViewerPersistProvider.novelIdIndexName),
        ),
        isTrue,
        reason: 'Expected index usage in DELETE plan, got: $deletePlan',
      );

      final deleted = await provider.delete(1001);
      expect(deleted, 1);
      expect(await provider.getNovelPersistById(1001), isNull);
      expect((await provider.getNovelPersistById(1002))?.offset, 420.5);

      await provider.close();
    });

    test('upgrades v1 database with duplicate novel_id rows safely and uses novel_id index', () async {
      final dbPath = tempDbPath('upgrade_v1_dupes.db');

      // Create legacy v1 schema without any index, containing duplicate novel_id rows.
      final legacyDb = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            create table $tableNovelViewerPersist (
              $cid integer primary key autoincrement,
              $cNovel_id integer not null,
              $cOffset REAL NOT NULL
            )
          ''');
        },
      );
      await legacyDb.insert(tableNovelViewerPersist, {
        cNovel_id: 777,
        cOffset: 100.0,
      });
      await legacyDb.insert(tableNovelViewerPersist, {
        cNovel_id: 777,
        cOffset: 250.0,
      });
      await legacyDb.insert(tableNovelViewerPersist, {
        cNovel_id: 888,
        cOffset: 512.25,
      });
      await legacyDb.close();

      final provider = NovelViewerPersistProvider();
      await provider.open(path: dbPath);

      final version = await provider.db.getVersion();
      expect(version, 2);

      // Saved offsets are preserved without failing on duplicate novel_id rows.
      final row777 = await provider.getNovelPersistById(777);
      expect(row777, isNotNull);
      expect(row777!.novelId, 777);
      final row888 = await provider.getNovelPersistById(888);
      expect(row888?.offset, 512.25);

      // EXPLAIN QUERY PLAN confirms index usage after upgrade.
      final selectPlan = await _explainPlan(
        provider.db,
        'SELECT $cid, $cNovel_id, $cOffset FROM $tableNovelViewerPersist WHERE $cNovel_id = ?',
        [888],
      );
      expect(
        selectPlan.any(
          (line) =>
              line.contains('USING INDEX') &&
              line.contains(NovelViewerPersistProvider.novelIdIndexName),
        ),
        isTrue,
        reason: 'Expected index usage after v1->v2 upgrade, got: $selectPlan',
      );

      final deletePlan = await _explainPlan(
        provider.db,
        'DELETE FROM $tableNovelViewerPersist WHERE $cNovel_id = ?',
        [777],
      );
      expect(
        deletePlan.any(
          (line) =>
              line.contains('USING INDEX') &&
              line.contains(NovelViewerPersistProvider.novelIdIndexName),
        ),
        isTrue,
        reason: 'Expected index usage in DELETE after v1->v2 upgrade, got: $deletePlan',
      );

      // Deleting duplicate novel_id clears all matching rows cleanly.
      final deletedCount = await provider.delete(777);
      expect(deletedCount, 2);
      expect(await provider.getNovelPersistById(777), isNull);

      await provider.close();
    });
  });

  group('NovelViewerPage integration', () {
    testWidgets('renders error retry and recovers cleanly on retry', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await Prefer.init();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => tempDir.path,
      );
      final fakeImageDio = Dio()
        ..httpClientAdapter = _FakeImageHttpClientAdapter();
      PixivCacheManager.initialize(fakeImageDio);

      final persist = _InMemoryPersistProvider({606: 120.0});
      var shouldFail = true;

      final api = _FakeApiClient(
        onWebviewNovel: (id) async {
          if (shouldFail) {
            throw DioException(
              requestOptions: RequestOptions(path: '/webview/v2/novel'),
              message: 'temporary network error',
            );
          }
          return Response(
            requestOptions: RequestOptions(path: '/webview/v2/novel'),
            data: _sampleWebviewHtml(id, text: 'Recovered chapter body'),
          );
        },
        onGetNovelDetail: (id) async => Response(
          requestOptions: RequestOptions(path: '/v2/novel/detail'),
          data: _sampleNovelDetailPayload(id),
        ),
      );

      final store = NovelStore(
        606,
        null,
        client: api,
        persistProvider: persist,
        insertHistory: (_) async {},
        computeSpans: (parsed) async => buildSpans(parsed),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NovelViewerPage(id: 606, novelStore: store),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Error view is shown with retry button.
      expect(find.byType(AppErrorView), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      // Retry succeeds and renders the novel with restored bookedOffset.
      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AppErrorView), findsNothing);
      expect(store.errorMessage, isNull);
      expect(store.novel?.id, 606);
      expect(store.novelTextResponse?.id, '606');
      expect(store.bookedOffset, 120.0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('Before-and-after benchmarks', () {
    test('parallel NovelStore.fetch cuts ID-based open latency vs sequential waterfall', () async {
      const webviewDelay = Duration(milliseconds: 90);
      const detailDelay = Duration(milliseconds: 90);
      final dbPath = tempDbPath('bench_fetch.db');
      final persist = _ScopedPersistProvider(dbPath);
      await persist.open();

      final api = _FakeApiClient(
        onWebviewNovel: (id) async {
          await Future<void>.delayed(webviewDelay);
          return Response(
            requestOptions: RequestOptions(path: '/webview/v2/novel'),
            data: _sampleWebviewHtml(id),
          );
        },
        onGetNovelDetail: (id) async {
          await Future<void>.delayed(detailDelay);
          return Response(
            requestOptions: RequestOptions(path: '/v2/novel/detail'),
            data: _sampleNovelDetailPayload(id),
          );
        },
      );

      // Baseline sequential simulation (matches pre-change waterfall).
      final seqWatch = Stopwatch()..start();
      final seqResp = await api.webviewNovel(9001);
      final seqJson = parseNovelJsonFromHtml(seqResp.data)!;
      final seqWeb = NovelWebResponse.fromJson(jsonDecode(seqJson));
      buildSpans(seqWeb);
      await api.getNovelDetail(9001);
      seqWatch.stop();

      // New parallel NovelStore.fetch().
      final store = NovelStore(
        9001,
        null,
        client: api,
        persistProvider: persist,
        insertHistory: (_) async {},
        computeSpans: (parsed) async => buildSpans(parsed),
      );
      final parWatch = Stopwatch()..start();
      await store.fetch();
      parWatch.stop();

      expect(store.errorMessage, isNull);
      expect(store.novel?.id, 9001);
      expect(store.novelTextResponse?.id, '9001');

      // ignore: avoid_print
      print(
        'Benchmark NovelStore.fetch (90ms + 90ms): '
        'sequential=${seqWatch.elapsedMilliseconds}ms, '
        'parallel=${parWatch.elapsedMilliseconds}ms',
      );

      expect(parWatch.elapsedMilliseconds, lessThan(seqWatch.elapsedMilliseconds));
      expect(
        parWatch.elapsedMilliseconds,
        lessThan(webviewDelay.inMilliseconds + detailDelay.inMilliseconds - 30),
      );

      await persist.close();
    });

    test('indexed v2 bookmark lookup outperforms unindexed v1 table scan across 25,000 rows', () async {
      const rowCount = 25000;
      const lookupIterations = 200;

      // 1. Unindexed v1 database (full table scan).
      final v1Path = tempDbPath('bench_v1.db');
      final v1Db = await openDatabase(
        v1Path,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            create table $tableNovelViewerPersist (
              $cid integer primary key autoincrement,
              $cNovel_id integer not null,
              $cOffset REAL NOT NULL
            )
          ''');
        },
      );
      await v1Db.transaction((txn) async {
        final batch = txn.batch();
        for (var i = 1; i <= rowCount; i++) {
          batch.insert(tableNovelViewerPersist, {
            cNovel_id: i,
            cOffset: i * 1.5,
          });
        }
        await batch.commit(noResult: true);
      });

      final v1Plan = await _explainPlan(
        v1Db,
        'SELECT $cid, $cNovel_id, $cOffset FROM $tableNovelViewerPersist WHERE $cNovel_id = ?',
        [rowCount - 1],
      );
      expect(v1Plan.any((line) => line.contains('SCAN')), isTrue);

      final v1Watch = Stopwatch()..start();
      for (var i = 0; i < lookupIterations; i++) {
        final targetId = rowCount - (i % 50);
        await v1Db.query(
          tableNovelViewerPersist,
          columns: [cid, cNovel_id, cOffset],
          where: '$cNovel_id = ?',
          whereArgs: [targetId],
        );
      }
      v1Watch.stop();
      await v1Db.close();

      // 2. Upgraded v2 database (indexed O(log N) lookup via cached handle).
      final provider = NovelViewerPersistProvider();
      await provider.open(path: v1Path);

      final v2Plan = await _explainPlan(
        provider.db,
        'SELECT $cid, $cNovel_id, $cOffset FROM $tableNovelViewerPersist WHERE $cNovel_id = ?',
        [rowCount - 1],
      );
      expect(
        v2Plan.any(
          (line) =>
              line.contains('USING INDEX') &&
              line.contains(NovelViewerPersistProvider.novelIdIndexName),
        ),
        isTrue,
      );

      final v2Watch = Stopwatch()..start();
      for (var i = 0; i < lookupIterations; i++) {
        final targetId = rowCount - (i % 50);
        final res = await provider.getNovelPersistById(targetId);
        expect(res?.offset, targetId * 1.5);
      }
      v2Watch.stop();

      // ignore: avoid_print
      print(
        'Benchmark bookmark lookup ($rowCount rows x $lookupIterations queries): '
        'unindexed_v1=${v1Watch.elapsedMicroseconds}us, '
        'indexed_v2=${v2Watch.elapsedMicroseconds}us',
      );

      expect(v2Watch.elapsedMicroseconds, lessThan(v1Watch.elapsedMicroseconds));

      await provider.close();
    });

    test('offloading HTML and JSON parsing to compute eliminates main-isolate stall on large novel HTML', () async {
      // Build a large realistic Pixiv webview HTML document with many DOM nodes
      // and a ~120k-character novel body.
      final bodyBuffer = StringBuffer();
      for (var i = 0; i < 600; i++) {
        bodyBuffer.write(
          '第$i段落の本文テキストです。[[rb:漢字>かんじ]]を含む長い小説のサンプル文章がここに続きます。\n',
        );
        if (i % 50 == 49) {
          bodyBuffer.write('[newpage]');
        }
      }
      final novelHtml = _sampleWebviewHtml(9002, text: bodyBuffer.toString());
      final fillerDom = List.generate(
        800,
        (i) => '<div class="node-$i"><span>item $i</span></div>',
      ).join();
      final largeHtml = novelHtml.replaceFirst(
        '<body></body>',
        '<body>$fillerDom</body>',
      );

      // Warm up both paths so JIT compilation does not skew timings.
      parseNovelHtmlAndSpans(_sampleWebviewHtml(9000));
      await compute(parseNovelHtmlAndSpans, _sampleWebviewHtml(9000));

      // 1. Legacy path: HTML DOM parse + balanced JSON scan + jsonDecode +
      //    NovelWebResponse.fromJson run synchronously on the main isolate
      //    before compute(buildSpans, parsedResponse).
      final legacyMainSyncWatch = Stopwatch()..start();
      final legacyJson = parseNovelJsonFromHtml(largeHtml)!;
      final legacyParsed = NovelWebResponse.fromJson(jsonDecode(legacyJson));
      legacyMainSyncWatch.stop();
      final legacySpans = await compute(buildSpans, legacyParsed);

      // 2. Offloaded path: main isolate sends raw HTML string to a single
      //    compute(parseNovelHtmlAndSpans, largeHtml) call.
      final offloadedMainSyncWatch = Stopwatch()..start();
      final offloadedFuture = compute(parseNovelHtmlAndSpans, largeHtml);
      offloadedMainSyncWatch.stop();
      final offloadedResult = await offloadedFuture;

      expect(offloadedResult.textResponse.id, legacyParsed.id);
      expect(offloadedResult.textResponse.text, legacyParsed.text);
      expect(offloadedResult.spans.length, legacySpans.length);

      // ignore: avoid_print
      print(
        'Benchmark large-HTML main-isolate sync stall (${largeHtml.length} chars): '
        'legacy_main_sync=${legacyMainSyncWatch.elapsedMicroseconds}us, '
        'offloaded_main_sync=${offloadedMainSyncWatch.elapsedMicroseconds}us',
      );

      expect(
        offloadedMainSyncWatch.elapsedMicroseconds,
        lessThan(legacyMainSyncWatch.elapsedMicroseconds),
      );
    });
  });
}
