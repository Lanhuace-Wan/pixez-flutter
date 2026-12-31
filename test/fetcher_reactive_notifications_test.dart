import 'dart:async';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/fluent/page/task/job_page.dart' as fluent_job;
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/save_path_utils.dart';
import 'package:pixez/store/save_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestTaskPersistProvider extends TaskPersistProvider {
  final String dbPath;
  final List<({String url, int status})> statusUpdates = [];

  _TestTaskPersistProvider(this.dbPath);

  @override
  Future open({String? path}) => super.open(path: path ?? dbPath);

  @override
  Future<int> updateStatusByUrl(String url, int status) {
    statusUpdates.add((url: url, status: status));
    return super.updateStatusByUrl(url, status);
  }

  Future<void> close() async {
    await db.close();
  }
}

Illusts _sampleIllust({required int id, required String title}) {
  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/${id}_sq.jpg',
      medium: 'https://example.com/${id}_m.jpg',
      large: 'https://example.com/${id}_l.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 100 + id,
      name: 'Artist $id',
      account: 'artist_$id',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/u_$id.jpg',
      ),
      comment: '',
      isFollowed: false,
    ),
    tags: const [],
    tools: const [],
    createDate: '2026-01-01T00:00:00+00:00',
    pageCount: 1,
    width: 1000,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/${id}_orig.jpg',
    ),
    metaPages: const [],
    totalView: 10,
    totalBookmarks: 5,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

TaskPersist _makeTask(int id, {required int status, String? title}) {
  return TaskPersist(
    userName: 'Artist $id',
    title: title ?? 'Task $id',
    url: 'https://i.pximg.net/img-original/img/2026/01/01/${id}_p0.jpg',
    userId: 1000 + id,
    illustId: id,
    fileName: '${id}_p0.jpg',
    status: status,
  );
}

Widget _buildMaterialApp(Widget home) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

Widget _buildFluentApp(Widget home) {
  return fluent.FluentApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

Future<void> _settleAsync(WidgetTester tester, {int ticks = 4}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  var dbCounter = 0;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_fetcher_reactive_');
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getTemporaryDirectory' ||
              call.method == 'getApplicationDocumentsDirectory' ||
              call.method == 'getApplicationSupportDirectory') {
            return tempDir.path;
          }
          return null;
        });
  });

  tearDownAll(() async {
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
    return p.join(tempDir.path, 'reactive_task_$dbCounter.db');
  }

  group('Fetcher reactive ChangeNotifier unit tests', () {
    late Fetcher localFetcher;
    late _TestTaskPersistProvider provider;

    setUp(() async {
      provider = _TestTaskPersistProvider(nextDbPath());
      await provider.open();
      localFetcher = Fetcher()..taskPersistProvider = provider;
    });

    tearDown(() async {
      localFetcher.stop();
      localFetcher.receivePort.close();
      localFetcher.dispose();
      await provider.close();
    });

    test(
      'urlPool is a Set<String> preserving insertion order with O(1) lookup',
      () {
        expect(localFetcher.urlPool, isA<Set<String>>());
        localFetcher.urlPool.add('https://example.com/a.jpg');
        localFetcher.urlPool.add('https://example.com/b.jpg');
        localFetcher.urlPool.add('https://example.com/a.jpg');
        expect(localFetcher.urlPool.length, equals(2));
        expect(
          localFetcher.urlPool.toList(),
          equals(['https://example.com/a.jpg', 'https://example.com/b.jpg']),
        );
        expect(
          localFetcher.urlPool.remove('https://example.com/a.jpg'),
          isTrue,
        );
        expect(
          localFetcher.urlPool.contains('https://example.com/a.jpg'),
          isFalse,
        );
      },
    );

    test('save, nextJob, removeJob, and removeJobs emit immediate structural notifications', () async {
      final events = <FetcherChangeType>[];
      localFetcher.addListener(() {
        events.add(localFetcher.lastChangeType);
      });

      final prevMax = userSetting.maxRunningTask;
      userSetting.maxRunningTask = 1;
      try {
        await localFetcher.save(
          'https://example.com/1.jpg',
          _sampleIllust(id: 1, title: 'One'),
          '1.jpg',
        );
        expect(events, equals([FetcherChangeType.structural]));
        expect(
          localFetcher.urlPool.contains('https://example.com/1.jpg'),
          isTrue,
        );

        // Second save stays queued (maxRunningTask == 1), still notifies structurally.
        await localFetcher.save(
          'https://example.com/2.jpg',
          _sampleIllust(id: 2, title: 'Two'),
          '2.jpg',
        );
        expect(events.length, equals(2));
        expect(
          localFetcher.urlPool.contains('https://example.com/2.jpg'),
          isFalse,
        );

        // Free slot by completing/removing first task from queue and urlPool, then call nextJob().
        localFetcher.queue.removeWhere(
          (element) => element.url == 'https://example.com/1.jpg',
        );
        localFetcher.urlPool.remove('https://example.com/1.jpg');
        localFetcher.nextJob();
        expect(events.length, equals(3));
        expect(events.last, equals(FetcherChangeType.structural));
        expect(
          localFetcher.urlPool.contains('https://example.com/2.jpg'),
          isTrue,
        );

        // removeJob removes from urlPool, jobMaps, and queue and notifies.
        localFetcher.jobMaps['https://example.com/2.jpg'] = JobEntity()
          ..status = 1;
        localFetcher.removeJob('https://example.com/2.jpg');
        expect(events.length, equals(4));
        expect(
          localFetcher.urlPool.contains('https://example.com/2.jpg'),
          isFalse,
        );
        expect(
          localFetcher.jobMaps.containsKey('https://example.com/2.jpg'),
          isFalse,
        );
        expect(
          localFetcher.queue.any((e) => e.url == 'https://example.com/2.jpg'),
          isFalse,
        );

        // removeJobs removes multiple items in one batch and notifies once.
        await localFetcher.save(
          'https://example.com/3.jpg',
          _sampleIllust(id: 3, title: 'Three'),
          '3.jpg',
        );
        localFetcher.jobMaps['https://example.com/3.jpg'] = JobEntity()
          ..status = 1;
        localFetcher.removeJobs(['https://example.com/3.jpg']);
        expect(events.length, equals(6));
        expect(localFetcher.queue, isEmpty);
        expect(
          localFetcher.jobMaps.containsKey('https://example.com/3.jpg'),
          isFalse,
        );
      } finally {
        userSetting.maxRunningTask = prevMax;
      }
    });

    test('PROGRESS updates this.jobMaps (not global fetcher) and throttles to ~200ms', () async {
      final events = <FetcherChangeType>[];
      localFetcher.addListener(() {
        events.add(localFetcher.lastChangeType);
      });

      const url = 'https://example.com/progress.jpg';
      fetcher.jobMaps.remove(url);

      // Burst 10 progress messages synchronously.
      for (var i = 1; i <= 10; i++) {
        localFetcher.handleMessageForTesting(
          IsoContactBean(
            state: IsoTaskState.PROGRESS,
            data: IsoProgressBean(min: i * 10, total: 100, url: url),
          ),
        );
      }

      // Leading edge fires once immediately; remaining 9 are coalesced.
      expect(events, equals([FetcherChangeType.progress]));
      expect(localFetcher.jobMaps[url]?.min, equals(100));
      expect(localFetcher.jobMaps[url]?.max, equals(100));
      expect(fetcher.jobMaps.containsKey(url), isFalse);
      expect(localFetcher.hasPendingProgressTimer, isTrue);

      // After throttle window (200ms), trailing edge delivers once.
      await Future<void>.delayed(const Duration(milliseconds: 230));
      expect(events.length, equals(2));
      expect(events.last, equals(FetcherChangeType.progress));

      // stop() cancels any pending cooldown timer cleanly.
      localFetcher.stop();
      expect(localFetcher.hasPendingProgressTimer, isFalse);
    });

    test('COMPLETE, ERROR, and _errorD remove from this.jobMaps and notify immediately', () async {
      final events = <FetcherChangeType>[];
      localFetcher.addListener(() {
        events.add(localFetcher.lastChangeType);
      });

      final task = _makeTask(50, status: 0);
      await provider.insert(task);
      final taskBean = TaskBean(
        url: task.url,
        illusts: _sampleIllust(id: 50, title: 'Err'),
        fileName: task.fileName,
        savePath: tempDir.path,
      );
      localFetcher.queue.add(taskBean);
      localFetcher.urlPool.add(task.url);
      localFetcher.jobMaps[task.url] = JobEntity()
        ..status = 1
        ..min = 50
        ..max = 100;

      // Trigger a progress event so a throttle timer is active.
      localFetcher.handleMessageForTesting(
        IsoContactBean(
          state: IsoTaskState.PROGRESS,
          data: IsoProgressBean(min: 60, total: 100, url: task.url),
        ),
      );
      expect(localFetcher.hasPendingProgressTimer, isTrue);

      // ERROR cancels throttle timer, removes from urlPool/queue/jobMaps, and notifies structurally.
      localFetcher.handleMessageForTesting(
        IsoContactBean(state: IsoTaskState.ERROR, data: taskBean),
      );
      expect(localFetcher.hasPendingProgressTimer, isFalse);
      expect(localFetcher.urlPool.contains(task.url), isFalse);
      expect(localFetcher.queue, isEmpty);
      expect(localFetcher.jobMaps.containsKey(task.url), isFalse);
      expect(events.last, equals(FetcherChangeType.structural));

      // Wait for async _errorD() to update DB and emit its structural notification.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(localFetcher.jobMaps[task.url]?.status, equals(3));
      expect(
        events.where((e) => e == FetcherChangeType.structural).length,
        greaterThanOrEqualTo(2),
      );
    });

    test('completeForTesting validates valid and rejected paths asynchronously and preserves error transitions', () async {
      final events = <FetcherChangeType>[];
      localFetcher.addListener(() {
        events.add(localFetcher.lastChangeType);
      });

      final canonicalBase = await tempDir.resolveSymbolicLinks();
      final illust = _sampleIllust(id: 60, title: 'Async Path Check');

      // 1. Valid path without attached validatedSavePath (async fallback).
      // Missing DB row causes early return after updateStatusByUrl(url, 2).
      const validFallbackUrl = 'https://example.com/valid_fallback.jpg';
      await localFetcher.completeForTesting(
        validFallbackUrl,
        tempDir.path,
        'artist_60/valid_fallback.jpg',
        illust,
      );
      expect(
        provider.statusUpdates.last,
        equals((url: validFallbackUrl, status: 2)),
      );
      expect(localFetcher.jobMaps.containsKey(validFallbackUrl), isFalse);

      // 2. Valid path with attached validatedSavePath (in-memory root verification).
      const validAttachedUrl = 'https://example.com/valid_attached.jpg';
      await localFetcher.completeForTesting(
        validAttachedUrl,
        tempDir.path,
        'artist_60/valid_attached.jpg',
        illust,
        validatedSavePath: p.join(
          canonicalBase,
          'artist_60',
          'valid_attached.jpg',
        ),
      );
      expect(
        provider.statusUpdates.last,
        equals((url: validAttachedUrl, status: 2)),
      );
      expect(localFetcher.jobMaps.containsKey(validAttachedUrl), isFalse);

      // 3. Rejected traversal path transitions existing task to error status (3).
      final traversalTask = _makeTask(61, status: 0);
      await provider.insert(traversalTask);
      await localFetcher.completeForTesting(
        traversalTask.url,
        tempDir.path,
        '../escape.jpg',
        illust,
      );
      expect(
        provider.statusUpdates.last,
        equals((url: traversalTask.url, status: 3)),
      );
      expect((await provider.getAccount(traversalTask.url))?.status, equals(3));
      expect(localFetcher.jobMaps[traversalTask.url]?.status, equals(3));
      expect(events.last, equals(FetcherChangeType.structural));

      // 4. Rejected attached validatedSavePath outside root transitions to error status (3)
      // without falling back to fileName.
      final escapedTask = _makeTask(62, status: 0);
      await provider.insert(escapedTask);
      await localFetcher.completeForTesting(
        escapedTask.url,
        tempDir.path,
        'safe_name.jpg',
        illust,
        validatedSavePath: p.join(p.dirname(canonicalBase), 'evil.jpg'),
      );
      expect(
        provider.statusUpdates.last,
        equals((url: escapedTask.url, status: 3)),
      );
      expect((await provider.getAccount(escapedTask.url))?.status, equals(3));
      expect(localFetcher.jobMaps[escapedTask.url]?.status, equals(3));
      expect(
        events.where((e) => e == FetcherChangeType.structural).length,
        equals(2),
      );
    });
  });

  group('Material & Fluent JobPage zero idle rebuilds and reactive updates', () {
    late _TestTaskPersistProvider provider;

    setUp(() async {
      fetcher.stop();
      fetcher.queue.clear();
      fetcher.urlPool.clear();
      fetcher.jobMaps.clear();
      provider = _TestTaskPersistProvider(nextDbPath());
      await provider.open();
      await provider.insertBatch([
        _makeTask(1, status: 2, title: 'Completed Alpha'),
        _makeTask(2, status: 2, title: 'Completed Beta'),
        _makeTask(3, status: 3, title: 'Failed Gamma'),
      ]);
    });

    tearDown(() async {
      fetcher.stop();
      fetcher.queue.clear();
      fetcher.urlPool.clear();
      fetcher.jobMaps.clear();
      await provider.close();
    });

    testWidgets(
      'Material JobPage has 0 idle rebuilds over 5s on all 4 tabs and ignores progress on Complete/Failed tabs',
      (tester) async {
        var jobPageRebuilds = 0;
        final previousCallback = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (Element e, bool builtOnce) {
          if (e.widget is JobPage) {
            jobPageRebuilds++;
          }
          previousCallback?.call(e, builtOnce);
        };
        addTearDown(() {
          debugOnRebuildDirtyWidget = previousCallback;
        });

        await tester.pumpWidget(
          _buildMaterialApp(JobPage(taskPersistProvider: provider)),
        );
        await _settleAsync(tester);

        // Verify 0 idle rebuilds over 5 seconds on all 4 tabs.
        for (final tabLabel in ['All', 'Running', 'Complete', 'Failed']) {
          await tester.tap(find.text(tabLabel));
          await _settleAsync(tester);

          jobPageRebuilds = 0;
          for (var sec = 0; sec < 5; sec++) {
            await tester.pump(const Duration(seconds: 1));
          }
          expect(
            jobPageRebuilds,
            equals(0),
            reason: 'Material JobPage rebuilt while idle on $tabLabel tab',
          );
        }

        // On Complete tab, PROGRESS notifications must trigger 0 rebuilds.
        await tester.tap(find.text('Complete'));
        await _settleAsync(tester);
        jobPageRebuilds = 0;
        fetcher.handleMessageForTesting(
          IsoContactBean(
            state: IsoTaskState.PROGRESS,
            data: IsoProgressBean(
              min: 50,
              total: 100,
              url: 'https://example.com/active.jpg',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          jobPageRebuilds,
          equals(0),
          reason: 'Complete tab must ignore Fetcher progress notifications',
        );

        // On Failed tab, PROGRESS notifications must trigger 0 rebuilds.
        await tester.tap(find.text('Failed'));
        await _settleAsync(tester);
        jobPageRebuilds = 0;
        fetcher.handleMessageForTesting(
          IsoContactBean(
            state: IsoTaskState.PROGRESS,
            data: IsoProgressBean(
              min: 75,
              total: 100,
              url: 'https://example.com/active.jpg',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          jobPageRebuilds,
          equals(0),
          reason: 'Failed tab must ignore Fetcher progress notifications',
        );

        // On Running tab, reactive structural + progress updates rebuild cleanly.
        await tester.tap(find.text('Running'));
        await _settleAsync(tester);
        const activeUrl = 'https://example.com/running_reactive.jpg';
        fetcher.urlPool.add(activeUrl);
        fetcher.queue.add(
          TaskBean(
            url: activeUrl,
            illusts: _sampleIllust(id: 99, title: 'Reactive Running Task'),
            fileName: 'running_reactive.jpg',
            savePath: tempDir.path,
          ),
        );
        fetcher.notifyStateChanged();
        await tester.pump();
        expect(find.text('Reactive Running Task'), findsOneWidget);

        // Pause detaches listener; resume reattaches and syncs.
        await tester.tap(find.byTooltip('Pause auto-refresh'));
        await tester.pump();
        const activeUrl2 = 'https://example.com/running_reactive_2.jpg';
        fetcher.urlPool.add(activeUrl2);
        fetcher.queue.add(
          TaskBean(
            url: activeUrl2,
            illusts: _sampleIllust(id: 100, title: 'Paused Task'),
            fileName: 'running_reactive_2.jpg',
            savePath: tempDir.path,
          ),
        );
        fetcher.notifyStateChanged();
        await tester.pump();
        expect(find.text('Paused Task'), findsNothing);

        await tester.tap(find.byTooltip('Resume auto-refresh'));
        await tester.pump();
        expect(find.text('Paused Task'), findsOneWidget);

        // Verify ascending sort order using indexed reverse lookup.
        final firstYBefore = tester
            .getTopLeft(find.text('Reactive Running Task'))
            .dy;
        final secondYBefore = tester.getTopLeft(find.text('Paused Task')).dy;
        expect(firstYBefore, lessThan(secondYBefore));

        await tester.tap(find.byIcon(Icons.sort));
        await tester.pump();
        // Switch back to Running so _list stays the 2 active items while asc == true.
        await tester.tap(find.text('Running').first);
        await tester.pump();
        final firstYAfter = tester
            .getTopLeft(find.text('Reactive Running Task'))
            .dy;
        final secondYAfter = tester.getTopLeft(find.text('Paused Task')).dy;
        expect(secondYAfter, lessThan(firstYAfter));

        fetcher.stop();
        await _settleAsync(tester, ticks: 2);
      },
    );

    testWidgets(
      'Fluent JobPage has 0 idle rebuilds over 5s on all 4 tabs and ignores progress on Complete/Failed tabs',
      (tester) async {
        var jobPageRebuilds = 0;
        final previousCallback = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (Element e, bool builtOnce) {
          if (e.widget is fluent_job.JobPage) {
            jobPageRebuilds++;
          }
          previousCallback?.call(e, builtOnce);
        };
        addTearDown(() {
          debugOnRebuildDirtyWidget = previousCallback;
        });

        await tester.pumpWidget(
          _buildFluentApp(fluent_job.JobPage(taskPersistProvider: provider)),
        );
        await _settleAsync(tester);

        // Verify 0 idle rebuilds over 5 seconds on all 4 tabs.
        for (final tabLabel in ['All', 'Running', 'Complete', 'Failed']) {
          await tester.tap(find.text(tabLabel));
          await _settleAsync(tester);

          jobPageRebuilds = 0;
          for (var sec = 0; sec < 5; sec++) {
            await tester.pump(const Duration(seconds: 1));
          }
          expect(
            jobPageRebuilds,
            equals(0),
            reason: 'Fluent JobPage rebuilt while idle on $tabLabel tab',
          );
        }

        // On Complete tab, PROGRESS notifications must trigger 0 rebuilds.
        await tester.tap(find.text('Complete'));
        await _settleAsync(tester);
        jobPageRebuilds = 0;
        fetcher.handleMessageForTesting(
          IsoContactBean(
            state: IsoTaskState.PROGRESS,
            data: IsoProgressBean(
              min: 50,
              total: 100,
              url: 'https://example.com/fluent_active.jpg',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          jobPageRebuilds,
          equals(0),
          reason:
              'Fluent Complete tab must ignore Fetcher progress notifications',
        );

        // On Failed tab, PROGRESS notifications must trigger 0 rebuilds.
        await tester.tap(find.text('Failed'));
        await _settleAsync(tester);
        jobPageRebuilds = 0;
        fetcher.handleMessageForTesting(
          IsoContactBean(
            state: IsoTaskState.PROGRESS,
            data: IsoProgressBean(
              min: 75,
              total: 100,
              url: 'https://example.com/fluent_active.jpg',
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          jobPageRebuilds,
          equals(0),
          reason:
              'Fluent Failed tab must ignore Fetcher progress notifications',
        );

        // On Running tab, reactive updates, pause/resume, and ascending reverse indexing work.
        await tester.tap(find.text('Running'));
        await _settleAsync(tester);
        const activeUrl1 = 'https://example.com/fluent_running_1.jpg';
        fetcher.urlPool.add(activeUrl1);
        fetcher.queue.add(
          TaskBean(
            url: activeUrl1,
            illusts: _sampleIllust(id: 201, title: 'Fluent Active 1'),
            fileName: 'fluent_running_1.jpg',
            savePath: tempDir.path,
          ),
        );
        fetcher.notifyStateChanged();
        await tester.pump();
        expect(find.text('Fluent Active 1'), findsOneWidget);

        await tester.tap(find.byIcon(fluent.FluentIcons.pause));
        await tester.pump();
        const activeUrl2 = 'https://example.com/fluent_running_2.jpg';
        fetcher.urlPool.add(activeUrl2);
        fetcher.queue.add(
          TaskBean(
            url: activeUrl2,
            illusts: _sampleIllust(id: 202, title: 'Fluent Active 2'),
            fileName: 'fluent_running_2.jpg',
            savePath: tempDir.path,
          ),
        );
        fetcher.notifyStateChanged();
        await tester.pump();
        expect(find.text('Fluent Active 2'), findsNothing);

        await tester.tap(find.byIcon(fluent.FluentIcons.play));
        await tester.pump();
        expect(find.text('Fluent Active 2'), findsOneWidget);

        final firstYBefore = tester.getTopLeft(find.text('Fluent Active 1')).dy;
        final secondYBefore = tester
            .getTopLeft(find.text('Fluent Active 2'))
            .dy;
        expect(firstYBefore, lessThan(secondYBefore));

        await tester.tap(find.byIcon(fluent.FluentIcons.sort_down));
        await tester.pump();
        await tester.tap(find.text('Running').first);
        await tester.pump();
        final firstYAfter = tester.getTopLeft(find.text('Fluent Active 1')).dy;
        final secondYAfter = tester.getTopLeft(find.text('Fluent Active 2')).dy;
        expect(secondYAfter, lessThan(firstYAfter));

        fetcher.stop();
        await _settleAsync(tester, ticks: 2);
        await tester.pump(const Duration(milliseconds: 150));
      },
    );
  });

  group('Performance benchmarks: O(Q) Set urlPool vs O(Q * R) List urlPool', () {
    test('nextJob() and active-list filtering over 1,000 queued items and 50 active URLs', () {
      const queueSize = 1000;
      const activeCount = 50;
      const iterations = 200;

      final queue = List<TaskBean>.generate(
        queueSize,
        (i) => TaskBean(
          url: 'https://i.pximg.net/img-original/img/2026/01/01/${i}_p0.jpg',
          illusts: null,
          fileName: '${i}_p0.jpg',
          savePath: '/tmp',
        ),
      );
      final activeUrlsList = List<String>.generate(
        activeCount,
        (i) => queue[i].url!,
      );
      final activeUrlsSet = activeUrlsList.toSet();

      // Baseline O(Q * R): List.contains scan for filtering + nextJob lookup.
      final listSw = Stopwatch()..start();
      var listMatches = 0;
      for (var iter = 0; iter < iterations; iter++) {
        TaskBean? next;
        for (final item in queue) {
          if (!activeUrlsList.contains(item.url)) {
            next = item;
            break;
          }
        }
        if (next != null) listMatches++;
        for (final item in queue) {
          if (activeUrlsList.contains(item.url)) {
            listMatches++;
          }
        }
      }
      listSw.stop();

      // Optimized O(Q): Set.contains lookup using Fetcher.urlPool.
      final benchFetcher = Fetcher();
      benchFetcher.queue.addAll(queue);
      benchFetcher.urlPool.addAll(activeUrlsSet);
      final prevMax = userSetting.maxRunningTask;
      userSetting.maxRunningTask = activeCount + 1;

      final setSw = Stopwatch()..start();
      var setMatches = 0;
      try {
        for (var iter = 0; iter < iterations; iter++) {
          benchFetcher.nextJob();
          if (benchFetcher.urlPool.length > activeCount) {
            setMatches++;
            benchFetcher.urlPool.remove(queue[activeCount].url);
          }
          for (final item in benchFetcher.queue) {
            if (benchFetcher.urlPool.contains(item.url)) {
              setMatches++;
            }
          }
        }
      } finally {
        userSetting.maxRunningTask = prevMax;
        benchFetcher.stop();
        benchFetcher.receivePort.close();
        benchFetcher.dispose();
      }
      setSw.stop();

      // Print benchmark summary for PR verification.
      // ignore: avoid_print
      print(
        '=== Fetcher O(Q) Set urlPool Benchmark (Q=$queueSize, R=$activeCount, x$iterations) ===',
      );
      // ignore: avoid_print
      print('Baseline List<String> O(Q*R): ${listSw.elapsedMicroseconds}us');
      // ignore: avoid_print
      print('Optimized Set<String> O(Q):   ${setSw.elapsedMicroseconds}us');
      // ignore: avoid_print
      print(
        'Speedup: ${(listSw.elapsedMicroseconds / (setSw.elapsedMicroseconds == 0 ? 1 : setSw.elapsedMicroseconds)).toStringAsFixed(2)}x',
      );

      expect(setMatches, equals(listMatches));
      expect(setSw.elapsedMicroseconds, lessThan(listSw.elapsedMicroseconds));
    });

    test('multi-page nested-folder path validation: sync 3x vs async 1x cached event-loop block time', () async {
      const pageCount = 60;
      final benchRoot = await Directory.systemTemp.createTemp(
        'pixez_path_bench_',
      );
      addTearDown(() async {
        if (await benchRoot.exists()) {
          await benchRoot.delete(recursive: true);
        }
      });

      final syncBase = await Directory(p.join(benchRoot.path, 'sync')).create();
      final asyncBase = await Directory(p.join(benchRoot.path, 'async'))
          .create();
      final fileNames = List<String>.generate(
        pageCount,
        (i) => 'artist_${i % 6}/series_${i % 12}/work_1000_p$i.jpg',
      );

      // Baseline: 3x synchronous resolveSafeDestinationPath + existsSync/createSync
      // per image (entryPoint x2 + Fetcher._complete x1).
      final syncPaths = <String>[];
      var syncCompleteTotalUs = 0;
      final syncBlockSw = Stopwatch()..start();
      for (final fileName in fileNames) {
        final preCheck = resolveSafeDestinationPath(syncBase.path, fileName);
        expect(preCheck, isNotNull);
        final postCheck = resolveSafeDestinationPath(syncBase.path, fileName);
        expect(postCheck, isNotNull);
        final file = File(postCheck!);
        if (!file.parent.existsSync()) {
          file.parent.createSync(recursive: true);
        }
        final completeSw = Stopwatch()..start();
        final completeCheck = resolveSafeDestinationPath(
          syncBase.path,
          fileName,
        );
        completeSw.stop();
        syncCompleteTotalUs += completeSw.elapsedMicroseconds;
        expect(completeCheck, isNotNull);
        syncPaths.add(completeCheck!);
      }
      syncBlockSw.stop();

      // Optimized: 1x cached canonicalBaseDir + 1x resolveSafeDestinationPathAsync
      // + async parent.create + in-memory containment check on complete.
      // Verify the event loop remains responsive by counting interleaved timer ticks.
      final asyncPaths = <String>[];
      var asyncCompleteTotalUs = 0;
      var interleavedTimerTicks = 0;
      final canonicalBaseCache = <String, String>{};
      final ticker = Timer.periodic(
        const Duration(milliseconds: 1),
        (_) => interleavedTimerTicks++,
      );
      try {
        for (final fileName in fileNames) {
          var canonicalBase = canonicalBaseCache[asyncBase.path];
          if (canonicalBase == null) {
            canonicalBase = await canonicalizeBaseDirAsync(asyncBase.path);
            if (canonicalBase != null) {
              canonicalBaseCache[asyncBase.path] = canonicalBase;
            }
          }

          final validated = await resolveSafeDestinationPathAsync(
            asyncBase.path,
            fileName,
            canonicalBaseDir: canonicalBase,
          );
          expect(validated, isNotNull);
          await File(validated!).parent.create(recursive: true);

          // Main-isolate _complete in-memory check (zero filesystem syscalls).
          final completeSw = Stopwatch()..start();
          final normalized = p.normalize(validated);
          final isSafe =
              canonicalBase != null &&
              normalized != canonicalBase &&
              p.isWithin(canonicalBase, normalized);
          completeSw.stop();
          asyncCompleteTotalUs += completeSw.elapsedMicroseconds;
          expect(isSafe, isTrue);
          asyncPaths.add(normalized);
        }
      } finally {
        ticker.cancel();
      }

      // Verify identical relative output paths and created directories.
      final syncCanonicalBase = await syncBase.resolveSymbolicLinks();
      final asyncCanonicalBase = await asyncBase.resolveSymbolicLinks();
      expect(
        asyncPaths.map((path) => p.relative(path, from: asyncCanonicalBase)),
        equals(
          syncPaths.map((path) => p.relative(path, from: syncCanonicalBase)),
        ),
      );
      for (final path in asyncPaths) {
        expect(await File(path).parent.exists(), isTrue);
      }

      final speedup =
          syncCompleteTotalUs /
          (asyncCompleteTotalUs == 0 ? 1 : asyncCompleteTotalUs);

      // ignore: avoid_print
      print(
        '=== Download Path Validation Benchmark ($pageCount nested pages) ===',
      );
      // ignore: avoid_print
      print(
        'Baseline sync 3x continuous event-loop block: ${syncBlockSw.elapsedMicroseconds}us',
      );
      // ignore: avoid_print
      print(
        'Baseline main-isolate _complete (60x sync):   ${syncCompleteTotalUs}us',
      );
      // ignore: avoid_print
      print(
        'Optimized main-isolate _complete (in-memory): ${asyncCompleteTotalUs}us (${speedup.toStringAsFixed(1)}x faster)',
      );
      // ignore: avoid_print
      print(
        'Interleaved 1ms event-loop ticks during async batch: $interleavedTimerTicks',
      );

      expect(interleavedTimerTicks, greaterThan(0));
      expect(asyncCompleteTotalUs, lessThan(syncCompleteTotalUs));
    });
  });
}
