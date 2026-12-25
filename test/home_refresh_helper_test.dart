import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/page/hello/recom/home_refresh_helper.dart';

class _FakeRefreshController {
  final List<String> finishRefreshResults = <String>[];

  void finishRefresh(String result) {
    finishRefreshResults.add(result);
  }
}

class _FakeLightingStore {
  final Future<List<int>> Function() _fetchIds;
  _FakeRefreshController? easyRefreshController;

  final List<int> iStores = <int>[];
  String? errorMessage;

  _FakeLightingStore(this._fetchIds);

  Future<bool> fetch() async {
    errorMessage = null;
    try {
      final ids = await _fetchIds();
      iStores
        ..clear()
        ..addAll(ids);
      easyRefreshController?.finishRefresh('success');
      return true;
    } catch (e) {
      errorMessage = e.toString();
      easyRefreshController?.finishRefresh('fail');
      return false;
    }
  }
}

class _FakeRecomUserStore {
  final Future<List<String>> Function() _fetchUsers;
  final _FakeRefreshController? controller;

  final List<String> users = <String>[];

  _FakeRecomUserStore(this.controller, this._fetchUsers);

  Future<void> fetch() async {
    try {
      final fetched = await _fetchUsers();
      users
        ..clear()
        ..addAll(fetched);
      controller?.finishRefresh('success');
    } catch (_) {
      controller?.finishRefresh('fail');
    }
  }
}

void main() {
  group('refreshHomeFeeds', () {
    test('starts all three fetches concurrently before any Completer finishes',
        () async {
      final spotlightCompleter = Completer<bool>();
      final recommendCompleter = Completer<bool>();
      final recomUsersCompleter = Completer<void>();

      final started = <String>[];
      var refreshCompleted = false;

      final refreshFuture = refreshHomeFeeds(
        fetchSpotlight: () {
          started.add('spotlight');
          return spotlightCompleter.future;
        },
        fetchRecommend: () {
          started.add('recommend');
          return recommendCompleter.future;
        },
        fetchRecomUsers: () {
          started.add('recomUsers');
          return recomUsersCompleter.future;
        },
      ).then((_) {
        refreshCompleted = true;
      });

      // Regression check: if spotlightStore.fetch() were awaited before
      // starting the other fetches, recommend and recomUsers would not have
      // started while spotlightCompleter is still pending.
      expect(started, equals(<String>['spotlight', 'recommend', 'recomUsers']));
      expect(refreshCompleted, isFalse);

      // Complete out of order; refreshHomeFeeds should wait for all three.
      recommendCompleter.complete(true);
      await Future<void>.delayed(Duration.zero);
      expect(refreshCompleted, isFalse);

      recomUsersCompleter.complete();
      await Future<void>.delayed(Duration.zero);
      expect(refreshCompleted, isFalse);

      spotlightCompleter.complete(true);
      await refreshFuture;
      expect(refreshCompleted, isTrue);
    });

    test('runs in parallel (~100ms) instead of sequentially (~200ms)',
        () async {
      const delay = Duration(milliseconds: 100);

      Future<bool> delayedFetch() async {
        await Future<void>.delayed(delay);
        return true;
      }

      // Baseline sequential pattern: await spotlight, then start recommend + users.
      final sequentialWatch = Stopwatch()..start();
      await delayedFetch();
      await Future.wait<void>([
        delayedFetch(),
        delayedFetch(),
      ]);
      sequentialWatch.stop();

      // Parallel pattern via shared helper.
      final parallelWatch = Stopwatch()..start();
      await refreshHomeFeeds(
        fetchSpotlight: delayedFetch,
        fetchRecommend: delayedFetch,
        fetchRecomUsers: delayedFetch,
      );
      parallelWatch.stop();

      expect(
        sequentialWatch.elapsed,
        greaterThanOrEqualTo(const Duration(milliseconds: 190)),
      );
      expect(
        parallelWatch.elapsed,
        lessThan(const Duration(milliseconds: 175)),
      );
      expect(parallelWatch.elapsed, lessThan(sequentialWatch.elapsed));
    });

    test(
        'isolates async and sync errors in spotlight fetch so sibling fetches still run',
        () async {
      var recommendRan = false;
      var recomUsersRan = false;
      final recordedErrors = <Object>[];

      await refreshHomeFeeds(
        fetchSpotlight: () async {
          throw StateError('async spotlight failure');
        },
        fetchRecommend: () async {
          recommendRan = true;
          return true;
        },
        fetchRecomUsers: () async {
          recomUsersRan = true;
        },
        onError: (error, _) => recordedErrors.add(error),
      );

      expect(recommendRan, isTrue);
      expect(recomUsersRan, isTrue);
      expect(recordedErrors, hasLength(1));

      recommendRan = false;
      recomUsersRan = false;
      recordedErrors.clear();

      await refreshHomeFeeds(
        fetchSpotlight: () {
          throw StateError('sync spotlight failure');
        },
        fetchRecommend: () async {
          recommendRan = true;
          return true;
        },
        fetchRecomUsers: () async {
          recomUsersRan = true;
        },
        onError: (error, _) => recordedErrors.add(error),
      );

      expect(recommendRan, isTrue);
      expect(recomUsersRan, isTrue);
      expect(recordedErrors, hasLength(1));
    });

    test(
        'recommend store still populates iStores and finishes refresh once when spotlight throws',
        () async {
      final controller = _FakeRefreshController();
      final lightingStore = _FakeLightingStore(() async => <int>[101, 202])
        ..easyRefreshController = controller;
      final recomUserStore = _FakeRecomUserStore(null, () async => <String>['u1']);

      await refreshHomeFeeds(
        fetchSpotlight: () async => throw Exception('spotlight network error'),
        fetchRecommend: lightingStore.fetch,
        fetchRecomUsers: recomUserStore.fetch,
      );

      expect(lightingStore.iStores, equals(<int>[101, 202]));
      expect(lightingStore.errorMessage, isNull);
      expect(recomUserStore.users, equals(<String>['u1']));
      expect(controller.finishRefreshResults, equals(<String>['success']));
    });

    test(
        'recommend store sets errorMessage and finishes refresh(fail) once when recommend fails',
        () async {
      final controller = _FakeRefreshController();
      final lightingStore = _FakeLightingStore(
        () async => throw Exception('recommend timeout'),
      )..easyRefreshController = controller;
      final recomUserStore = _FakeRecomUserStore(null, () async => <String>['u1']);

      await refreshHomeFeeds(
        fetchSpotlight: () async => throw Exception('spotlight timeout'),
        fetchRecommend: lightingStore.fetch,
        fetchRecomUsers: recomUserStore.fetch,
      );

      expect(lightingStore.iStores, isEmpty);
      expect(lightingStore.errorMessage, contains('recommend timeout'));
      expect(controller.finishRefreshResults, equals(<String>['fail']));
    });
  });
}
