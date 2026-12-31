import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:path/path.dart' as p;
import 'package:pixez/constants.dart';
import 'package:pixez/models/export_tag_history_data.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/store/tag_history_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _CountingTagsPersistProvider extends TagsPersistProvider {
  final String dbPath;
  final Duration? openDelay;
  int openCalls = 0;
  int openDatabaseCalls = 0;
  int replaceTagCalls = 0;
  int insertCalls = 0;
  int insertAllCalls = 0;
  int getAllAccountCalls = 0;
  int deleteCalls = 0;
  int deleteAllCalls = 0;

  _CountingTagsPersistProvider(this.dbPath, {this.openDelay});

  void resetCounts() {
    openCalls = 0;
    openDatabaseCalls = 0;
    replaceTagCalls = 0;
    insertCalls = 0;
    insertAllCalls = 0;
    getAllAccountCalls = 0;
    deleteCalls = 0;
    deleteAllCalls = 0;
  }

  @override
  Future<void> open({String? path}) {
    openCalls++;
    return super.open(path: path ?? dbPath);
  }

  @override
  Future<Database> openDatabaseFile(
    String dbPath, {
    required int version,
    required OnDatabaseCreateFn onCreate,
    required OnDatabaseVersionChangeFn onUpgrade,
  }) async {
    openDatabaseCalls++;
    if (openDelay != null) {
      await Future<void>.delayed(openDelay!);
    }
    return super.openDatabaseFile(
      dbPath,
      version: version,
      onCreate: onCreate,
      onUpgrade: onUpgrade,
    );
  }

  @override
  Future<TagsPersist> replaceTag(TagsPersist tag) {
    replaceTagCalls++;
    return super.replaceTag(tag);
  }

  @override
  Future<TagsPersist> insert(TagsPersist tag) {
    insertCalls++;
    return super.insert(tag);
  }

  @override
  Future<void> insertAll(List<TagsPersist> tags) {
    insertAllCalls++;
    return super.insertAll(tags);
  }

  @override
  Future<List<TagsPersist>> getAllAccount() {
    getAllAccountCalls++;
    return super.getAllAccount();
  }

  @override
  Future<int> delete(int id) {
    deleteCalls++;
    return super.delete(id);
  }

  @override
  Future<int> deleteAll({int type = 0}) {
    deleteAllCalls++;
    return super.deleteAll(type: type);
  }
}

TagsPersist _makeTag(
  String name, {
  String? translatedName,
  int? type = 0,
  int? id,
}) {
  final tag = TagsPersist(
    id: id,
    name: name,
    translatedName: translatedName ?? 'tr_$name',
  );
  tag.type = type;
  return tag;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late int originalConstantsType;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_tag_history_test_');
    originalConstantsType = Constants.type;
    Constants.type = 0;
  });

  tearDown(() async {
    Constants.type = originalConstantsType;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('dev.flutter.pigeon.pixez_saf.SafApi.openFile', null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String tempDbPath(String fileName) => p.join(tempDir.path, fileName);

  group('TagsPersistProvider open() caching and coalescing', () {
    test('sequential open() calls reuse the same Database handle until close()', () async {
      final dbPath = tempDbPath('sequential_open.db');
      final provider = _CountingTagsPersistProvider(dbPath);

      await provider.open();
      final db1 = provider.db;
      expect(provider.openDatabaseCalls, 1);
      expect(provider.isOpen, isTrue);

      await provider.open();
      await provider.open();
      expect(identical(provider.db, db1), isTrue);
      expect(provider.openDatabaseCalls, 1);

      await provider.close();
      expect(provider.isOpen, isFalse);

      await provider.open();
      expect(provider.openDatabaseCalls, 2);
      expect(identical(provider.db, db1), isFalse);
      expect(provider.isOpen, isTrue);

      await provider.close();
    });

    test('concurrent open() calls coalesce into a single openDatabase() call', () async {
      final dbPath = tempDbPath('concurrent_open.db');
      final provider = _CountingTagsPersistProvider(
        dbPath,
        openDelay: const Duration(milliseconds: 30),
      );

      await Future.wait([
        provider.open(),
        provider.open(),
        provider.open(),
        provider.open(),
      ]);

      expect(provider.openCalls, 4);
      expect(provider.openDatabaseCalls, 1);
      expect(provider.isOpen, isTrue);

      final dbHandle = provider.db;
      await provider.open();
      expect(identical(provider.db, dbHandle), isTrue);
      expect(provider.openDatabaseCalls, 1);

      await provider.close();
    });
  });

  group('Schema v3 creation and migrations', () {
    test('fresh v3 database creates idx_tag_name_type and idx_tag_type_id', () async {
      final provider = TagsPersistProvider();
      await provider.open(path: tempDbPath('fresh_v3.db'));

      final indexes = await provider.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='tag'",
      );
      final indexNames = indexes.map((r) => r['name'] as String).toSet();
      expect(indexNames, contains('idx_tag_name_type'));
      expect(indexNames, contains('idx_tag_type_id'));

      final versionRows = await provider.db.rawQuery('PRAGMA user_version');
      expect(versionRows.first.values.first, 3);

      await provider.close();
    });

    test('v1 database upgrades cleanly to v3 with type column, indexes, and zero data loss', () async {
      final dbPath = tempDbPath('upgrade_v1.db');
      final v1Db = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
create table tag (
  _id integer primary key autoincrement,
  name text not null,
  translated_name text not null)
''');
        },
      );
      await v1Db.insert('tag', {'name': 'legacy_a', 'translated_name': 'Legacy A'});
      await v1Db.insert('tag', {'name': 'legacy_b', 'translated_name': 'Legacy B'});
      await v1Db.close();

      final provider = TagsPersistProvider();
      await provider.open(path: dbPath);

      final all = await provider.getAllAccount();
      expect(all.length, 2);
      expect(all.map((e) => e.name).toList(), ['legacy_b', 'legacy_a']);
      // Legacy rows with type IS NULL must remain untouched.
      expect(all.every((e) => e.type == null), isTrue);

      final indexes = await provider.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='tag'",
      );
      final indexNames = indexes.map((r) => r['name'] as String).toSet();
      expect(indexNames, contains('idx_tag_name_type'));
      expect(indexNames, contains('idx_tag_type_id'));

      await provider.close();
    });

    test('v2 database upgrades cleanly to v3 preserving null types and duplicates', () async {
      final dbPath = tempDbPath('upgrade_v2.db');
      final v2Db = await openDatabase(
        dbPath,
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
create table tag (
  _id integer primary key autoincrement,
  name text not null,
  translated_name text not null,
  type integer)
''');
        },
      );
      await v2Db.insert('tag', {'name': 'null_type_tag', 'translated_name': 'Null', 'type': null});
      await v2Db.insert('tag', {'name': 'illust_dup', 'translated_name': 'Old', 'type': 0});
      await v2Db.insert('tag', {'name': 'illust_dup', 'translated_name': 'New', 'type': 0});
      await v2Db.insert('tag', {'name': 'novel_tag', 'translated_name': 'Novel', 'type': 1});
      await v2Db.close();

      final provider = TagsPersistProvider();
      await provider.open(path: dbPath);

      final all = await provider.getAllAccount();
      expect(all.length, 4);
      final nullRow = all.singleWhere((e) => e.name == 'null_type_tag');
      expect(nullRow.type, isNull);
      expect(all.where((e) => e.name == 'illust_dup').length, 2);
      expect(all.singleWhere((e) => e.name == 'novel_tag').type, 1);

      final indexes = await provider.db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index' AND tbl_name='tag'",
      );
      final indexNames = indexes.map((r) => r['name'] as String).toSet();
      expect(indexNames, contains('idx_tag_name_type'));
      expect(indexNames, contains('idx_tag_type_id'));

      await provider.close();
    });
  });

  group('EXPLAIN QUERY PLAN regressions', () {
    void assertIndexedPlan(
      List<Map<String, Object?>> plan, {
      required String label,
      required String expectedIndex,
    }) {
      final details = plan.map((row) => (row['detail'] ?? '').toString()).toList();
      final joined = details.join('\n');
      expect(
        joined.contains('USE TEMP B-TREE'),
        isFalse,
        reason: '$label fell back to temp B-tree:\n$joined',
      );
      for (final d in details) {
        final isUnindexedScan = d.startsWith('SCAN ') && !d.contains('USING INDEX');
        expect(
          isUnindexedScan,
          isFalse,
          reason: '$label fell back to full-table SCAN:\n$joined',
        );
      }
      expect(
        details.any((d) => d.contains('SEARCH ') && d.contains(expectedIndex)),
        isTrue,
        reason: '$label did not use $expectedIndex:\n$joined',
      );
    }

    test('delete by (name, type), deleteAll by type, and ordered type query use indexes', () async {
      final provider = TagsPersistProvider();
      await provider.open(path: tempDbPath('explain_plan.db'));

      final deleteByNameTypePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN DELETE FROM tag WHERE name = ? AND type = ?',
        ['landscape', 0],
      );
      assertIndexedPlan(
        deleteByNameTypePlan,
        label: 'replaceTag DELETE',
        expectedIndex: 'idx_tag_name_type',
      );

      final deleteAllByTypePlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN DELETE FROM tag WHERE type = ?',
        [0],
      );
      assertIndexedPlan(
        deleteAllByTypePlan,
        label: 'deleteAll DELETE',
        expectedIndex: 'idx_tag_type_id',
      );

      final selectByTypeOrderedPlan = await provider.db.rawQuery(
        'EXPLAIN QUERY PLAN SELECT _id, name, translated_name, type FROM tag WHERE type = ? ORDER BY _id DESC',
        [0],
      );
      assertIndexedPlan(
        selectByTypeOrderedPlan,
        label: 'SELECT by type ORDER BY _id DESC',
        expectedIndex: 'idx_tag_type_id',
      );

      await provider.close();
    });
  });

  group('TagHistoryStore incremental updates and counting provider regressions', () {
    test('insert(), delete(), and deleteAll() run 0 getAllAccount() and 0 extra open() calls', () async {
      final dbPath = tempDbPath('store_incremental.db');
      final counting = _CountingTagsPersistProvider(dbPath);
      final store = TagHistoryStore()..tagsPersistProvider = counting;

      // Seed initial tags (including illust type=0, novel type=1, and legacy type=null).
      await counting.open();
      await counting.db.insert('tag', {
        'name': 'legacy_null',
        'translated_name': 'Legacy Null',
        'type': null,
      });
      await counting.insertAll([
        _makeTag('alpha', type: 0),
        _makeTag('beta', type: 0),
        _makeTag('alpha', type: 1),
        _makeTag('novel_only', type: 1),
      ]);
      counting.resetCounts();

      // Initial fetch loads all 5 rows without re-opening the cached handle.
      await store.fetch();
      expect(counting.openCalls, 0);
      expect(counting.openDatabaseCalls, 0);
      expect(counting.getAllAccountCalls, 1);
      expect(store.tags.length, 5);
      counting.resetCounts();

      // 1. Insert brand new illust tag.
      Constants.type = 0;
      await store.insert(_makeTag('gamma', translatedName: 'Gamma'));
      expect(counting.openCalls, 0);
      expect(counting.openDatabaseCalls, 0);
      expect(counting.getAllAccountCalls, 0);
      expect(counting.replaceTagCalls, 1);
      expect(store.tags.first.name, 'gamma');
      expect(store.tags.first.type, 0);
      expect(store.tags.first.id, isNotNull);
      expect(store.tags.length, 6);

      // 2. Re-insert existing illust tag 'alpha' -> deduplicated, moved to index 0, novel 'alpha' untouched.
      final oldAlphaId = store.tags
          .singleWhere((e) => e.name == 'alpha' && e.type == 0)
          .id!;
      await store.insert(_makeTag('alpha', translatedName: 'Alpha Updated'));
      expect(counting.openCalls, 0);
      expect(counting.openDatabaseCalls, 0);
      expect(counting.getAllAccountCalls, 0);
      expect(counting.replaceTagCalls, 2);
      expect(store.tags.first.name, 'alpha');
      expect(store.tags.first.translatedName, 'Alpha Updated');
      expect(store.tags.first.id, greaterThan(oldAlphaId));
      expect(store.tags.where((e) => e.name == 'alpha' && e.type == 0).length, 1);
      expect(store.tags.where((e) => e.name == 'alpha' && e.type == 1).length, 1);
      expect(store.tags.length, 6);

      // Verify SQLite state matches in-memory list order (_id DESC).
      final dbRowsAfterInsert = await counting.db.query('tag', orderBy: '_id DESC');
      expect(
        dbRowsAfterInsert.map((r) => r['_id']).toList(),
        store.tags.map((t) => t.id).toList(),
      );

      // 3. Delete single tag by id -> 0 getAllAccount(), 0 open().
      final gammaId = store.tags.singleWhere((e) => e.name == 'gamma').id!;
      await store.delete(gammaId);
      expect(counting.openCalls, 0);
      expect(counting.openDatabaseCalls, 0);
      expect(counting.getAllAccountCalls, 0);
      expect(counting.deleteCalls, 1);
      expect(store.tags.any((e) => e.id == gammaId), isFalse);
      expect(store.tags.length, 5);

      // 4. deleteAll() for Constants.type = 0 -> removes only type == 0 rows, keeps type == 1 & type == null.
      Constants.type = 0;
      await store.deleteAll();
      expect(counting.openCalls, 0);
      expect(counting.openDatabaseCalls, 0);
      expect(counting.getAllAccountCalls, 0);
      expect(counting.deleteAllCalls, 1);
      expect(store.tags.where((e) => e.type == 0), isEmpty);
      expect(store.tags.where((e) => e.type == 1).length, 2);
      expect(store.tags.where((e) => e.type == null).length, 1);

      final dbRowsAfterDeleteAll = await counting.db.query('tag', orderBy: '_id DESC');
      expect(
        dbRowsAfterDeleteAll.map((r) => r['_id']).toList(),
        store.tags.map((t) => t.id).toList(),
      );

      await counting.close();
    });

    test('insertAll() commits in a single batched transaction and importData() deduplicates with <= 1 open()', () async {
      final dbPath = tempDbPath('store_import.db');
      final counting = _CountingTagsPersistProvider(dbPath);
      final store = TagHistoryStore()..tagsPersistProvider = counting;

      // Seed 2 existing rows directly in a separate connection so `counting` starts cold.
      final seedProvider = TagsPersistProvider();
      await seedProvider.open(path: dbPath);
      await seedProvider.insertAll([
        _makeTag('existing_illust', type: 0),
        _makeTag('existing_novel', type: 1),
      ]);
      await seedProvider.close();

      // Prepare export payload with existing duplicates, intra-file duplicates, and new tags.
      final exportPayload = ExportData(
        tagHisotry: [
          _makeTag('existing_illust', type: 0, id: 999),
          _makeTag('new_tag_1', type: 0, id: 1001),
          _makeTag('new_tag_1', type: 0, id: 1002), // duplicate inside import file
          _makeTag('new_tag_2', type: 1, id: 1003),
          _makeTag('existing_illust', type: 1, id: 1004), // same name, different type -> allowed
        ],
      );
      final payloadBytes = Uint8List.fromList(utf8.encode(jsonEncode(exportPayload)));
      const codec = StandardMessageCodec();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(
        'dev.flutter.pigeon.pixez_saf.SafApi.openFile',
        (message) async => codec.encodeMessage(<Object?>[payloadBytes]),
      );

      // Cold-start importData(): opens tag.db once and batches all new rows in one insertAll() call.
      await store.importData();
      expect(counting.openCalls, 1);
      expect(counting.openDatabaseCalls, 1);
      expect(counting.insertAllCalls, 1);
      expect(store.tags.length, 5);
      expect(store.tags.every((t) => t.id != null && t.id! > 0), isTrue);

      // Verify exact set of (name, type) pairs persisted in DB and in memory.
      final keys = store.tags.map((t) => '${t.name}:${t.type}').toSet();
      expect(keys, {
        'existing_illust:0',
        'existing_novel:1',
        'new_tag_1:0',
        'new_tag_2:1',
        'existing_illust:1',
      });

      // Second importData() with same payload skips all duplicates with 0 extra open() and 0 insertAll() calls.
      counting.resetCounts();
      await store.importData();
      expect(counting.openCalls, 0);
      expect(counting.openDatabaseCalls, 0);
      expect(counting.insertAllCalls, 0);
      expect(store.tags.length, 5);

      await counting.close();
    });
  });

  group('Benchmark (5,000 rows before vs after)', () {
    test('records baseline vs post-fix timings for insert(), deleteAll(), and 1,000-row insertAll()', () async {
      const seedCount = 5000;
      const importCount = 1000;

      // --- Baseline: legacy unindexed v2 schema + reopen + N+1 delete + full reload + per-row txn.insert ---
      final legacyPath = tempDbPath('bench_legacy_tags.db');
      Future<Database> openLegacyDb() {
        return openDatabase(
          legacyPath,
          version: 2,
          onCreate: (db, version) async {
            await db.execute('''
create table tag (
  _id integer primary key autoincrement,
  name text not null,
  translated_name text not null,
  type integer)
''');
          },
        );
      }

      final legacySeedDb = await openLegacyDb();
      await legacySeedDb.transaction((txn) async {
        final batch = txn.batch();
        for (int i = 0; i < seedCount; i++) {
          batch.insert('tag', {
            'name': 'tag_$i',
            'translated_name': 'tr_$i',
            'type': i % 2,
          });
        }
        await batch.commit(noResult: true);
      });
      await legacySeedDb.close();

      // Baseline insert(): reopen + scan/delete + insert + reopen + full getAllAccount() reload.
      final legacyLoadedDb = await openLegacyDb();
      final legacyInMemory = (await legacyLoadedDb.query('tag', orderBy: '_id DESC'))
          .map(TagsPersist.fromJson)
          .toList();

      final legacyInsertSw = Stopwatch()..start();
      final legacyInsertDb1 = await openLegacyDb();
      for (final item in legacyInMemory) {
        if (item.name == 'tag_2500' && item.type == 0) {
          await legacyInsertDb1.delete('tag', where: '_id = ?', whereArgs: [item.id]);
        }
      }
      await legacyInsertDb1.insert('tag', {
        'name': 'tag_2500',
        'translated_name': 'tr_updated',
        'type': 0,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final legacyInsertDb2 = await openLegacyDb();
      final reloadedAfterInsert = await legacyInsertDb2.query('tag', orderBy: '_id DESC');
      legacyInsertSw.stop();
      expect(reloadedAfterInsert.length, seedCount);

      // Baseline 1,000-row insertAll(): sequential awaited txn.insert() loop.
      final legacyImportSw = Stopwatch()..start();
      await legacyInsertDb2.transaction((txn) async {
        for (int i = 0; i < importCount; i++) {
          await txn.insert('tag', {
            'name': 'import_$i',
            'translated_name': 'tr_import_$i',
            'type': 0,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });
      legacyImportSw.stop();

      // Baseline deleteAll(): reopen + unindexed DELETE WHERE type = 0 + reopen + full reload.
      final legacyDeleteAllSw = Stopwatch()..start();
      final legacyDelDb1 = await openLegacyDb();
      await legacyDelDb1.delete('tag', where: 'type = ?', whereArgs: [0]);
      final legacyDelDb2 = await openLegacyDb();
      final reloadedAfterDeleteAll = await legacyDelDb2.query('tag', orderBy: '_id DESC');
      legacyDeleteAllSw.stop();
      expect(reloadedAfterDeleteAll.length, seedCount ~/ 2);
      await legacyDelDb2.close();

      // --- Post-fix: cached v3 TagsPersistProvider + indexed replaceTag + batched insertAll + incremental store ---
      final v3Path = tempDbPath('bench_v3_tags.db');
      final v3Provider = _CountingTagsPersistProvider(v3Path);
      final v3Store = TagHistoryStore()..tagsPersistProvider = v3Provider;
      await v3Provider.open();
      await v3Provider.insertAll(
        List.generate(
          seedCount,
          (i) => _makeTag('tag_$i', translatedName: 'tr_$i', type: i % 2),
        ),
      );
      await v3Store.fetch();
      v3Provider.resetCounts();

      Constants.type = 0;
      final v3InsertSw = Stopwatch()..start();
      await v3Store.insert(_makeTag('tag_2500', translatedName: 'tr_updated', type: 0));
      v3InsertSw.stop();
      expect(v3Provider.openCalls, 0);
      expect(v3Provider.getAllAccountCalls, 0);
      expect(v3Store.tags.length, seedCount);
      expect(v3Store.tags.first.name, 'tag_2500');

      final importTags = List.generate(
        importCount,
        (i) => _makeTag('import_$i', translatedName: 'tr_import_$i', type: 0),
      );
      final v3ImportSw = Stopwatch()..start();
      await v3Provider.insertAll(importTags);
      v3ImportSw.stop();

      final v3DeleteAllSw = Stopwatch()..start();
      await v3Store.deleteAll();
      v3DeleteAllSw.stop();
      expect(v3Provider.openCalls, 0);
      expect(v3Provider.getAllAccountCalls, 0);
      expect(v3Store.tags.length, seedCount ~/ 2);

      final remainingDbRows = await v3Provider.db.query('tag');
      expect(remainingDbRows.length, seedCount ~/ 2);

      // ignore: avoid_print
      print(
        'TagHistory Benchmark (5,000 rows seeded, 1,000 rows imported):\n'
        '  insert()     : legacy=${legacyInsertSw.elapsedMicroseconds}us vs v3=${v3InsertSw.elapsedMicroseconds}us\n'
        '  insertAll(1k): legacy=${legacyImportSw.elapsedMicroseconds}us vs v3=${v3ImportSw.elapsedMicroseconds}us\n'
        '  deleteAll()  : legacy=${legacyDeleteAllSw.elapsedMicroseconds}us vs v3=${v3DeleteAllSw.elapsedMicroseconds}us',
      );

      await v3Provider.close();
    });
  });
}
