import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/models/illust_persist.dart';
import 'package:pixez/models/novel_persist.dart';
import 'package:pixez/models/novel_recom_response.dart' as novel_model;
import 'package:pixez/page/novel/history/novel_history_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _CountingNovelPersistProvider extends NovelPersistProvider {
  final String dbPath;
  int getAllAccountCalls = 0;
  int getPageCalls = 0;
  int insertCalls = 0;
  int deleteCalls = 0;

  _CountingNovelPersistProvider(this.dbPath);

  @override
  Future<void> open({String? path}) => super.open(path: path ?? dbPath);

  @override
  Future<List<NovelPersist>> getAllAccount() {
    getAllAccountCalls++;
    return super.getAllAccount();
  }

  @override
  Future<List<NovelPersist>> getPage({
    int limit = NovelPersistProvider.defaultPageSize,
    int? beforeTime,
    int? beforeId,
  }) {
    getPageCalls++;
    return super.getPage(
      limit: limit,
      beforeTime: beforeTime,
      beforeId: beforeId,
    );
  }

  @override
  Future<NovelPersist> insert(NovelPersist todo) {
    insertCalls++;
    return super.insert(todo);
  }

  @override
  Future<int> delete(int id) {
    deleteCalls++;
    return super.delete(id);
  }
}

novel_model.Novel _makeNovel(int id, {String? title, String? author}) {
  return novel_model.Novel(
    id: id,
    title: title ?? 'Novel $id',
    caption: '',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: novel_model.ImageUrls(
      squareMedium: 'https://example.com/n/$id.jpg',
      medium: 'https://example.com/n/$id.jpg',
      large: 'https://example.com/n/$id.jpg',
    ),
    createDate: DateTime.fromMillisecondsSinceEpoch(1700000000000),
    tags: const [],
    pageCount: 1,
    textLength: 1000,
    user: novel_model.User(
      id: id * 10,
      name: author ?? 'Author $id',
      account: 'author_$id',
      profileImageUrls: novel_model.ProfileImageUrls(
        medium: 'https://example.com/u/$id.jpg',
      ),
      isFollowed: false,
    ),
    series: novel_model.Series(),
    isBookmarked: false,
    totalBookmarks: 0,
    totalView: 0,
    visible: true,
    totalComments: 0,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 0,
  );
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_history_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String tempDbPath(String name) => p.join(tempDir.path, name);

  group('Schema migrations & deduplication', () {
    test(
      'illustpersist.db upgrades from v1 to v3 with deduplication and indexes',
      () async {
        final dbPath = tempDbPath('illust_v1.db');
        final legacyDb = await openDatabase(
          dbPath,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE illustpersist (
                id integer primary key autoincrement,
                illust_id integer not null,
                user_id integer not null,
                picture_url text not null,
                time integer not null
              )
            ''');
          },
        );

        // Seed duplicate illust_id=100 (different times) and illust_id=200 (same time, different ids).
        await legacyDb.insert('illustpersist', {
          'illust_id': 100,
          'user_id': 1,
          'picture_url': 'old_url',
          'time': 1000,
        });
        await legacyDb.insert('illustpersist', {
          'illust_id': 100,
          'user_id': 1,
          'picture_url': 'newest_url',
          'time': 2000,
        });
        await legacyDb.insert('illustpersist', {
          'illust_id': 200,
          'user_id': 2,
          'picture_url': 'same_time_lower_id',
          'time': 3000,
        });
        await legacyDb.insert('illustpersist', {
          'illust_id': 200,
          'user_id': 2,
          'picture_url': 'same_time_higher_id',
          'time': 3000,
        });
        await legacyDb.close();

        final provider = IllustPersistProvider();
        await provider.open(path: dbPath);

        final all = await provider.getAllAccount();
        expect(all.length, 2);

        final r100 = await provider.getAccount(100);
        expect(r100, isNotNull);
        expect(r100!.pictureUrl, 'newest_url');
        expect(r100.time, 2000);

        final r200 = await provider.getAccount(200);
        expect(r200, isNotNull);
        expect(r200!.pictureUrl, 'same_time_higher_id');
        expect(r200.time, 3000);

        final indexes = await provider.db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='illustpersist'",
        );
        final indexNames = indexes.map((r) => r['name'] as String).toSet();
        expect(indexNames, contains('idx_illustpersist_illust_id'));
        expect(indexNames, contains('idx_illustpersist_time'));

        await provider.close();
      },
    );

    test(
      'illustpersist.db upgrades from v2 to v3 with deduplication and indexes',
      () async {
        final dbPath = tempDbPath('illust_v2.db');
        final legacyDb = await openDatabase(
          dbPath,
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE illustpersist (
                id integer primary key autoincrement,
                illust_id integer not null,
                user_id integer not null,
                picture_url text not null,
                title text,
                user_name text,
                time integer not null
              )
            ''');
          },
        );

        await legacyDb.insert('illustpersist', {
          'illust_id': 42,
          'user_id': 7,
          'picture_url': 'u1',
          'title': 'old title',
          'user_name': 'author',
          'time': 500,
        });
        await legacyDb.insert('illustpersist', {
          'illust_id': 42,
          'user_id': 7,
          'picture_url': 'u2',
          'title': 'mid title',
          'user_name': 'author',
          'time': 900,
        });
        await legacyDb.insert('illustpersist', {
          'illust_id': 42,
          'user_id': 7,
          'picture_url': 'u3',
          'title': 'latest tie-break title',
          'user_name': 'author',
          'time': 900,
        });
        await legacyDb.close();

        final provider = IllustPersistProvider();
        await provider.open(path: dbPath);

        final all = await provider.getAllAccount();
        expect(all.length, 1);
        expect(all.first.title, 'latest tie-break title');
        expect(all.first.pictureUrl, 'u3');

        await provider.close();
      },
    );

    test(
      'Novelpersist.db upgrades from v1 to v2 with deduplication and indexes',
      () async {
        final dbPath = tempDbPath('novel_v1.db');
        final legacyDb = await openDatabase(
          dbPath,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE Novelpersist (
                id integer primary key autoincrement,
                novel_id integer not null,
                user_id integer not null,
                picture_url text not null,
                title text not null,
                user_name text not null,
                time integer not null
              )
            ''');
          },
        );

        await legacyDb.insert('Novelpersist', {
          'novel_id': 10,
          'user_id': 1,
          'picture_url': 'p1',
          'title': 'Old Novel',
          'user_name': 'Author',
          'time': 100,
        });
        await legacyDb.insert('Novelpersist', {
          'novel_id': 10,
          'user_id': 1,
          'picture_url': 'p2',
          'title': 'Newer Novel',
          'user_name': 'Author',
          'time': 200,
        });
        await legacyDb.insert('Novelpersist', {
          'novel_id': 20,
          'user_id': 2,
          'picture_url': 'p3',
          'title': 'Tie Lower',
          'user_name': 'Author 2',
          'time': 300,
        });
        await legacyDb.insert('Novelpersist', {
          'novel_id': 20,
          'user_id': 2,
          'picture_url': 'p4',
          'title': 'Tie Higher',
          'user_name': 'Author 2',
          'time': 300,
        });
        await legacyDb.close();

        final provider = NovelPersistProvider();
        await provider.open(path: dbPath);

        final all = await provider.getAllAccount();
        expect(all.length, 2);

        final n10 = await provider.getAccount(10);
        expect(n10, isNotNull);
        expect(n10!.title, 'Newer Novel');

        final n20 = await provider.getAccount(20);
        expect(n20, isNotNull);
        expect(n20!.title, 'Tie Higher');

        final indexes = await provider.db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='Novelpersist'",
        );
        final indexNames = indexes.map((r) => r['name'] as String).toSet();
        expect(indexNames, contains('idx_novelpersist_novel_id'));
        expect(indexNames, contains('idx_novelpersist_time'));

        await provider.close();
      },
    );

    test('open() reuses an already-open Database handle', () async {
      final illustProvider = IllustPersistProvider();
      await illustProvider.open(path: tempDbPath('reuse_illust.db'));
      final db1 = illustProvider.db;
      await illustProvider.open(path: tempDbPath('reuse_illust.db'));
      expect(identical(illustProvider.db, db1), isTrue);
      await illustProvider.close();

      final novelProvider = NovelPersistProvider();
      await novelProvider.open(path: tempDbPath('reuse_novel.db'));
      final ndb1 = novelProvider.db;
      await novelProvider.open(path: tempDbPath('reuse_novel.db'));
      expect(identical(novelProvider.db, ndb1), isTrue);
      await novelProvider.close();
    });
  });

  group('EXPLAIN QUERY PLAN regressions', () {
    void assertIndexedPlan(
      List<Map<String, Object?>> plan, {
      required String label,
      bool requireSearch = true,
    }) {
      final details = plan
          .map((row) => (row['detail'] ?? '').toString())
          .toList();
      final joined = details.join('\n');
      expect(
        joined.contains('USE TEMP B-TREE FOR ORDER BY'),
        isFalse,
        reason: '$label fell back to temp B-tree sort:\n$joined',
      );
      for (final d in details) {
        final isUnindexedScan =
            d.startsWith('SCAN ') && !d.contains('USING INDEX');
        expect(
          isUnindexedScan,
          isFalse,
          reason: '$label fell back to full-table SCAN:\n$joined',
        );
      }
      if (requireSearch) {
        expect(
          details.any((d) => d.contains('SEARCH ') && d.contains('USING INDEX')),
          isTrue,
          reason: '$label did not use indexed SEARCH:\n$joined',
        );
      }
    }

    test('illustpersist queries use indexes without temp B-tree', () async {
      final provider = IllustPersistProvider();
      await provider.open(path: tempDbPath('plan_illust.db'));

      final getAccountPlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT id, illust_id, user_id, picture_url, time, user_name, title '
        'FROM illustpersist WHERE illust_id = ?',
        [123],
      );
      assertIndexedPlan(getAccountPlan, label: 'illustpersist.getAccount');

      final deletePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN DELETE FROM illustpersist WHERE illust_id = ?',
        [123],
      );
      assertIndexedPlan(deletePlan, label: 'illustpersist.delete');

      final firstPagePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT id, illust_id, user_id, picture_url, time, user_name, title '
        'FROM illustpersist ORDER BY time DESC, id DESC LIMIT 50',
      );
      assertIndexedPlan(
        firstPagePlan,
        label: 'illustpersist.getPage(first)',
        requireSearch: false,
      );
      expect(
        firstPagePlan.any(
          (r) => r['detail'].toString().contains('idx_illustpersist_time'),
        ),
        isTrue,
      );

      final nextPagePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT id, illust_id, user_id, picture_url, time, user_name, title '
        'FROM illustpersist WHERE time <= ? AND ((time < ?) OR (time = ? AND id < ?)) '
        'ORDER BY time DESC, id DESC LIMIT 50',
        [1000, 1000, 1000, 50],
      );
      assertIndexedPlan(nextPagePlan, label: 'illustpersist.getPage(cursor)');

      final upsertPlan = await provider.db.rawQuery(
        '''
        EXPLAIN QUERY PLAN
        INSERT INTO illustpersist (illust_id, user_id, picture_url, title, user_name, time)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(illust_id) DO UPDATE SET
          user_id = excluded.user_id,
          picture_url = excluded.picture_url,
          title = excluded.title,
          user_name = excluded.user_name,
          time = excluded.time
        ''',
        [1, 2, 'u', 't', 'n', 100],
      );
      assertIndexedPlan(
        upsertPlan,
        label: 'illustpersist.upsert',
        requireSearch: false,
      );

      await provider.close();
    });

    test('Novelpersist queries use indexes without temp B-tree', () async {
      final provider = NovelPersistProvider();
      await provider.open(path: tempDbPath('plan_novel.db'));

      final getAccountPlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT id, novel_id, user_id, picture_url, time, title, user_name '
        'FROM Novelpersist WHERE novel_id = ?',
        [123],
      );
      assertIndexedPlan(getAccountPlan, label: 'Novelpersist.getAccount');

      final deletePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN DELETE FROM Novelpersist WHERE novel_id = ?',
        [123],
      );
      assertIndexedPlan(deletePlan, label: 'Novelpersist.delete');

      final firstPagePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT id, novel_id, user_id, picture_url, time, title, user_name '
        'FROM Novelpersist ORDER BY time DESC, id DESC LIMIT 50',
      );
      assertIndexedPlan(
        firstPagePlan,
        label: 'Novelpersist.getPage(first)',
        requireSearch: false,
      );
      expect(
        firstPagePlan.any(
          (r) => r['detail'].toString().contains('idx_novelpersist_time'),
        ),
        isTrue,
      );

      final nextPagePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT id, novel_id, user_id, picture_url, time, title, user_name '
        'FROM Novelpersist WHERE time <= ? AND ((time < ?) OR (time = ? AND id < ?)) '
        'ORDER BY time DESC, id DESC LIMIT 50',
        [1000, 1000, 1000, 50],
      );
      assertIndexedPlan(nextPagePlan, label: 'Novelpersist.getPage(cursor)');

      final upsertPlan = await provider.db.rawQuery(
        '''
        EXPLAIN QUERY PLAN
        INSERT INTO Novelpersist (novel_id, user_id, picture_url, title, user_name, time)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(novel_id) DO UPDATE SET
          user_id = excluded.user_id,
          picture_url = excluded.picture_url,
          title = excluded.title,
          user_name = excluded.user_name,
          time = excluded.time
        ''',
        [1, 2, 'u', 't', 'n', 100],
      );
      assertIndexedPlan(
        upsertPlan,
        label: 'Novelpersist.upsert',
        requireSearch: false,
      );

      await provider.close();
    });
  });

  group('Keyset pagination & batch upsert', () {
    test(
      'IllustPersistProvider getPage and searchPage paginate without duplicates or gaps including same-ms timestamps',
      () async {
        final provider = IllustPersistProvider();
        await provider.open(path: tempDbPath('paginate_illust.db'));

        // Create 135 rows where every group of 5 shares the exact same millisecond timestamp.
        final items = List.generate(135, (i) {
          final isMatch = i % 3 == 0;
          return IllustPersist(
            illustId: 1000 + i,
            userId: 50 + (i % 10),
            pictureUrl: 'https://example.com/$i.jpg',
            title: isMatch ? 'Sunset Landscape $i' : 'Portrait $i',
            userName: i % 5 == 0 ? 'AlphaArtist' : 'OtherArtist',
            time: 1700000000000 + (i ~/ 5) * 1000,
          );
        });
        await provider.insertAll(items);

        // Paginate all rows in pages of 23 (non-divisor of 5 and 135 to stress timestamp boundaries).
        final collected = <IllustPersist>[];
        int? cursorTime;
        int? cursorId;
        while (true) {
          final page = await provider.getPage(
            limit: 23,
            beforeTime: cursorTime,
            beforeId: cursorId,
          );
          if (page.isEmpty) break;
          collected.addAll(page);
          cursorTime = page.last.time;
          cursorId = page.last.id;
          if (page.length < 23) break;
        }

        expect(collected.length, 135);
        expect(collected.map((e) => e.illustId).toSet().length, 135);
        for (int i = 1; i < collected.length; i++) {
          final prev = collected[i - 1];
          final curr = collected[i];
          final ordered =
              prev.time > curr.time ||
              (prev.time == curr.time && prev.id! > curr.id!);
          expect(ordered, isTrue, reason: 'Out of order at index $i');
        }

        // Paginate searchPage("Sunset") in pages of 11.
        final searched = <IllustPersist>[];
        cursorTime = null;
        cursorId = null;
        while (true) {
          final page = await provider.searchPage(
            'Sunset',
            limit: 11,
            beforeTime: cursorTime,
            beforeId: cursorId,
          );
          if (page.isEmpty) break;
          searched.addAll(page);
          cursorTime = page.last.time;
          cursorId = page.last.id;
          if (page.length < 11) break;
        }

        final expectedCount = items
            .where((e) => e.title!.contains('Sunset'))
            .length;
        expect(searched.length, expectedCount);
        expect(searched.map((e) => e.illustId).toSet().length, expectedCount);
        for (int i = 1; i < searched.length; i++) {
          final prev = searched[i - 1];
          final curr = searched[i];
          final ordered =
              prev.time > curr.time ||
              (prev.time == curr.time && prev.id! > curr.id!);
          expect(ordered, isTrue);
        }

        await provider.close();
      },
    );

    test(
      'NovelPersistProvider getPage and insertAll paginate without duplicates or gaps including same-ms timestamps',
      () async {
        final provider = NovelPersistProvider();
        await provider.open(path: tempDbPath('paginate_novel.db'));

        final items = List.generate(120, (i) {
          return NovelPersist(
            novelId: 2000 + i,
            userId: 10 + (i % 5),
            pictureUrl: 'https://example.com/n/$i.jpg',
            title: 'Novel Title $i',
            userName: 'Author ${i % 4}',
            time: 1700000000000 + (i ~/ 4) * 500,
          );
        });
        await provider.insertAll(items);

        final collected = <NovelPersist>[];
        int? cursorTime;
        int? cursorId;
        while (true) {
          final page = await provider.getPage(
            limit: 17,
            beforeTime: cursorTime,
            beforeId: cursorId,
          );
          if (page.isEmpty) break;
          collected.addAll(page);
          cursorTime = page.last.time;
          cursorId = page.last.id;
          if (page.length < 17) break;
        }

        expect(collected.length, 120);
        expect(collected.map((e) => e.novelId).toSet().length, 120);
        for (int i = 1; i < collected.length; i++) {
          final prev = collected[i - 1];
          final curr = collected[i];
          final ordered =
              prev.time > curr.time ||
              (prev.time == curr.time && prev.id! > curr.id!);
          expect(ordered, isTrue);
        }

        await provider.close();
      },
    );
  });

  group('NovelHistoryStore incremental updates & pagination', () {
    test(
      'insert executes 0 getAllAccount() calls and keeps data newest-first & deduplicated',
      () async {
        final dbPath = tempDbPath('novel_store.db');
        final countingProvider = _CountingNovelPersistProvider(dbPath);
        final store = NovelHistoryStore()
          ..novelPersistProvider = countingProvider;

        // Seed 65 novels directly into DB.
        await countingProvider.open();
        await countingProvider.insertAll(
          List.generate(65, (i) {
            return NovelPersist(
              novelId: i + 1,
              userId: 100 + i,
              pictureUrl: 'https://example.com/$i.jpg',
              title: 'Seeded Novel ${i + 1}',
              userName: 'Author',
              time: 1000 + i,
            );
          }),
        );

        await store.fetch();
        expect(store.data.length, 50);
        expect(store.hasMore, isTrue);
        expect(countingProvider.getAllAccountCalls, 0);
        expect(countingProvider.getPageCalls, 1);

        // Insert a brand-new novel -> 0 getAllAccount() and 0 additional getPage() calls.
        await store.insert(_makeNovel(999, title: 'Brand New Novel'));
        expect(countingProvider.getAllAccountCalls, 0);
        expect(countingProvider.getPageCalls, 1);
        expect(store.data.first.novelId, 999);
        expect(store.data.first.title, 'Brand New Novel');
        expect(store.data.length, 51);

        // Re-insert an existing novel (novelId=60) -> deduplicated and moved to index 0.
        await store.insert(_makeNovel(60, title: 'Updated Novel 60'));
        expect(countingProvider.getAllAccountCalls, 0);
        expect(countingProvider.getPageCalls, 1);
        expect(store.data.first.novelId, 60);
        expect(store.data.first.title, 'Updated Novel 60');
        expect(store.data.where((e) => e.novelId == 60).length, 1);
        expect(store.data.length, 51);

        // Incremental delete -> 0 getAllAccount() and 0 additional getPage() calls.
        await store.delete(999);
        expect(countingProvider.getAllAccountCalls, 0);
        expect(countingProvider.getPageCalls, 1);
        expect(store.data.any((e) => e.novelId == 999), isFalse);
        expect(store.data.length, 50);

        // Load second page -> remaining 15 seeded rows.
        await store.loadMore();
        expect(store.data.length, 65);
        expect(store.hasMore, isFalse);
        expect(countingProvider.getAllAccountCalls, 0);

        await countingProvider.close();
      },
    );
  });

  group('Benchmark (10,000 rows before vs after)', () {
    test(
      'records before-and-after timings for insert, delete, getPage(50), and 1,000-row import',
      () async {
        const seedCount = 10000;
        const importCount = 1000;

        // --- Legacy unindexed Illust DB ---
        final legacyIllustPath = tempDbPath('bench_legacy_illust.db');
        final legacyIllustDb = await openDatabase(
          legacyIllustPath,
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE illustpersist (
                id integer primary key autoincrement,
                illust_id integer not null,
                user_id integer not null,
                picture_url text not null,
                title text,
                user_name text,
                time integer not null
              )
            ''');
          },
        );
        await legacyIllustDb.transaction((txn) async {
          final batch = txn.batch();
          for (int i = 0; i < seedCount; i++) {
            batch.insert('illustpersist', {
              'illust_id': i + 1,
              'user_id': i % 100,
              'picture_url': 'https://example.com/$i.jpg',
              'title': 'Title $i',
              'user_name': 'User ${i % 50}',
              'time': 1700000000000 + i,
            });
          }
          await batch.commit(noResult: true);
        });

        final legacyIllustInsertSw = Stopwatch()..start();
        final existing = await legacyIllustDb.query(
          'illustpersist',
          columns: ['id', 'illust_id', 'user_id', 'picture_url', 'time'],
          where: 'illust_id = ?',
          whereArgs: [5000],
        );
        await legacyIllustDb.insert('illustpersist', {
          if (existing.isNotEmpty) 'id': existing.first['id'],
          'illust_id': 5000,
          'user_id': 1,
          'picture_url': 'https://example.com/updated.jpg',
          'title': 'Updated',
          'user_name': 'User',
          'time': 1700000099999,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        legacyIllustInsertSw.stop();

        final legacyIllustDeleteSw = Stopwatch()..start();
        await legacyIllustDb.delete(
          'illustpersist',
          where: 'illust_id = ?',
          whereArgs: [7500],
        );
        legacyIllustDeleteSw.stop();

        final legacyIllustLoadSw = Stopwatch()..start();
        final legacyIllustAll = await legacyIllustDb.query(
          'illustpersist',
          orderBy: 'time',
        );
        legacyIllustLoadSw.stop();
        expect(legacyIllustAll.length, seedCount - 1);

        final legacyIllustImportSw = Stopwatch()..start();
        for (int i = 0; i < importCount; i++) {
          final id = 20000 + i;
          final found = await legacyIllustDb.query(
            'illustpersist',
            columns: ['id'],
            where: 'illust_id = ?',
            whereArgs: [id],
          );
          await legacyIllustDb.insert('illustpersist', {
            if (found.isNotEmpty) 'id': found.first['id'],
            'illust_id': id,
            'user_id': 1,
            'picture_url': 'https://example.com/$id.jpg',
            'title': 'Import $id',
            'user_name': 'User',
            'time': 1700000100000 + i,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        legacyIllustImportSw.stop();
        await legacyIllustDb.close();

        // --- Indexed IllustPersistProvider (v3) ---
        final illustProvider = IllustPersistProvider();
        await illustProvider.open(path: tempDbPath('bench_v3_illust.db'));
        await illustProvider.insertAll(
          List.generate(seedCount, (i) {
            return IllustPersist(
              illustId: i + 1,
              userId: i % 100,
              pictureUrl: 'https://example.com/$i.jpg',
              title: 'Title $i',
              userName: 'User ${i % 50}',
              time: 1700000000000 + i,
            );
          }),
        );

        final newIllustInsertSw = Stopwatch()..start();
        await illustProvider.insert(
          IllustPersist(
            illustId: 5000,
            userId: 1,
            pictureUrl: 'https://example.com/updated.jpg',
            title: 'Updated',
            userName: 'User',
            time: 1700000099999,
          ),
        );
        newIllustInsertSw.stop();

        final newIllustDeleteSw = Stopwatch()..start();
        await illustProvider.delete(7500);
        newIllustDeleteSw.stop();

        final newIllustPageSw = Stopwatch()..start();
        final illustPage = await illustProvider.getPage(limit: 50);
        newIllustPageSw.stop();
        expect(illustPage.length, 50);

        final illustImportItems = List.generate(importCount, (i) {
          final id = 20000 + i;
          return IllustPersist(
            illustId: id,
            userId: 1,
            pictureUrl: 'https://example.com/$id.jpg',
            title: 'Import $id',
            userName: 'User',
            time: 1700000100000 + i,
          );
        });
        final newIllustImportSw = Stopwatch()..start();
        await illustProvider.insertAll(illustImportItems);
        newIllustImportSw.stop();
        await illustProvider.close();

        // --- Legacy unindexed Novel DB ---
        final legacyNovelPath = tempDbPath('bench_legacy_novel.db');
        final legacyNovelDb = await openDatabase(
          legacyNovelPath,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE Novelpersist (
                id integer primary key autoincrement,
                novel_id integer not null,
                user_id integer not null,
                picture_url text not null,
                title text not null,
                user_name text not null,
                time integer not null
              )
            ''');
          },
        );
        await legacyNovelDb.transaction((txn) async {
          final batch = txn.batch();
          for (int i = 0; i < seedCount; i++) {
            batch.insert('Novelpersist', {
              'novel_id': i + 1,
              'user_id': i % 100,
              'picture_url': 'https://example.com/n/$i.jpg',
              'title': 'Novel $i',
              'user_name': 'Author ${i % 50}',
              'time': 1700000000000 + i,
            });
          }
          await batch.commit(noResult: true);
        });

        final legacyNovelInsertSw = Stopwatch()..start();
        final existingNovel = await legacyNovelDb.query(
          'Novelpersist',
          columns: ['id'],
          where: 'novel_id = ?',
          whereArgs: [5000],
        );
        await legacyNovelDb.insert('Novelpersist', {
          if (existingNovel.isNotEmpty) 'id': existingNovel.first['id'],
          'novel_id': 5000,
          'user_id': 1,
          'picture_url': 'https://example.com/n/updated.jpg',
          'title': 'Updated Novel',
          'user_name': 'Author',
          'time': 1700000099999,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        legacyNovelInsertSw.stop();

        final legacyNovelDeleteSw = Stopwatch()..start();
        await legacyNovelDb.delete(
          'Novelpersist',
          where: 'novel_id = ?',
          whereArgs: [7500],
        );
        legacyNovelDeleteSw.stop();

        final legacyNovelLoadSw = Stopwatch()..start();
        final legacyNovelAll = await legacyNovelDb.query(
          'Novelpersist',
          orderBy: 'time DESC',
        );
        legacyNovelLoadSw.stop();
        expect(legacyNovelAll.length, seedCount - 1);

        final legacyNovelImportSw = Stopwatch()..start();
        for (int i = 0; i < importCount; i++) {
          final id = 20000 + i;
          final found = await legacyNovelDb.query(
            'Novelpersist',
            columns: ['id'],
            where: 'novel_id = ?',
            whereArgs: [id],
          );
          await legacyNovelDb.insert('Novelpersist', {
            if (found.isNotEmpty) 'id': found.first['id'],
            'novel_id': id,
            'user_id': 1,
            'picture_url': 'https://example.com/n/$id.jpg',
            'title': 'Import Novel $id',
            'user_name': 'Author',
            'time': 1700000100000 + i,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        legacyNovelImportSw.stop();
        await legacyNovelDb.close();

        // --- Indexed NovelPersistProvider (v2) ---
        final novelProvider = NovelPersistProvider();
        await novelProvider.open(path: tempDbPath('bench_v2_novel.db'));
        await novelProvider.insertAll(
          List.generate(seedCount, (i) {
            return NovelPersist(
              novelId: i + 1,
              userId: i % 100,
              pictureUrl: 'https://example.com/n/$i.jpg',
              title: 'Novel $i',
              userName: 'Author ${i % 50}',
              time: 1700000000000 + i,
            );
          }),
        );

        final newNovelInsertSw = Stopwatch()..start();
        await novelProvider.insert(
          NovelPersist(
            novelId: 5000,
            userId: 1,
            pictureUrl: 'https://example.com/n/updated.jpg',
            title: 'Updated Novel',
            userName: 'Author',
            time: 1700000099999,
          ),
        );
        newNovelInsertSw.stop();

        final newNovelDeleteSw = Stopwatch()..start();
        await novelProvider.delete(7500);
        newNovelDeleteSw.stop();

        final newNovelPageSw = Stopwatch()..start();
        final novelPage = await novelProvider.getPage(limit: 50);
        newNovelPageSw.stop();
        expect(novelPage.length, 50);

        final novelImportItems = List.generate(importCount, (i) {
          final id = 20000 + i;
          return NovelPersist(
            novelId: id,
            userId: 1,
            pictureUrl: 'https://example.com/n/$id.jpg',
            title: 'Import Novel $id',
            userName: 'Author',
            time: 1700000100000 + i,
          );
        });
        final newNovelImportSw = Stopwatch()..start();
        await novelProvider.insertAll(novelImportItems);
        newNovelImportSw.stop();
        await novelProvider.close();

        // Print benchmark summary for inspection.
        // ignore: avoid_print
        print(
          '=== Benchmark (10,000 seeded rows) ===\n'
          'Illust insert:  legacy=${legacyIllustInsertSw.elapsedMicroseconds}us  indexed=${newIllustInsertSw.elapsedMicroseconds}us\n'
          'Illust delete:  legacy=${legacyIllustDeleteSw.elapsedMicroseconds}us  indexed=${newIllustDeleteSw.elapsedMicroseconds}us\n'
          'Illust load:    legacy(all)=${legacyIllustLoadSw.elapsedMicroseconds}us  indexed(page 50)=${newIllustPageSw.elapsedMicroseconds}us\n'
          'Illust import(1k): legacy=${legacyIllustImportSw.elapsedMilliseconds}ms  indexed(batch)=${newIllustImportSw.elapsedMilliseconds}ms\n'
          'Novel  insert:  legacy=${legacyNovelInsertSw.elapsedMicroseconds}us  indexed=${newNovelInsertSw.elapsedMicroseconds}us\n'
          'Novel  delete:  legacy=${legacyNovelDeleteSw.elapsedMicroseconds}us  indexed=${newNovelDeleteSw.elapsedMicroseconds}us\n'
          'Novel  load:    legacy(all)=${legacyNovelLoadSw.elapsedMicroseconds}us  indexed(page 50)=${newNovelPageSw.elapsedMicroseconds}us\n'
          'Novel  import(1k): legacy=${legacyNovelImportSw.elapsedMilliseconds}ms  indexed(batch)=${newNovelImportSw.elapsedMilliseconds}ms',
        );

        // Sanity assertions: batched import should be dramatically faster than unbatched loop.
        expect(
          newIllustImportSw.elapsedMilliseconds,
          lessThan(legacyIllustImportSw.elapsedMilliseconds),
        );
        expect(
          newNovelImportSw.elapsedMilliseconds,
          lessThan(legacyNovelImportSw.elapsedMilliseconds),
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}
