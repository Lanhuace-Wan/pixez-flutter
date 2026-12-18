import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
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
    bool initialPositionBooked = false,
    double initialBookedOffset = 0.0,
  }) {
    novelTextResponse = response;
    positionBooked = initialPositionBooked;
    bookedOffset = initialBookedOffset;
  }

  final List<double> bookPositionCalls = <double>[];
  int deleteBookPositionCalls = 0;

  @override
  Future<void> fetch() async {}

  @override
  Future<void> fetchOffset() async {}

  @override
  Future<void> bookPosition(double offset) async {
    bookPositionCalls.add(offset);
    positionBooked = true;
    bookedOffset = offset;
  }

  @override
  Future<void> deleteBookPosition() async {
    deleteBookPositionCalls++;
    positionBooked = false;
  }
}

Novel _makeTestNovel({
  int id = 2001,
  String title = 'Test Chronicle of Stars',
  String authorName = 'Author Test',
  String coverUrl = '',
  String avatarUrl = '',
}) {
  return Novel(
    id: id,
    title: title,
    caption: '<p>Test novel HTML caption.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: coverUrl,
      medium: coverUrl,
      large: coverUrl,
    ),
    createDate: DateTime(2026, 2, 1),
    tags: <Tag>[
      Tag(name: 'Fantasy', translatedName: 'ファンタジー', addedByUploadedUser: true),
      Tag(name: 'Original', translatedName: null, addedByUploadedUser: true),
    ],
    pageCount: 2,
    textLength: 2400,
    user: User(
      id: 77,
      name: authorName,
      account: 'novel_author',
      profileImageUrls: ProfileImageUrls(medium: avatarUrl),
      isFollowed: false,
    ),
    series: Series(id: 55, title: 'Starlight Series'),
    isBookmarked: false,
    totalBookmarks: 120,
    totalView: 980,
    visible: true,
    totalComments: 7,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 2,
  );
}

NovelWebResponse _makeWebResponse({
  String id = '2001',
  String title = 'Test Chronicle of Stars',
  String coverUrl = '',
  required String text,
  Map<String, NovelIllusts?>? illusts,
  Map<String, NovelImage>? images,
  bool includeSeriesNav = true,
}) {
  return NovelWebResponse(
    id: id,
    title: title,
    seriesId: 55,
    seriesTitle: 'Starlight Series',
    seriesIsWatched: false,
    userId: '77',
    coverUrl: coverUrl,
    tags: const ['Fantasy', 'Original'],
    caption: '<p>Test novel HTML caption.</p>',
    cdate: '2026-02-01T00:00:00+09:00',
    rating: NovelRating(like: 50, bookmark: 120, view: 980),
    text: text,
    marker: null,
    illusts: illusts,
    images: images,
    seriesNavigation: includeSeriesNav
        ? SeriesNavigation(
            prevNovel: PrevNovel(
              id: 2000,
              viewable: true,
              contentOrder: '1',
              title: 'Previous Chapter Title',
              coverUrl: null,
            ),
            nextNovel: PrevNovel(
              id: 2002,
              viewable: true,
              contentOrder: '3',
              title: 'Next Chapter Title',
              coverUrl: null,
            ),
          )
        : null,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 2,
    isOriginal: true,
  );
}

String _richNovelBodyText() {
  final ch1Fill = List<String>.generate(
    18,
    (i) => 'Chapter one paragraph $i with sufficient words to wrap cleanly. ',
  ).join();
  final ch2Fill = List<String>.generate(
    18,
    (i) => 'Chapter two paragraph $i continuing the story smoothly. ',
  ).join();
  return '[chapter:Chapter One]\n'
      '[[rb:漢字>かんじ]] begins here.\n\n'
      '$ch1Fill\n'
      '[newpage]\n'
      '[chapter:Chapter Two]\n'
      '[pixivimage:555-0]\n'
      '[uploadedimage:up1]\n'
      '[[jumpuri:Pixiv ＞ https://www.pixiv.net/novels/show.php?id=1]]\n'
      '$ch2Fill';
}

_TestNovelStore _makeRichStore({
  int id = 2001,
  String coverUrl = '',
  bool initialPositionBooked = false,
  double initialBookedOffset = 0.0,
}) {
  final illustEntry = NovelIllusts(
    illust: NovelIllust(
      images: NovelIllustImages(
        small: 'https://example.com/illust_s.jpg',
        medium: 'https://example.com/illust_m.jpg',
        original: 'https://example.com/illust_o.jpg',
      ),
    ),
  );
  final uploaded = NovelImage(
    novelImageId: 'up1',
    sl: '0',
    urls: NovelUrls(
      the240Mw: null,
      the480Mw: null,
      the1200X1200: 'https://example.com/up_1200.jpg',
      the128X128: 'https://example.com/up_128.jpg',
      original: 'https://example.com/up_orig.jpg',
    ),
  );

  final novel = _makeTestNovel(id: id, coverUrl: coverUrl);
  final response = _makeWebResponse(
    id: '$id',
    coverUrl: coverUrl,
    text: _richNovelBodyText(),
    illusts: <String, NovelIllusts?>{'555-0': illustEntry},
    images: <String, NovelImage>{'up1': uploaded},
  );
  return _TestNovelStore(
    id,
    novel,
    response: response,
    initialPositionBooked: initialPositionBooked,
    initialBookedOffset: initialBookedOffset,
  );
}

Widget _wrapMaterial(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool isAmoled = false,
  Size? mediaSize,
  List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
}) {
  final app = MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    theme: AppThemeBuilder.build(
      brightness: brightness,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: isAmoled,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );

  if (mediaSize == null && displayFeatures.isEmpty) {
    return app;
  }

  return MediaQuery(
    data: MediaQueryData(
      size: mediaSize ?? const Size(884, 768),
      displayFeatures: displayFeatures,
    ),
    child: app,
  );
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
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

  group('Mode switching & persistence', () {
    testWidgets(
      'defaults to Scroll mode, switches to Paged mode via AppBar/Settings, persists across remount, and switches back cleanly',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        final store = _makeRichStore();

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ListView), findsOneWidget);
        expect(find.byType(NovelPagedView), findsNothing);
        expect(find.text('Test Chronicle of Stars'), findsOneWidget);
        expect(find.textContaining('View comments (7)'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 1-tap AppBar switch to Paged mode.
        await tester.tap(find.byTooltip('Paged mode'));
        await tester.pumpAndSettle();

        expect(find.byType(NovelPagedView), findsOneWidget);
        expect(find.byType(ListView), findsNothing);
        expect(
          NovelReaderPrefs.loadReadingMode(),
          equals(NovelReadingMode.paged),
        );
        expect(tester.takeException(), isNull);

        // Re-mount a fresh NovelViewerPage: should restore Paged mode.
        final remountStore = _makeRichStore();
        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: remountStore)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NovelPagedView), findsOneWidget);
        expect(find.byType(ListView), findsNothing);
        expect(tester.takeException(), isNull);

        // Switch back to Scroll mode via Settings sheet SegmentedButton.
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();

        expect(
          find.byType(SegmentedButton<NovelReadingMode>),
          findsOneWidget,
        );
        await tester.tap(find.text('Scroll'));
        await tester.pumpAndSettle();

        // Dismiss Settings sheet.
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();

        expect(find.byType(ListView), findsOneWidget);
        expect(find.byType(NovelPagedView), findsNothing);
        expect(
          NovelReaderPrefs.loadReadingMode(),
          equals(NovelReadingMode.scroll),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'exiting from Paged mode preserves existing bookedOffset without overwriting SQLite to 0.0',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);

        final store = _makeRichStore(
          initialPositionBooked: true,
          initialBookedOffset: 240.0,
        );

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NovelPagedView), findsOneWidget);
        expect(store.bookPositionCalls, isEmpty);
        // Should restore past Cover Page 0 based on legacy bookedOffset > 0.
        expect(find.textContaining('1 / '), findsNothing);

        // Unmount NovelViewerPage cleanly.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();

        expect(
          store.bookPositionCalls,
          isEmpty,
          reason: 'Must never overwrite legacy Scroll bookedOffset when exiting Paged mode',
        );
        expect(store.bookedOffset, equals(240.0));
        expect(NovelReaderProgressStore.get(2001), isNotNull);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Paged navigation & content parity', () {
    testWidgets(
      'supports Cover metadata, HUD toggle, tap zones, curl drag, Slider, prev/next buttons, and keyboard shortcuts (ignoring Alt+ArrowLeft)',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore();

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // HUD starts visible inside SafeArea on Cover Page 0.
        expect(find.byType(Slider), findsOneWidget);
        expect(find.byType(SafeArea), findsWidgets);
        expect(find.text('Test Chronicle of Stars'), findsWidgets);
        expect(find.text('Author Test'), findsOneWidget);
        expect(find.text('Starlight Series'), findsOneWidget);
        expect(find.textContaining('1 / '), findsWidgets);

        // Center tap on empty canvas below Cover metadata hides HUD; second tap restores HUD.
        final emptyCoverY =
            (tester.getBottomLeft(find.byIcon(Icons.comment_outlined)).dy +
                    40.0)
                .clamp(480.0, 680.0);
        await tester.tapAt(Offset(180, emptyCoverY));
        await tester.pumpAndSettle();
        expect(find.byType(Slider), findsNothing);

        await tester.tapAt(Offset(180, emptyCoverY));
        await tester.pumpAndSettle();
        expect(find.byType(Slider), findsOneWidget);

        // Cover Page 0 disables edge tap-zone turning, so use Next page button.
        await tester.tap(find.byTooltip('Next page'));
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsWidgets);

        // On body page 2: right 30% tap turns forward to page 3.
        await tester.tapAt(const Offset(330, 400));
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        // Left 30% tap turns backward to page 2.
        await tester.tapAt(const Offset(30, 400));
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsWidgets);

        // Interactive horizontal curl drag turns forward to page 3.
        await tester.drag(
          find.byType(NovelPageTurnContainer),
          const Offset(-240, 0),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        // Keyboard shortcuts: ArrowRight, ArrowLeft, PageDown, PageUp, Space.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.textContaining('4 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
        expect(find.textContaining('4 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        // Alt+ArrowLeft must be ignored so desktop back navigation stays intact.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(find.textContaining('4 / '), findsWidgets);

        // Bottom scrubber Slider & Previous page button.
        final slider = tester.widget<Slider>(find.byType(Slider));
        expect(slider.max, greaterThanOrEqualTo(4.0));
        await tester.tap(find.byTooltip('Previous page'));
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders TOC chapters, ruby Semantics, inline images, End series navigation, bookmark toggle, and surface/typography presets',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await _setViewport(tester, const Size(360, 800));
          await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
          final store = _makeRichStore();

          await tester.pumpWidget(
            _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
          );
          await tester.pumpAndSettle();

          // Jump to Chapter One via TOC sheet and verify ruby Semantics.
          await tester.tap(find.byTooltip('Chapters'));
          await tester.pumpAndSettle();

          expect(find.text('Chapters'), findsOneWidget);
          expect(find.text('Cover'), findsOneWidget);
          expect(find.text('Chapter One'), findsOneWidget);
          expect(find.text('Chapter Two'), findsOneWidget);
          expect(find.text('End / Series Navigation'), findsOneWidget);

          await tester.tap(find.text('Chapter One'));
          await tester.pumpAndSettle();

          expect(find.text('Chapter One'), findsOneWidget);
          expect(find.bySemanticsLabel('漢字 (かんじ)'), findsOneWidget);

          // Jump to Chapter Two (after [newpage]) and verify inline images.
          await tester.tap(find.byTooltip('Chapters'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Chapter Two'));
          await tester.pumpAndSettle();

          expect(find.text('Chapter Two'), findsOneWidget);
          expect(find.byType(PixivImage), findsWidgets);

          // Reading marker (Pixiv しおり) toggle records estimated pixels & removes on second tap.
          await tester.tap(find.byIcon(Icons.bookmark_border));
          await tester.pumpAndSettle();

          expect(store.bookPositionCalls, hasLength(1));
          expect(store.bookPositionCalls.single, greaterThan(1.0));
          expect(NovelReaderProgressStore.get(2001), isNotNull);
          expect(find.byIcon(Icons.bookmark), findsOneWidget);

          await tester.tap(find.byIcon(Icons.bookmark));
          await tester.pumpAndSettle();

          expect(store.deleteBookPositionCalls, equals(1));
          expect(NovelReaderProgressStore.get(2001), isNull);

          // Jump to End / Series Navigation page.
          await tester.tap(find.byTooltip('Chapters'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('End / Series Navigation'));
          await tester.pumpAndSettle();

          expect(find.text('Previous Chapter Title'), findsOneWidget);
          expect(find.text('Next Chapter Title'), findsOneWidget);
          expect(find.textContaining('View comments (7)'), findsOneWidget);

          // Open Settings and exercise font size, font family, and all surface presets.
          await tester.tap(find.byTooltip('Settings'));
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text('Serif'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Serif'));
          await tester.pumpAndSettle();
          expect(
            NovelReaderPrefs.loadFontPreset(),
            equals(ReaderFontPreset.serif),
          );

          for (final (label, expectedBg) in const [
            ('Sepia', Color(0xFFF5EFE0)),
            ('Sage', Color(0xFFE8F0E5)),
            ('Dark', Color(0xFF18191D)),
            ('AMOLED', Color(0xFF000000)),
          ]) {
            await tester.ensureVisible(find.text(label));
            await tester.pumpAndSettle();
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
            final viewerScaffold = tester.widget<Scaffold>(
              find.descendant(
                of: find.byType(NovelViewerPage),
                matching: find.byType(Scaffold),
              ),
            );
            expect(viewerScaffold.backgroundColor, equals(expectedBg));
          }

          // Adjust font size Slider in Settings sheet.
          final fontSlider = find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Slider),
              )
              .first;
          await tester.ensureVisible(fontSlider);
          await tester.pumpAndSettle();
          await tester.drag(fontSlider, const Offset(80, 0));
          await tester.pumpAndSettle();

          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await tester.pumpAndSettle();
          expect(NovelReaderPrefs.loadFontSize(), greaterThan(16.0));
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  });

  group('Foldable unfolded layout', () {
    testWidgets(
      'renders two-page spread at 900x768 with zero overflow',
      (tester) async {
        await _setViewport(tester, const Size(900, 768));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore();

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // Bottom HUD shows spread counter 1–2 / N, and both pane footers render.
        expect(find.textContaining('1–2 / '), findsOneWidget);
        expect(find.textContaining(RegExp(r'^1 / \d+$')), findsOneWidget);
        expect(find.textContaining(RegExp(r'^2 / \d+$')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'places two panes outside vertical DisplayFeature hinge at 884x768',
      (tester) async {
        await _setViewport(tester, const Size(884, 768));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore();

        const hinge = DisplayFeature(
          bounds: Rect.fromLTWH(432, 0, 20, 768),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );

        await tester.pumpWidget(
          _wrapMaterial(
            NovelViewerPage(id: 2001, novelStore: store),
            mediaSize: const Size(884, 768),
            displayFeatures: const <DisplayFeature>[hinge],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('1–2 / '), findsOneWidget);

        final leftFooterFinder = find.textContaining(RegExp(r'^1 / \d+$'));
        final rightFooterFinder = find.textContaining(RegExp(r'^2 / \d+$'));
        expect(leftFooterFinder, findsOneWidget);
        expect(rightFooterFinder, findsOneWidget);

        final leftRect = tester.getRect(leftFooterFinder);
        final rightRect = tester.getRect(rightFooterFinder);
        expect(leftRect.right, lessThanOrEqualTo(432.0));
        expect(rightRect.left, greaterThanOrEqualTo(452.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'keeps SM_F971B 475x751 flat single-page, switches 751x475 landscape to spread, and separates Z Fold 674x841 0-width fold panes',
      (tester) async {
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore();

        // SM_F971B 475x751 flat portrait -> single-page.
        await _setViewport(tester, const Size(475, 751));
        await tester.pumpWidget(
          _wrapMaterial(
            NovelViewerPage(id: 2001, novelStore: store),
            mediaSize: const Size(475, 751),
            displayFeatures: const <DisplayFeature>[
              DisplayFeature(
                bounds: Rect.fromLTWH(237.5, 0, 0, 751),
                type: DisplayFeatureType.fold,
                state: DisplayFeatureState.postureFlat,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('1–2 / '), findsNothing);
        expect(find.textContaining(RegExp(r'^1 / \d+$')), findsWidgets);
        expect(tester.takeException(), isNull);

        // SM_F971B 751x475 landscape -> two-page spread with zero overflow.
        await _setViewport(tester, const Size(751, 475));
        await tester.pumpWidget(
          _wrapMaterial(
            NovelViewerPage(id: 2001, novelStore: store),
            mediaSize: const Size(751, 475),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('1–2 / '), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Z Fold 674x841 with 0-width vertical fold -> 20dp symmetric gutter around x=337.
        await _setViewport(tester, const Size(674, 841));
        await tester.pumpWidget(
          _wrapMaterial(
            NovelViewerPage(id: 2001, novelStore: store),
            mediaSize: const Size(674, 841),
            displayFeatures: const <DisplayFeature>[
              DisplayFeature(
                bounds: Rect.fromLTWH(337, 0, 0, 841),
                type: DisplayFeatureType.fold,
                state: DisplayFeatureState.postureFlat,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('1–2 / '), findsOneWidget);
        final leftRect = tester.getRect(
          find.textContaining(RegExp(r'^1 / \d+$')),
        );
        final rightRect = tester.getRect(
          find.textContaining(RegExp(r'^2 / \d+$')),
        );
        expect(leftRect.right, lessThanOrEqualTo(327.0));
        expect(rightRect.left, greaterThanOrEqualTo(347.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders Tabletop mode with reading pane above horizontal fold and control deck below',
      (tester) async {
        await _setViewport(tester, const Size(674, 840));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore();

        const tabletopFold = DisplayFeature(
          bounds: Rect.fromLTWH(0, 420, 674, 0),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );

        await tester.pumpWidget(
          _wrapMaterial(
            NovelViewerPage(id: 2001, novelStore: store),
            mediaSize: const Size(674, 840),
            displayFeatures: const <DisplayFeature>[tabletopFold],
          ),
        );
        await tester.pumpAndSettle();

        final turnRect = tester.getRect(find.byType(NovelPageTurnContainer));
        final sliderRect = tester.getRect(find.byType(Slider));
        expect(turnRect.bottom, lessThanOrEqualTo(420.0));
        expect(sliderRect.top, greaterThanOrEqualTo(420.0));
        expect(find.byType(Slider), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    for (final mode in const [
      NovelPageTransitionMode.curl,
      NovelPageTransitionMode.slide,
    ]) {
      testWidgets(
        'preserves reading anchor across live fold <-> unfold transitions in ${mode.name} mode',
        (tester) async {
          await _setViewport(tester, const Size(360, 800));
          await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
          await NovelReaderPrefs.savePageTransition(mode);
          final store = _makeRichStore();

          await tester.pumpWidget(
            _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
          );
          await tester.pumpAndSettle();

          // Jump to Chapter Two via TOC sheet so we are deep in body content.
          await tester.tap(find.byTooltip('Chapters'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Chapter Two'));
          await tester.pumpAndSettle();
          expect(find.text('Chapter Two'), findsOneWidget);

          // Live unfold: 360x800 (single) -> 900x768 (two-page spread).
          tester.view.physicalSize = const Size(900, 768);
          await tester.pumpAndSettle();
          expect(find.text('Chapter Two'), findsOneWidget);
          expect(find.textContaining('–'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Live fold back: 900x768 (spread) -> 360x800 (single).
          tester.view.physicalSize = const Size(360, 800);
          await tester.pumpAndSettle();
          expect(find.text('Chapter Two'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'constrains Scroll mode body to a centered 680dp reading column on wide unfolded screens',
      (tester) async {
        await _setViewport(tester, const Size(960, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.scroll);
        final store = _makeRichStore();

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        final headerRect = tester.getRect(find.text('Test Chronicle of Stars'));
        final captionCardRect = tester.getRect(find.byType(Card).first);
        expect(headerRect.width, lessThanOrEqualTo(680.0));
        expect(captionCardRect.width, lessThanOrEqualTo(680.0));
        expect(captionCardRect.left, greaterThanOrEqualTo(140.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('E-Ink low-refresh mode', () {
    testWidgets(
      'uses Duration.zero swap, disables AnimatedSwitcher/curl painter, sets PixivImage.fade == false, and turns instantaneously',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore(coverUrl: 'https://example.com/cover.jpg');

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // Initially animated curl mode uses AnimatedSwitcher for HUD overlays.
        expect(find.byType(AnimatedSwitcher), findsWidgets);

        // Enable E-Ink low-refresh switch inside Settings sheet.
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('E-Ink low-refresh'));
        await tester.pumpAndSettle();

        expect(
          NovelReaderPrefs.loadPageTransition(),
          equals(NovelPageTransitionMode.eInk),
        );

        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();

        // HUD overlays should no longer use AnimatedSwitcher, and PixivImage.fade must be false.
        expect(
          find.ancestor(
            of: find.byType(Slider),
            matching: find.byType(AnimatedSwitcher),
          ),
          findsNothing,
        );
        expect(
          find.ancestor(
            of: find.byType(AppBar),
            matching: find.byType(AnimatedSwitcher),
          ),
          findsNothing,
        );
        final coverImg = tester.widget<PixivImage>(find.byType(PixivImage).first);
        expect(coverImg.fade, isFalse);

        // Move to body page 2: zero AnimatedSwitcher anywhere, no ClipPath curl,
        // and center tap toggles HUD in a single frame without animation.
        await tester.tap(find.byTooltip('Next page'));
        await tester.pump();
        expect(find.textContaining('2 / '), findsWidgets);
        expect(find.byType(AnimatedSwitcher), findsNothing);
        expect(find.byType(ClipPath), findsNothing);

        await tester.tapAt(const Offset(180, 400));
        await tester.pump();
        expect(find.byType(Slider), findsNothing);

        await tester.tapAt(const Offset(180, 400));
        await tester.pump();
        expect(find.byType(Slider), findsOneWidget);

        await tester.tapAt(const Offset(330, 400));
        await tester.pump();
        expect(find.textContaining('3 / '), findsWidgets);
        expect(find.byType(ClipPath), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('MD3 Baseline & FluentApp tree safety', () {
    testWidgets(
      'Settings sheet conforms to MD3 Baseline (no BackdropFilter, drag handle, SegmentedButton, ChoiceChip, Slider)',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeRichStore();

        await tester.pumpWidget(
          _wrapMaterial(NovelViewerPage(id: 2001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();

        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.byType(BottomSheet), findsOneWidget);
        final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(sheet.showDragHandle, isTrue);
        expect(
          find.byType(SegmentedButton<NovelReadingMode>),
          findsOneWidget,
        );
        expect(
          find.byType(SegmentedButton<NovelPageTransitionMode>),
          findsOneWidget,
        );
        expect(
          find.byType(SegmentedButton<NovelSpreadLayoutMode>),
          findsOneWidget,
        );
        expect(find.byType(ChoiceChip), findsNWidgets(8));
        expect(find.byType(Slider), findsNWidgets(3));
        expect(tester.takeException(), isNull);
      },
    );

    for (final (label, themeMode) in const [
      ('dark', ThemeMode.dark),
      ('light', ThemeMode.light),
    ]) {
      testWidgets(
        'renders NovelViewerPage and opens Settings, TOC, and More sheets safely under FluentApp ($label) with no Material Theme ancestor',
        (tester) async {
          await _setViewport(tester, const Size(800, 720));
          await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
          final store = _makeRichStore();

          await tester.pumpWidget(
            fluent.FluentApp(
              themeMode: themeMode,
              theme: fluent.FluentThemeData.light(),
              darkTheme: fluent.FluentThemeData.dark(),
              home: NovelViewerPage(id: 2001, novelStore: store),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(NovelPagedView), findsOneWidget);
          expect(find.text('Test Chronicle of Stars'), findsWidgets);
          expect(tester.takeException(), isNull);

          // Open Settings sheet inside FluentApp (no MaterialLocalizations ancestor).
          await tester.tap(find.byIcon(Icons.text_fields_rounded));
          await tester.pumpAndSettle();
          expect(find.text('Reading Mode'), findsOneWidget);
          expect(
            find.byType(SegmentedButton<NovelReadingMode>),
            findsOneWidget,
          );
          final sheetContext = tester.element(find.text('Reading Mode'));
          expect(
            Theme.of(sheetContext).brightness,
            equals(themeMode == ThemeMode.dark ? Brightness.dark : Brightness.light),
          );
          expect(AppLocalizations.of(sheetContext), isNotNull);
          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();

          // Open Chapters TOC sheet inside FluentApp.
          await tester.tap(find.byIcon(Icons.toc_outlined));
          await tester.pumpAndSettle();
          expect(find.text('Chapters'), findsOneWidget);
          expect(find.text('Chapter One'), findsOneWidget);
          await tester.tap(find.text('Chapter One'));
          await tester.pumpAndSettle();
          expect(find.text('Chapter One'), findsOneWidget);

          // Open More sheet inside FluentApp.
          await tester.tap(find.byIcon(Icons.more_vert));
          await tester.pumpAndSettle();
          expect(find.text('Previous Chapter Title'), findsOneWidget);
          expect(find.text('Next Chapter Title'), findsOneWidget);
          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'opens [[jumpuri:...]] AlertDialog and Tag long-press dialog safely inside dark FluentApp without MaterialLocalizations',
      (tester) async {
        await _setViewport(tester, const Size(800, 720));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _TestNovelStore(
          2002,
          _makeTestNovel(id: 2002),
          response: _makeWebResponse(
            id: '2002',
            text: '[[jumpuri:Pixiv ＞ https://www.pixiv.net/novels/show.php?id=1]]',
          ),
        );

        await tester.pumpWidget(
          fluent.FluentApp(
            themeMode: ThemeMode.dark,
            theme: fluent.FluentThemeData.light(),
            darkTheme: fluent.FluentThemeData.dark(),
            home: NovelViewerPage(id: 2002, novelStore: store),
          ),
        );
        await tester.pumpAndSettle();

        // Long-press Tag chip on Cover Page 0 -> opens AlertDialog safely.
        await tester.longPress(find.textContaining('#Fantasy'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Fantasy'), findsOneWidget);
        final tagDialogCtx = tester.element(find.byType(AlertDialog));
        expect(Theme.of(tagDialogCtx).brightness, equals(Brightness.dark));
        expect(AppLocalizations.of(tagDialogCtx), isNotNull);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);

        // Advance to body page, dismiss HUD so top line is unobstructed, and tap [[jumpuri:...]] link.
        await tester.tap(find.byTooltip('Next page'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(400, 400));
        await tester.pumpAndSettle();
        final linkFinder = find.text('Pixiv');
        expect(linkFinder, findsOneWidget);
        await tester.tapAt(tester.getTopLeft(linkFinder) + const Offset(20, 10));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('External link'), findsOneWidget);
        expect(
          find.text('https://www.pixiv.net/novels/show.php?id=1'),
          findsOneWidget,
        );
        final linkDialogCtx = tester.element(find.byType(AlertDialog));
        expect(Theme.of(linkDialogCtx).brightness, equals(Brightness.dark));
        expect(AppLocalizations.of(linkDialogCtx), isNotNull);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}
