import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/er/prefer.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/glance_illust_persist.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

GlanceIllustPersist _makeGlanceItem({
  required int illustId,
  required String type,
  required int time,
  int? userId,
  String? title,
  String? userName,
  String? pictureUrl,
  String? largeUrl,
  String? originalUrl,
}) {
  return GlanceIllustPersist(
    illustId: illustId,
    userId: userId ?? illustId * 10,
    pictureUrl: pictureUrl ?? 'https://example.com/$illustId/m.jpg',
    originalUrl: originalUrl ?? 'https://example.com/$illustId/o.jpg',
    largeUrl: largeUrl ?? 'https://example.com/$illustId/l.jpg',
    time: time,
    title: title ?? 'Title $illustId',
    userName: userName ?? 'User $illustId',
    type: type,
  );
}

Map<String, dynamic> _illustJson({
  required int id,
  required int userId,
  List<String> tags = const <String>[],
  int illustAIType = 1,
  int sanityLevel = 2,
  int xRestrict = 0,
}) {
  return <String, dynamic>{
    'id': id,
    'title': 'Illust $id',
    'type': 'illust',
    'image_urls': <String, dynamic>{
      'square_medium': 'https://example.com/$id/sq.jpg',
      'medium': 'https://example.com/$id/m.jpg',
      'large': 'https://example.com/$id/l.jpg',
    },
    'caption': '',
    'restrict': 0,
    'user': <String, dynamic>{
      'id': userId,
      'name': 'User $userId',
      'account': 'user_$userId',
      'profile_image_urls': <String, dynamic>{
        'medium': 'https://example.com/u/$userId.jpg',
      },
      'is_followed': false,
    },
    'tags': tags
        .map((name) => <String, dynamic>{'name': name, 'translated_name': name})
        .toList(),
    'tools': <String>[],
    'create_date': '2026-01-01T00:00:00+09:00',
    'page_count': 1,
    'width': 800,
    'height': 1200,
    'sanity_level': sanityLevel,
    'x_restrict': xRestrict,
    'meta_single_page': <String, dynamic>{
      'original_image_url': 'https://example.com/$id/o.jpg',
    },
    'meta_pages': <dynamic>[],
    'total_view': 100,
    'total_bookmarks': 10,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'illust_ai_type': illustAIType,
    'total_comments': 0,
  };
}

class _SpyEasyRefreshController extends EasyRefreshController {
  final List<IndicatorResult> finishRefreshResults = <IndicatorResult>[];
  final List<String> events;

  _SpyEasyRefreshController(this.events) : super(controlFinishRefresh: true);

  @override
  void finishRefresh([
    IndicatorResult result = IndicatorResult.success,
    bool force = false,
  ]) {
    finishRefreshResults.add(result);
    events.add('finishRefresh:${result.name}');
    super.finishRefresh(result, force);
  }
}

class _FakeGlanceIllustPersistProvider extends GlanceIllustPersistProvider {
  final List<String> events;
  final Completer<void>? insertGate;
  final Object? openError;
  final Object? insertError;
  final Completer<void> insertStarted = Completer<void>();
  final Completer<void> insertFinished = Completer<void>();
  final List<List<GlanceIllustPersist>> persistedBatches =
      <List<GlanceIllustPersist>>[];

  _FakeGlanceIllustPersistProvider({
    required this.events,
    this.insertGate,
    this.openError,
    this.insertError,
  });

  @override
  Future<void> open({String? path}) async {
    events.add('glance.open:start');
    if (openError != null) {
      events.add('glance.open:error');
      throw openError!;
    }
    events.add('glance.open:done');
  }

  @override
  Future<int> insertAll(List<GlanceIllustPersist> todo) async {
    events.add('glance.insertAll:start');
    if (!insertStarted.isCompleted) {
      insertStarted.complete();
    }
    if (insertGate != null) {
      await insertGate!.future;
    }
    if (insertError != null) {
      events.add('glance.insertAll:error');
      if (!insertFinished.isCompleted) {
        insertFinished.complete();
      }
      throw insertError!;
    }
    persistedBatches.add(List<GlanceIllustPersist>.from(todo));
    events.add('glance.insertAll:done');
    if (!insertFinished.isCompleted) {
      insertFinished.complete();
    }
    return 0;
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  final List<GlanceIllustPersistProvider> openProviders =
      <GlanceIllustPersistProvider>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    userSetting.hIsNotAllow = false;
    muteStore.updateBanTags(<BanTagPersist>[]);
    muteStore.updateBanUserIds(<BanUserIdPersist>[]);
    muteStore.updateBanIllusts(<BanIllustIdPersist>[]);
    muteStore.banAIIllust = false;
    tempDir = await Directory.systemTemp.createTemp('pixez_glance_test_');
  });

  tearDown(() async {
    for (final provider in openProviders) {
      await provider.close();
    }
    openProviders.clear();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String tempDbPath(String name) => p.join(tempDir.path, name);

  GlanceIllustPersistProvider track(GlanceIllustPersistProvider provider) {
    openProviders.add(provider);
    return provider;
  }

  group('Deduplication and row id preservation', () {
    test(
      'repeated insertAll() deduplicates by (illust_id, type), updates metadata/time, and preserves row id',
      () async {
        final dbPath = tempDbPath('dedup.db');
        final provider = track(GlanceIllustPersistProvider());
        await provider.open(path: dbPath);

        await provider.insertAll(<GlanceIllustPersist>[
          _makeGlanceItem(
            illustId: 1001,
            type: 'recom',
            time: 100,
            title: 'Old Title 1001',
            pictureUrl: 'https://example.com/1001/old.jpg',
          ),
          _makeGlanceItem(
            illustId: 1002,
            type: 'recom',
            time: 200,
            title: 'Old Title 1002',
          ),
          _makeGlanceItem(
            illustId: 1001,
            type: 'rank',
            time: 150,
            title: 'Rank Title 1001',
          ),
        ]);

        final initialRecom = await provider.getLikeIllusts('recom');
        final initialRank = await provider.getLikeIllusts('rank');
        expect(initialRecom.length, 2);
        expect(initialRank.length, 1);

        final initialIdsByKey = <String, int>{
          for (final item in [...initialRecom, ...initialRank])
            '${item.illustId}:${item.type}': item.id!,
        };

        // Re-insert overlapping items with updated metadata and newer timestamps.
        await provider.insertAll(<GlanceIllustPersist>[
          _makeGlanceItem(
            illustId: 1001,
            type: 'recom',
            time: 500,
            title: 'Updated Title 1001',
            userName: 'Updated Author 1001',
            pictureUrl: 'https://example.com/1001/new.jpg',
            largeUrl: 'https://example.com/1001/new_l.jpg',
            originalUrl: 'https://example.com/1001/new_o.jpg',
          ),
          _makeGlanceItem(
            illustId: 1002,
            type: 'recom',
            time: 600,
            title: 'Updated Title 1002',
          ),
          _makeGlanceItem(
            illustId: 1003,
            type: 'recom',
            time: 700,
            title: 'New Title 1003',
          ),
        ]);

        final updatedRecom = await provider.getLikeIllusts('recom');
        final updatedRank = await provider.getLikeIllusts('rank');
        expect(updatedRecom.length, 3);
        expect(updatedRank.length, 1);

        final recom1001 = updatedRecom.firstWhere((e) => e.illustId == 1001);
        final recom1002 = updatedRecom.firstWhere((e) => e.illustId == 1002);
        final rank1001 = updatedRank.first;

        // Row IDs must be preserved across upserts for iOS widget disk cache compatibility.
        expect(recom1001.id, initialIdsByKey['1001:recom']);
        expect(recom1002.id, initialIdsByKey['1002:recom']);
        expect(rank1001.id, initialIdsByKey['1001:rank']);

        expect(recom1001.title, 'Updated Title 1001');
        expect(recom1001.userName, 'Updated Author 1001');
        expect(recom1001.pictureUrl, 'https://example.com/1001/new.jpg');
        expect(recom1001.largeUrl, 'https://example.com/1001/new_l.jpg');
        expect(recom1001.originalUrl, 'https://example.com/1001/new_o.jpg');
        expect(recom1001.time, 500);

        // Rank row with same illustId remains independent and untouched.
        expect(rank1001.title, 'Rank Title 1001');
        expect(rank1001.time, 150);
      },
    );

    test('insert() upserts in place and preserves row id', () async {
      final dbPath = tempDbPath('single_upsert.db');
      final provider = track(GlanceIllustPersistProvider());
      await provider.open(path: dbPath);

      final first = await provider.insert(
        _makeGlanceItem(illustId: 42, type: 'recom', time: 10, title: 'v1'),
      );
      expect(first.id, isNotNull);

      final second = await provider.insert(
        _makeGlanceItem(illustId: 42, type: 'recom', time: 20, title: 'v2'),
      );
      expect(second.id, first.id);

      final rows = await provider.getLikeIllusts('recom');
      expect(rows.length, 1);
      expect(rows.first.id, first.id);
      expect(rows.first.title, 'v2');
      expect(rows.first.time, 20);
    });
  });

  group('Per-type retention capping', () {
    test(
      'caps rows independently per type across recom, rank, and follow_illust keeping newest rows',
      () async {
        final dbPath = tempDbPath('cap.db');
        final provider = track(GlanceIllustPersistProvider());
        await provider.open(path: dbPath);

        const types = <String>['recom', 'rank', 'follow_illust'];
        // Insert 5 batches of 30 items (150 distinct items) per type.
        for (final type in types) {
          for (var batchIndex = 0; batchIndex < 5; batchIndex++) {
            final batchItems = List<GlanceIllustPersist>.generate(30, (i) {
              final seq = batchIndex * 30 + i + 1; // 1..150
              return _makeGlanceItem(
                illustId: seq,
                type: type,
                time: seq * 1000,
              );
            });
            await provider.insertAll(batchItems);
          }
        }

        final allRows = await provider.getAllAccount();
        expect(
          allRows.length,
          GlanceIllustPersistProvider.defaultMaxRowsPerType * types.length,
        );

        for (final type in types) {
          final rows = await provider.getLikeIllusts(type);
          expect(rows.length, GlanceIllustPersistProvider.defaultMaxRowsPerType);
          // Newest 100 items (illustId 51..150) should be retained.
          final illustIds = rows.map((e) => e.illustId).toSet();
          expect(illustIds.length, 100);
          expect(illustIds.contains(150), isTrue);
          expect(illustIds.contains(51), isTrue);
          expect(illustIds.contains(50), isFalse);
          expect(illustIds.contains(1), isFalse);
        }
      },
    );
  });

  group('Schema migration v2 -> v3 and v1 -> v3', () {
    test(
      'v2-to-v3 migration deduplicates keeping newest time, prunes each type to cap, creates indexes, and preserves schema & journal mode',
      () async {
        final dbPath = tempDbPath('migrate_v2_to_v3.db');

        // Create a legacy v2 database without indexes or unique constraints.
        final legacyDb = await openDatabase(
          dbPath,
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              create table $tableIllustPersist (
                $cid integer primary key autoincrement,
                $cillust_id integer not null,
                $cuser_id integer not null,
                $cpicture_url text not null,
                $ctype text not null,
                $ctitle text,
                $clarge_url text,
                $coriginal_url text,
                $cuser_name text,
                $ctime integer not null
              )
            ''');
          },
        );

        // Seed duplicates + >100 items per type.
        await legacyDb.transaction((txn) async {
          final batch = txn.batch();
          for (final type in <String>['recom', 'rank', 'follow_illust']) {
            for (var i = 1; i <= 140; i++) {
              // Older duplicate
              batch.insert(tableIllustPersist, <String, Object?>{
                cillust_id: i,
                cuser_id: i * 10,
                cpicture_url: 'https://example.com/$i/old.jpg',
                ctype: type,
                ctitle: 'Old $type $i',
                clarge_url: 'https://example.com/$i/old_l.jpg',
                coriginal_url: 'https://example.com/$i/old_o.jpg',
                cuser_name: 'OldUser $i',
                ctime: i * 100,
              });
              // Newer duplicate
              batch.insert(tableIllustPersist, <String, Object?>{
                cillust_id: i,
                cuser_id: i * 10,
                cpicture_url: 'https://example.com/$i/new.jpg',
                ctype: type,
                ctitle: 'New $type $i',
                clarge_url: 'https://example.com/$i/new_l.jpg',
                coriginal_url: 'https://example.com/$i/new_o.jpg',
                cuser_name: 'NewUser $i',
                ctime: i * 100 + 50,
              });
            }
          }
          await batch.commit(noResult: true);
        });
        await legacyDb.close();

        // Open with GlanceIllustPersistProvider to trigger v2 -> v3 migration.
        final provider = track(GlanceIllustPersistProvider());
        await provider.open(path: dbPath);

        final versionRows = await provider.db.rawQuery('PRAGMA user_version');
        expect(versionRows.first.values.first, 3);

        // Verify journal mode is not WAL (compatible with Android OPEN_READONLY).
        final journalRows = await provider.db.rawQuery('PRAGMA journal_mode');
        final journalMode =
            (journalRows.first.values.first as String).toLowerCase();
        expect(journalMode, isNot('wal'));

        // Verify exact table columns are preserved.
        final tableInfo = await provider.db.rawQuery(
          'PRAGMA table_info($tableIllustPersist)',
        );
        final columnNames = tableInfo.map((r) => r['name'] as String).toSet();
        expect(
          columnNames,
          <String>{
            cid,
            cillust_id,
            cuser_id,
            cpicture_url,
            ctype,
            ctitle,
            clarge_url,
            coriginal_url,
            cuser_name,
            ctime,
          },
        );

        // Verify both indexes exist.
        final indexes = await provider.db.rawQuery(
          "SELECT name, sql FROM sqlite_master WHERE type = 'index' AND tbl_name = ?",
          <Object?>[tableIllustPersist],
        );
        final indexNames = indexes.map((r) => r['name'] as String).toSet();
        expect(
          indexNames.contains(GlanceIllustPersistProvider.indexIllustType),
          isTrue,
        );
        expect(
          indexNames.contains(GlanceIllustPersistProvider.indexTypeTime),
          isTrue,
        );

        // Verify deduplication and per-type cap across all three feed types.
        for (final type in <String>['recom', 'rank', 'follow_illust']) {
          final rows = await provider.getLikeIllusts(type);
          expect(rows.length, GlanceIllustPersistProvider.defaultMaxRowsPerType);
          final distinctIllustIds = rows.map((e) => e.illustId).toSet();
          expect(distinctIllustIds.length, 100);
          // Kept newest 100 (41..140) with the newer duplicate's metadata.
          final newest = rows.firstWhere((e) => e.illustId == 140);
          expect(newest.title, 'New $type 140');
          expect(newest.pictureUrl, 'https://example.com/140/new.jpg');
          expect(newest.time, 140 * 100 + 50);
          expect(distinctIllustIds.contains(41), isTrue);
          expect(distinctIllustIds.contains(40), isFalse);
        }
      },
    );

    test(
      'v1-to-v3 migration adds v2 columns, deduplicates, prunes, and indexes',
      () async {
        final dbPath = tempDbPath('migrate_v1_to_v3.db');
        final legacyDb = await openDatabase(
          dbPath,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              create table $tableIllustPersist (
                $cid integer primary key autoincrement,
                $cillust_id integer not null,
                $cuser_id integer not null,
                $cpicture_url text not null,
                $ctype text not null,
                $ctitle text,
                $cuser_name text,
                $ctime integer not null
              )
            ''');
          },
        );
        await legacyDb.insert(tableIllustPersist, <String, Object?>{
          cillust_id: 7,
          cuser_id: 70,
          cpicture_url: 'https://example.com/7/old.jpg',
          ctype: 'recom',
          ctitle: 'old',
          cuser_name: 'u',
          ctime: 10,
        });
        await legacyDb.insert(tableIllustPersist, <String, Object?>{
          cillust_id: 7,
          cuser_id: 70,
          cpicture_url: 'https://example.com/7/new.jpg',
          ctype: 'recom',
          ctitle: 'new',
          cuser_name: 'u',
          ctime: 20,
        });
        await legacyDb.close();

        final provider = track(GlanceIllustPersistProvider());
        await provider.open(path: dbPath);

        final rows = await provider.getLikeIllusts('recom');
        expect(rows.length, 1);
        expect(rows.first.title, 'new');
        expect(rows.first.originalUrl, isNull);
        expect(rows.first.largeUrl, isNull);
      },
    );
  });

  group('EXPLAIN QUERY PLAN index usage', () {
    test(
      'native widget WHERE type = ? query uses idx_glanceillustpersist_type_time index',
      () async {
        final dbPath = tempDbPath('explain.db');
        final provider = track(GlanceIllustPersistProvider());
        await provider.open(path: dbPath);

        await provider.insertAll(
          List<GlanceIllustPersist>.generate(
            50,
            (i) => _makeGlanceItem(illustId: i + 1, type: 'recom', time: i),
          ),
        );

        final widgetPlan = await provider.db.rawQuery(
          'EXPLAIN QUERY PLAN SELECT * FROM $tableIllustPersist WHERE $ctype = ? ORDER BY RANDOM() LIMIT 1',
          <Object?>['recom'],
        );
        final widgetPlanText = widgetPlan
            .map((row) => row.values.join(' '))
            .join('\n');
        expect(
          widgetPlanText,
          contains(GlanceIllustPersistProvider.indexTypeTime),
        );
        expect(widgetPlanText.toUpperCase(), contains('SEARCH'));
        expect(widgetPlanText.toUpperCase(), isNot(contains('SCAN $tableIllustPersist')));

        final orderedPlan = await provider.db.rawQuery(
          'EXPLAIN QUERY PLAN SELECT * FROM $tableIllustPersist WHERE $ctype = ? ORDER BY $ctime DESC',
          <Object?>['recom'],
        );
        final orderedPlanText = orderedPlan
            .map((row) => row.values.join(' '))
            .join('\n');
        expect(
          orderedPlanText,
          contains(GlanceIllustPersistProvider.indexTypeTime),
        );
        expect(orderedPlanText.toUpperCase(), isNot(contains('USE TEMP B-TREE')));
      },
    );
  });

  group('Shared connection reuse and serialized concurrent writes', () {
    test(
      'multiple providers share a single Database handle and serialize overlapping insertAll calls without lock errors',
      () async {
        final dbPath = tempDbPath('shared_conn.db');
        final p1 = track(GlanceIllustPersistProvider());
        final p2 = track(GlanceIllustPersistProvider());
        final p3 = track(GlanceIllustPersistProvider());

        await Future.wait(<Future<void>>[
          p1.open(path: dbPath),
          p2.open(path: dbPath),
          p3.open(path: dbPath),
        ]);

        expect(identical(p1.db, p2.db), isTrue);
        expect(identical(p2.db, p3.db), isTrue);

        // Fire overlapping writes across three feed types simultaneously.
        await Future.wait(<Future<int>>[
          p1.insertAll(
            List<GlanceIllustPersist>.generate(
              120,
              (i) => _makeGlanceItem(illustId: i + 1, type: 'recom', time: i),
            ),
          ),
          p2.insertAll(
            List<GlanceIllustPersist>.generate(
              120,
              (i) => _makeGlanceItem(illustId: i + 1, type: 'rank', time: i),
            ),
          ),
          p3.insertAll(
            List<GlanceIllustPersist>.generate(
              120,
              (i) => _makeGlanceItem(
                illustId: i + 1,
                type: 'follow_illust',
                time: i,
              ),
            ),
          ),
        ]);

        expect((await p1.getLikeIllusts('recom')).length, 100);
        expect((await p2.getLikeIllusts('rank')).length, 100);
        expect((await p3.getLikeIllusts('follow_illust')).length, 100);

        // Closing via one provider allows another provider to transparently reopen on next write.
        await p2.close();
        await p1.insertAll(<GlanceIllustPersist>[
          _makeGlanceItem(illustId: 9999, type: 'recom', time: 999999),
        ]);
        final recomAfterReopen = await p1.getLikeIllusts('recom');
        expect(recomAfterReopen.length, 100);
        expect(recomAfterReopen.any((e) => e.illustId == 9999), isTrue);
      },
    );
  });

  group('LightingStore.fetch() async widget persistence', () {
    test(
      'calls finishRefresh(IndicatorResult.success) before background widget persistence finishes',
      () async {
        final events = <String>[];
        final insertGate = Completer<void>();
        final fakeProvider = _FakeGlanceIllustPersistProvider(
          events: events,
          insertGate: insertGate,
        );
        final controller = _SpyEasyRefreshController(events);

        final store = LightingStore(
          ApiForceSource(
            glanceKey: 'recom',
            futureGet: (force) async => Response<Map<String, dynamic>>(
              requestOptions: RequestOptions(path: '/recom'),
              data: <String, dynamic>{
                'illusts': <Map<String, dynamic>>[
                  _illustJson(id: 1, userId: 10),
                  _illustJson(id: 2, userId: 20),
                ],
                'next_url': null,
              },
            ),
          ),
        );
        store.easyRefreshController = controller;
        store.glanceIllustPersistProvider = fakeProvider;

        final ok = await store.fetch();
        expect(ok, isTrue);
        expect(store.refreshing, isFalse);
        expect(store.errorMessage, isNull);
        expect(store.iStores.length, 2);
        expect(controller.finishRefreshResults, <IndicatorResult>[
          IndicatorResult.success,
        ]);

        // Refresh has already completed while widget persistence is still blocked.
        expect(insertGate.isCompleted, isFalse);
        await fakeProvider.insertStarted.future;
        expect(
          events.indexOf('finishRefresh:success'),
          lessThan(events.indexOf('glance.insertAll:start')),
        );
        expect(fakeProvider.insertFinished.isCompleted, isFalse);

        // Release background write and confirm it finishes cleanly.
        insertGate.complete();
        await fakeProvider.insertFinished.future;
        expect(fakeProvider.persistedBatches.length, 1);
        expect(
          fakeProvider.persistedBatches.single.map((e) => e.illustId).toList(),
          <int>[1, 2],
        );
        expect(
          fakeProvider.persistedBatches.single.every((e) => e.type == 'recom'),
          isTrue,
        );
      },
    );

    test(
      'isolates widget persistence errors so refresh still succeeds with no errorMessage',
      () async {
        final uncaughtErrors = <Object>[];

        await runZonedGuarded(
          () async {
            for (final failOnOpen in <bool>[true, false]) {
              final events = <String>[];
              final fakeProvider = _FakeGlanceIllustPersistProvider(
                events: events,
                openError: failOnOpen ? StateError('open failed') : null,
                insertError: failOnOpen ? null : StateError('insert failed'),
              );
              final controller = _SpyEasyRefreshController(events);

              final store = LightingStore(
                ApiForceSource(
                  glanceKey: 'rank',
                  futureGet: (force) async => Response<Map<String, dynamic>>(
                    requestOptions: RequestOptions(path: '/rank'),
                    data: <String, dynamic>{
                      'illusts': <Map<String, dynamic>>[
                        _illustJson(id: 10, userId: 100),
                      ],
                      'next_url': null,
                    },
                  ),
                ),
              );
              store.easyRefreshController = controller;
              store.glanceIllustPersistProvider = fakeProvider;

              final ok = await store.fetch();
              // Allow background microtasks to settle.
              await Future<void>.delayed(const Duration(milliseconds: 20));

              expect(ok, isTrue);
              expect(store.refreshing, isFalse);
              expect(store.errorMessage, isNull);
              expect(store.iStores.length, 1);
              expect(controller.finishRefreshResults, <IndicatorResult>[
                IndicatorResult.success,
              ]);
            }
          },
          (error, stack) {
            uncaughtErrors.add(error);
          },
        );

        expect(uncaughtErrors, isEmpty);
      },
    );

    test(
      'preserves R-18 and mute filtering before launching background widget persistence',
      () async {
        userSetting.hIsNotAllow = true;
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'muted_tag', translateName: ''),
        ]);

        final events = <String>[];
        final fakeProvider = _FakeGlanceIllustPersistProvider(events: events);
        final controller = _SpyEasyRefreshController(events);

        final store = LightingStore(
          ApiForceSource(
            glanceKey: 'follow_illust',
            futureGet: (force) async => Response<Map<String, dynamic>>(
              requestOptions: RequestOptions(path: '/follow'),
              data: <String, dynamic>{
                'illusts': <Map<String, dynamic>>[
                  _illustJson(id: 1, userId: 10, tags: <String>['safe']),
                  _illustJson(id: 2, userId: 20, tags: <String>['R-18']),
                  _illustJson(id: 3, userId: 30, tags: <String>['muted_tag']),
                  _illustJson(id: 4, userId: 40, tags: <String>['landscape']),
                ],
                'next_url': null,
              },
            ),
          ),
        );
        store.easyRefreshController = controller;
        store.glanceIllustPersistProvider = fakeProvider;

        final ok = await store.fetch();
        expect(ok, isTrue);
        await fakeProvider.insertFinished.future;

        expect(fakeProvider.persistedBatches.length, 1);
        expect(
          fakeProvider.persistedBatches.single.map((e) => e.illustId).toList(),
          <int>[1, 4],
        );
      },
    );
  });

  group('Benchmark (10,000 rows before vs after)', () {
    test(
      'migrating a 10,000-row v2 table to v3 cuts widget SELECT to sub-millisecond indexed scans and decouples refresh latency',
      () async {
        final dbPath = tempDbPath('bench_10k.db');

        // 1. Seed a legacy unindexed 10,000-row v2 database across 3 feed types.
        final legacyDb = await openDatabase(
          dbPath,
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              create table $tableIllustPersist (
                $cid integer primary key autoincrement,
                $cillust_id integer not null,
                $cuser_id integer not null,
                $cpicture_url text not null,
                $ctype text not null,
                $ctitle text,
                $clarge_url text,
                $coriginal_url text,
                $cuser_name text,
                $ctime integer not null
              )
            ''');
          },
        );

        const types = <String>['recom', 'rank', 'follow_illust'];
        await legacyDb.transaction((txn) async {
          final batch = txn.batch();
          for (var i = 0; i < 10000; i++) {
            final type = types[i % types.length];
            final illustId = (i % 500) + 1;
            batch.insert(tableIllustPersist, <String, Object?>{
              cillust_id: illustId,
              cuser_id: illustId * 10,
              cpicture_url: 'https://example.com/$illustId/m.jpg',
              ctype: type,
              ctitle: 'Illust $illustId',
              clarge_url: 'https://example.com/$illustId/l.jpg',
              coriginal_url: 'https://example.com/$illustId/o.jpg',
              cuser_name: 'User $illustId',
              ctime: 1700000000 + i,
            });
          }
          await batch.commit(noResult: true);
        });

        const queryIterations = 50;
        const widgetQuery =
            'SELECT * FROM glanceillustpersist WHERE type = ? ORDER BY RANDOM() LIMIT 1';

        // Warm up & measure BEFORE (10,000 unindexed rows).
        await legacyDb.rawQuery(widgetQuery, <Object?>['recom']);
        final beforeWatch = Stopwatch()..start();
        for (var i = 0; i < queryIterations; i++) {
          await legacyDb.rawQuery(widgetQuery, <Object?>['recom']);
        }
        beforeWatch.stop();
        final beforeAvgUs = beforeWatch.elapsedMicroseconds / queryIterations;

        // Measure BEFORE blocking refresh overhead (reopen + 30-row insert).
        await legacyDb.close();
        final blockingWatch = Stopwatch()..start();
        final reopened = await openDatabase(dbPath, version: 2);
        final legacyBatch = reopened.batch();
        for (var i = 0; i < 30; i++) {
          legacyBatch.insert(tableIllustPersist, <String, Object?>{
            cillust_id: 9000 + i,
            cuser_id: i,
            cpicture_url: 'https://example.com/$i/m.jpg',
            ctype: 'recom',
            ctitle: 'Refresh $i',
            clarge_url: 'https://example.com/$i/l.jpg',
            coriginal_url: 'https://example.com/$i/o.jpg',
            cuser_name: 'User $i',
            ctime: 1800000000 + i,
          });
        }
        await legacyBatch.commit(noResult: true);
        blockingWatch.stop();
        final beforeRefreshSqliteUs = blockingWatch.elapsedMicroseconds;
        await reopened.close();

        // 2. Upgrade to v3 via GlanceIllustPersistProvider.
        final migrateWatch = Stopwatch()..start();
        final provider = track(GlanceIllustPersistProvider());
        await provider.open(path: dbPath);
        migrateWatch.stop();

        final totalAfterRows =
            (await provider.db.rawQuery(
                  'SELECT COUNT(*) AS cnt FROM $tableIllustPersist',
                )).first['cnt']
                as int;
        expect(totalAfterRows, 300);

        // Warm up & measure AFTER (bounded 100/type indexed rows).
        await provider.db.rawQuery(widgetQuery, <Object?>['recom']);
        final afterWatch = Stopwatch()..start();
        for (var i = 0; i < queryIterations; i++) {
          await provider.db.rawQuery(widgetQuery, <Object?>['recom']);
        }
        afterWatch.stop();
        final afterAvgUs = afterWatch.elapsedMicroseconds / queryIterations;

        // Measure AFTER LightingStore.fetch() completion time (non-blocking).
        final store = LightingStore(
          ApiForceSource(
            glanceKey: 'recom',
            futureGet: (force) async => Response<Map<String, dynamic>>(
              requestOptions: RequestOptions(path: '/recom'),
              data: <String, dynamic>{
                'illusts': List<Map<String, dynamic>>.generate(
                  30,
                  (i) => _illustJson(id: 20000 + i, userId: i + 1),
                ),
                'next_url': null,
              },
            ),
          ),
        );
        store.glanceIllustPersistProvider = provider;
        final afterRefreshWatch = Stopwatch()..start();
        final ok = await store.fetch();
        afterRefreshWatch.stop();
        expect(ok, isTrue);

        // Let background write enqueue and finish before teardown.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await provider.getLikeIllusts('recom');

        // ignore: avoid_print
        print(
          'Glance 10k benchmark: '
          'widget SELECT before=${beforeAvgUs.toStringAsFixed(1)}us, '
          'after=${afterAvgUs.toStringAsFixed(1)}us, '
          'rowsAfter=$totalAfterRows, '
          'migration=${migrateWatch.elapsedMilliseconds}ms, '
          'beforeBlockingSqlite=${beforeRefreshSqliteUs}us, '
          'afterFetchTotal=${afterRefreshWatch.elapsedMicroseconds}us',
        );

        // Sub-millisecond indexed widget query (< 1000us) and faster than unindexed 10k scan.
        expect(afterAvgUs, lessThan(1000.0));
        expect(afterAvgUs, lessThan(beforeAvgUs));
      },
    );
  });
}
