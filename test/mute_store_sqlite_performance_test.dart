import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/models/ban_comment_persist.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/comment_response.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ConcurrencyTracker {
  int inFlightOpens = 0;
  int maxConcurrentOpens = 0;
  int inFlightReads = 0;
  int maxConcurrentReads = 0;
  int inFlightInserts = 0;
  int maxConcurrentInserts = 0;

  void reset() {
    inFlightOpens = 0;
    maxConcurrentOpens = 0;
    inFlightReads = 0;
    maxConcurrentReads = 0;
    inFlightInserts = 0;
    maxConcurrentInserts = 0;
  }

  Future<T> trackOpen<T>(Future<T> Function() fn, {Duration? delay}) async {
    inFlightOpens++;
    if (inFlightOpens > maxConcurrentOpens) {
      maxConcurrentOpens = inFlightOpens;
    }
    try {
      if (delay != null) {
        await Future<void>.delayed(delay);
      }
      return await fn();
    } finally {
      inFlightOpens--;
    }
  }

  Future<T> trackRead<T>(Future<T> Function() fn, {Duration? delay}) async {
    inFlightReads++;
    if (inFlightReads > maxConcurrentReads) {
      maxConcurrentReads = inFlightReads;
    }
    try {
      if (delay != null) {
        await Future<void>.delayed(delay);
      }
      return await fn();
    } finally {
      inFlightReads--;
    }
  }

  Future<T> trackInsert<T>(Future<T> Function() fn, {Duration? delay}) async {
    inFlightInserts++;
    if (inFlightInserts > maxConcurrentInserts) {
      maxConcurrentInserts = inFlightInserts;
    }
    try {
      if (delay != null) {
        await Future<void>.delayed(delay);
      }
      return await fn();
    } finally {
      inFlightInserts--;
    }
  }
}

class _CountingBanIllustIdProvider extends BanIllustIdProvider {
  final String dbPath;
  final _ConcurrencyTracker? tracker;
  final Duration? artificialDelay;

  int openCalls = 0;
  int actualOpenCalls = 0;
  int insertCalls = 0;
  int insertAllCalls = 0;
  int deleteCalls = 0;
  int getAllAccountCalls = 0;

  _CountingBanIllustIdProvider(
    this.dbPath, {
    this.tracker,
    this.artificialDelay,
  });

  void resetCounts() {
    openCalls = 0;
    actualOpenCalls = 0;
    insertCalls = 0;
    insertAllCalls = 0;
    deleteCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) async {
    openCalls++;
    final wasOpen = isOpen;
    Future<void> run() async {
      await super.open(path: path ?? dbPath);
      if (!wasOpen && isOpen) {
        actualOpenCalls++;
      }
    }

    if (tracker != null) {
      await tracker!.trackOpen(run, delay: artificialDelay);
    } else {
      await run();
    }
  }

  @override
  Future<BanIllustIdPersist> insert(BanIllustIdPersist todo) {
    insertCalls++;
    return super.insert(todo);
  }

  @override
  Future<List<BanIllustIdPersist>> insertAll(List<BanIllustIdPersist> todos) {
    insertAllCalls++;
    if (tracker != null) {
      return tracker!.trackInsert(
        () => super.insertAll(todos),
        delay: artificialDelay,
      );
    }
    return super.insertAll(todos);
  }

  @override
  Future<int> delete(int id) {
    deleteCalls++;
    return super.delete(id);
  }

  @override
  Future<List<BanIllustIdPersist>> getAllAccount() {
    getAllAccountCalls++;
    if (tracker != null) {
      return tracker!.trackRead(
        () => super.getAllAccount(),
        delay: artificialDelay,
      );
    }
    return super.getAllAccount();
  }
}

class _CountingBanUserIdProvider extends BanUserIdProvider {
  final String dbPath;
  final _ConcurrencyTracker? tracker;
  final Duration? artificialDelay;

  int openCalls = 0;
  int actualOpenCalls = 0;
  int insertCalls = 0;
  int insertAllCalls = 0;
  int deleteCalls = 0;
  int getAllAccountCalls = 0;

  _CountingBanUserIdProvider(
    this.dbPath, {
    this.tracker,
    this.artificialDelay,
  });

  void resetCounts() {
    openCalls = 0;
    actualOpenCalls = 0;
    insertCalls = 0;
    insertAllCalls = 0;
    deleteCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) async {
    openCalls++;
    final wasOpen = isOpen;
    Future<void> run() async {
      await super.open(path: path ?? dbPath);
      if (!wasOpen && isOpen) {
        actualOpenCalls++;
      }
    }

    if (tracker != null) {
      await tracker!.trackOpen(run, delay: artificialDelay);
    } else {
      await run();
    }
  }

  @override
  Future<BanUserIdPersist> insert(BanUserIdPersist todo) {
    insertCalls++;
    return super.insert(todo);
  }

  @override
  Future<List<BanUserIdPersist>> insertAll(List<BanUserIdPersist> list) {
    insertAllCalls++;
    if (tracker != null) {
      return tracker!.trackInsert(
        () => super.insertAll(list),
        delay: artificialDelay,
      );
    }
    return super.insertAll(list);
  }

  @override
  Future<int> delete(int id) {
    deleteCalls++;
    return super.delete(id);
  }

  @override
  Future<List<BanUserIdPersist>> getAllAccount() {
    getAllAccountCalls++;
    if (tracker != null) {
      return tracker!.trackRead(
        () => super.getAllAccount(),
        delay: artificialDelay,
      );
    }
    return super.getAllAccount();
  }
}

class _CountingBanTagProvider extends BanTagProvider {
  final String dbPath;
  final _ConcurrencyTracker? tracker;
  final Duration? artificialDelay;

  int openCalls = 0;
  int actualOpenCalls = 0;
  int insertCalls = 0;
  int insertAllCalls = 0;
  int deleteCalls = 0;
  int getAllAccountCalls = 0;

  _CountingBanTagProvider(
    this.dbPath, {
    this.tracker,
    this.artificialDelay,
  });

  void resetCounts() {
    openCalls = 0;
    actualOpenCalls = 0;
    insertCalls = 0;
    insertAllCalls = 0;
    deleteCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) async {
    openCalls++;
    final wasOpen = isOpen;
    Future<void> run() async {
      await super.open(path: path ?? dbPath);
      if (!wasOpen && isOpen) {
        actualOpenCalls++;
      }
    }

    if (tracker != null) {
      await tracker!.trackOpen(run, delay: artificialDelay);
    } else {
      await run();
    }
  }

  @override
  Future<BanTagPersist> insert(BanTagPersist todo) {
    insertCalls++;
    return super.insert(todo);
  }

  @override
  Future<List<BanTagPersist>> insertAll(List<BanTagPersist> list) {
    insertAllCalls++;
    if (tracker != null) {
      return tracker!.trackInsert(
        () => super.insertAll(list),
        delay: artificialDelay,
      );
    }
    return super.insertAll(list);
  }

  @override
  Future<int> delete(int id) {
    deleteCalls++;
    return super.delete(id);
  }

  @override
  Future<List<BanTagPersist>> getAllAccount() {
    getAllAccountCalls++;
    if (tracker != null) {
      return tracker!.trackRead(
        () => super.getAllAccount(),
        delay: artificialDelay,
      );
    }
    return super.getAllAccount();
  }
}

class _CountingBanCommenProvider extends BanCommenProvider {
  final String dbPath;

  int openCalls = 0;
  int actualOpenCalls = 0;
  int insertCalls = 0;
  int deleteCalls = 0;
  int getAllAccountCalls = 0;

  _CountingBanCommenProvider(this.dbPath);

  void resetCounts() {
    openCalls = 0;
    actualOpenCalls = 0;
    insertCalls = 0;
    deleteCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) async {
    openCalls++;
    final wasOpen = isOpen;
    await super.open(path: path ?? dbPath);
    if (!wasOpen && isOpen) {
      actualOpenCalls++;
    }
  }

  @override
  Future<BanCommentPersist> insert(BanCommentPersist todo) {
    insertCalls++;
    return super.insert(todo);
  }

  @override
  Future<int> delete(int id) {
    deleteCalls++;
    return super.delete(id);
  }

  @override
  Future<List<BanCommentPersist>> getAllAccount() {
    getAllAccountCalls++;
    return super.getAllAccount();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    BanTagRegexCache.clear();
    tempDir = await Directory.systemTemp.createTemp('pixez_mute_sqlite_test_');
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.pixez_saf.SafApi.createFile',
        SafApi.pigeonChannelCodec,
      ),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.pixez_saf.SafApi.writeUri',
        SafApi.pigeonChannelCodec,
      ),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler(
      const BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.pixez_saf.SafApi.openFile',
        SafApi.pigeonChannelCodec,
      ),
      null,
    );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String tempDbPath(String name) => p.join(tempDir.path, name);

  Future<List<Map<String, Object?>>> listIndexes(
    Database db,
    String table,
  ) async {
    return db.rawQuery("PRAGMA index_list('$table')");
  }

  Future<List<String>> indexColumns(Database db, String indexName) async {
    final rows = List<Map<String, Object?>>.from(
      await db.rawQuery("PRAGMA index_info('$indexName')"),
    );
    rows.sort((a, b) => (a['seqno'] as int).compareTo(b['seqno'] as int));
    return rows.map((r) => r['name'] as String).toList();
  }

  MuteStore createIsolatedMuteStore(
    String prefix, {
    _ConcurrencyTracker? tracker,
    Duration? artificialDelay,
  }) {
    final store = MuteStore();
    store.banIllustIdProvider = _CountingBanIllustIdProvider(
      tempDbPath('${prefix}_banillustid.db'),
      tracker: tracker,
      artificialDelay: artificialDelay,
    );
    store.banUserIdProvider = _CountingBanUserIdProvider(
      tempDbPath('${prefix}_banuserid.db'),
      tracker: tracker,
      artificialDelay: artificialDelay,
    );
    store.banTagProvider = _CountingBanTagProvider(
      tempDbPath('${prefix}_bantag.db'),
      tracker: tracker,
      artificialDelay: artificialDelay,
    );
    store.banCommentPersistProvider = _CountingBanCommenProvider(
      tempDbPath('${prefix}_banncommentid.db'),
    );
    return store;
  }

  Future<void> closeStore(MuteStore store) async {
    await Future.wait([
      store.banIllustIdProvider.close(),
      store.banUserIdProvider.close(),
      store.banTagProvider.close(),
      store.banCommentPersistProvider.close(),
    ]);
  }

  group('Handle caching, concurrent open coalescing, and safe close', () {
    test('all four providers cache DB handle, coalesce concurrent opens, and reopen after close', () async {
      final illustProvider = BanIllustIdProvider();
      final userProvider = BanUserIdProvider();
      final tagProvider = BanTagProvider();
      final commentProvider = BanCommenProvider();

      final illustPath = tempDbPath('cache_illust.db');
      final userPath = tempDbPath('cache_user.db');
      final tagPath = tempDbPath('cache_tag.db');
      final commentPath = tempDbPath('cache_comment.db');

      addTearDown(() async {
        await illustProvider.close();
        await userProvider.close();
        await tagProvider.close();
        await commentProvider.close();
      });

      // Concurrent opens coalesce into a single Database instance
      await Future.wait([
        illustProvider.open(path: illustPath),
        illustProvider.open(path: illustPath),
        illustProvider.open(path: illustPath),
      ]);
      final firstIllustDb = illustProvider.db;
      await illustProvider.open(path: illustPath);
      expect(identical(illustProvider.db, firstIllustDb), isTrue);
      expect(illustProvider.isOpen, isTrue);

      await Future.wait([
        userProvider.open(path: userPath),
        userProvider.open(path: userPath),
        userProvider.open(path: userPath),
      ]);
      final firstUserDb = userProvider.db;
      await userProvider.open(path: userPath);
      expect(identical(userProvider.db, firstUserDb), isTrue);
      expect(userProvider.isOpen, isTrue);

      await Future.wait([
        tagProvider.open(path: tagPath),
        tagProvider.open(path: tagPath),
        tagProvider.open(path: tagPath),
      ]);
      final firstTagDb = tagProvider.db;
      await tagProvider.open(path: tagPath);
      expect(identical(tagProvider.db, firstTagDb), isTrue);
      expect(tagProvider.isOpen, isTrue);

      await Future.wait([
        commentProvider.open(path: commentPath),
        commentProvider.open(path: commentPath),
        commentProvider.open(path: commentPath),
      ]);
      final firstCommentDb = commentProvider.db;
      await commentProvider.open(path: commentPath);
      expect(identical(commentProvider.db, firstCommentDb), isTrue);
      expect(commentProvider.isOpen, isTrue);

      // Close clears _db safely and allows reopening; double close is safe
      await illustProvider.close();
      await illustProvider.close();
      expect(illustProvider.isOpen, isFalse);
      await illustProvider.open(path: illustPath);
      expect(illustProvider.isOpen, isTrue);
      expect(identical(illustProvider.db, firstIllustDb), isFalse);

      await userProvider.close();
      expect(userProvider.isOpen, isFalse);
      await userProvider.open(path: userPath);
      expect(userProvider.isOpen, isTrue);

      await tagProvider.close();
      expect(tagProvider.isOpen, isFalse);
      await tagProvider.open(path: tagPath);
      expect(tagProvider.isOpen, isTrue);

      await commentProvider.close();
      expect(commentProvider.isOpen, isFalse);
      await commentProvider.open(path: commentPath);
      expect(commentProvider.isOpen, isTrue);
    });
  });

  group('Schema v2 creation and v1 -> v2 upgrade with non-unique secondary indexes', () {
    test('fresh v2 databases create all four non-unique secondary indexes', () async {
      final illustProvider = BanIllustIdProvider();
      final userProvider = BanUserIdProvider();
      final tagProvider = BanTagProvider();
      final commentProvider = BanCommenProvider();

      addTearDown(() async {
        await illustProvider.close();
        await userProvider.close();
        await tagProvider.close();
        await commentProvider.close();
      });

      await Future.wait([
        illustProvider.open(path: tempDbPath('fresh_illust.db')),
        userProvider.open(path: tempDbPath('fresh_user.db')),
        tagProvider.open(path: tempDbPath('fresh_tag.db')),
        commentProvider.open(path: tempDbPath('fresh_comment.db')),
      ]);

      expect(await illustProvider.db.getVersion(), equals(2));
      final illustIndexes = await listIndexes(illustProvider.db, tableBanIllustId);
      final illustIdxRow = illustIndexes.firstWhere((r) => r['name'] == idxBanIllustId);
      expect(illustIdxRow['unique'], equals(0));
      expect(await indexColumns(illustProvider.db, idxBanIllustId), equals([columnIllustId]));

      expect(await userProvider.db.getVersion(), equals(2));
      final userIndexes = await listIndexes(userProvider.db, tableBanUserId);
      final userIdxRow = userIndexes.firstWhere((r) => r['name'] == idxBanUserId);
      expect(userIdxRow['unique'], equals(0));
      expect(await indexColumns(userProvider.db, idxBanUserId), equals([columnUserId]));

      expect(await tagProvider.db.getVersion(), equals(2));
      final tagIndexes = await listIndexes(tagProvider.db, tableBanTag);
      final tagIdxRow = tagIndexes.firstWhere((r) => r['name'] == idxBanTagName);
      expect(tagIdxRow['unique'], equals(0));
      expect(await indexColumns(tagProvider.db, idxBanTagName), equals(['name']));

      expect(await commentProvider.db.getVersion(), equals(2));
      final commentIndexes = await listIndexes(commentProvider.db, tableBanComment);
      final commentIdxRow = commentIndexes.firstWhere((r) => r['name'] == idxBanCommentId);
      expect(commentIdxRow['unique'], equals(0));
      expect(await indexColumns(commentProvider.db, idxBanCommentId), equals([columnCommentId]));
    });

    test('v1 databases with duplicate rows upgrade cleanly to v2 with indexes and zero data loss', () async {
      final illustPath = tempDbPath('v1_illust.db');
      final userPath = tempDbPath('v1_user.db');
      final tagPath = tempDbPath('v1_tag.db');
      final commentPath = tempDbPath('v1_comment.db');

      // Seed v1 DBs with duplicate values in the indexed columns
      final v1Illust = await openDatabase(
        illustPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableBanIllustId (
  id integer primary key autoincrement,
  illust_id text not null,
  name text not null
)
''');
        },
      );
      await v1Illust.insert(tableBanIllustId, {'illust_id': '12345', 'name': 'Dup A'});
      await v1Illust.insert(tableBanIllustId, {'illust_id': '12345', 'name': 'Dup B'});
      await v1Illust.close();

      final v1User = await openDatabase(
        userPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableBanUserId (
  id integer primary key autoincrement,
  user_id text not null,
  name text not null
)
''');
        },
      );
      await v1User.insert(tableBanUserId, {'user_id': '999', 'name': 'User A'});
      await v1User.insert(tableBanUserId, {'user_id': '999', 'name': 'User B'});
      await v1User.close();

      final v1Tag = await openDatabase(
        tagPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableBanTag (
  id integer primary key autoincrement,
  translate_name text not null,
  name text not null
)
''');
        },
      );
      await v1Tag.insert(tableBanTag, {'translate_name': 't1', 'name': 'dup_tag'});
      await v1Tag.insert(tableBanTag, {'translate_name': 't2', 'name': 'dup_tag'});
      await v1Tag.close();

      final v1Comment = await openDatabase(
        commentPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableBanComment (
  id integer primary key autoincrement,
  comment_id text not null,
  name text not null
)
''');
        },
      );
      await v1Comment.insert(tableBanComment, {'comment_id': '777', 'name': 'Spam A'});
      await v1Comment.insert(tableBanComment, {'comment_id': '777', 'name': 'Spam B'});
      await v1Comment.close();

      final illustProvider = BanIllustIdProvider();
      final userProvider = BanUserIdProvider();
      final tagProvider = BanTagProvider();
      final commentProvider = BanCommenProvider();
      addTearDown(() async {
        await illustProvider.close();
        await userProvider.close();
        await tagProvider.close();
        await commentProvider.close();
      });

      await Future.wait([
        illustProvider.open(path: illustPath),
        userProvider.open(path: userPath),
        tagProvider.open(path: tagPath),
        commentProvider.open(path: commentPath),
      ]);

      expect(await illustProvider.db.getVersion(), equals(2));
      expect((await illustProvider.getAllAccount()).length, equals(2));
      expect(
        (await listIndexes(illustProvider.db, tableBanIllustId))
            .map((r) => r['name']),
        contains(idxBanIllustId),
      );

      expect(await userProvider.db.getVersion(), equals(2));
      expect((await userProvider.getAllAccount()).length, equals(2));
      expect(
        (await listIndexes(userProvider.db, tableBanUserId))
            .map((r) => r['name']),
        contains(idxBanUserId),
      );

      expect(await tagProvider.db.getVersion(), equals(2));
      expect((await tagProvider.getAllAccount()).length, equals(2));
      expect(
        (await listIndexes(tagProvider.db, tableBanTag)).map((r) => r['name']),
        contains(idxBanTagName),
      );

      expect(await commentProvider.db.getVersion(), equals(2));
      expect((await commentProvider.getAllAccount()).length, equals(2));
      expect(
        (await listIndexes(commentProvider.db, tableBanComment))
            .map((r) => r['name']),
        contains(idxBanCommentId),
      );
    });
  });

  group('Batched insertAll() correctness and 1,000-row benchmark', () {
    test('insertAll populates ids in order, preserves contents, and handles empty lists', () async {
      final illustProvider = BanIllustIdProvider();
      final userProvider = BanUserIdProvider();
      final tagProvider = BanTagProvider();
      addTearDown(() async {
        await illustProvider.close();
        await userProvider.close();
        await tagProvider.close();
      });

      await Future.wait([
        illustProvider.open(path: tempDbPath('batch_illust.db')),
        userProvider.open(path: tempDbPath('batch_user.db')),
        tagProvider.open(path: tempDbPath('batch_tag.db')),
      ]);

      expect(await illustProvider.insertAll([]), isEmpty);
      expect(await userProvider.insertAll([]), isEmpty);
      expect(await tagProvider.insertAll([]), isEmpty);

      final illusts = List.generate(
        50,
        (i) => BanIllustIdPersist(illustId: '${10000 + i}', name: 'Illust $i'),
      );
      final insertedIllusts = await illustProvider.insertAll(illusts);
      expect(insertedIllusts.every((e) => e.id != null && e.id! > 0), isTrue);
      for (var i = 1; i < insertedIllusts.length; i++) {
        expect(insertedIllusts[i].id!, greaterThan(insertedIllusts[i - 1].id!));
      }
      final storedIllusts = await illustProvider.getAllAccount();
      expect(storedIllusts.length, equals(50));
      expect(storedIllusts[25].illustId, equals('10025'));
      expect(storedIllusts[25].id, equals(insertedIllusts[25].id));

      final users = List.generate(
        50,
        (i) => BanUserIdPersist(userId: '${20000 + i}', name: 'User $i'),
      );
      final insertedUsers = await userProvider.insertAll(users);
      expect(insertedUsers.every((e) => e.id != null && e.id! > 0), isTrue);
      final storedUsers = await userProvider.getAllAccount();
      expect(storedUsers.length, equals(50));
      expect(storedUsers[25].userId, equals('20025'));
      expect(storedUsers[25].id, equals(insertedUsers[25].id));

      final tags = List.generate(
        50,
        (i) => BanTagPersist(name: 'tag_$i', translateName: 'trans_$i'),
      );
      final insertedTags = await tagProvider.insertAll(tags);
      expect(insertedTags.every((e) => e.id != null && e.id! > 0), isTrue);
      final storedTags = await tagProvider.getAllAccount();
      expect(storedTags.length, equals(50));
      expect(storedTags[25].name, equals('tag_25'));
      expect(storedTags[25].translateName, equals('trans_25'));
      expect(storedTags[25].id, equals(insertedTags[25].id));
    });

    test('benchmark: 1,000-row insertAll() batch vs legacy per-row txn.insert() loop', () async {
      const rowCount = 1000;

      // Legacy per-row txn.insert() loop baseline
      final legacyDb = await openDatabase(
        tempDbPath('bench_legacy_1000.db'),
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableBanIllustId (
  id integer primary key autoincrement,
  illust_id text not null,
  name text not null
)
''');
        },
      );
      addTearDown(() => legacyDb.close());

      final legacyRows = List.generate(
        rowCount,
        (i) => BanIllustIdPersist(illustId: '${100000 + i}', name: 'Legacy $i'),
      );
      final legacyWatch = Stopwatch()..start();
      await legacyDb.transaction((txn) async {
        for (final item in legacyRows) {
          item.id = await txn.insert(
            tableBanIllustId,
            item.toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });
      legacyWatch.stop();

      // Optimized txn.batch() insertAll()
      final batchProvider = _CountingBanIllustIdProvider(
        tempDbPath('bench_batch_1000.db'),
      );
      addTearDown(() => batchProvider.close());
      await batchProvider.open();

      final batchRows = List.generate(
        rowCount,
        (i) => BanIllustIdPersist(illustId: '${100000 + i}', name: 'Batch $i'),
      );
      final batchWatch = Stopwatch()..start();
      await batchProvider.insertAll(batchRows);
      batchWatch.stop();

      // ignore: avoid_print
      print(
        '[Benchmark] 1,000-row insertAll: legacy per-row txn.insert='
        '${legacyWatch.elapsedMilliseconds}ms (1000 awaits), '
        'txn.batch=${batchWatch.elapsedMilliseconds}ms (1 commit)',
      );

      expect(batchProvider.insertAllCalls, equals(1));
      expect(batchProvider.insertCalls, equals(0));
      expect(batchRows.every((e) => e.id != null), isTrue);
      expect((await batchProvider.getAllAccount()).length, equals(rowCount));
      expect(
        batchWatch.elapsedMicroseconds,
        lessThan(legacyWatch.elapsedMicroseconds),
      );
    });
  });

  group('MuteStore in-memory single-row updates and 50-toggle benchmark', () {
    test('unloaded table falls back to full fetch once, then single-row mutations execute 0 reopens and 0 full-table scans', () async {
      final store = createIsolatedMuteStore('single_row');
      addTearDown(() => closeStore(store));

      final userProv = store.banUserIdProvider as _CountingBanUserIdProvider;
      final tagProv = store.banTagProvider as _CountingBanTagProvider;
      final illustProv = store.banIllustIdProvider as _CountingBanIllustIdProvider;
      final commentProv = store.banCommentPersistProvider as _CountingBanCommenProvider;

      // 1. Fallback on first write when table is not yet loaded
      expect(store.isBanUserIdsLoaded, isFalse);
      final rev0 = store.revision;
      await store.insertBanUserId('101', 'Artist 101');
      expect(store.isBanUserIdsLoaded, isTrue);
      expect(userProv.actualOpenCalls, equals(1));
      expect(userProv.insertCalls, equals(1));
      expect(userProv.getAllAccountCalls, equals(1));
      expect(store.isUserMuted(101), isTrue);
      expect(store.revision, equals(rev0 + 1));

      // 2. Subsequent single-row user insert & delete: 0 reopens, 0 getAllAccount
      userProv.resetCounts();
      await store.insertBanUserId('102', 'Artist 102');
      await store.insertBanUserId('102', 'Artist 102 Duplicate');
      expect(userProv.actualOpenCalls, equals(0));
      expect(userProv.getAllAccountCalls, equals(0));
      expect(userProv.insertCalls, equals(2));
      expect(store.banUserIds.length, equals(3));
      expect(store.isUserMuted(102), isTrue);
      expect(store.revision, equals(rev0 + 3));

      // Deleting one duplicate row of '102' keeps user 102 muted
      final dup102Rows =
          store.banUserIds.where((e) => e.userId == '102').toList();
      await store.deleteBanUserId(dup102Rows.first.id!);
      expect(userProv.actualOpenCalls, equals(0));
      expect(userProv.getAllAccountCalls, equals(0));
      expect(store.isUserMuted(102), isTrue);
      expect(store.revision, equals(rev0 + 4));

      // Deleting the second row of '102' unmutes user 102
      await store.deleteBanUserId(dup102Rows.last.id!);
      expect(userProv.actualOpenCalls, equals(0));
      expect(userProv.getAllAccountCalls, equals(0));
      expect(store.isUserMuted(102), isFalse);
      expect(store.revision, equals(rev0 + 5));

      // 3. Tags: load once, then insert + delete regex tag in memory with cache eviction
      await store.fetchBanTags();
      tagProv.resetCounts();
      final revBeforeTag = store.revision;
      final regexTag = BanTagPersist(name: "r'^spoiler_\\d+\$'", translateName: '');
      await store.insertBanTag(regexTag);
      expect(tagProv.actualOpenCalls, equals(0));
      expect(tagProv.getAllAccountCalls, equals(0));
      expect(store.matchesBannedTags(['spoiler_42']), isTrue);
      expect(BanTagRegexCache.length, equals(1));
      expect(store.revision, equals(revBeforeTag + 1));

      await store.deleteBanTag(regexTag.id!);
      expect(tagProv.actualOpenCalls, equals(0));
      expect(tagProv.getAllAccountCalls, equals(0));
      expect(store.matchesBannedTags(['spoiler_42']), isFalse);
      expect(BanTagRegexCache.length, equals(0));
      expect(store.revision, equals(revBeforeTag + 2));

      // 4. Illusts: load once, then insert + delete in memory
      await store.fetchBanIllusts();
      illustProv.resetCounts();
      final revBeforeIllust = store.revision;
      final illustRule = BanIllustIdPersist(illustId: '55555', name: 'Muted Work');
      await store.insertBanIllusts(illustRule);
      expect(illustProv.actualOpenCalls, equals(0));
      expect(illustProv.getAllAccountCalls, equals(0));
      expect(store.isIllustMuted(55555), isTrue);
      expect(store.revision, equals(revBeforeIllust + 1));

      await store.deleteBanIllusts(illustRule.id!);
      expect(illustProv.actualOpenCalls, equals(0));
      expect(illustProv.getAllAccountCalls, equals(0));
      expect(store.isIllustMuted(55555), isFalse);
      expect(store.revision, equals(revBeforeIllust + 2));

      // 5. Comments: load once (empty table leaves revision unchanged), then insert in memory
      final revBeforeFetchComment = store.revision;
      await store.fetchBanComments();
      expect(store.revision, equals(revBeforeFetchComment));
      commentProv.resetCounts();
      final revBeforeComment = store.revision;
      await store.insertComment(
        Comment()
          ..id = 888
          ..user = User(
            name: 'Spammer',
            account: 'spammer',
            profileImageUrls: ProfileImageUrls(medium: ''),
          ),
      );
      expect(commentProv.actualOpenCalls, equals(0));
      expect(commentProv.getAllAccountCalls, equals(0));
      expect(store.banComments.length, equals(1));
      expect(store.banComments.first.commentId, equals('888'));
      expect(store.isCommentMuted(888), isTrue);
      expect(store.revision, equals(revBeforeComment + 1));
    });

    test('benchmark: 50 sequential single-row mute toggles (0 reopens, 0 full-table scans)', () async {
      final store = createIsolatedMuteStore('bench_50_toggles');
      addTearDown(() => closeStore(store));

      final userProv = store.banUserIdProvider as _CountingBanUserIdProvider;
      await userProv.open();
      await userProv.insertAll(
        List.generate(
          500,
          (i) => BanUserIdPersist(userId: '${50000 + i}', name: 'Seed $i'),
        ),
      );
      await store.fetchBanUserIds();
      userProv.resetCounts();

      final optimizedWatch = Stopwatch()..start();
      for (var i = 0; i < 25; i++) {
        await store.insertBanUserId('${90000 + i}', 'Toggle $i');
        final addedId = store.banUserIds.last.id!;
        await store.deleteBanUserId(addedId);
      }
      optimizedWatch.stop();

      expect(userProv.actualOpenCalls, equals(0));
      expect(userProv.getAllAccountCalls, equals(0));
      expect(userProv.insertCalls, equals(25));
      expect(userProv.deleteCalls, equals(25));
      expect(store.banUserIds.length, equals(500));

      // Legacy simulation: reopen + write + reopen + getAllAccount on each of 50 toggles
      final legacyPath = tempDbPath('bench_50_toggles_legacy.db');
      final legacyProv = BanUserIdProvider();
      await legacyProv.open(path: legacyPath);
      await legacyProv.insertAll(
        List.generate(
          500,
          (i) => BanUserIdPersist(userId: '${50000 + i}', name: 'Seed $i'),
        ),
      );
      await legacyProv.close();

      final legacyWatch = Stopwatch()..start();
      for (var i = 0; i < 25; i++) {
        final db1 = await openDatabase(legacyPath, version: 2);
        final rowId = await db1.insert(
          tableBanUserId,
          BanUserIdPersist(userId: '${90000 + i}', name: 'Toggle $i').toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await db1.query(tableBanUserId, columns: ['id', 'user_id', 'name']);
        await db1.delete(tableBanUserId, where: 'id = ?', whereArgs: [rowId]);
        await db1.query(tableBanUserId, columns: ['id', 'user_id', 'name']);
        await db1.close();
      }
      legacyWatch.stop();

      // ignore: avoid_print
      print(
        '[Benchmark] 50 single-row mute toggles (500-row table): '
        'legacy=${legacyWatch.elapsedMilliseconds}ms (50 rescans + reopens), '
        'optimized=${optimizedWatch.elapsedMilliseconds}ms (0 reopens, 0 rescans)',
      );
    });
  });

  group('Parallel export() and importFile() with byte-compatible JSON', () {
    testWidgets('export() and importFile() run provider operations in parallel and preserve exact JSON format', (tester) async {
      final tracker = _ConcurrencyTracker();
      final sourceStore = createIsolatedMuteStore(
        'export_src',
        tracker: tracker,
        artificialDelay: const Duration(milliseconds: 25),
      );
      final targetStore = createIsolatedMuteStore(
        'import_dst',
        tracker: tracker,
        artificialDelay: const Duration(milliseconds: 25),
      );
      addTearDown(() async {
        await tester.runAsync(() async {
          await closeStore(sourceStore);
          await closeStore(targetStore);
        });
      });

      late fluent.BuildContext capturedContext;
      await tester.pumpWidget(
        fluent.FluentApp(
          home: fluent.Builder(
            builder: (context) {
              capturedContext = context;
              return const fluent.SizedBox.shrink();
            },
          ),
        ),
      );

      await tester.runAsync(() async {
        // Seed source DBs
        await Future.wait([
          sourceStore.banIllustIdProvider.open(),
          sourceStore.banUserIdProvider.open(),
          sourceStore.banTagProvider.open(),
        ]);
        await sourceStore.banIllustIdProvider.insertAll([
          BanIllustIdPersist(illustId: '111', name: 'Illust A'),
          BanIllustIdPersist(illustId: '222', name: 'Illust B'),
        ]);
        await sourceStore.banUserIdProvider.insertAll([
          BanUserIdPersist(userId: '333', name: 'User A'),
        ]);
        await sourceStore.banTagProvider.insertAll([
          BanTagPersist(name: 'blocked_tag', translateName: 'Blocked Tag'),
        ]);

        // Close handles so export() exercises parallel open() + parallel getAllAccount()
        await closeStore(sourceStore);
        tracker.reset();

        Uint8List? exportedBytes;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.pixez_saf.SafApi.createFile',
            SafApi.pigeonChannelCodec,
          ),
          (message) async => <Object?>['content://mock/pixez_mute.json'],
        );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.pixez_saf.SafApi.writeUri',
            SafApi.pigeonChannelCodec,
          ),
          (message) async {
            final args = message as List<Object?>;
            exportedBytes = args[1] as Uint8List;
            return <Object?>[null];
          },
        );

        await sourceStore.export(capturedContext);

        expect(exportedBytes, isNotNull);
        expect(tracker.maxConcurrentOpens, greaterThanOrEqualTo(2));
        expect(tracker.maxConcurrentReads, greaterThanOrEqualTo(2));

        // Verify byte-compatible JSON format
        final exportedJson = utf8.decode(exportedBytes!);
        final expectedJson = jsonEncode({
          'banillustid': await sourceStore.banIllustIdProvider.getAllAccount(),
          'banuserid': await sourceStore.banUserIdProvider.getAllAccount(),
          'bantag': await sourceStore.banTagProvider.getAllAccount(),
        });
        expect(exportedJson, equals(expectedJson));

        // Now test importFile() into targetStore (even after targetStore was already loaded!)
        await Future.wait([
          targetStore.fetchBanIllusts(),
          targetStore.fetchBanUserIds(),
          targetStore.fetchBanTags(),
        ]);
        await closeStore(targetStore);
        tracker.reset();

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler(
          const BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.pixez_saf.SafApi.openFile',
            SafApi.pigeonChannelCodec,
          ),
          (message) async => <Object?>[exportedBytes],
        );

        final revBeforeImport = targetStore.revision;
        await targetStore.importFile();

        expect(tracker.maxConcurrentOpens, greaterThanOrEqualTo(2));
        expect(tracker.maxConcurrentInserts, greaterThanOrEqualTo(2));
        expect(tracker.maxConcurrentReads, greaterThanOrEqualTo(2));

        expect(targetStore.banillusts.length, equals(2));
        expect(targetStore.banUserIds.length, equals(1));
        expect(targetStore.banTags.length, equals(1));
        expect(targetStore.isIllustMuted(111), isTrue);
        expect(targetStore.isIllustMuted(222), isTrue);
        expect(targetStore.isUserMuted(333), isTrue);
        expect(targetStore.matchesBannedTags(['blocked_tag']), isTrue);
        expect(targetStore.revision, equals(revBeforeImport + 3));
      });
    });
  });

  group('Repeated profile and Shield page opens (20-open benchmark)', () {
    test('20 simulated UsersPage and ShieldPage opens execute 0 redundant opens or full-table scans', () async {
      final store = createIsolatedMuteStore('page_opens');
      addTearDown(() => closeStore(store));

      final userProv = store.banUserIdProvider as _CountingBanUserIdProvider;
      final illustProv = store.banIllustIdProvider as _CountingBanIllustIdProvider;
      final tagProv = store.banTagProvider as _CountingBanTagProvider;
      final commentProv = store.banCommentPersistProvider as _CountingBanCommenProvider;

      // Seed 200 rows per table
      await Future.wait([
        userProv.open(),
        illustProv.open(),
        tagProv.open(),
        commentProv.open(),
      ]);
      await Future.wait([
        userProv.insertAll(
          List.generate(200, (i) => BanUserIdPersist(userId: '$i', name: 'U$i')),
        ),
        illustProv.insertAll(
          List.generate(200, (i) => BanIllustIdPersist(illustId: '$i', name: 'I$i')),
        ),
        tagProv.insertAll(
          List.generate(200, (i) => BanTagPersist(name: 't$i', translateName: '')),
        ),
      ]);
      await commentProv.insert(BanCommentPersist(commentId: '1', name: 'C1'));

      // Initial startup load (mirrors muteStore.init() + first ShieldPage open)
      await Future.wait([
        store.fetchBanUserIds(force: true),
        store.fetchBanIllusts(force: true),
        store.fetchBanTags(force: true),
        store.fetchBanComments(force: true),
      ]);

      userProv.resetCounts();
      illustProv.resetCounts();
      tagProv.resetCounts();
      commentProv.resetCounts();

      // 20 simulated Material/Fluent UsersPage opens + 20 ShieldPage opens
      final optimizedWatch = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        // UsersPage.initState()
        await store.fetchBanUserIds();
        // ShieldPage.initState()
        await Future.wait([
          store.fetchBanIllusts(),
          store.fetchBanUserIds(),
          store.fetchBanComments(),
        ]);
      }
      optimizedWatch.stop();

      expect(userProv.openCalls, equals(0));
      expect(userProv.actualOpenCalls, equals(0));
      expect(userProv.getAllAccountCalls, equals(0));
      expect(illustProv.openCalls, equals(0));
      expect(illustProv.actualOpenCalls, equals(0));
      expect(illustProv.getAllAccountCalls, equals(0));
      expect(commentProv.openCalls, equals(0));
      expect(commentProv.actualOpenCalls, equals(0));
      expect(commentProv.getAllAccountCalls, equals(0));

      // Verify force: true still reloads from SQLite
      await store.fetchBanUserIds(force: true);
      expect(userProv.getAllAccountCalls, equals(1));
      expect(userProv.actualOpenCalls, equals(0));

      // Baseline comparison: 20 forced reloads (simulating pre-optimization behavior)
      final baselineWatch = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        await store.fetchBanUserIds(force: true);
        await store.fetchBanIllusts(force: true);
        await store.fetchBanUserIds(force: true);
        await store.fetchBanComments(force: true);
      }
      baselineWatch.stop();

      // ignore: avoid_print
      print(
        '[Benchmark] 20 UsersPage + 20 ShieldPage opens (200-row tables): '
        'baseline=${baselineWatch.elapsedMilliseconds}ms (80 scans), '
        'optimized=${optimizedWatch.elapsedMilliseconds}ms (0 opens, 0 scans)',
      );
    });
  });
}
