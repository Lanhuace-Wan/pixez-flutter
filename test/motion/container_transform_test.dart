import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show novelHistoryStore, userSetting;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_reader_status_bar.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/md3_container_transform.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineTestCacheManager implements CacheManager {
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
  _TestNovelStore(super.id, super.novel, {NovelWebResponse? response}) {
    novelTextResponse = response;
  }

  @override
  Future<void> fetch() async {}

  @override
  Future<void> fetchOffset() async {}
}

const String _coverUrl = 'https://example.com/cover_m.jpg';

Novel _makeNovel(int id) {
  return Novel(
    id: id,
    title: 'Novel $id',
    caption: '',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: _coverUrl,
      medium: _coverUrl,
      large: _coverUrl,
    ),
    createDate: DateTime(2026, 2, 1),
    tags: <Tag>[
      Tag(name: 'Fantasy', translatedName: null, addedByUploadedUser: true),
    ],
    pageCount: 2,
    textLength: 2400,
    user: User(
      id: 77,
      name: 'Author $id',
      account: 'novel_author',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    series: Series(id: null, title: null),
    isBookmarked: false,
    totalBookmarks: 120,
    totalView: 980,
    visible: true,
    totalComments: 7,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

NovelWebResponse _makeResponse(int id) {
  final body = List<String>.generate(
    40,
    (i) => 'Paragraph $i of the container transform body text that wraps.',
  ).join('\n');
  return NovelWebResponse(
    id: '$id',
    title: 'Novel $id',
    seriesId: null,
    seriesTitle: null,
    seriesIsWatched: false,
    userId: '77',
    coverUrl: _coverUrl,
    tags: const ['Fantasy'],
    caption: '',
    cdate: '2026-02-01T00:00:00+09:00',
    rating: NovelRating(like: 1, bookmark: 1, view: 1),
    text: body,
    marker: null,
    illusts: null,
    images: null,
    seriesNavigation: null,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

class _Feed {
  _Feed({this.count = 12, this.prefilledText = true}) {
    for (var i = 0; i < count; i++) {
      final id = 3000 + i;
      stores[id] = _TestNovelStore(
        id,
        _makeNovel(id),
        response: prefilledText ? _makeResponse(id) : null,
      );
    }
  }

  final int count;
  final bool prefilledText;
  final ScrollController controller = ScrollController();
  final Map<int, _TestNovelStore> stores = <int, _TestNovelStore>{};

  Widget build() {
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
      locale: const Locale('en'),
      home: Scaffold(
        body: ListView(
          controller: controller,
          children: [
            for (final entry in stores.entries)
              NovelCard(
                id: entry.key,
                novel: entry.value.novel!,
                novelStore: entry.value,
              ),
          ],
        ),
      ),
    );
  }
}

const Size _viewport = Size(400, 800);
final Rect _full = Offset.zero & _viewport;

Future<void> _setViewport(WidgetTester tester) async {
  tester.view.physicalSize = _viewport;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Finder _inPlaceCard(int index) => find.descendant(
  of: find.byType(Md3OpenContainer, skipOffstage: false).at(index),
  matching: find.byType(Card, skipOffstage: false),
  skipOffstage: false,
);

Visibility _inPlaceVisibility(WidgetTester tester, int index) =>
    tester.widget<Visibility>(
      find
          .descendant(
            of: find.byType(Md3OpenContainer, skipOffstage: false).at(index),
            matching: find.byType(Visibility, skipOffstage: false),
            skipOffstage: false,
          )
          .first,
    );

Md3ContainerTransformRoute<dynamic> _routeOf(WidgetTester tester) {
  final route = ModalRoute.of(
    tester.element(find.byType(NovelViewerPage, skipOffstage: false)),
  );
  expect(route, isA<Md3ContainerTransformRoute<dynamic>>());
  return route! as Md3ContainerTransformRoute<dynamic>;
}

Finder _coverHeroes({bool skipOffstage = true}) => find.byWidgetPredicate(
  (w) => w is Hero && w.tag is String && (w.tag as String).startsWith('novel_cover_'),
  skipOffstage: skipOffstage,
);

void _expectRectNear(Rect actual, Rect expected, {double tol = 1.0}) {
  expect((actual.left - expected.left).abs(), lessThanOrEqualTo(tol),
      reason: 'left $actual vs $expected');
  expect((actual.top - expected.top).abs(), lessThanOrEqualTo(tol),
      reason: 'top $actual vs $expected');
  expect((actual.right - expected.right).abs(), lessThanOrEqualTo(tol),
      reason: 'right $actual vs $expected');
  expect((actual.bottom - expected.bottom).abs(), lessThanOrEqualTo(tol),
      reason: 'bottom $actual vs $expected');
}

Future<void> _sendBackGesture(
  WidgetTester tester,
  String method, [
  double progress = 0.0,
]) async {
  final ByteData message = const StandardMethodCodec().encodeMethodCall(
    MethodCall(
      method,
      (method == 'startBackGesture' || method == 'updateBackGestureProgress')
          ? <String, Object?>{
              'touchOffset': <double>[5.0, 400.0],
              'progress': progress,
              'swipeEdge': 0,
            }
          : null,
    ),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    message,
    (_) {},
  );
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
    userSetting.seedColor = const Color(0xFF42A5F5);
    userSetting.schemeVariantIndex = 0;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    runInAction(() => userSetting.novelReadingMode = 0);
    Constants.type = 0;
    Leader.debugOverrideIsFluent = false;
    NovelPaginator.clearCache();
    NovelReaderTopStatusBar.debugResetForTest();
    pixivCacheManager = _OfflineTestCacheManager();
    novelHistoryStore.data.clear();
  });

  tearDown(() async {
    NovelPaginator.clearCache();
    novelHistoryStore.data.clear();
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    runInAction(() => userSetting.novelReadingMode = 0);
    Leader.debugOverrideIsFluent = null;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  testWidgets(
    'tapping a NovelCard pushes Md3ContainerTransformRoute: rect card -> arc -> full screen, page laid out at full size from frame 0',
    (tester) async {
      await _setViewport(tester);
      final feed = _Feed();
      await tester.pumpWidget(feed.build());
      await tester.pumpAndSettle();

      final cardRect = tester.getRect(_inPlaceCard(1));
      await tester.tap(find.text('Novel 3001'));
      // Frame 1 builds the new route offstage at progress 1.0 (hero
      // measurement); frame 2 is the first visible frame at t = 0.
      await tester.pump();
      await tester.pump();

      final route = _routeOf(tester);
      final pageState = tester.state(
        find.byType(NovelViewerPage, skipOffstage: false),
      );
      _expectRectNear(route.debugContainerRect!, cardRect);
      expect(route.debugContainerRadius, closeTo(route.closedRadius, 0.01));
      expect(
        tester.getSize(find.byType(NovelViewerPage, skipOffstage: false)),
        _viewport,
      );

      await tester.pump(const Duration(milliseconds: 250)); // t = 0.5
      final mid = route.debugContainerRect!;
      expect(mid.width, greaterThan(cardRect.width - 0.5));
      expect(mid.height, greaterThan(cardRect.height + 1));
      expect(mid.height, lessThan(_full.height - 1));
      expect(
        mid != cardRect && mid != _full,
        isTrue,
        reason: 'mid-flight rect must be strictly between: $mid',
      );
      expect(route.debugContainerRadius, greaterThan(0.0));
      expect(route.debugContainerRadius, lessThan(route.closedRadius));
      expect(
        tester.getSize(find.byType(NovelViewerPage, skipOffstage: false)),
        _viewport,
      );

      await tester.pump(const Duration(milliseconds: 260)); // t >= 1
      await tester.pump();
      _expectRectNear(route.debugContainerRect!, _full);
      expect(route.debugContainerRadius, closeTo(0.0, 0.01));
      expect(
        tester.getSize(find.byType(NovelViewerPage)),
        _viewport,
      );
      // Same State object: never remounted when the transition settles.
      expect(
        identical(tester.state(find.byType(NovelViewerPage)), pageState),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'closed card is hidden while the route is active and visible again exactly after pop completes',
    (tester) async {
      await _setViewport(tester);
      final feed = _Feed();
      await tester.pumpWidget(feed.build());
      await tester.pumpAndSettle();

      expect(_inPlaceVisibility(tester, 1).visible, isTrue);
      await tester.tap(find.text('Novel 3001'));
      await tester.pump();
      expect(_inPlaceVisibility(tester, 1).visible, isFalse);
      expect(_inPlaceVisibility(tester, 0).visible, isTrue);
      await tester.pumpAndSettle();
      expect(_inPlaceVisibility(tester, 1).visible, isFalse);

      Navigator.of(tester.element(find.byType(NovelViewerPage))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_inPlaceVisibility(tester, 1).visible, isFalse);
      await tester.pumpAndSettle();
      expect(find.byType(NovelViewerPage), findsNothing);
      expect(_inPlaceVisibility(tester, 1).visible, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reverse re-measures the source after the list scrolled; lost source shrinks toward center',
    (tester) async {
      await _setViewport(tester);
      final feed = _Feed(count: 30);
      await tester.pumpWidget(feed.build());
      await tester.pumpAndSettle();

      final before = tester.getRect(_inPlaceCard(2));
      await tester.tap(find.text('Novel 3002'));
      await tester.pumpAndSettle();
      final route = _routeOf(tester);
      _expectRectNear(route.sourceRect, before);

      feed.controller.jumpTo(60.0);
      Navigator.of(tester.element(find.byType(NovelViewerPage))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final after = tester.getRect(_inPlaceCard(2));
      expect((after.top - before.top).abs(), greaterThan(50.0));
      _expectRectNear(route.sourceRect, after);
      expect(route.sourceLost, isFalse);
      await tester.pumpAndSettle();
      expect(find.byType(NovelViewerPage), findsNothing);

      // Source scrolled far away / recycled => fade toward the center.
      final firstRect = tester.getRect(_inPlaceCard(0));
      expect(firstRect.top, lessThan(10));
      await tester.tap(find.text('Novel 3003'));
      await tester.pumpAndSettle();
      final route2 = _routeOf(tester);
      feed.controller.jumpTo(feed.controller.position.maxScrollExtent);
      Navigator.of(tester.element(find.byType(NovelViewerPage))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(route2.sourceLost, isTrue);
      await tester.pump(const Duration(milliseconds: 150));
      final shrinking = route2.debugContainerRect!;
      expect(shrinking.center.dx, closeTo(_full.center.dx, 1.0));
      expect(shrinking.center.dy, closeTo(_full.center.dy, 1.0));
      expect(shrinking.width, lessThan(_full.width));
      await tester.pumpAndSettle();
      expect(find.byType(NovelViewerPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final mode in NovelReadingMode.values) {
    testWidgets(
      'cover Hero ($mode) uses the unique card tag and lands on the skeleton cover with zero delta when content becomes ready',
      (tester) async {
        await _setViewport(tester);
        await NovelReaderPrefs.saveReadingMode(mode);
        final feed = _Feed(count: 3, prefilledText: false);
        await tester.pumpWidget(feed.build());
        await tester.pumpAndSettle();

        final cardHeroes = _coverHeroes();
        expect(cardHeroes, findsNWidgets(3));
        final cardTag =
            (tester.widget<Hero>(cardHeroes.at(1))).tag as String;
        expect(cardTag, startsWith('novel_cover_3001_'));
        final tags = {
          for (final e in cardHeroes.evaluate()) (e.widget as Hero).tag,
        };
        expect(tags.length, 3, reason: 'tags must be unique per card');

        await tester.tap(find.text('Novel 3001'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // In flight: reader skeleton cover carries the same tag.
        final readerHero = find.descendant(
          of: find.byType(NovelViewerPage),
          matching: find.byWidgetPredicate(
            (w) => w is Hero && w.tag == cardTag,
          ),
        );
        expect(readerHero, findsOneWidget);
        if (mode == NovelReadingMode.paged) {
          expect(
            tester.widget<NovelPagedView>(find.byType(NovelPagedView))
                .deferPagination,
            isTrue,
          );
        }

        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 16));
        final skeletonRect = tester.getRect(readerHero);
        expect(skeletonRect.isEmpty, isFalse);

        // Content becomes ready.
        final store = feed.stores[3001]!;
        final response = _makeResponse(3001);
        runInAction(() {
          store.spans = NovelSpansGenerator().buildSpans(response);
          store.novelTextResponse = response;
        });
        await tester.pump();
        expect(tester.getRect(readerHero), skeletonRect);
        await tester.pumpAndSettle();
        expect(tester.getRect(readerHero), skeletonRect);
        if (mode == NovelReadingMode.paged) {
          expect(
            tester.widget<NovelPagedView>(find.byType(NovelPagedView))
                .deferPagination,
            isFalse,
          );
        } else {
          expect(find.textContaining('Paragraph 0 of the'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'paged mode defers pagination until the push completes, then restores the saved page',
    (tester) async {
      await _setViewport(tester);
      await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
      final feed = _Feed(count: 3);
      await tester.pumpWidget(feed.build());
      await tester.pumpAndSettle();
      await NovelReaderProgressStore.save(
        3001,
        const NovelProgressAnchor(spanIndex: 30, charOffset: 0, fraction: 0.7),
      );

      await tester.tap(find.text('Novel 3001'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<NovelPagedView>(find.byType(NovelPagedView))
            .deferPagination,
        isTrue,
      );
      await tester.pumpAndSettle();
      final view = tester.widget<NovelPagedView>(find.byType(NovelPagedView));
      expect(view.deferPagination, isFalse);
      expect(view.focusedPageIndex, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'instant motion (E-Ink / no animations) => plain push, no container transform, no cover Hero',
    (tester) async {
      await _setViewport(tester);
      userSetting.disableAnimations = true;
      final feed = _Feed(count: 3);
      await tester.pumpWidget(feed.build());
      await tester.pumpAndSettle();
      expect(_coverHeroes(), findsNothing);

      await tester.tap(find.text('Novel 3001'));
      await tester.pump();
      final route = ModalRoute.of(
        tester.element(find.byType(NovelViewerPage)),
      );
      expect(route, isA<Md3SharedAxisPageRoute<dynamic>>());
      expect(route, isNot(isA<Md3ContainerTransformRoute<dynamic>>()));
      expect(_coverHeroes(skipOffstage: false), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'predictive back: container scales to 0.90 + 28dp radius with gesture progress; cancel restores, commit shrinks back into the card',
    (tester) async {
      await _setViewport(tester);
      final feed = _Feed(count: 3);
      await tester.pumpWidget(feed.build());
      await tester.pumpAndSettle();
      final cardRect = tester.getRect(_inPlaceCard(1));

      await tester.tap(find.text('Novel 3001'));
      await tester.pumpAndSettle();
      final route = _routeOf(tester);

      await _sendBackGesture(tester, 'startBackGesture', 0.0);
      await tester.pump();
      expect(route.predictiveBackActive, isTrue);
      await _sendBackGesture(tester, 'updateBackGestureProgress', 0.5);
      await tester.pump();
      expect(route.predictiveBackProgress, closeTo(0.5, 1e-6));
      final scaled = route.debugContainerRect!;
      expect(scaled.width, closeTo(_full.width * 0.95, 0.5));
      expect(scaled.height, closeTo(_full.height * 0.95, 0.5));
      expect(scaled.center.dx, greaterThan(_full.center.dx)); // left edge
      expect(route.debugContainerRadius, closeTo(14.0, 0.01));
      // The list underneath is revealed during the gesture.
      expect(find.text('Novel 3000'), findsWidgets);

      await _sendBackGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(route.predictiveBackProgress, 0.0);
      expect(route.isCurrent, isTrue);
      _expectRectNear(route.debugContainerRect!, _full);

      await _sendBackGesture(tester, 'startBackGesture', 0.0);
      await _sendBackGesture(tester, 'updateBackGestureProgress', 0.6);
      await tester.pump();
      await _sendBackGesture(tester, 'commitBackGesture');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      // Reverse starts from the scaled container (no jump).
      final first = route.debugContainerRect!;
      expect(first.width, closeTo(_full.width * 0.94, 2.0));
      await tester.pumpAndSettle();
      expect(find.byType(NovelViewerPage), findsNothing);
      // Shrinks back into the (re-measured) card.
      _expectRectNear(route.sourceRect, cardRect);
      expect(route.sourceLost, isFalse);
      expect(_inPlaceVisibility(tester, 1).visible, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
