import 'dart:ui'
    show DisplayFeature, DisplayFeatureState, DisplayFeatureType, PointerDeviceKind;

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show novelHistoryStore, userSetting;
import 'package:pixez/models/illust.dart' show Illusts;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_page_curl.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineHttpClientAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString('offline test', 503);
  }

  @override
  void close({bool force = false}) {}
}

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

Novel _makeNovel({
  int id = 7001,
  String title = 'Polish Batch Test Novel',
  int aiType = 1,
}) {
  return Novel(
    id: id,
    title: title,
    caption: '<p>Test caption</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
    createDate: DateTime(2026, 12, 8),
    tags: const <Tag>[],
    pageCount: 2,
    textLength: 2400,
    user: User(
      id: 42,
      name: 'Test Author',
      account: 'test_author',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    series: Series(id: 10, title: 'Polish Series'),
    isBookmarked: false,
    totalBookmarks: 50,
    totalView: 500,
    visible: true,
    totalComments: 1,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: aiType,
  );
}

NovelWebResponse _makeWebResponse(
  String text, {
  String id = '7001',
  Map<String, NovelIllusts?>? illusts,
  Map<String, NovelImage>? images,
  SeriesNavigation? seriesNavigation,
}) {
  return NovelWebResponse(
    id: id,
    title: 'Polish Batch Test Novel',
    seriesId: 10,
    seriesTitle: 'Polish Series',
    seriesIsWatched: false,
    userId: '42',
    coverUrl: '',
    tags: const <String>[],
    caption: '<p>Test caption</p>',
    cdate: '2026-12-08T00:00:00+09:00',
    rating: NovelRating(like: 10, bookmark: 50, view: 500),
    text: text,
    marker: null,
    illusts: illusts,
    images: images,
    seriesNavigation: seriesNavigation,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

Illusts _makeMultiPageIllust({required int id, required int pageCount}) {
  return Illusts.fromJson(<String, dynamic>{
    'id': id,
    'title': 'Illust $id',
    'type': 'illust',
    'image_urls': <String, dynamic>{
      'square_medium': 'https://i.pximg.net/sq_$id.jpg',
      'medium': 'https://i.pximg.net/cover_$id.jpg',
      'large': 'https://i.pximg.net/large_$id.jpg',
    },
    'caption': '',
    'restrict': 0,
    'user': <String, dynamic>{
      'id': 1,
      'name': 'Artist',
      'account': 'artist',
      'profile_image_urls': <String, dynamic>{'medium': ''},
      'is_followed': false,
    },
    'tags': <dynamic>[],
    'tools': <dynamic>[],
    'create_date': '2026-12-08T00:00:00+09:00',
    'page_count': pageCount,
    'width': 1000,
    'height': 1000,
    'sanity_level': 2,
    'x_restrict': 0,
    'meta_single_page': <String, dynamic>{},
    'meta_pages': List<Map<String, dynamic>>.generate(
      pageCount,
      (i) => <String, dynamic>{
        'image_urls': <String, dynamic>{
          'square_medium': 'https://i.pximg.net/p${i}_sq.jpg',
          'medium': 'https://i.pximg.net/p${i}_med.jpg',
          'large': 'https://i.pximg.net/p${i}_lg.jpg',
          'original': 'https://i.pximg.net/p${i}_orig.jpg',
        },
      },
    ),
    'total_view': 10,
    'total_bookmarks': 5,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'illust_ai_type': 1,
    'illust_book_style': 0,
  });
}

Widget _wrapApp(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool isAmoled = false,
  bool isEInk = false,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    theme: AppThemeBuilder.build(
      brightness: brightness,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: isAmoled,
      isEInk: isEInk,
      disableAnimations: disableAnimations,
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

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _OfflineHttpClientAdapter();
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
    userSetting.seedColor = const Color(0xFF42A5F5);
    userSetting.schemeVariantIndex = 0;
    Constants.type = 0;
    Leader.debugOverrideIsFluent = false;
    NovelPaginator.clearCache();
    pixivCacheManager = _OfflineTestCacheManager();
    novelHistoryStore.data.clear();
  });

  tearDown(() async {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.isAMOLED = false;
    NovelPaginator.clearCache();
    novelHistoryStore.data.clear();
    Constants.type = 0;
    Leader.debugOverrideIsFluent = null;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('N1 — Novel parser & chapter-turn fixes', () {
    test(
      '[pixivimage:12345-1] and [pixivimage:12345-2] map 1-based page indices to 0-based 0 and 1 accurately',
      () {
        final spans = NovelSpansGenerator().buildSpans(
          _makeWebResponse(
            '[pixivimage:12345-1][pixivimage:12345-2][pixivimage:12345-99][pixivimage:12345]',
          ),
        );
        final imageSpans = spans.whereType<PixivImageSpanData>().toList();
        expect(imageSpans, hasLength(4));
        expect(imageSpans[0].targetIndex, equals(1));
        expect(imageSpans[1].targetIndex, equals(2));
        expect(imageSpans[2].targetIndex, equals(99));
        expect(imageSpans[3].targetIndex, equals(0));

        expect(PixivImageSpan.resolveMetaPageIndex(imageSpans[0].targetIndex, 3), equals(0));
        expect(PixivImageSpan.resolveMetaPageIndex(imageSpans[1].targetIndex, 3), equals(1));
        expect(PixivImageSpan.resolveMetaPageIndex(imageSpans[2].targetIndex, 3), equals(2));
        expect(PixivImageSpan.resolveMetaPageIndex(imageSpans[3].targetIndex, 3), equals(0));

        final multiPage = _makeMultiPageIllust(id: 12345, pageCount: 3);
        expect(
          PixivImageSpan.resolveFetchedImageUrl(multiPage, imageSpans[0].targetIndex),
          equals('https://i.pximg.net/p0_med.jpg'),
        );
        expect(
          PixivImageSpan.resolveFetchedImageUrl(multiPage, imageSpans[1].targetIndex),
          equals('https://i.pximg.net/p1_med.jpg'),
        );
        expect(
          PixivImageSpan.resolveFetchedImageUrl(multiPage, imageSpans[2].targetIndex),
          equals('https://i.pximg.net/p2_med.jpg'),
        );
        expect(
          PixivImageSpan.resolveFetchedImageUrl(multiPage, imageSpans[3].targetIndex),
          equals('https://i.pximg.net/cover_12345.jpg'),
        );

        // Single-page illust with empty metaPages falls back safely without RangeError.
        final singlePage = _makeMultiPageIllust(id: 12345, pageCount: 0);
        expect(
          PixivImageSpan.resolveFetchedImageUrl(singlePage, 1),
          equals('https://i.pximg.net/cover_12345.jpg'),
        );
      },
    );

    test('[uploadedimage:...] prefers the1200X1200 ?? original ?? the128X128', () {
      final response = _makeWebResponse(
        '[uploadedimage:high][uploadedimage:origOnly][uploadedimage:thumbOnly]',
        images: <String, NovelImage>{
          'high': NovelImage(
            novelImageId: 'high',
            sl: '0',
            urls: NovelUrls(
              the240Mw: null,
              the480Mw: null,
              the1200X1200: 'https://example.com/1200.jpg',
              the128X128: 'https://example.com/128.jpg',
              original: 'https://example.com/orig.jpg',
            ),
          ),
          'origOnly': NovelImage(
            novelImageId: 'origOnly',
            sl: '0',
            urls: NovelUrls(
              the240Mw: null,
              the480Mw: null,
              the1200X1200: '',
              the128X128: 'https://example.com/128_b.jpg',
              original: 'https://example.com/orig_b.jpg',
            ),
          ),
          'thumbOnly': NovelImage(
            novelImageId: 'thumbOnly',
            sl: '0',
            urls: NovelUrls(
              the240Mw: null,
              the480Mw: null,
              the1200X1200: null,
              the128X128: 'https://example.com/128_c.jpg',
              original: null,
            ),
          ),
        },
      );

      final uploaded = NovelSpansGenerator()
          .buildSpans(response)
          .where((s) => s.type == NovelSpansType.uploadedImage)
          .toList();
      expect(uploaded, hasLength(3));
      expect(uploaded[0].text, equals('https://example.com/1200.jpg'));
      expect(uploaded[1].text, equals('https://example.com/orig_b.jpg'));
      expect(uploaded[2].text, equals('https://example.com/128_c.jpg'));
    });

    testWidgets(
      '[[jumpuri:Pixiv Home > https://www.pixiv.net]] renders "Pixiv Home" and [jump:3] renders clean jump label',
      (tester) async {
        final spans = NovelSpansGenerator().buildSpans(
          _makeWebResponse(
            'Visit [[jumpuri:Pixiv Home > https://www.pixiv.net]] or [jump:3] or [jump:0] or [[jumpuri:Spoof > https://evilpixiv.net/phish]].',
          ),
        );

        final jumpUri = spans.whereType<JumpUriSpanData>().single;
        expect(jumpUri.title, equals('Pixiv Home'));
        expect(jumpUri.url, equals('https://www.pixiv.net'));
        expect(jumpUri.displayText, equals('Pixiv Home'));

        final jumpPage = spans.whereType<JumpPageSpanData>().single;
        expect(jumpPage.pageNumber, equals(3));

        // Verify novelSpansDatatoInlineSpan renders 'Pixiv Home' and '→ Page 3' cleanly.
        int? jumpedTo;
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: Builder(
                builder: (context) {
                  final gen = NovelSpansGenerator();
                  return Text.rich(
                    TextSpan(
                      children: [
                        for (final s in spans)
                          gen.novelSpansDatatoInlineSpan(
                            context,
                            s,
                            onJumpToPage: (p) => jumpedTo = p,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Pixiv Home'), findsOneWidget);
        expect(find.textContaining('https://www.pixiv.net'), findsNothing);
        expect(find.text('→ Page 3'), findsOneWidget);
        expect(find.textContaining('[jump:3]'), findsNothing);
        expect(find.textContaining('[jump:0]'), findsOneWidget);

        await tester.tap(find.text('→ Page 3'));
        await tester.pump();
        expect(jumpedTo, equals(3));
      },
    );

    testWidgets(
      'turning past last page in Paged mode opens next chapter in series',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.eInk);

        final store = _TestNovelStore(
          7001,
          _makeNovel(id: 7001),
          response: _makeWebResponse(
            'Short single body page.',
            seriesNavigation: SeriesNavigation(
              prevNovel: null,
              nextNovel: PrevNovel(
                id: 7002,
                viewable: true,
                contentOrder: '2',
                title: 'Next Chapter',
                coverUrl: null,
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 7001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // Advance from Cover (page 0) -> Body (page 1) -> End (page 2).
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(find.text('Next Chapter'), findsOneWidget);

        // First swipe left past the End page arms the 2-step confirmation
        // (preventing accidental chapter jumps on blank endleaves) and stays on 7001.
        await tester.drag(
          find.byType(NovelPageTurnContainer),
          const Offset(-160, 0),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<NovelViewerPage>(find.byType(NovelViewerPage)).id,
          equals(7001),
        );

        // Second swipe within the confirmation window commits to next chapter 7002.
        await tester.drag(
          find.byType(NovelPageTurnContainer),
          const Offset(-160, 0),
        );
        await tester.pumpAndSettle();

        final viewer = tester.widget<NovelViewerPage>(
          find.byType(NovelViewerPage),
        );
        expect(viewer.id, equals(7002));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('N2 — Scroll mode inline ruby/link paragraph merging', () {
    testWidgets(
      'merges inline ruby and jumpuri into one Text.rich inside a single outer SelectionArea and styles chapter headings',
      (tester) async {
        await _setViewport(tester, const Size(420, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.scroll);

        final store = _TestNovelStore(
          7010,
          _makeNovel(id: 7010),
          response: _makeWebResponse(
            '[chapter:第一章 始まり]\n'
            '今日は[[rb:漢字>かんじ]]と[[jumpuri:Pixiv Home > https://www.pixiv.net]]を一行で読む。\n'
            '[newpage]\n'
            '次のページ。',
          ),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 7010, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // Exactly ONE outer SelectionArea wrapping the ListView.
        expect(find.byType(SelectionArea), findsOneWidget);

        // Inline sentence with ruby + link is rendered as a single merged paragraph containing all parts.
        final mergedParagraph = find.textContaining(
          '今日は漢字(かんじ)とPixiv Homeを一行で読む。',
        );
        expect(mergedParagraph, findsOneWidget);

        // Chapter heading uses bold typography.
        final chapterText = tester.widget<Text>(find.text('第一章 始まり'));
        expect(chapterText.style?.fontWeight, equals(FontWeight.w700));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('N3 — Hardware / Bluetooth keys & Slide drag devices', () {
    testWidgets(
      'NovelViewerPage Paged mode responds to arrowDown/arrowUp and mediaTrackNext/Previous keys cleanly',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.eInk);

        final longBody = List<String>.generate(
          40,
          (i) => 'Line $i with enough prose to create multiple pages in paged reader mode. ',
        ).join();
        final store = _TestNovelStore(
          7020,
          _makeNovel(id: 7020),
          response: _makeWebResponse(longBody),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 7020, novelStore: store)),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('1 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.mediaTrackNext);
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsWidgets);

        await tester.sendKeyEvent(LogicalKeyboardKey.mediaTrackPrevious);
        await tester.pumpAndSettle();
        expect(find.textContaining('1 / '), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Scroll mode responds to arrowDown/arrowUp keys and jumps instantly in E-Ink mode',
      (tester) async {
        await _setViewport(tester, const Size(360, 600));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.scroll);
        userSetting.isEInkMode = true;

        final longBody = List<String>.generate(
          80,
          (i) => 'Paragraph $i of scrollable novel text to exceed viewport height cleanly.\n',
        ).join();
        final store = _TestNovelStore(
          7021,
          _makeNovel(id: 7021),
          response: _makeWebResponse(longBody),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 7021, novelStore: store), isEInk: true),
        );
        await tester.pumpAndSettle();

        final listView = tester.widget<ListView>(find.byType(ListView));
        final controller = listView.controller!;
        expect(controller.offset, equals(0.0));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(controller.offset, greaterThan(300.0));

        final afterDown = controller.offset;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pump();
        expect(controller.offset, lessThan(afterDown));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Slide transition PageView enables mouse, stylus, and trackpad dragDevices',
      (tester) async {
        await _setViewport(tester, const Size(400, 700));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.slide);

        final store = _TestNovelStore(
          7022,
          _makeNovel(id: 7022),
          response: _makeWebResponse('Slide view body page text.'),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 7022, novelStore: store)),
        );
        await tester.pumpAndSettle();

        final scrollConfig = tester.widget<ScrollConfiguration>(
          find.ancestor(
            of: find.byType(PageView),
            matching: find.byType(ScrollConfiguration),
          ).first,
        );
        expect(
          scrollConfig.behavior.dragDevices,
          containsAll(<PointerDeviceKind>{
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.trackpad,
          }),
        );
      },
    );
  });

  group('E1, E4, E7 — E-Ink dark contrast, auto-spread, and slider flash-storm fixes', () {
    testWidgets(
      'Dark E-Ink NovelReaderPalette.resolve(context, ReaderSurfacePreset.system) preserves pure #FFFFFF foreground',
      (tester) async {
        late BuildContext capturedContext;

        // 1. Dark E-Ink -> pure white foreground (#FFFFFF).
        userSetting.isEInkMode = true;
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
            brightness: Brightness.dark,
            isEInk: true,
          ),
        );
        final eInkPalette = NovelReaderPalette.resolve(
          capturedContext,
          ReaderSurfacePreset.system,
        );
        expect(eInkPalette.background, equals(const Color(0xFF000000)));
        expect(eInkPalette.foreground, equals(const Color(0xFFFFFFFF)));

        // 2. Non-E-Ink AMOLED dark mode -> still dims to #D4D4DA.
        userSetting.isEInkMode = false;
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
            brightness: Brightness.dark,
            isAmoled: true,
            isEInk: false,
          ),
        );
        final amoledPalette = NovelReaderPalette.resolve(
          capturedContext,
          ReaderSurfacePreset.system,
        );
        expect(amoledPalette.background, equals(const Color(0xFF000000)));
        expect(amoledPalette.foreground, equals(const Color(0xFFD4D4DA)));
      },
    );

    test(
      'NovelSpreadLayoutSpec.resolve keeps single-page on 724x536 non-hinged landscape (Boox Poke3) when userSetting.isEInkMode is true',
      () {
        final tokens = AppTokens.fromColorScheme(
          ColorScheme.fromSeed(seedColor: const Color(0xFF42A5F5)),
          isEInk: true,
        );

        userSetting.isEInkMode = true;
        final poke3Spec = NovelSpreadLayoutSpec.resolve(
          const Size(724, 536),
          const <DisplayFeature>[],
          NovelSpreadLayoutMode.auto,
          EdgeInsets.zero,
          tokens,
        );
        expect(poke3Spec.isTwoPageSpread, isFalse);

        // Explicit spread mode still honors user preference on >= 600dp.
        final forcedSpread = NovelSpreadLayoutSpec.resolve(
          const Size(724, 536),
          const <DisplayFeature>[],
          NovelSpreadLayoutMode.spread,
          EdgeInsets.zero,
          tokens,
        );
        expect(forcedSpread.isTwoPageSpread, isTrue);

        // Physical vertical hinge still splits into two-page spread even in E-Ink mode.
        final hingedEInk = NovelSpreadLayoutSpec.resolve(
          const Size(724, 536),
          const <DisplayFeature>[
            DisplayFeature(
              bounds: Rect.fromLTWH(360, 0, 4, 536),
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.postureFlat,
            ),
          ],
          NovelSpreadLayoutMode.auto,
          EdgeInsets.zero,
          tokens,
        );
        expect(hingedEInk.isTwoPageSpread, isTrue);

        // Non-E-Ink 724x536 landscape still uses wide-landscape auto spread.
        userSetting.isEInkMode = false;
        final normalWideSpec = NovelSpreadLayoutSpec.resolve(
          const Size(724, 536),
          const <DisplayFeature>[],
          NovelSpreadLayoutMode.auto,
          EdgeInsets.zero,
          tokens,
        );
        expect(normalWideSpec.isTwoPageSpread, isTrue);
      },
    );

    testWidgets(
      'E-Ink mode forces NovelPageTransitionMode.eInk, renders crisp AI badge border, and adds +/- steppers in settings sheet',
      (tester) async {
        await _setViewport(tester, const Size(400, 800));
        userSetting.isEInkMode = true;
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.curl);

        final store = _TestNovelStore(
          7030,
          _makeNovel(id: 7030, aiType: 2),
          response: _makeWebResponse('E-Ink body page content.'),
        );

        await tester.pumpWidget(
          _wrapApp(
            NovelViewerPage(id: 7030, novelStore: store),
            isEInk: true,
          ),
        );
        await tester.pumpAndSettle();

        final turnContainer = tester.widget<NovelPageTurnContainer>(
          find.byType(NovelPageTurnContainer),
        );
        expect(turnContainer.transitionMode, equals(NovelPageTransitionMode.eInk));

        // AI badge chip rendered with crisp 1dp outline border and onSurface text in E-Ink mode.
        final aiTextFinder = find.text('AI-generated');
        expect(aiTextFinder, findsOneWidget);
        final aiText = tester.widget<Text>(aiTextFinder);
        final badgeScheme = Theme.of(tester.element(aiTextFinder)).colorScheme;
        expect(aiText.style?.color, equals(badgeScheme.onSurface));
        final aiContainer = tester.widget<Container>(
          find
              .ancestor(of: aiTextFinder, matching: find.byType(Container))
              .first,
        );
        final aiDecoration = aiContainer.decoration! as BoxDecoration;
        expect(aiDecoration.color, equals(badgeScheme.surfaceContainerLow));
        expect(aiDecoration.border, equals(Border.all(color: badgeScheme.outline)));

        // Open settings sheet -> verify +/- stepper buttons & E4 deferred slider commit.
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.remove), findsNWidgets(2));
        expect(find.byIcon(Icons.add), findsNWidgets(2));

        final fontPlus = find.byIcon(Icons.add).first;
        await tester.ensureVisible(fontPlus);
        await tester.pumpAndSettle();
        await tester.tap(fontPlus);
        await tester.pumpAndSettle();
        expect(find.text('17 pt'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.remove).first);
        await tester.pumpAndSettle();
        expect(find.text('16 pt'), findsOneWidget);

        // Verify E4 deferred slider commit: mid-drag updates preview label without saving until drag end.
        final fontSlider = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Slider),
            )
            .first;
        await tester.ensureVisible(fontSlider);
        await tester.pumpAndSettle();
        final dragGesture = await tester.startGesture(
          tester.getCenter(fontSlider),
        );
        await dragGesture.moveBy(const Offset(40, 0));
        await tester.pump();
        expect(NovelReaderPrefs.loadFontSize(), equals(16.0));
        await dragGesture.up();
        await tester.pumpAndSettle();
        expect(NovelReaderPrefs.loadFontSize(), greaterThan(16.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('F3 — Scroll mode fold/unfold progress preservation', () {
    testWidgets(
      'preserves relative scroll fraction across significant viewport width change',
      (tester) async {
        await _setViewport(tester, const Size(360, 640));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.scroll);

        final longBody = List<String>.generate(
          60,
          (i) =>
              'Fold preservation sentence $i with enough length to wrap differently across narrow and wide screens.\n',
        ).join();
        final store = _TestNovelStore(
          7040,
          _makeNovel(id: 7040),
          response: _makeWebResponse(longBody),
        );

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 7040, novelStore: store)),
        );
        await tester.pumpAndSettle();

        final controller = tester
            .widget<ListView>(find.byType(ListView))
            .controller!;
        final initialMax = controller.position.maxScrollExtent;
        expect(initialMax, greaterThan(400.0));

        // Scroll to middle of the document and record settled fraction.
        controller.jumpTo(initialMax * 0.5);
        await tester.pumpAndSettle();
        final settledMaxBefore = controller.position.maxScrollExtent;
        final beforeFraction = controller.offset / settledMaxBefore;
        expect(beforeFraction, greaterThan(0.2));
        expect(beforeFraction, lessThan(0.95));

        // Unfold viewport from 360dp wide -> 800dp wide.
        tester.view.physicalSize = const Size(800, 640);
        await tester.pumpAndSettle();

        final afterMax = controller.position.maxScrollExtent;
        expect(afterMax, lessThan(settledMaxBefore));
        final afterFraction = controller.offset / afterMax;
        expect(afterFraction, closeTo(beforeFraction, 0.08));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
