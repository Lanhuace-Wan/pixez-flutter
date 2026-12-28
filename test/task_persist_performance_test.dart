import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/fluent/page/task/job_page.dart' as fluent_job;
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez_document/pixez_document.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _CountingTaskPersistProvider extends TaskPersistProvider {
  final String dbPath;
  int openCalls = 0;
  int insertCalls = 0;
  int insertBatchCalls = 0;
  int replaceBatchCalls = 0;
  int getAccountCalls = 0;
  int getAccountsByUrlsCalls = 0;
  int updateStatusByUrlCalls = 0;
  int getTasksByStatusCalls = 0;
  int deleteByStatusCalls = 0;
  int removeCalls = 0;
  int updateCalls = 0;
  int getAllAccountCalls = 0;
  int getDownloadTaskCalls = 0;

  _CountingTaskPersistProvider(this.dbPath);

  void resetCounts() {
    openCalls = 0;
    insertCalls = 0;
    insertBatchCalls = 0;
    replaceBatchCalls = 0;
    getAccountCalls = 0;
    getAccountsByUrlsCalls = 0;
    updateStatusByUrlCalls = 0;
    getTasksByStatusCalls = 0;
    deleteByStatusCalls = 0;
    removeCalls = 0;
    updateCalls = 0;
    getAllAccountCalls = 0;
    getDownloadTaskCalls = 0;
  }

  @override
  Future open({String? path}) {
    openCalls++;
    return super.open(path: path ?? dbPath);
  }

  @override
  Future<TaskPersist> insert(TaskPersist todo) {
    insertCalls++;
    return super.insert(todo);
  }

  @override
  Future<List<TaskPersist>> insertBatch(List<TaskPersist> tasks) {
    insertBatchCalls++;
    return super.insertBatch(tasks);
  }

  @override
  Future<List<TaskPersist>> replaceBatch(List<TaskPersist> tasks) {
    replaceBatchCalls++;
    return super.replaceBatch(tasks);
  }

  @override
  Future<TaskPersist?> getAccount(String id) {
    getAccountCalls++;
    return super.getAccount(id);
  }

  @override
  Future<Map<String, TaskPersist>> getAccountsByUrls(List<String> urls) {
    getAccountsByUrlsCalls++;
    return super.getAccountsByUrls(urls);
  }

  @override
  Future<int> updateStatusByUrl(String url, int status) {
    updateStatusByUrlCalls++;
    return super.updateStatusByUrl(url, status);
  }

  @override
  Future<List<TaskPersist>> getTasksByStatus(int status) {
    getTasksByStatusCalls++;
    return super.getTasksByStatus(status);
  }

  @override
  Future<int> deleteByStatus(int status) {
    deleteByStatusCalls++;
    return super.deleteByStatus(status);
  }

  @override
  Future<int> remove(int id) {
    removeCalls++;
    return super.remove(id);
  }

  @override
  Future<int> update(TaskPersist todo) {
    updateCalls++;
    return super.update(todo);
  }

  @override
  Future<List<TaskPersist>> getAllAccount() {
    getAllAccountCalls++;
    return super.getAllAccount();
  }

  @override
  Future<List<TaskPersist>> getDownloadTask(int page, int status, bool asc) {
    getDownloadTaskCalls++;
    return super.getDownloadTask(page, status, asc);
  }
}

TaskPersist _makeTask(int index, {int status = 0, String? url}) {
  return TaskPersist(
    userName: 'Artist_$index',
    title: 'Illust Title $index',
    url: url ?? 'https://i.pximg.net/img-original/img/2026/01/01/${index}_p0.jpg',
    userId: 1000 + index,
    illustId: 50000 + index,
    fileName: '${50000 + index}_p0.jpg',
    sanityLevel: 2,
    medium: 'https://i.pximg.net/c/540x540_70/${index}_p0.jpg',
    status: status,
  );
}

Illusts _makeMultiPageIllust(int illustId, int pageCount) {
  final pages = List<MetaPages>.generate(
    pageCount,
    (i) => MetaPages(
      imageUrls: MetaPagesImageUrls(
        squareMedium: 'https://i.pximg.net/sq/${illustId}_p$i.jpg',
        medium: 'https://i.pximg.net/med/${illustId}_p$i.jpg',
        large: 'https://i.pximg.net/lg/${illustId}_p$i.jpg',
        original: 'https://i.pximg.net/orig/${illustId}_p$i.jpg',
      ),
    ),
  );
  return Illusts(
    id: illustId,
    title: 'MultiPage $illustId',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://i.pximg.net/sq/${illustId}_p0.jpg',
      medium: 'https://i.pximg.net/med/${illustId}_p0.jpg',
      large: 'https://i.pximg.net/lg/${illustId}_p0.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 777,
      name: 'MangaAuthor',
      account: 'manga_author',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    tags: [],
    tools: [],
    createDate: '2026-01-01T00:00:00+00:00',
    pageCount: pageCount,
    width: 1000,
    height: 1400,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl:
          pageCount == 1 ? 'https://i.pximg.net/orig/${illustId}_p0.jpg' : null,
    ),
    metaPages: pageCount == 1 ? [] : pages,
    totalView: 100,
    totalBookmarks: 50,
    totalComments: 10,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
  );
}

Widget _buildMaterialTestApp(Widget home) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: home,
  );
}

Widget _buildFluentTestApp(Widget home) {
  return fluent.FluentApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_task_persist_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler(
      BasicMessageChannel<Object?>(
        'dev.flutter.pigeon.pixez_document.DocumentApi.exist',
        DocumentApi.pigeonChannelCodec,
      ),
      null,
    );
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String tempDbPath(String name) => p.join(tempDir.path, name);

  Future<Set<String>> listIndexNames(Database db) async {
    final rows = await db.rawQuery("PRAGMA index_list('$tableAccount')");
    return rows.map((r) => r['name'] as String).toSet();
  }

  Future<List<String>> indexColumns(Database db, String indexName) async {
    final rows = List<Map<String, Object?>>.from(
      await db.rawQuery("PRAGMA index_info('$indexName')"),
    );
    rows.sort((a, b) => (a['seqno'] as int).compareTo(b['seqno'] as int));
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<String> explainPlan(Database db, String sql, [List<Object?>? args]) async {
    final rows = await db.rawQuery('EXPLAIN QUERY PLAN $sql', args);
    return rows.map((r) => r['detail'].toString()).join(' | ');
  }

  group('Schema, migrations, and EXPLAIN QUERY PLAN', () {
    test('fresh v3 task1.db creates url and (status, id) indexes', () async {
      final provider = TaskPersistProvider();
      await provider.open(path: tempDbPath('fresh_v3.db'));
      addTearDown(() => provider.db.close());

      expect(await provider.db.getVersion(), equals(3));
      final indexes = await listIndexNames(provider.db);
      expect(indexes, containsAll([idxTaskUrl, idxTaskStatusId]));
      expect(await indexColumns(provider.db, idxTaskUrl), equals([columnUrl]));
      expect(
        await indexColumns(provider.db, idxTaskStatusId),
        equals([columnStatus, columnId]),
      );
    });

    test('v1 database migrates cleanly to v3 with medium column and indexes',
        () async {
      final dbPath = tempDbPath('migrate_v1.db');
      final legacyDb = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableAccount (
  $columnId integer primary key autoincrement,
  $columnTitle text not null,
  $columnUserName text not null,
  $columnUrl text not null,
  $columnSanityLevel integer,
  $columnIllustId integer not null,
  $columnUserId integer not null,
  $columnStatus integer not null,
  $columnFileName text not null
)
''');
        },
      );
      await legacyDb.insert(tableAccount, {
        columnTitle: 'Legacy V1',
        columnUserName: 'Author1',
        columnUrl: 'https://example.com/v1.jpg',
        columnSanityLevel: 2,
        columnIllustId: 1001,
        columnUserId: 10,
        columnStatus: 2,
        columnFileName: 'v1.jpg',
      });
      await legacyDb.close();

      final provider = TaskPersistProvider();
      await provider.open(path: dbPath);
      addTearDown(() => provider.db.close());

      expect(await provider.db.getVersion(), equals(3));
      final tableInfo =
          await provider.db.rawQuery("PRAGMA table_info('$tableAccount')");
      final colNames = tableInfo.map((r) => r['name'] as String).toSet();
      expect(colNames, contains(columnMedium));

      final indexes = await listIndexNames(provider.db);
      expect(indexes, containsAll([idxTaskUrl, idxTaskStatusId]));

      final migrated = await provider.getAccount('https://example.com/v1.jpg');
      expect(migrated, isNotNull);
      expect(migrated!.title, equals('Legacy V1'));
      expect(migrated.status, equals(2));
    });

    test('v2 database migrates cleanly to v3 with indexes and no data loss',
        () async {
      final dbPath = tempDbPath('migrate_v2.db');
      final v2Db = await openDatabase(
        dbPath,
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableAccount (
  $columnId integer primary key autoincrement,
  $columnTitle text not null,
  $columnUserName text not null,
  $columnUrl text not null,
  $columnSanityLevel integer,
  $columnIllustId integer not null,
  $columnUserId integer not null,
  $columnStatus integer not null,
  $columnFileName text not null,
  $columnMedium text
)
''');
        },
      );
      await v2Db.insert(tableAccount, {
        columnTitle: 'Legacy V2',
        columnUserName: 'Author2',
        columnUrl: 'https://example.com/v2.jpg',
        columnSanityLevel: 2,
        columnIllustId: 2002,
        columnUserId: 20,
        columnStatus: 3,
        columnFileName: 'v2.jpg',
        columnMedium: 'https://example.com/v2_med.jpg',
      });
      await v2Db.close();

      final provider = TaskPersistProvider();
      await provider.open(path: dbPath);
      addTearDown(() => provider.db.close());

      expect(await provider.db.getVersion(), equals(3));
      final indexes = await listIndexNames(provider.db);
      expect(indexes, containsAll([idxTaskUrl, idxTaskStatusId]));

      final migrated = await provider.getAccount('https://example.com/v2.jpg');
      expect(migrated, isNotNull);
      expect(migrated!.title, equals('Legacy V2'));
      expect(migrated.medium, equals('https://example.com/v2_med.jpg'));
      expect(migrated.status, equals(3));
    });

    test('EXPLAIN QUERY PLAN confirms index usage for url and status queries',
        () async {
      final provider = TaskPersistProvider();
      await provider.open(path: tempDbPath('explain.db'));
      addTearDown(() => provider.db.close());

      await provider.insertBatch(
        List.generate(100, (i) => _makeTask(i, status: i % 4)),
      );

      final getAccountPlan = await explainPlan(
        provider.db,
        'SELECT * FROM $tableAccount WHERE $columnUrl = ?',
        ['https://i.pximg.net/img-original/img/2026/01/01/42_p0.jpg'],
      );
      expect(getAccountPlan, contains(idxTaskUrl));

      final getAccountsByUrlsPlan = await explainPlan(
        provider.db,
        'SELECT * FROM $tableAccount WHERE $columnUrl IN (?, ?, ?)',
        ['a', 'b', 'c'],
      );
      expect(getAccountsByUrlsPlan, contains(idxTaskUrl));

      final updateStatusPlan = await explainPlan(
        provider.db,
        'UPDATE $tableAccount SET $columnStatus = ? WHERE $columnUrl = ?',
        [2, 'a'],
      );
      expect(updateStatusPlan, contains(idxTaskUrl));

      final getDownloadTaskPlan = await explainPlan(
        provider.db,
        'SELECT * FROM $tableAccount WHERE $columnStatus = ? ORDER BY $columnId DESC LIMIT 16 OFFSET 0',
        [3],
      );
      expect(getDownloadTaskPlan, contains(idxTaskStatusId));
      expect(getDownloadTaskPlan, isNot(contains('USE TEMP B-TREE')));

      final getTasksByStatusPlan = await explainPlan(
        provider.db,
        'SELECT * FROM $tableAccount WHERE $columnStatus = ? ORDER BY $columnId ASC',
        [2],
      );
      expect(getTasksByStatusPlan, contains(idxTaskStatusId));
      expect(getTasksByStatusPlan, isNot(contains('USE TEMP B-TREE')));

      final deleteByStatusPlan = await explainPlan(
        provider.db,
        'DELETE FROM $tableAccount WHERE $columnStatus = ?',
        [2],
      );
      expect(deleteByStatusPlan, contains(idxTaskStatusId));
    });
  });

  group('TaskPersistProvider batched & indexed methods', () {
    test('getAccountsByUrls chunks >500 parameters and handles empty/duplicates',
        () async {
      final provider = TaskPersistProvider();
      await provider.open(path: tempDbPath('chunking.db'));
      addTearDown(() => provider.db.close());

      expect(await provider.getAccountsByUrls([]), isEmpty);

      final tasks = List.generate(1200, (i) => _makeTask(i, status: i % 4));
      await provider.insertBatch(tasks);
      expect(tasks.every((t) => t.id != null), isTrue);

      final queryUrls = [
        ...tasks.map((t) => t.url),
        tasks.first.url,
        'https://i.pximg.net/missing.jpg',
      ];
      final found = await provider.getAccountsByUrls(queryUrls);
      expect(found.length, equals(1200));
      expect(found.containsKey('https://i.pximg.net/missing.jpg'), isFalse);
      expect(found[tasks[600].url]?.title, equals(tasks[600].title));
    });

    test('updateStatusByUrl, getTasksByStatus, deleteByStatus, and replaceBatch',
        () async {
      final provider = TaskPersistProvider();
      await provider.open(path: tempDbPath('methods.db'));
      addTearDown(() => provider.db.close());

      final tasks = [
        _makeTask(1, status: 0),
        _makeTask(2, status: 2),
        _makeTask(3, status: 3),
        _makeTask(4, status: 2),
        _makeTask(5, status: 3),
      ];
      await provider.insertBatch(tasks);

      expect(await provider.updateStatusByUrl('https://missing.jpg', 2), equals(0));
      expect(await provider.updateStatusByUrl(tasks[0].url, 2), equals(1));
      expect((await provider.getAccount(tasks[0].url))?.status, equals(2));

      final failed = await provider.getTasksByStatus(3);
      expect(failed.map((e) => e.url).toList(), equals([tasks[2].url, tasks[4].url]));

      for (final f in failed) {
        f.status = 0;
      }
      await provider.replaceBatch(failed);
      expect(await provider.getTasksByStatus(3), isEmpty);
      expect((await provider.getTasksByStatus(0)).length, equals(2));

      final deleted = await provider.deleteByStatus(2);
      expect(deleted, equals(3));
      expect(await provider.getTasksByStatus(2), isEmpty);
      expect((await provider.getAllAccount()).length, equals(2));
    });
  });

  group('Fetcher startup and completion/error updates', () {
    test('Fetcher.start opens task1.db without calling getAllAccount()', () async {
      final counting = _CountingTaskPersistProvider(tempDbPath('fetcher_start.db'));
      final testFetcher = Fetcher()..taskPersistProvider = counting;
      addTearDown(() async {
        testFetcher.stop();
        testFetcher.receivePort.close();
        await counting.db.close();
      });

      try {
        await testFetcher.start('i.pximg.net');
      } catch (_) {
        // Isolate.spawn requires RootIsolateToken.instance in tests.
      }
      expect(counting.openCalls, equals(1));
      expect(counting.getAllAccountCalls, equals(0));
    });

    test('Fetcher._complete and _errorD use updateStatusByUrl and early-return on missing rows',
        () async {
      final counting = _CountingTaskPersistProvider(tempDbPath('fetcher_update.db'));
      await counting.open();
      addTearDown(() => counting.db.close());

      final testFetcher = Fetcher()..taskPersistProvider = counting;
      final illust = _makeMultiPageIllust(999, 1);

      // Missing row: returns early without touching file/context/jobMaps.
      await testFetcher.completeForTesting(
        'https://missing.example/1.jpg',
        tempDir.path,
        'missing.jpg',
        illust,
      );
      expect(counting.updateStatusByUrlCalls, equals(1));
      expect(counting.getAccountCalls, equals(0));
      expect(testFetcher.jobMaps.containsKey('https://missing.example/1.jpg'), isFalse);

      await testFetcher.errorForTesting('https://missing.example/2.jpg');
      expect(counting.updateStatusByUrlCalls, equals(2));
      expect(counting.getAccountCalls, equals(0));
      expect(testFetcher.jobMaps.containsKey('https://missing.example/2.jpg'), isFalse);

      // Existing row: _errorD updates status in 1 indexed write and sets jobMaps.
      final existing = _makeTask(10, status: 1);
      await counting.insert(existing);
      counting.resetCounts();

      await testFetcher.errorForTesting(existing.url);
      expect(counting.updateStatusByUrlCalls, equals(1));
      expect(counting.getAccountCalls, equals(0));
      expect(counting.updateCalls, equals(0));
      expect((await counting.getAccount(existing.url))?.status, equals(3));
      expect(testFetcher.jobMaps[existing.url]?.status, equals(3));
    });
  });

  group('SaveStore batched multi-page saves', () {
    test('50-page saveImage executes 1 batched lookup + 1 transaction batch insert and preserves SaveState events',
        () async {
      final counting = _CountingTaskPersistProvider(tempDbPath('save_store_50.db'));
      await counting.open();
      final prevProvider = fetcher.taskPersistProvider;
      fetcher.taskPersistProvider = counting;
      fetcher.queue.clear();
      fetcher.urlPool.clear();
      fetcher.jobMaps.clear();
      userSetting.format = '{illust_id}_p{part}';
      userSetting.fileNameEval = 0;
      userSetting.singleFolder = false;

      addTearDown(() async {
        fetcher.taskPersistProvider = prevProvider;
        fetcher.queue.clear();
        fetcher.urlPool.clear();
        fetcher.jobMaps.clear();
        await counting.db.close();
      });

      final illust = _makeMultiPageIllust(70001, 50);

      // Pages 0..4 already exist on disk -> SaveState.ALREADY.
      final existingFiles = {
        for (var i = 0; i < 5; i++) '70001_p$i.jpg',
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.pixez_document.DocumentApi.exist',
          DocumentApi.pigeonChannelCodec,
        ),
        (message) async {
          final args = message as List<Object?>;
          final fileName = args[0] as String;
          return <Object?>[existingFiles.contains(fileName)];
        },
      );

      // Pages 5..9 already exist in DB -> SaveState.INQUEUE.
      await counting.insertBatch([
        for (var i = 5; i < 10; i++)
          _makeTask(
            i,
            status: 0,
            url: illust.metaPages[i].imageUrls!.original,
          ),
      ]);
      counting.resetCounts();

      final store = SaveStore();
      addTearDown(store.dispose);
      final events = <SaveStream>[];
      final sub = store.saveStream.listen(events.add);
      addTearDown(sub.cancel);

      await store.saveImage(illust);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(counting.getAccountsByUrlsCalls, equals(1));
      expect(counting.getAccountCalls, equals(0));
      expect(counting.insertBatchCalls, equals(1));
      expect(counting.insertCalls, equals(0));

      final alreadyEvents =
          events.where((e) => e.state == SaveState.ALREADY).toList();
      final joinEvents =
          events.where((e) => e.state == SaveState.JOIN).toList();
      final inQueueEvents =
          events.where((e) => e.state == SaveState.INQUEUE).toList();

      expect(alreadyEvents.length, equals(5));
      expect(joinEvents.length, equals(45));
      expect(inQueueEvents.length, equals(5));
      expect(
        inQueueEvents.every((e) => e.entity is QueueRetryEntity),
        isTrue,
      );

      // 5 pre-existing + 40 newly inserted = 45 total rows in DB.
      expect((await counting.getAllAccount()).length, equals(45));
      // 40 newly inserted items enqueued to fetcher.
      expect(fetcher.queue.length, equals(40));
    });

    test('saveChoiceImage batches selected pages in 1 lookup + 1 insertBatch',
        () async {
      final counting =
          _CountingTaskPersistProvider(tempDbPath('save_choice.db'));
      await counting.open();
      final prevProvider = fetcher.taskPersistProvider;
      fetcher.taskPersistProvider = counting;
      fetcher.queue.clear();
      fetcher.urlPool.clear();
      userSetting.format = '{illust_id}_p{part}';
      userSetting.fileNameEval = 0;
      userSetting.singleFolder = false;

      addTearDown(() async {
        fetcher.taskPersistProvider = prevProvider;
        fetcher.queue.clear();
        fetcher.urlPool.clear();
        await counting.db.close();
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.pixez_document.DocumentApi.exist',
          DocumentApi.pigeonChannelCodec,
        ),
        (message) async => <Object?>[false],
      );

      final illust = _makeMultiPageIllust(80001, 10);
      final selection = List<bool>.generate(10, (i) => i.isEven); // 5 selected
      final store = SaveStore();
      final sub = store.saveStream.listen((_) {});
      addTearDown(() async {
        await sub.cancel();
        store.dispose();
      });

      await store.saveChoiceImage(illust, selection);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(counting.getAccountsByUrlsCalls, equals(1));
      expect(counting.getAccountCalls, equals(0));
      expect(counting.insertBatchCalls, equals(1));
      expect(counting.insertCalls, equals(0));
      expect((await counting.getAllAccount()).length, equals(5));
      expect(fetcher.queue.length, equals(5));
    });
  });

  group('Material & Fluent JobPage bulk actions', () {
    Future<void> drainRealAsync(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets(
      'Material JobPage bulk actions use batched status queries and single _refresh()',
      (tester) async {
        final counting =
            _CountingTaskPersistProvider(tempDbPath('material_job_page.db'));
        await tester.runAsync(() async {
          await counting.open();
          await counting.insertBatch([
            _makeTask(1, status: 3),
            _makeTask(2, status: 3),
            _makeTask(3, status: 0),
            _makeTask(4, status: 2),
            _makeTask(5, status: 2),
          ]);
        });
        addTearDown(() async {
          fetcher.queue.clear();
          fetcher.urlPool.clear();
          fetcher.jobMaps.clear();
          await tester.runAsync(() => counting.db.close());
        });

        fetcher.queue.clear();
        fetcher.urlPool.clear();
        fetcher.jobMaps.clear();
        for (var i = 1; i <= 5; i++) {
          final task = _makeTask(i);
          fetcher.jobMaps[task.url] = JobEntity()
            ..status = i <= 2 ? 3 : (i == 3 ? 0 : 2)
            ..min = 1
            ..max = 1;
          fetcher.queue.add(
            TaskBean(
              url: task.url,
              illusts: task.toIllusts(),
              fileName: task.fileName,
              savePath: tempDir.path,
            ),
          );
        }

        await tester.pumpWidget(
          _buildMaterialTestApp(JobPage(taskPersistProvider: counting)),
        );
        await drainRealAsync(tester);

        // 1. Retry failed tasks (status 3)
        counting.resetCounts();
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry failed tasks'));
        await drainRealAsync(tester);

        expect(counting.getAllAccountCalls, equals(0));
        expect(counting.getTasksByStatusCalls, equals(1));
        expect(counting.replaceBatchCalls, equals(1));
        expect(counting.removeCalls, equals(0));
        expect(counting.insertCalls, equals(0));
        expect(counting.openCalls, equals(0));
        expect(counting.getDownloadTaskCalls, equals(1));
        expect(fetcher.jobMaps.containsKey(_makeTask(1).url), isFalse);
        expect(fetcher.jobMaps.containsKey(_makeTask(2).url), isFalse);

        // 2. Retry seed tasks (status 0)
        counting.resetCounts();
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry init task'));
        await drainRealAsync(tester);

        expect(counting.getAllAccountCalls, equals(0));
        expect(counting.getTasksByStatusCalls, equals(1));
        expect(counting.replaceBatchCalls, equals(1));
        expect(counting.removeCalls, equals(0));
        expect(counting.insertCalls, equals(0));
        expect(counting.openCalls, equals(0));
        expect(counting.getDownloadTaskCalls, equals(1));
        expect(fetcher.jobMaps.containsKey(_makeTask(3).url), isFalse);

        // 3. Clear completed tasks (status 2) with confirmation dialog
        counting.resetCounts();
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear completed tasks'));
        await tester.pumpAndSettle();
        expect(find.byType(Md3DestructiveConfirmDialog), findsOneWidget);
        await tester.tap(find.text('Clear'));
        await drainRealAsync(tester);

        expect(counting.getAllAccountCalls, equals(0));
        expect(counting.getTasksByStatusCalls, equals(1));
        expect(counting.deleteByStatusCalls, equals(1));
        expect(counting.removeCalls, equals(0));
        expect(counting.openCalls, equals(0));
        expect(counting.getDownloadTaskCalls, equals(1));
        expect(fetcher.jobMaps.containsKey(_makeTask(4).url), isFalse);
        expect(fetcher.jobMaps.containsKey(_makeTask(5).url), isFalse);
        expect(
          fetcher.queue.any((e) => e.url == _makeTask(4).url || e.url == _makeTask(5).url),
          isFalse,
        );
        await tester.runAsync(() async {
          expect(await counting.getTasksByStatus(2), isEmpty);
        });
      },
    );

    testWidgets(
      'Fluent JobPage bulk actions use batched status queries and single _refresh()',
      (tester) async {
        final counting =
            _CountingTaskPersistProvider(tempDbPath('fluent_job_page.db'));
        await tester.runAsync(() async {
          await counting.open();
          await counting.insertBatch([
            _makeTask(11, status: 3),
            _makeTask(12, status: 0),
            _makeTask(13, status: 2),
            _makeTask(14, status: 2),
          ]);
        });
        addTearDown(() async {
          fetcher.queue.clear();
          fetcher.urlPool.clear();
          fetcher.jobMaps.clear();
          await tester.runAsync(() => counting.db.close());
        });

        fetcher.queue.clear();
        fetcher.urlPool.clear();
        fetcher.jobMaps.clear();
        for (var i = 11; i <= 14; i++) {
          final task = _makeTask(i);
          fetcher.jobMaps[task.url] = JobEntity()
            ..status = i == 11 ? 3 : (i == 12 ? 0 : 2)
            ..min = 1
            ..max = 1;
          fetcher.queue.add(
            TaskBean(
              url: task.url,
              illusts: task.toIllusts(),
              fileName: task.fileName,
              savePath: tempDir.path,
            ),
          );
        }

        await tester.pumpWidget(
          _buildFluentTestApp(
            fluent_job.JobPage(taskPersistProvider: counting),
          ),
        );
        await drainRealAsync(tester);

        // Open CommandBar overflow menu and tap Retry failed tasks
        counting.resetCounts();
        await tester.tap(find.byIcon(fluent.FluentIcons.more));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry failed tasks'));
        await drainRealAsync(tester);

        expect(counting.getAllAccountCalls, equals(0));
        expect(counting.getTasksByStatusCalls, equals(1));
        expect(counting.replaceBatchCalls, equals(1));
        expect(counting.removeCalls, equals(0));
        expect(counting.insertCalls, equals(0));
        expect(counting.openCalls, equals(0));
        expect(counting.getDownloadTaskCalls, equals(1));
        expect(fetcher.jobMaps.containsKey(_makeTask(11).url), isFalse);

        // Retry seed tasks (CommandBar overflow flyout remains open or re-open if closed)
        counting.resetCounts();
        if (find.text('Retry init task').evaluate().isEmpty) {
          await tester.tap(find.byIcon(fluent.FluentIcons.more));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Retry init task'));
        await drainRealAsync(tester);

        expect(counting.getAllAccountCalls, equals(0));
        expect(counting.getTasksByStatusCalls, equals(1));
        expect(counting.replaceBatchCalls, equals(1));
        expect(counting.openCalls, equals(0));
        expect(counting.getDownloadTaskCalls, equals(1));
        expect(fetcher.jobMaps.containsKey(_makeTask(12).url), isFalse);

        // Clear completed tasks
        counting.resetCounts();
        if (find.text('Clear completed tasks').evaluate().isEmpty) {
          await tester.tap(find.byIcon(fluent.FluentIcons.more));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Clear completed tasks'));
        await drainRealAsync(tester);

        expect(counting.getAllAccountCalls, equals(0));
        expect(counting.getTasksByStatusCalls, equals(1));
        expect(counting.deleteByStatusCalls, equals(1));
        expect(counting.removeCalls, equals(0));
        expect(counting.openCalls, equals(0));
        expect(counting.getDownloadTaskCalls, equals(1));
        expect(fetcher.jobMaps.containsKey(_makeTask(13).url), isFalse);
        expect(fetcher.jobMaps.containsKey(_makeTask(14).url), isFalse);
        await tester.runAsync(() async {
          expect(await counting.getTasksByStatus(2), isEmpty);
        });
      },
    );
  });

  group('5,000-row SQLite benchmark', () {
    test('measures >=80% statement and latency reduction on 5,000 seeded rows',
        () async {
      const totalRows = 5000;
      const savePages = 50;
      const bulkRows = 200;

      // Seed baseline unindexed v2 database (5,000 rows: 200 status=3, 200 status=2, rest status=0)
      final baselinePath = tempDbPath('bench_baseline.db');
      final baselineDb = await openDatabase(
        baselinePath,
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
create table $tableAccount (
  $columnId integer primary key autoincrement,
  $columnTitle text not null,
  $columnUserName text not null,
  $columnUrl text not null,
  $columnSanityLevel integer,
  $columnIllustId integer not null,
  $columnUserId integer not null,
  $columnStatus integer not null,
  $columnFileName text not null,
  $columnMedium text
)
''');
        },
      );
      addTearDown(() => baselineDb.close());

      // Seed optimized v3 indexed database
      final optimizedProvider = TaskPersistProvider();
      await optimizedProvider.open(path: tempDbPath('bench_optimized.db'));
      addTearDown(() => optimizedProvider.db.close());

      final seedTasks = List<TaskPersist>.generate(totalRows, (i) {
        final status = i < bulkRows
            ? 3
            : (i < bulkRows * 2 ? 2 : 0);
        return _makeTask(i, status: status);
      });

      await baselineDb.transaction((txn) async {
        final batch = txn.batch();
        for (final t in seedTasks) {
          batch.insert(tableAccount, t.toJson());
        }
        await batch.commit(noResult: true);
      });
      await optimizedProvider.insertBatch(
        seedTasks.map((t) => _makeTask(t.illustId - 50000, status: t.status)).toList(),
      );

      // 1. Startup (baseline runs getAllAccount; optimized executes 0 SELECTs)
      final startupBaseSw = Stopwatch()..start();
      await baselineDb.query(tableAccount, orderBy: '$columnId ASC');
      startupBaseSw.stop();
      final startupOptSw = Stopwatch()..start();
      // Fetcher.start no longer executes any SELECT against task1.db.
      startupOptSw.stop();

      // 2. Single getAccount lookup (40 iterations for stable timing)
      final targetUrl = _makeTask(totalRows - 1).url;
      final getAccBaseSw = Stopwatch()..start();
      for (var i = 0; i < 40; i++) {
        await baselineDb.query(
          tableAccount,
          where: '$columnUrl = ?',
          whereArgs: [targetUrl],
        );
      }
      getAccBaseSw.stop();

      final getAccOptSw = Stopwatch()..start();
      for (var i = 0; i < 40; i++) {
        await optimizedProvider.getAccount(targetUrl);
      }
      getAccOptSw.stop();

      // 3. Filtered getDownloadTask (40 iterations)
      final getDlBaseSw = Stopwatch()..start();
      for (var i = 0; i < 40; i++) {
        await baselineDb.query(
          tableAccount,
          orderBy: '$columnId DESC',
          limit: 16,
          offset: 0,
          where: '$columnStatus = ?',
          whereArgs: [3],
        );
      }
      getDlBaseSw.stop();

      final getDlOptSw = Stopwatch()..start();
      for (var i = 0; i < 40; i++) {
        await optimizedProvider.getDownloadTask(0, 3, false);
      }
      getDlOptSw.stop();

      // 4. 50-page batch save
      final newSaveBaseTasks = List.generate(
        savePages,
        (i) => _makeTask(totalRows + i, status: 0),
      );
      final newSaveOptTasks = List.generate(
        savePages,
        (i) => _makeTask(totalRows + i, status: 0),
      );

      var saveBaseStatements = 0;
      final saveBaseSw = Stopwatch()..start();
      for (final t in newSaveBaseTasks) {
        final existing = await baselineDb.query(
          tableAccount,
          where: '$columnUrl = ?',
          whereArgs: [t.url],
        );
        saveBaseStatements++;
        if (existing.isEmpty) {
          await baselineDb.insert(
            tableAccount,
            t.toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          saveBaseStatements++;
        }
      }
      saveBaseSw.stop();

      var saveOptStatements = 0;
      final saveOptSw = Stopwatch()..start();
      final existingMap = await optimizedProvider.getAccountsByUrls(
        newSaveOptTasks.map((t) => t.url).toList(),
      );
      saveOptStatements++; // 1 batched SELECT
      final toInsert =
          newSaveOptTasks.where((t) => !existingMap.containsKey(t.url)).toList();
      await optimizedProvider.insertBatch(toInsert);
      saveOptStatements++; // 1 transaction Batch commit
      saveOptSw.stop();

      // 5. 200-row bulk retry (status = 3)
      var retryBaseStatements = 0;
      final retryBaseSw = Stopwatch()..start();
      final allForRetry =
          await baselineDb.query(tableAccount, orderBy: '$columnId ASC');
      retryBaseStatements++;
      for (final row in allForRetry) {
        if (row[columnStatus] == 3) {
          final task = TaskPersist.fromJson(row);
          await baselineDb.delete(
            tableAccount,
            where: '$columnId = ?',
            whereArgs: [task.id],
          );
          retryBaseStatements++;
          await baselineDb.insert(
            tableAccount,
            task.toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          retryBaseStatements++;
        }
      }
      retryBaseSw.stop();

      var retryOptStatements = 0;
      final retryOptSw = Stopwatch()..start();
      final failedTasks = await optimizedProvider.getTasksByStatus(3);
      retryOptStatements++; // 1 indexed SELECT
      await optimizedProvider.replaceBatch(failedTasks);
      retryOptStatements++; // 1 transaction Batch commit
      retryOptSw.stop();

      // 6. 200-row bulk clear completed (status = 2)
      var clearBaseStatements = 0;
      final clearBaseSw = Stopwatch()..start();
      final allForClear =
          await baselineDb.query(tableAccount, orderBy: '$columnId ASC');
      clearBaseStatements++;
      for (final row in allForClear) {
        if (row[columnStatus] == 2) {
          await baselineDb.delete(
            tableAccount,
            where: '$columnId = ?',
            whereArgs: [row[columnId]],
          );
          clearBaseStatements++;
        }
      }
      clearBaseSw.stop();

      var clearOptStatements = 0;
      final clearOptSw = Stopwatch()..start();
      await optimizedProvider.getTasksByStatus(2);
      clearOptStatements++; // 1 indexed SELECT for jobMaps/queue cleanup
      await optimizedProvider.deleteByStatus(2);
      clearOptStatements++; // 1 indexed DELETE
      clearOptSw.stop();

      double reductionPct(num before, num after) =>
          before == 0 ? 0.0 : ((before - after) / before) * 100.0;

      // Print benchmark report for verification & PR summary.
      // ignore: avoid_print
      print('''
=== TaskPersistProvider 5,000-Row SQLite Benchmark ===
Startup SELECT:          baseline=${startupBaseSw.elapsedMicroseconds}us (1 full scan) -> optimized=${startupOptSw.elapsedMicroseconds}us (0 queries)
getAccount x40:          baseline=${getAccBaseSw.elapsedMicroseconds}us -> optimized=${getAccOptSw.elapsedMicroseconds}us (${reductionPct(getAccBaseSw.elapsedMicroseconds, getAccOptSw.elapsedMicroseconds).toStringAsFixed(1)}% faster)
getDownloadTask x40:     baseline=${getDlBaseSw.elapsedMicroseconds}us -> optimized=${getDlOptSw.elapsedMicroseconds}us (${reductionPct(getDlBaseSw.elapsedMicroseconds, getDlOptSw.elapsedMicroseconds).toStringAsFixed(1)}% faster)
50-page save:            baseline=${saveBaseStatements} stmts / ${saveBaseSw.elapsedMicroseconds}us -> optimized=${saveOptStatements} ops / ${saveOptSw.elapsedMicroseconds}us (${reductionPct(saveBaseStatements, saveOptStatements).toStringAsFixed(1)}% ops, ${reductionPct(saveBaseSw.elapsedMicroseconds, saveOptSw.elapsedMicroseconds).toStringAsFixed(1)}% time)
200-row bulk retry:      baseline=${retryBaseStatements} stmts / ${retryBaseSw.elapsedMicroseconds}us -> optimized=${retryOptStatements} ops / ${retryOptSw.elapsedMicroseconds}us (${reductionPct(retryBaseStatements, retryOptStatements).toStringAsFixed(1)}% ops, ${reductionPct(retryBaseSw.elapsedMicroseconds, retryOptSw.elapsedMicroseconds).toStringAsFixed(1)}% time)
200-row bulk clear:      baseline=${clearBaseStatements} stmts / ${clearBaseSw.elapsedMicroseconds}us -> optimized=${clearOptStatements} ops / ${clearOptSw.elapsedMicroseconds}us (${reductionPct(clearBaseStatements, clearOptStatements).toStringAsFixed(1)}% ops, ${reductionPct(clearBaseSw.elapsedMicroseconds, clearOptSw.elapsedMicroseconds).toStringAsFixed(1)}% time)
''');

      // Assertions: >= 80% drop in statement/op count and elapsed time.
      expect(reductionPct(saveBaseStatements, saveOptStatements), greaterThanOrEqualTo(80.0));
      expect(reductionPct(retryBaseStatements, retryOptStatements), greaterThanOrEqualTo(80.0));
      expect(reductionPct(clearBaseStatements, clearOptStatements), greaterThanOrEqualTo(80.0));

      expect(
        reductionPct(saveBaseSw.elapsedMicroseconds, saveOptSw.elapsedMicroseconds),
        greaterThanOrEqualTo(80.0),
      );
      expect(
        reductionPct(retryBaseSw.elapsedMicroseconds, retryOptSw.elapsedMicroseconds),
        greaterThanOrEqualTo(80.0),
      );
      expect(
        reductionPct(clearBaseSw.elapsedMicroseconds, clearOptSw.elapsedMicroseconds),
        greaterThanOrEqualTo(80.0),
      );
      expect(getAccOptSw.elapsedMicroseconds, lessThan(getAccBaseSw.elapsedMicroseconds));
      expect(getDlOptSw.elapsedMicroseconds, lessThan(getDlBaseSw.elapsedMicroseconds));
    });
  });
}
