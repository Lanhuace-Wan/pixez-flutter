import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/fluent/page/history/history_page.dart' as fluent_history;
import 'package:pixez/fluent/page/search/suggest/search_suggestion_page.dart'
    as fluent_suggest;
import 'package:pixez/models/illust_persist.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/history/history_page.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/search/suggest/suggestion_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class _CapturedAutocompleteRequest {
  final String word;
  final CancelToken? cancelToken;
  final Completer<ResponseBody> completer;

  _CapturedAutocompleteRequest({
    required this.word,
    required this.cancelToken,
    required this.completer,
  });

  void completeWithTags(List<String> tagNames) {
    if (completer.isCompleted) return;
    completer.complete(
      ResponseBody.fromString(
        jsonEncode({
          'tags': [
            for (final name in tagNames)
              {'name': name, 'translated_name': 'tr_$name'},
          ],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
  }
}

class _ControlledAutocompleteAdapter implements HttpClientAdapter {
  final List<_CapturedAutocompleteRequest> requests = [];
  final bool autoComplete;
  final bool respectCancellation;
  final List<Completer<void>> _requestWaiters = [];

  _ControlledAutocompleteAdapter({
    this.autoComplete = false,
    this.respectCancellation = true,
  });

  Future<void> waitForRequestCount(int count) async {
    while (requests.length < count) {
      final waiter = Completer<void>();
      _requestWaiters.add(waiter);
      await waiter.future;
    }
  }

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    final word = options.queryParameters['word']?.toString() ?? '';
    final completer = Completer<ResponseBody>();
    final captured = _CapturedAutocompleteRequest(
      word: word,
      cancelToken: options.cancelToken,
      completer: completer,
    );
    requests.add(captured);
    for (final waiter in List<Completer<void>>.from(_requestWaiters)) {
      if (!waiter.isCompleted) {
        waiter.complete();
      }
    }
    _requestWaiters.clear();

    if (respectCancellation && cancelFuture != null) {
      cancelFuture.then((_) {
        if (!completer.isCompleted) {
          completer.completeError(
            DioException.requestCancelled(
              requestOptions: options,
              reason: 'Cancelled by test adapter',
            ),
          );
        }
      });
    }

    if (autoComplete) {
      captured.completeWithTags(['${word}_tag']);
    }

    return completer.future;
  }
}

class _RecordingHistoryNotifier extends History {
  final List<IllustPersist> initialData;
  int fetchCalls = 0;
  final List<String> searchCalls = [];

  _RecordingHistoryNotifier({this.initialData = const []});

  @override
  HistoryState build() {
    return HistoryState(data: initialData, word: '');
  }

  @override
  Future<void> fetch() async {
    fetchCalls++;
    state = HistoryState(data: initialData, word: '');
  }

  @override
  Future<void> search(String word) async {
    searchCalls.add(word);
    state = HistoryState(data: initialData, word: word);
  }
}

class _BuildBodyCountingHistoryPage extends HistoryPage {
  final VoidCallback onBuildBody;

  const _BuildBodyCountingHistoryPage({required this.onBuildBody});

  @override
  Widget buildBody(
    List<IllustPersist> data,
    WidgetRef ref, {
    String query = '',
    VoidCallback? onClearSearch,
  }) {
    onBuildBody();
    return super.buildBody(
      data,
      ref,
      query: query,
      onClearSearch: onClearSearch,
    );
  }
}

Dio _createTestDio(HttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'))
    ..httpClientAdapter = adapter;
}

Widget _wrapMaterialApp(Widget home) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

Widget _wrapFluentApp(Widget home) {
  return fluent.FluentApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cacheDir;
  late Dio originalHttpClient;

  setUpAll(() async {
    cacheDir = await Directory.systemTemp.createTemp('pixez_debounce_test_');
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return cacheDir.path;
    });
    PixivCacheManager.initialize(apiClient.httpClient);
    originalHttpClient = apiClient.httpClient;
  });

  tearDown(() {
    apiClient.httpClient = originalHttpClient;
  });

  tearDownAll(() async {
    if (await cacheDir.exists()) {
      await cacheDir.delete(recursive: true);
    }
  });

  group('SuggestionStore cancellation and generation guard', () {
    test('cancels previous CancelToken when a newer fetch starts', () async {
      final adapter = _ControlledAutocompleteAdapter();
      final client = ApiClient()..httpClient = _createTestDio(adapter);
      final store = SuggestionStore(client: client);

      final firstFetch = store.fetch('cat');
      await adapter.waitForRequestCount(1);
      expect(adapter.requests, hasLength(1));
      final firstToken = adapter.requests[0].cancelToken;
      expect(firstToken, isNotNull);
      expect(firstToken!.isCancelled, isFalse);

      final secondFetch = store.fetch('cats');
      await adapter.waitForRequestCount(2);
      expect(adapter.requests, hasLength(2));
      expect(firstToken.isCancelled, isTrue);
      expect(adapter.requests[1].cancelToken?.isCancelled, isFalse);

      adapter.requests[1].completeWithTags(['cats_result']);
      await Future.wait([firstFetch, secondFetch]);

      expect(
        store.autoWords?.tags.map((t) => t.name).toList(),
        equals(['cats_result']),
      );
    });

    test(
      'ignores out-of-order stale response even if adapter ignores CancelToken',
      () async {
        final adapter = _ControlledAutocompleteAdapter(
          respectCancellation: false,
        );
        final client = ApiClient()..httpClient = _createTestDio(adapter);
        final store = SuggestionStore(client: client);

        final firstFetch = store.fetch('old');
        await adapter.waitForRequestCount(1);
        final secondFetch = store.fetch('new');
        await adapter.waitForRequestCount(2);

        // Newer request resolves first.
        adapter.requests[1].completeWithTags(['new_tag']);
        await secondFetch;
        expect(
          store.autoWords?.tags.map((t) => t.name).toList(),
          equals(['new_tag']),
        );

        // Stale earlier request resolves later and must be dropped.
        adapter.requests[0].completeWithTags(['stale_tag']);
        await firstFetch;
        expect(
          store.autoWords?.tags.map((t) => t.name).toList(),
          equals(['new_tag']),
        );
      },
    );

    test(
      'cancel() aborts in-flight request, drops late response, and clears when requested',
      () async {
        final adapter = _ControlledAutocompleteAdapter(
          respectCancellation: false,
        );
        final client = ApiClient()..httpClient = _createTestDio(adapter);
        final store = SuggestionStore(client: client);
        store.autoWords = AutoWords(tags: [Tags(name: 'existing')]);

        final pendingFetch = store.fetch('pending');
        await adapter.waitForRequestCount(1);
        expect(adapter.requests, hasLength(1));
        final token = adapter.requests[0].cancelToken!;

        store.cancel(clearResults: true);
        expect(token.isCancelled, isTrue);
        expect(store.autoWords, isNull);

        adapter.requests[0].completeWithTags(['late_tag']);
        await pendingFetch;
        expect(store.autoWords, isNull);
      },
    );

    test('ignores Dio cancellation errors quietly', () async {
      final adapter = _ControlledAutocompleteAdapter(
        respectCancellation: true,
      );
      final client = ApiClient()..httpClient = _createTestDio(adapter);
      final store = SuggestionStore(client: client);
      store.autoWords = AutoWords(tags: [Tags(name: 'keep_me')]);

      final pendingFetch = store.fetch('cancelled_query');
      store.cancel();

      await expectLater(pendingFetch, completes);
      expect(
        store.autoWords?.tags.map((t) => t.name).toList(),
        equals(['keep_me']),
      );
    });
  });

  group('Material SearchSuggestionPage debounce, cancellation, and scoped Observer', () {
    testWidgets(
      'debounces rapid typing to one request and scopes Observer inside CustomScrollView',
      (tester) async {
        final adapter = _ControlledAutocompleteAdapter(autoComplete: true);
        apiClient.httpClient = _createTestDio(adapter);

        await tester.pumpWidget(_wrapMaterialApp(const SearchSuggestionPage()));
        await tester.pump();

        // Observer should not wrap Scaffold.
        expect(
          find.ancestor(
            of: find.byType(Scaffold),
            matching: find.byType(Observer, skipOffstage: false),
          ),
          findsNothing,
        );

        await tester.enterText(find.byType(TextField), 'p');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'pi');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'pixi');
        await tester.pump(const Duration(milliseconds: 100));

        expect(adapter.requests, isEmpty);

        await tester.pump(SearchSuggestionPage.searchDebounceDuration);
        await tester.pump();

        expect(adapter.requests, hasLength(1));
        expect(adapter.requests.single.word, equals('pixi'));
        expect(find.text('pixi_tag'), findsOneWidget);
        expect(
          find.ancestor(
            of: find.text('pixi_tag'),
            matching: find.byType(Observer),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'clear, URL paste, submit, and dispose cancel pending timers and active requests',
      (tester) async {
        final adapter = _ControlledAutocompleteAdapter(autoComplete: false);
        apiClient.httpClient = _createTestDio(adapter);

        await tester.pumpWidget(_wrapMaterialApp(const SearchSuggestionPage()));
        await tester.pump();

        // Clear cancels pending debounce timer before it fires.
        await tester.enterText(find.byType(TextField), 'alpha');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byIcon(Icons.close));
        await tester.pump(SearchSuggestionPage.searchDebounceDuration);
        expect(adapter.requests, isEmpty);

        // Clear cancels in-flight request immediately.
        await tester.enterText(find.byType(TextField), 'beta');
        await tester.pump(SearchSuggestionPage.searchDebounceDuration);
        expect(adapter.requests, hasLength(1));
        expect(adapter.requests.last.cancelToken?.isCancelled, isFalse);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pump();
        expect(adapter.requests.last.cancelToken?.isCancelled, isTrue);

        // URL paste cancels pending timer immediately.
        await tester.enterText(find.byType(TextField), 'gamma');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(
          find.byType(TextField),
          'https://example.com/test',
        );
        await tester.pump(SearchSuggestionPage.searchDebounceDuration);
        expect(adapter.requests, hasLength(1));

        // Dispose cancels pending debounce timer.
        await tester.enterText(find.byType(TextField), 'delta');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(_wrapMaterialApp(const SizedBox.shrink()));
        await tester.pump(SearchSuggestionPage.searchDebounceDuration);
        expect(adapter.requests, hasLength(1));
      },
    );
  });

  group('Fluent SearchSuggestionPage debounce, cancellation, and scoped Observer', () {
    testWidgets(
      'debounces rapid typing, cancels on clear/dispose, and scopes Observer',
      (tester) async {
        final adapter = _ControlledAutocompleteAdapter(autoComplete: true);
        apiClient.httpClient = _createTestDio(adapter);

        await tester.pumpWidget(
          _wrapFluentApp(const fluent_suggest.SearchSuggestionPage()),
        );
        await tester.pump();

        expect(
          find.ancestor(
            of: find.byType(fluent.ScaffoldPage),
            matching: find.byType(Observer, skipOffstage: false),
          ),
          findsNothing,
        );

        await tester.enterText(find.byType(fluent.TextBox), 'f');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(fluent.TextBox), 'flu');
        await tester.pump(const Duration(milliseconds: 100));
        expect(adapter.requests, isEmpty);

        await tester.pump(
          fluent_suggest.SearchSuggestionPage.searchDebounceDuration,
        );
        await tester.pump();

        expect(adapter.requests, hasLength(1));
        expect(adapter.requests.single.word, equals('flu'));
        expect(find.text('flu_tag'), findsOneWidget);
        expect(
          find.ancestor(
            of: find.text('flu_tag'),
            matching: find.byType(Observer),
          ),
          findsOneWidget,
        );

        // Clear button cancels pending timer and clears displayed suggestions.
        await tester.enterText(find.byType(fluent.TextBox), 'more');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byIcon(fluent.FluentIcons.chrome_close));
        await tester.pump(
          fluent_suggest.SearchSuggestionPage.searchDebounceDuration,
        );
        expect(adapter.requests, hasLength(1));
        expect(find.text('flu_tag'), findsNothing);

        // Dispose cancels pending timer.
        await tester.enterText(find.byType(fluent.TextBox), 'unmounted');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(_wrapFluentApp(const SizedBox.shrink()));
        await tester.pump(
          fluent_suggest.SearchSuggestionPage.searchDebounceDuration,
        );
        expect(adapter.requests, hasLength(1));
      },
    );
  });

  group('Material HistoryPage debounce and scoped rebuilds', () {
    testWidgets(
      'debounces rapid typing, clears immediately, and avoids body rebuilds on text input',
      (tester) async {
        final notifier = _RecordingHistoryNotifier(
          initialData: [
            IllustPersist(
              illustId: 101,
              userId: 1,
              pictureUrl: 'https://example.com/101.jpg',
              time: 1700000000000,
              title: 'Sample',
              userName: 'Artist',
            ),
          ],
        );
        var buildBodyCalls = 0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [historyProvider.overrideWith(() => notifier)],
            child: _wrapMaterialApp(
              _BuildBodyCountingHistoryPage(
                onBuildBody: () => buildBodyCalls++,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        expect(find.byType(GridView), findsOneWidget);
        final initialBuildBodyCalls = buildBodyCalls;
        final initialFetchCalls = notifier.fetchCalls;
        expect(find.byIcon(Icons.close), findsNothing);

        // Rapid typing should update clear button without rebuilding HistoryPage body.
        await tester.enterText(find.byType(TextField), 'a');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byIcon(Icons.close), findsOneWidget);
        expect(buildBodyCalls, equals(initialBuildBodyCalls));

        await tester.enterText(find.byType(TextField), 'ab');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'abc');
        await tester.pump(const Duration(milliseconds: 100));

        expect(notifier.searchCalls, isEmpty);
        expect(buildBodyCalls, equals(initialBuildBodyCalls));

        // After debounce elapses, exactly one search call executes.
        await tester.pump(HistoryPage.searchDebounceDuration);
        await tester.pump();
        expect(notifier.searchCalls, equals(['abc']));

        // Clear button cancels pending debounce timer and calls fetch() immediately.
        await tester.enterText(find.byType(TextField), 'pending');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byIcon(Icons.close));
        await tester.pump();

        expect(notifier.fetchCalls, equals(initialFetchCalls + 1));
        expect(find.byIcon(Icons.close), findsNothing);

        await tester.pump(HistoryPage.searchDebounceDuration);
        expect(notifier.searchCalls, equals(['abc']));

        // Dispose cancels pending debounce timer.
        await tester.enterText(find.byType(TextField), 'disposed');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [historyProvider.overrideWith(() => notifier)],
            child: _wrapMaterialApp(const SizedBox.shrink()),
          ),
        );
        await tester.pump(HistoryPage.searchDebounceDuration);
        expect(notifier.searchCalls, equals(['abc']));
      },
    );
  });

  group('Fluent HistoryPage debounce and cancellation', () {
    testWidgets(
      'debounces rapid typing and cancels pending timer on clear and dispose',
      (tester) async {
        final notifier = _RecordingHistoryNotifier();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [historyProvider.overrideWith(() => notifier)],
            child: _wrapFluentApp(const fluent_history.HistoryPage()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));

        final initialFetchCalls = notifier.fetchCalls;

        await tester.enterText(find.byType(fluent.TextBox), 'k');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(fluent.TextBox), 'kit');
        await tester.pump(const Duration(milliseconds: 100));
        expect(notifier.searchCalls, isEmpty);

        await tester.pump(fluent_history.HistoryPage.searchDebounceDuration);
        await tester.pump();
        expect(notifier.searchCalls, equals(['kit']));

        // Clear button cancels pending timer and fetches immediately.
        await tester.enterText(find.byType(fluent.TextBox), 'cancel_me');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byIcon(fluent.FluentIcons.clear));
        await tester.pump();

        expect(notifier.fetchCalls, equals(initialFetchCalls + 1));
        await tester.pump(fluent_history.HistoryPage.searchDebounceDuration);
        expect(notifier.searchCalls, equals(['kit']));

        // Dispose cancels pending timer.
        await tester.enterText(find.byType(fluent.TextBox), 'bye');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [historyProvider.overrideWith(() => notifier)],
            child: _wrapFluentApp(const SizedBox.shrink()),
          ),
        );
        await tester.pump(fluent_history.HistoryPage.searchDebounceDuration);
        expect(notifier.searchCalls, equals(['kit']));
      },
    );
  });
}
