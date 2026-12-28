import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/models/illust.dart' hide Tags;
import 'package:pixez/models/tags.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/page/search/component/search_history_section.dart';
import 'package:pixez/page/search/component/search_trending_grid.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/page/search/search_bar.dart';
import 'package:pixez/page/search/search_page.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/search/trend_tags_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ConfigurableSearchAdapter implements HttpClientAdapter {
  bool failTrendTags = false;
  int trendTagsFetchCount = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.contains('trending-tags')) {
      trendTagsFetchCount++;
      if (failTrendTags) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: 'Simulated network failure',
        );
      }
      return ResponseBody.fromString(
        jsonEncode({
          'trend_tags': [
            {
              'tag': 'landscape',
              'translated_name': 'Scenery',
              'illust': {
                'id': 1001,
                'image_urls': {
                  'square_medium': 'https://example.com/1001_sq.jpg',
                  'medium': 'https://example.com/1001_m.jpg',
                  'large': 'https://example.com/1001_l.jpg',
                },
              },
            },
          ],
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v1/search/novel')) {
      return ResponseBody.fromString(
        jsonEncode({'novels': [], 'next_url': null}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v1/search/illust') ||
        path.contains('/v1/search/popular-preview/illust')) {
      return ResponseBody.fromString(
        jsonEncode({'illusts': [], 'next_url': null}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    if (path.contains('/v1/search/user')) {
      return ResponseBody.fromString(
        jsonEncode({'user_previews': [], 'next_url': null}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode({'tags': []}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

AccountPersist _fakeAccount({int isPremium = 0}) {
  return AccountPersist(
    id: 1,
    accessToken: 'token',
    refreshToken: 'refresh',
    deviceToken: 'device',
    userId: '12345',
    userImage: '',
    name: 'Tester',
    account: 'tester',
    mailAddress: 'tester@example.com',
    isPremium: isPremium,
    xRestrict: 0,
    isMailAuthorized: 1,
    passWord: 'password',
  );
}

Widget _wrapApp(
  Widget home, {
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    theme: ThemeData(useMaterial3: true),
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Dio originalHttpClient;
  late _ConfigurableSearchAdapter adapter;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('pixez_md3_search_kit_');
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    PixivCacheManager.initialize(apiClient.httpClient);
    originalHttpClient = apiClient.httpClient;
  });

  setUp(() {
    adapter = _ConfigurableSearchAdapter();
    apiClient.httpClient = Dio(
      BaseOptions(baseUrl: 'https://app-api.pixiv.net'),
    )..httpClientAdapter = adapter;
    accountStore.now = _fakeAccount(isPremium: 0);
    tagHistoryStore.tags.clear();
  });

  tearDown(() {
    apiClient.httpClient = originalHttpClient;
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Adaptive trending grid breakpoints & card clipping', () {
    test('SliverSearchTrendingGrid.columnCountForWidth adapts across MD3 breakpoints', () {
      expect(SliverSearchTrendingGrid.columnCountForWidth(320), 3);
      expect(SliverSearchTrendingGrid.columnCountForWidth(599), 3);
      expect(SliverSearchTrendingGrid.columnCountForWidth(600), 4);
      expect(SliverSearchTrendingGrid.columnCountForWidth(839), 4);
      expect(SliverSearchTrendingGrid.columnCountForWidth(840), 5);
      expect(SliverSearchTrendingGrid.columnCountForWidth(1199), 5);
      expect(SliverSearchTrendingGrid.columnCountForWidth(1200), 6);
      expect(SliverSearchTrendingGrid.columnCountForWidth(1600), 8);
    });

    testWidgets('SearchTrendingTagCard clips Card, puts InkWell inside Card, and uses bottom gradient scrim', (tester) async {
      var tapped = false;
      final tag = TrendTags(
        tag: 'cyberpunk',
        translatedName: 'Cyberpunk',
        illust: TrendTagsIllust(
          id: 42,
          imageUrls: ImageUrls(
            squareMedium: 'https://example.com/42.jpg',
            medium: 'https://example.com/42_m.jpg',
            large: 'https://example.com/42_l.jpg',
          ),
        ),
      );

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: SizedBox(
              width: 140,
              height: 140,
              child: SearchTrendingTagCard(
                tag: tag,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final card = tester.widget<Card>(find.byType(Card));
      expect(card.clipBehavior, Clip.antiAlias);
      expect(
        find.descendant(of: find.byType(Card), matching: find.byType(InkWell)),
        findsOneWidget,
      );

      final decoratedBoxes = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((b) =>
              b.decoration is BoxDecoration &&
              (b.decoration as BoxDecoration).gradient is LinearGradient)
          .toList();
      expect(decoratedBoxes, isNotEmpty);

      await tester.tap(find.byType(InkWell));
      await tester.pump();
      expect(tapped, isTrue);
    });
  });

  group('PixezSearchBar & SearchSuggestionPage MD3 Search View', () {
    testWidgets('PixezSearchBar exposes localized tooltips and >=48dp touch targets', (tester) async {
      await tester.pumpWidget(_wrapApp(const Scaffold(body: PixezSearchBar())));
      await tester.pump();

      final searchBtnFinder = find.ancestor(
        of: find.byIcon(Icons.search),
        matching: find.byType(IconButton),
      );
      final imageBtnFinder = find.ancestor(
        of: find.byIcon(Icons.image_search),
        matching: find.byType(IconButton),
      );

      expect(tester.widget<IconButton>(searchBtnFinder).tooltip, 'Search');
      expect(
        tester.widget<IconButton>(imageBtnFinder).tooltip,
        'Search by image',
      );
      expect(tester.getSize(searchBtnFinder).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(searchBtnFinder).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(imageBtnFinder).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(imageBtnFinder).height, greaterThanOrEqualTo(48));
    });

    testWidgets('SearchSuggestionPage uses MD3 Search View roles, conditional clear button, tooltips, and no empty numeric ListTile', (tester) async {
      await tester.pumpWidget(_wrapApp(const SearchSuggestionPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      final context = tester.element(find.byType(AppBar));
      final colorScheme = Theme.of(context).colorScheme;
      expect(appBar.backgroundColor, colorScheme.surfaceContainerHigh);
      expect(appBar.foregroundColor, colorScheme.onSurface);

      // Clear icon is hidden when query is empty.
      expect(find.byIcon(Icons.close), findsNothing);

      // Paste button and FAB have localized tooltips.
      final pasteBtn = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.paste),
          matching: find.byType(IconButton),
        ),
      );
      expect(pasteBtn.tooltip, 'Paste');

      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.tooltip, 'Search by image');

      // Enter 4-digit ID -> clear icon appears + 3 shortcut tiles with leading icons.
      await tester.enterText(find.byType(TextField), '1234');
      await tester.pump();
      expect(find.byIcon(Icons.close), findsOneWidget);
      final clearBtn = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.close),
          matching: find.byType(IconButton),
        ),
      );
      expect(clearBtn.tooltip, 'Clear');
      expect(find.byType(ListTile), findsNWidgets(3));
      expect(find.text('Illust ID'), findsOneWidget);
      expect(find.text('User ID'), findsOneWidget);
      expect(find.text('Pixivision Id'), findsOneWidget);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      expect(find.byIcon(Icons.person_outline), findsOneWidget);
      expect(find.byIcon(Icons.auto_stories_outlined), findsOneWidget);

      // Enter 5-digit ID -> exactly 2 ListTiles (NO empty placeholder tile).
      await tester.enterText(find.byType(TextField), '12345');
      await tester.pump();
      expect(find.byType(ListTile), findsNWidgets(2));
      expect(find.text('Pixivision Id'), findsNothing);

      // Tapping clear hides clear icon and removes shortcut tiles.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.byType(ListTile), findsNothing);
    });
  });

  group('TrendTagsStore & NovelSearchPage loading/error retry states', () {
    test('TrendTagsStore exposes loading and error states and recovers on retry', () async {
      adapter.failTrendTags = true;
      final store = TrendTagsStore();

      await store.fetch();
      expect(store.isLoading, isFalse);
      expect(store.hasError, isTrue);
      expect(store.trendTags, isEmpty);

      adapter.failTrendTags = false;
      await store.fetch();
      expect(store.isLoading, isFalse);
      expect(store.hasError, isFalse);
      expect(store.trendTags, hasLength(1));
      expect(store.trendTags.first.tag, 'landscape');
    });

    testWidgets('SearchPage shows AppErrorView on trending fetch failure and retries successfully', (tester) async {
      adapter.failTrendTags = true;

      await tester.pumpWidget(
        _wrapApp(const Scaffold(body: SearchPage())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AppErrorView), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      adapter.failTrendTags = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AppErrorView), findsNothing);
      expect(find.text('#landscape'), findsOneWidget);
    });

    testWidgets('NovelSearchPage shows AppErrorView on fetch failure and retries successfully', (tester) async {
      adapter.failTrendTags = true;

      await tester.pumpWidget(
        _wrapApp(const Scaffold(body: NovelSearchPage())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AppErrorView), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      adapter.failTrendTags = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AppErrorView), findsNothing);
      expect(find.text('#landscape'), findsOneWidget);
    });
  });

  group('SearchHistorySection chips, expand label, and clear confirmation', () {
    testWidgets('renders InputChips, labeled Show more/Show less ActionChip, and 48dp clear button with confirmation dialog', (tester) async {
      var cleared = false;
      final tags = [
        for (var i = 0; i < 25; i++)
          TagsPersist(id: i + 1, name: 'tag_$i', translatedName: 'Tag $i'),
      ];

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: SingleChildScrollView(
              child: SearchHistorySection(
                tags: tags,
                onTagTap: (_) {},
                onTagDelete: (_) async {},
                onClearAll: () async {
                  cleared = true;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(InputChip), findsNWidgets(12));
      expect(find.widgetWithText(ActionChip, 'Show more'), findsOneWidget);

      // Expand shows all 25 chips and switches label to Show less.
      await tester.tap(find.widgetWithText(ActionChip, 'Show more'));
      await tester.pumpAndSettle();
      expect(find.byType(InputChip), findsNWidgets(25));
      expect(find.widgetWithText(ActionChip, 'Show less'), findsOneWidget);

      // Clear history button is >= 48dp tall and opens confirmation AlertDialog.
      final clearBtnFinder = find.ancestor(
        of: find.text('Clear search history'),
        matching: find.byType(TextButton),
      );
      expect(clearBtnFinder, findsOneWidget);
      expect(tester.getSize(clearBtnFinder).height, greaterThanOrEqualTo(48));

      // Tapping Cancel does not clear.
      await tester.tap(clearBtnFinder);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(cleared, isFalse);

      // Tapping Clear confirms deletion.
      await tester.tap(clearBtnFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(cleared, isTrue);
    });
  });

  group('Result toolbars (320dp no-overflow, 48dp targets, active indicators) & filter sheets', () {
    testWidgets('NovelResultList has no RenderFlex overflow at 320dp, >=48dp buttons with tooltips, and localized filter sheet', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapApp(
          const Scaffold(
            body: NovelResultList(
              word: 'very_long_novel_search_query_for_320dp_compact_viewport',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);

      for (final entry in [
        (Icons.date_range, 'Date range'),
        (Icons.sort, 'Likes'),
        (Icons.filter_alt_outlined, 'Filter'),
      ]) {
        final btnFinder = find.ancestor(
          of: find.byIcon(entry.$1),
          matching: find.byType(IconButton),
        );
        expect(btnFinder, findsOneWidget);
        final size = tester.getSize(btnFinder);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(tester.widget<IconButton>(btnFinder).tooltip, entry.$2);
      }

      // Open filter sheet and verify non-interactive title, FilledButton apply, and section headers.
      await tester.tap(find.byIcon(Icons.filter_alt_outlined));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Apply'), findsOneWidget);
      expect(find.text('Match mode'), findsOneWidget);
      expect(find.text('Sort order'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('Filter'), matching: find.byType(TextButton)),
        findsNothing,
      );

      // Select Keywords & Apply -> filter button shows active Badge.
      await tester.tap(find.text('Keywords'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
      await tester.pumpAndSettle();

      final filterBadge = tester.widget<Badge>(
        find.ancestor(
          of: find.byIcon(Icons.filter_alt_outlined),
          matching: find.byType(Badge),
        ),
      );
      expect(filterBadge.isLabelVisible, isTrue);
    });

    testWidgets('ResultIllustSortWidget uses plain Text title, FilledButton apply, RadioListTile, and SegmentedButton<UgoiraFilter>', (tester) async {
      var applied = false;
      UgoiraFilter? selectedUgoira;
      String? selectedTarget;

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: ResultIllustSortWidget(
              searchAIType: 0,
              selectSort: 'date_desc',
              searchTarget: 'partial_match_for_tags',
              ugoiraFilter: UgoiraFilter.all,
              onPremium: () {},
              onApply: () => applied = true,
              onSateChange: ({
                required bool recordRememberCurrentSelection,
                required int searchAIType,
                required String searchTarget,
                required String selectSort,
                required UgoiraFilter ugoiraFilter,
              }) {
                selectedTarget = searchTarget;
                selectedUgoira = ugoiraFilter;
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Title is plain Text, not a dead TextButton.
      expect(find.text('Filter'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('Filter'), matching: find.byType(TextButton)),
        findsNothing,
      );
      expect(find.widgetWithText(FilledButton, 'Apply'), findsOneWidget);
      expect(find.text('Match mode'), findsOneWidget);
      expect(find.text('Sort order'), findsOneWidget);
      expect(find.text('Ugoira'), findsOneWidget);
      expect(find.byType(RadioListTile<String>), findsNWidgets(6));
      expect(find.byType(SegmentedButton<UgoiraFilter>), findsOneWidget);

      await tester.tap(find.text('Tag exact matches'));
      await tester.pump();
      await tester.tap(find.text('Only Ugoira'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
      await tester.pump();

      expect(applied, isTrue);
      expect(selectedTarget, 'exact_match_for_tags');
      expect(selectedUgoira, UgoiraFilter.onlyUgoira);
    });

    testWidgets('NovelResultPage localizes Novel tab instead of hardcoding English', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const NovelResultPage(word: 'fantasy'),
          locale: const Locale('zh'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Novel'), findsNothing);
      expect(find.text('小说'), findsOneWidget);
    });

    testWidgets('ResultIllustList disposes _scrollController cleanly without leaking topStore listener', (tester) async {
      await tester.pumpWidget(
        _wrapApp(
          const Scaffold(
            body: ResultIllustList(word: 'disposal_check'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Unmount ResultIllustList.
      await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
      await tester.pump();

      // Emitting scroll-to-top event after unmount must not throw.
      topStore.setTop('401');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
