import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show novelHistoryStore, userSetting;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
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
    id: 4101,
    title: 'Spine Book Gesture Chronicle',
    caption: '<p>Testing flexible center-spine book curl and one-handed swipe.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
    createDate: DateTime(2026, 12, 8),
    tags: const <Tag>[],
    pageCount: 1,
    textLength: 4200,
    user: User(
      id: 99,
      name: 'Fold Author',
      account: 'fold_author',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    series: Series(id: 0, title: ''),
    isBookmarked: false,
    totalBookmarks: 12,
    totalView: 120,
    visible: true,
    totalComments: 0,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

NovelWebResponse _makeLongMultiSpreadResponse() {
  final buffer = StringBuffer();
  for (var chapter = 1; chapter <= 6; chapter++) {
    buffer.writeln('[chapter:Chapter $chapter]');
    for (var p = 1; p <= 8; p++) {
      buffer.writeln(
        'Chapter $chapter paragraph $p: The open book rests across the folding '
        'hinge, with supple paper curving gently around the center spine as '
        'the thumb sweeps effortlessly from either side of the screen.',
      );
    }
    if (chapter < 6) {
      buffer.writeln('[newpage]');
    }
  }
  return NovelWebResponse(
    id: '4101',
    title: 'Spine Book Gesture Chronicle',
    seriesId: null,
    seriesTitle: null,
    seriesIsWatched: null,
    userId: '99',
    coverUrl: '',
    tags: const [],
    caption: '<p>Testing flexible center-spine book curl and one-handed swipe.</p>',
    cdate: '2026-12-08T00:00:00+09:00',
    rating: NovelRating(like: 0, bookmark: 12, view: 120),
    text: buffer.toString(),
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

/// Performs a realistic multi-frame Android touch horizontal swipe (`down` ->
/// multiple `moveBy` frames with `pump(16ms)` -> `up`), exercising the exact
/// `SelectableRegion` + `GestureArena` + mid-drag `setState` path that real
/// touchscreens hit at 60-120Hz.
Future<void> _multiFrameTouchSwipe(
  WidgetTester tester, {
  required Offset start,
  required double totalDx,
  int steps = 10,
  Duration stepDelay = const Duration(milliseconds: 16),
}) async {
  final gesture = await tester.startGesture(
    start,
    kind: PointerDeviceKind.touch,
  );
  await tester.pump(stepDelay);
  final stepDx = totalDx / steps;
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(stepDx, 0.0), timeStamp: stepDelay * (i + 1));
    await tester.pump(stepDelay);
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
    userSetting.seedColor = const Color(0xFF42A5F5);
    userSetting.schemeVariantIndex = 0;
    Constants.type = 0;
    Leader.debugOverrideIsFluent = false;
    NovelPaginator.clearCache();
    pixivCacheManager = _OfflineTestCacheManager();
    novelHistoryStore.data.clear();
  });

  tearDown(() async {
    NovelPaginator.clearCache();
    novelHistoryStore.data.clear();
    Constants.type = 0;
    Leader.debugOverrideIsFluent = null;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('computeSpineBookCurlGeometry invariants', () {
    test(
      'forward turn anchors paper root at center spine and lands seamlessly on left leaf',
      () {
        const size = Size(900, 768);
        const spineX = 450.0;

        final start = computeSpineBookCurlGeometry(
          size,
          spineX: spineX,
          progress: 0.0,
          turningNext: true,
          tilt: 0.6,
        );
        expect(start.tipCenter, closeTo(900.0, 0.001));
        expect(start.foldCenter, closeTo(900.0, 0.001));
        expect(start.flapWidth, closeTo(0.0, 0.001));

        final mid = computeSpineBookCurlGeometry(
          size,
          spineX: spineX,
          progress: 0.5,
          turningNext: true,
          tilt: 0.6,
        );
        expect(mid.tipCenter, closeTo(450.0, 0.001));
        expect(mid.foldCenter, greaterThan(spineX));
        expect(mid.foldCenter, lessThan(900.0));
        expect(mid.flapWidth, greaterThan(100.0));
        // Positive tilt (lower corner grab) bends bottom edge ahead of top edge.
        expect(mid.tipBottom, lessThan(mid.tipTop));

        final end = computeSpineBookCurlGeometry(
          size,
          spineX: spineX,
          progress: 1.0,
          turningNext: true,
          tilt: 0.6,
        );
        expect(end.tipTop, closeTo(0.0, 0.001));
        expect(end.tipBottom, closeTo(0.0, 0.001));
        expect(end.foldTop, closeTo(spineX, 0.001));
        expect(end.foldBottom, closeTo(spineX, 0.001));
        expect(end.flapWidth, closeTo(spineX, 0.001));
      },
    );

    test('backward turn mirrors forward turn around asymmetric spine', () {
      const size = Size(900, 768);
      const spineX = 420.0;

      final start = computeSpineBookCurlGeometry(
        size,
        spineX: spineX,
        progress: 0.0,
        turningNext: false,
        tilt: 0.5,
      );
      expect(start.tipCenter, closeTo(0.0, 0.001));
      expect(start.foldCenter, closeTo(0.0, 0.001));
      expect(start.flapWidth, closeTo(0.0, 0.001));

      final mid = computeSpineBookCurlGeometry(
        size,
        spineX: spineX,
        progress: 0.5,
        turningNext: false,
        tilt: 0.5,
      );
      expect(mid.tipCenter, closeTo(450.0, 0.001));
      expect(mid.foldCenter, lessThan(spineX));
      expect(mid.foldCenter, greaterThan(0.0));
      expect(mid.tipBottom, greaterThan(mid.tipTop));

      final end = computeSpineBookCurlGeometry(
        size,
        spineX: spineX,
        progress: 1.0,
        turningNext: false,
        tilt: 0.5,
      );
      expect(end.foldTop, closeTo(spineX, 0.001));
      expect(end.foldBottom, closeTo(spineX, 0.001));
      expect(end.tipTop, closeTo(900.0, 0.001));
      expect(end.tipBottom, closeTo(900.0, 0.001));
      expect(end.flapWidth, closeTo(900.0 - spineX, 0.001));
    });
  });

  group('Multi-frame touch swipe & center-spine book curl on unfolded foldable', () {
    testWidgets(
      'Curl mode supports one-handed bidirectional multi-frame touch swipe from BOTH left and right halves without cancelling',
      (tester) async {
        tester.view.physicalSize = const Size(900, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.curl);

        final store = _TestNovelStore(
          4101,
          _makeNovel(),
          response: _makeLongMultiSpreadResponse(),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 4101, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        // Starts on first spread (1–2).
        expect(_pageCounterFinder(1), findsOneWidget);
        expect(_pageCounterFinder(2), findsOneWidget);

        // 1. Left-hand grip on LEFT half (x=220): short swipe LEFT -> spread 3–4.
        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(220, 420),
          totalDx: -140.0,
        );
        expect(_pageCounterFinder(3), findsOneWidget);
        expect(_pageCounterFinder(4), findsOneWidget);

        // 2. Right-hand grip on RIGHT half (x=720): short swipe LEFT -> spread 5–6.
        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(720, 460),
          totalDx: -140.0,
        );
        expect(_pageCounterFinder(5), findsOneWidget);
        expect(_pageCounterFinder(6), findsOneWidget);

        // 3. Right-hand grip on RIGHT half (x=660): short swipe RIGHT -> spread 3–4.
        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(660, 460),
          totalDx: 140.0,
        );
        expect(_pageCounterFinder(3), findsOneWidget);
        expect(_pageCounterFinder(4), findsOneWidget);

        // 4. Left-hand grip on LEFT half (x=160): short swipe RIGHT -> spread 1–2.
        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(160, 420),
          totalDx: 140.0,
        );
        expect(_pageCounterFinder(1), findsOneWidget);
        expect(_pageCounterFinder(2), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Curl mode mid-drag renders real backface target leaf and revealed underlay around center spine',
      (tester) async {
        tester.view.physicalSize = const Size(900, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.curl);

        final store = _TestNovelStore(
          4101,
          _makeNovel(),
          response: _makeLongMultiSpreadResponse(),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 4101, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        // Hold a touch drag halfway across the right leaf without releasing.
        final gesture = await tester.startGesture(
          const Offset(760, 500),
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 16));
        for (var i = 1; i <= 6; i++) {
          await gesture.moveBy(
            const Offset(-28.0, 0.0),
            timeStamp: Duration(milliseconds: 16 * i),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }

        // Mid-drag: active spread (1/2) stays mounted while curled backface
        // leaf (page 3) and revealed underlay leaf (page 4) are rendered live.
        expect(_pageCounterFinder(1), findsOneWidget);
        expect(_pageCounterFinder(2), findsOneWidget);
        expect(_pageCounterFinder(3), findsOneWidget);
        expect(_pageCounterFinder(4), findsOneWidget);

        await gesture.up();
        await tester.pumpAndSettle();
        // Release past threshold commits cleanly to spread 3–4.
        expect(_pageCounterFinder(3), findsOneWidget);
        expect(_pageCounterFinder(4), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Slide mode preserves full-spread smooth swipe across 50% midpoint without cancelling mid-drag',
      (tester) async {
        tester.view.physicalSize = const Size(900, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(
          NovelPageTransitionMode.slide,
        );

        final store = _TestNovelStore(
          4101,
          _makeNovel(),
          response: _makeLongMultiSpreadResponse(),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 4101, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        expect(_pageCounterFinder(1), findsOneWidget);

        // Multi-frame drag >50% of 900dp triggers onPageChanged mid-drag; must
        // stay smooth and land cleanly on spread 3–4.
        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(760, 420),
          totalDx: -520.0,
          steps: 14,
        );
        expect(_pageCounterFinder(3), findsOneWidget);
        expect(_pageCounterFinder(4), findsOneWidget);

        // Swipe back from left half -> spread 1–2.
        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(180, 420),
          totalDx: 520.0,
          steps: 14,
        );
        expect(_pageCounterFinder(1), findsOneWidget);
        expect(_pageCounterFinder(2), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'E-Ink mode and single-page compact Curl mode both respond to multi-frame touch swipe',
      (tester) async {
        tester.view.physicalSize = const Size(900, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.eInk);

        final store = _TestNovelStore(
          4101,
          _makeNovel(),
          response: _makeLongMultiSpreadResponse(),
        );
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 4101, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(200, 420),
          totalDx: -90.0,
        );
        expect(_pageCounterFinder(3), findsOneWidget);

        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(200, 420),
          totalDx: 90.0,
        );
        expect(_pageCounterFinder(1), findsOneWidget);

        // Single-page phone (360x800) in Curl mode: multi-frame touch drag on text.
        tester.view.physicalSize = const Size(360, 800);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.curl);
        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(key: UniqueKey(), id: 4101, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(240, 420),
          totalDx: -140.0,
        );
        expect(_pageCounterFinder(2), findsOneWidget);

        await _multiFrameTouchSwipe(
          tester,
          start: const Offset(100, 420),
          totalDx: 140.0,
        );
        expect(_pageCounterFinder(1), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
