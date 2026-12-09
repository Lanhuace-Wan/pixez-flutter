import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show novelHistoryStore, userSetting;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/viewer/novel_page_curl.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineCacheManager implements CacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    return Stream<FileResponse>.error(Exception('offline test'));
  }

  @override
  Future<void> removeFile(String key) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestNovelStore extends NovelStore {
  _TestNovelStore(
    super.id,
    super.novel, {
    required NovelWebResponse response,
  }) {
    novelTextResponse = response;
  }

  @override
  Future<void> fetch() async {}

  @override
  Future<void> fetchOffset() async {}

  @override
  Future<void> bookPosition(double? position) async {}
}

Novel _makeNovel() {
  return Novel(
    id: 5201,
    title: 'Paper Fold & E-Ink Chronicle',
    caption: '<p>Testing full-drag curl, smooth slide tap, and grouped icons.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
    createDate: DateTime(2026, 12, 9),
    tags: const <Tag>[],
    pageCount: 1,
    textLength: 4800,
    user: User(
      id: 77,
      name: 'Craft Author',
      account: 'craft_author',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    series: Series(id: 88, title: 'Chronicle Series'),
    isBookmarked: false,
    totalBookmarks: 42,
    totalView: 420,
    visible: true,
    totalComments: 0,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

NovelWebResponse _makeResponse({bool includeSeries = true}) {
  final buffer = StringBuffer();
  for (var chapter = 1; chapter <= 6; chapter++) {
    buffer.writeln('[chapter:Section $chapter]');
    for (var p = 1; p <= 8; p++) {
      buffer.writeln(
        'Section $chapter paragraph $p: Supple paper arches gently across the '
        'binding as the reader turns pages smoothly without snapping back.',
      );
    }
    if (chapter < 6) {
      buffer.writeln('[newpage]');
    }
  }
  return NovelWebResponse(
    id: '5201',
    title: 'Paper Fold & E-Ink Chronicle',
    seriesId: includeSeries ? '88' : null,
    seriesTitle: includeSeries ? 'Chronicle Series' : null,
    seriesIsWatched: false,
    userId: '77',
    coverUrl: '',
    tags: const [],
    caption: '<p>Testing full-drag curl, smooth slide tap, and grouped icons.</p>',
    cdate: '2026-12-09T00:00:00+09:00',
    rating: NovelRating(like: 0, bookmark: 42, view: 420),
    text: buffer.toString(),
    marker: null,
    illusts: null,
    images: null,
    seriesNavigation: includeSeries
        ? SeriesNavigation(
            prevNovel: PrevNovel(
              id: 5200,
              viewable: true,
              contentOrder: '1',
              title: 'Chapter 1: Prelude',
              coverUrl: '',
            ),
            nextNovel: PrevNovel(
              id: 5202,
              viewable: true,
              contentOrder: '3',
              title: 'Chapter 3: Finale',
              coverUrl: '',
            ),
          )
        : null,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    theme: AppThemeBuilder.build(
      brightness: Brightness.light,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: false,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en', 'US'),
    home: child,
  );
}

Finder _pageCounterFinder(int oneBasedPage) {
  return find.descendant(
    of: find.byType(NovelPagedView),
    matching: find.textContaining(RegExp('^$oneBasedPage / \\d+\$')),
  );
}

Future<void> _dragToFullLimitAndHold(
  WidgetTester tester, {
  required Offset start,
  required double totalDx,
  int steps = 16,
  int holdFrames = 4,
}) async {
  final gesture = await tester.startGesture(
    start,
    kind: PointerDeviceKind.touch,
  );
  await tester.pump(const Duration(milliseconds: 16));
  final stepDx = totalDx / steps;
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(
      Offset(stepDx, 0.0),
      timeStamp: Duration(milliseconds: 16 * (i + 1)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  // Hold at the end of travel where rawProgress would hit 1.0.
  for (var h = 0; h < holdFrames; h++) {
    await gesture.moveBy(
      Offset(totalDx.sign * 2.0, 0.0),
      timeStamp: Duration(milliseconds: 16 * (steps + h + 1)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    userSetting.prefs = prefs;
    userSetting.novelFontsize = 16.0;
    userSetting.themeMode = ThemeMode.light;
    userSetting.isAMOLED = false;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.eInkPagedBrowsing = false;
    userSetting.novelReadingMode = 0;
    userSetting.seedColor = const Color(0xFF42A5F5);
    userSetting.schemeVariantIndex = 0;
    Constants.type = 0;
    Leader.debugOverrideIsFluent = false;
    NovelPaginator.clearCache();
    pixivCacheManager = _OfflineCacheManager();
    novelHistoryStore.data.clear();
  });

  tearDown(() async {
    NovelPaginator.clearCache();
    novelHistoryStore.data.clear();
    Constants.type = 0;
    Leader.debugOverrideIsFluent = null;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.eInkPagedBrowsing = false;
    userSetting.novelReadingMode = 0;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('Req 1 & 4: Curl full-drag commit & realistic paper-fold optics', () {
    testWidgets(
      'Single-page curl dragged all the way to limit (1.0) commits forward and backward without snapping back',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.curl);

        final store = _TestNovelStore(
          5201,
          _makeNovel(),
          response: _makeResponse(),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 5201, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        expect(_pageCounterFinder(1), findsOneWidget);

        // Drag far past dragSpan to the left edge and hold at full limit.
        await _dragToFullLimitAndHold(
          tester,
          start: const Offset(390, 460),
          totalDx: -380.0,
        );
        expect(_pageCounterFinder(2), findsOneWidget);

        // Drag all the way to the right limit to go back to page 1.
        await _dragToFullLimitAndHold(
          tester,
          start: const Offset(20, 460),
          totalDx: 380.0,
        );
        expect(_pageCounterFinder(1), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Two-page spine curl dragged to full limit commits cleanly and renders foreshortened backface mid-curl',
      (tester) async {
        tester.view.physicalSize = const Size(900, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.curl);

        final store = _TestNovelStore(
          5201,
          _makeNovel(),
          response: _makeResponse(),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 5201, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        expect(_pageCounterFinder(1), findsOneWidget);
        expect(_pageCounterFinder(2), findsOneWidget);

        // Start a drag and pause mid-curl to verify Transform foreshortening +
        // zero exceptions while active.
        final midGesture = await tester.startGesture(
          const Offset(820, 480),
          kind: PointerDeviceKind.touch,
        );
        for (var i = 1; i <= 8; i++) {
          await midGesture.moveBy(
            const Offset(-22.0, 0.0),
            timeStamp: Duration(milliseconds: 16 * i),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(
          find.descendant(
            of: find.byType(NovelPageTurnContainer),
            matching: find.byType(Transform),
          ),
          findsWidgets,
        );

        // Continue dragging all the way past the travel limit and hold.
        for (var i = 9; i <= 24; i++) {
          await midGesture.moveBy(
            const Offset(-22.0, 0.0),
            timeStamp: Duration(milliseconds: 16 * i),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        await midGesture.up();
        await tester.pumpAndSettle();

        expect(_pageCounterFinder(3), findsOneWidget);
        expect(_pageCounterFinder(4), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Req 2: Slide mode tap pre-warming & smooth turn without mid-flight thrash', () {
    testWidgets(
      'Slide PageView enables allowImplicitScrolling and chains rapid taps cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(
          NovelPageTransitionMode.slide,
        );

        int callbackCount = 0;
        int current = 0;

        await tester.pumpWidget(
          _wrapApp(
            StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: NovelPageTurnContainer(
                    currentIndex: current,
                    totalCount: 6,
                    step: 1,
                    transitionMode: NovelPageTransitionMode.slide,
                    paperColor: Colors.white,
                    backfaceColor: const Color(0xFFF0F0F0),
                    shadowColor: Colors.black,
                    pageBuilder: (context, idx) => Center(
                      child: Text('SlidePage $idx'),
                    ),
                    onPageChanged: (next) {
                      callbackCount++;
                      setState(() => current = next);
                    },
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pageView = tester.widget<PageView>(find.byType(PageView));
        expect(pageView.allowImplicitScrolling, isTrue);
        // Adjacent page 1 is already pre-warmed in cacheExtent BEFORE any tap!
        expect(find.text('SlidePage 0'), findsOneWidget);
        expect(
          find.text('SlidePage 1', skipOffstage: false),
          findsOneWidget,
        );

        // Tap right edge to advance smoothly.
        await tester.tapAt(const Offset(360, 440));
        // Mid-animation (~80ms): callback should NOT thrash mid-flight.
        await tester.pump(const Duration(milliseconds: 80));
        expect(callbackCount, equals(0));

        await tester.pumpAndSettle();
        expect(current, equals(1));
        expect(callbackCount, equals(1));

        // Tap right edge again -> advances smoothly to page 2; tap left -> back to 1.
        await tester.tapAt(const Offset(360, 440));
        await tester.pumpAndSettle();
        expect(current, equals(2));

        await tester.tapAt(const Offset(40, 440));
        await tester.pumpAndSettle();
        expect(current, equals(1));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Req 3: E-Ink paginated browsing mode', () {
    test('computeEInkPageSize returns sensible bounded counts', () {
      expect(
        computeEInkPageSize(
          availableHeight: 720,
          crossAxisCount: 2,
          isNovelList: false,
        ),
        equals(6),
      );
      expect(
        computeEInkPageSize(
          availableHeight: 720,
          crossAxisCount: 1,
          isNovelList: true,
        ),
        equals(3),
      );
    });

    testWidgets(
      'EInkPagedFeedView uses full-screen vertical swipe (up=next, down=prev/refresh) with no Prev/Next buttons',
      (tester) async {
        tester.view.physicalSize = const Size(412, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var items = List<int>.generate(8, (i) => i);
        var hasMore = true;
        var loadMoreCalls = 0;
        var refreshCalls = 0;

        await tester.pumpWidget(
          _wrapApp(
            StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: EInkPagedFeedView(
                    itemCount: items.length,
                    crossAxisCountBuilder: (_) => 2,
                    hasMore: () => hasMore,
                    onLoadMore: () async {
                      loadMoreCalls++;
                      setState(() {
                        items = List<int>.generate(14, (i) => i);
                        hasMore = false;
                      });
                    },
                    onRefresh: () async {
                      refreshCalls++;
                    },
                    itemBuilder: (context, index, _) =>
                        Center(child: Text('Item #$index')),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // No space-consuming Prev/Next buttons should exist.
        expect(find.text('Prev'), findsNothing);
        expect(find.text('Next'), findsNothing);

        // Page 1 shows first 6 items (2 cols x 3 rows) and 1 / 2+ badge.
        expect(find.text('Item #0'), findsOneWidget);
        expect(find.text('Item #5'), findsOneWidget);
        expect(find.text('Item #6'), findsNothing);
        expect(find.text('1 / 2+'), findsOneWidget);

        // Swipe DOWN on Page 1 -> triggers refresh.
        await tester.drag(find.byType(EInkPagedFeedView), const Offset(0, 140));
        await tester.pumpAndSettle();
        expect(refreshCalls, equals(1));
        expect(find.text('1 / 2+'), findsOneWidget);

        // Swipe UP -> Page 2 (items 6..7).
        await tester.drag(
          find.byType(EInkPagedFeedView),
          const Offset(0, -140),
        );
        await tester.pumpAndSettle();
        expect(find.text('Item #6'), findsOneWidget);
        expect(find.text('Item #7'), findsOneWidget);
        expect(find.text('Item #0'), findsNothing);
        expect(find.text('2 / 2+'), findsOneWidget);

        // Swipe UP on last buffered page -> triggers onLoadMore and advances to Page 3.
        await tester.drag(
          find.byType(EInkPagedFeedView),
          const Offset(0, -140),
        );
        await tester.pumpAndSettle();
        expect(loadMoreCalls, equals(1));
        expect(find.text('Item #12'), findsOneWidget);
        expect(find.text('3 / 3'), findsOneWidget);

        // Swipe DOWN -> returns to Page 2.
        await tester.drag(find.byType(EInkPagedFeedView), const Offset(0, 140));
        await tester.pumpAndSettle();
        expect(find.text('Item #6'), findsOneWidget);
        expect(find.text('2 / 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test('userSetting.setEInkPagedBrowsing persists and updates reactively', () async {
      expect(userSetting.eInkPagedBrowsing, isFalse);
      await userSetting.setEInkPagedBrowsing(true);
      expect(userSetting.eInkPagedBrowsing, isTrue);
      expect(userSetting.prefs.getBool('eink_paged_browsing'), isTrue);
    });
  });

  group('Req 5: Novel reader top-right AppBar intuitive icon grouping', () {
    testWidgets(
      'Wide unfolded layout groups Heart+Bookmark, Prev+TOC+Next, and Mode+Settings in order',
      (tester) async {
        tester.view.physicalSize = const Size(900, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _TestNovelStore(
          5201,
          _makeNovel(),
          response: _makeResponse(includeSeries: true),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 5201, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        final heartX = tester.getCenter(find.byType(NovelBookmarkButton)).dx;
        final bookmarkX =
            tester.getCenter(find.byIcon(Icons.bookmark_border)).dx;
        final prevX =
            tester.getCenter(find.byIcon(Icons.skip_previous_outlined)).dx;
        final tocX = tester.getCenter(find.byIcon(Icons.toc_outlined)).dx;
        final nextX =
            tester.getCenter(find.byIcon(Icons.skip_next_outlined)).dx;
        final modeX =
            tester.getCenter(find.byIcon(Icons.view_day_outlined)).dx;
        final settingsX =
            tester.getCenter(find.byIcon(Icons.text_fields_rounded)).dx;
        final moreX = tester.getCenter(find.byIcon(Icons.more_vert)).dx;

        // Group 1 (Heart + Bookmark) < Group 2 (Prev + TOC + Next) < Group 3 (Mode + Settings) < More
        expect(heartX, lessThan(bookmarkX));
        expect(bookmarkX, lessThan(prevX));
        expect(prevX, lessThan(tocX));
        expect(tocX, lessThan(nextX));
        expect(nextX, lessThan(modeX));
        expect(modeX, lessThan(settingsX));
        expect(settingsX, lessThan(moreX));
      },
    );

    testWidgets(
      'Compact layout keeps Heart+Bookmark adjacent and unified TOC sheet includes series chapters & sections',
      (tester) async {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _TestNovelStore(
          5201,
          _makeNovel(),
          response: _makeResponse(includeSeries: true),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 5201, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        final heartX = tester.getCenter(find.byType(NovelBookmarkButton)).dx;
        final bookmarkX =
            tester.getCenter(find.byIcon(Icons.bookmark_border)).dx;
        final tocX = tester.getCenter(find.byIcon(Icons.toc_outlined)).dx;
        final settingsX =
            tester.getCenter(find.byIcon(Icons.text_fields_rounded)).dx;

        expect(heartX, lessThan(bookmarkX));
        expect(bookmarkX, lessThan(tocX));
        expect(tocX, lessThan(settingsX));

        // Opening TOC shows BOTH series chapter switching AND in-novel sections.
        await tester.tap(find.byIcon(Icons.toc_outlined));
        await tester.pumpAndSettle();
        expect(find.text('Chapter 1: Prelude'), findsOneWidget);
        expect(find.text('Chapter 3: Finale'), findsOneWidget);
        expect(find.text('Section 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
