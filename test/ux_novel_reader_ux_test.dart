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
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/foldable_layout.dart';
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
}

Novel _makeNovel({
  int id = 3001,
  String title = 'Starlight Over the Quiet Valley',
}) {
  return Novel(
    id: id,
    title: title,
    caption: '<p>A concise test caption.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
    createDate: DateTime(2026, 3, 1),
    tags: <Tag>[
      Tag(name: 'Fantasy', translatedName: 'ファンタジー', addedByUploadedUser: true),
    ],
    pageCount: 2,
    textLength: 4200,
    user: User(
      id: 88,
      name: 'Test Author',
      account: 'test_author',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    series: Series(id: 66, title: 'Quiet Valley Series'),
    isBookmarked: false,
    totalBookmarks: 99,
    totalView: 1234,
    visible: true,
    totalComments: 4,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

_TestNovelStore _makeStore({int id = 3001}) {
  final ch1 = List<String>.generate(
    45,
    (i) =>
        'Chapter one sentence $i carrying enough narrative text to span across multiple pages cleanly. ',
  ).join();
  final ch2 = List<String>.generate(
    20,
    (i) => 'Chapter two sentence $i continuing after a manual page break. ',
  ).join();
  final bodyText =
      '[chapter:Opening Dawn]\n$ch1\n[newpage]\n[chapter:Second Horizon]\n$ch2';
  final novel = _makeNovel(id: id);
  final response = NovelWebResponse(
    id: '$id',
    title: novel.title,
    seriesId: 66,
    seriesTitle: 'Quiet Valley Series',
    seriesIsWatched: false,
    userId: '88',
    coverUrl: '',
    tags: const ['Fantasy'],
    caption: novel.caption,
    cdate: '2026-03-01T00:00:00+09:00',
    rating: NovelRating(like: 20, bookmark: 99, view: 1234),
    text: bodyText,
    marker: null,
    illusts: null,
    images: null,
    seriesNavigation: SeriesNavigation(
      prevNovel: PrevNovel(
        id: 3000,
        viewable: true,
        contentOrder: '1',
        title: 'Prologue',
        coverUrl: null,
      ),
      nextNovel: PrevNovel(
        id: 3002,
        viewable: true,
        contentOrder: '3',
        title: 'Epilogue',
        coverUrl: null,
      ),
    ),
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
  return _TestNovelStore(id, novel, response: response);
}

Widget _wrapApp(
  Widget child, {
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('en', 'US'),
}) {
  return MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    theme: AppThemeBuilder.build(
      brightness: brightness,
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
    locale: locale,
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

  group('P0 Status-Bar Icon Contrast Inversion', () {
    testWidgets(
      'NovelReaderPalette.systemOverlayStyle matches paper brightness for Light/Sepia/Sage vs SoftDark/AMOLED',
      (tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
            brightness: Brightness.dark,
          ),
        );

        for (final preset in const [
          ReaderSurfacePreset.sepia,
          ReaderSurfacePreset.sage,
        ]) {
          final palette = NovelReaderPalette.resolve(capturedContext, preset);
          final style = palette.systemOverlayStyle;
          expect(palette.brightness, equals(Brightness.light));
          expect(style.statusBarColor, equals(Colors.transparent));
          expect(style.statusBarIconBrightness, equals(Brightness.dark));
          expect(style.statusBarBrightness, equals(Brightness.light));
          expect(style.systemNavigationBarColor, equals(Colors.transparent));
          expect(
            style.systemNavigationBarIconBrightness,
            equals(Brightness.dark),
          );
        }

        for (final preset in const [
          ReaderSurfacePreset.softDark,
          ReaderSurfacePreset.amoled,
        ]) {
          final palette = NovelReaderPalette.resolve(capturedContext, preset);
          final style = palette.systemOverlayStyle;
          expect(palette.brightness, equals(Brightness.dark));
          expect(style.statusBarColor, equals(Colors.transparent));
          expect(style.statusBarIconBrightness, equals(Brightness.light));
          expect(style.statusBarBrightness, equals(Brightness.dark));
          expect(style.systemNavigationBarColor, equals(Colors.transparent));
          expect(
            style.systemNavigationBarIconBrightness,
            equals(Brightness.light),
          );
        }

        // Light system theme -> dark status bar icons.
        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
            brightness: Brightness.light,
          ),
        );
        await tester.pumpAndSettle();
        final lightSystem = NovelReaderPalette.resolve(
          capturedContext,
          ReaderSurfacePreset.system,
        ).systemOverlayStyle;
        expect(lightSystem.statusBarIconBrightness, equals(Brightness.dark));
        expect(lightSystem.statusBarBrightness, equals(Brightness.light));
        expect(
          lightSystem.systemNavigationBarIconBrightness,
          equals(Brightness.dark),
        );
      },
    );

    testWidgets(
      'NovelViewerPage wraps Scaffold in AnnotatedRegion<SystemUiOverlayStyle> matching paper brightness even when app ThemeData is opposite',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));

        // 1. Dark app theme + Sepia paper -> Paged mode & Scroll mode both emit dark icons.
        await NovelReaderPrefs.saveSurfacePreset(ReaderSurfacePreset.sepia);
        for (final mode in const [
          NovelReadingMode.paged,
          NovelReadingMode.scroll,
        ]) {
          await NovelReaderPrefs.saveReadingMode(mode);
          final store = _makeStore();
          await tester.pumpWidget(
            _wrapApp(
              NovelViewerPage(
                key: UniqueKey(),
                id: 3001,
                novelStore: store,
              ),
              brightness: Brightness.dark,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byType(NovelPagedView),
            mode == NovelReadingMode.paged ? findsOneWidget : findsNothing,
          );

          final regionFinder = find.descendant(
            of: find.byType(NovelViewerPage),
            matching: find.ancestor(
              of: find.byType(Scaffold),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            ),
          );
          expect(regionFinder, findsOneWidget);
          final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            regionFinder,
          );
          expect(
            region.value.statusBarIconBrightness,
            equals(Brightness.dark),
          );
          expect(region.value.statusBarBrightness, equals(Brightness.light));
          expect(
            region.value.systemNavigationBarIconBrightness,
            equals(Brightness.dark),
          );

          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(
            appBar.systemOverlayStyle?.statusBarIconBrightness,
            equals(Brightness.dark),
          );
          expect(tester.takeException(), isNull);
        }

        // 2. Light app theme + AMOLED paper -> Paged mode & Scroll mode both emit light icons.
        await NovelReaderPrefs.saveSurfacePreset(ReaderSurfacePreset.amoled);
        for (final mode in const [
          NovelReadingMode.paged,
          NovelReadingMode.scroll,
        ]) {
          await NovelReaderPrefs.saveReadingMode(mode);
          final store = _makeStore();
          await tester.pumpWidget(
            _wrapApp(
              NovelViewerPage(
                key: UniqueKey(),
                id: 3001,
                novelStore: store,
              ),
              brightness: Brightness.light,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byType(NovelPagedView),
            mode == NovelReadingMode.paged ? findsOneWidget : findsNothing,
          );

          final regionFinder = find.descendant(
            of: find.byType(NovelViewerPage),
            matching: find.ancestor(
              of: find.byType(Scaffold),
              matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            ),
          );
          expect(regionFinder, findsOneWidget);
          final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            regionFinder,
          );
          expect(
            region.value.statusBarIconBrightness,
            equals(Brightness.light),
          );
          expect(region.value.statusBarBrightness, equals(Brightness.dark));
          expect(
            region.value.systemNavigationBarIconBrightness,
            equals(Brightness.light),
          );

          final appBar = tester.widget<AppBar>(find.byType(AppBar));
          expect(
            appBar.systemOverlayStyle?.statusBarIconBrightness,
            equals(Brightness.light),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('P1 Cover Page Right-Tap, Compact Toolbar & Chapter Progress', () {
    testWidgets(
      'NovelPagedView right-edge tap turns from Cover page 0 to body page 1 while left-edge tap stays on page 0',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeStore();

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 3001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NovelPagedView), findsOneWidget);
        expect(find.textContaining('1 / '), findsWidgets);

        final emptyCoverY =
            (tester.getBottomLeft(find.byIcon(Icons.comment_outlined)).dy +
                    40.0)
                .clamp(480.0, 680.0);

        // Left-edge tap on Cover page 0 should not turn backward.
        await tester.tapAt(Offset(24, emptyCoverY));
        await tester.pumpAndSettle();
        expect(find.textContaining('1 / '), findsWidgets);

        // Right-edge tap on Cover page 0 turns forward cleanly to page 1 (2 / N).
        await tester.tapAt(Offset(336, emptyCoverY));
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsWidgets);
        expect(find.text('Opening Dawn'), findsOneWidget);
        // Active chapter progress surfaces in bottom HUD.
        expect(find.textContaining('Opening Dawn · '), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Turn to continuation page of Opening Dawn (page 3 / N) -> footer also shows chapter title.
        await tester.tapAt(const Offset(336, 400));
        await tester.pumpAndSettle();
        expect(find.textContaining('3 / '), findsWidgets);
        expect(find.text('Opening Dawn'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'compact Paged top overlay pairs Heart and Bookmark together, trims Scroll mode to overflow sheet',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
        final store = _makeStore();

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 3001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // Compact AppBar keeps Heart + Bookmark paired together while moving
        // Scroll mode into the overflow sheet so the title has breathing room.
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(NovelBookmarkButton),
          ),
          findsOneWidget,
        );
        expect(find.byTooltip('Scroll mode'), findsNothing);
        expect(find.byTooltip('Chapters'), findsOneWidget);
        expect(find.byTooltip('Settings'), findsOneWidget);
        expect(find.byIcon(Icons.more_vert), findsOneWidget);

        // Overflow sheet exposes Scroll mode and NovelBookmarkButton.
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        expect(find.text('Scroll mode'), findsOneWidget);
        expect(find.byType(NovelBookmarkButton), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Scroll mode AppBar hides raw text.length and reveals ellipsized novel.title when scrolled past header',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.scroll);
        final store = _makeStore();

        await tester.pumpWidget(
          _wrapApp(NovelViewerPage(id: 3001, novelStore: store)),
        );
        await tester.pumpAndSettle();

        // Must never display raw character length in AppBar.
        expect(
          find.text('${store.novelTextResponse!.text.length}'),
          findsNothing,
        );

        // Scroll past the cover header -> novel.title appears in AppBar with ellipsis.
        await tester.drag(find.byType(ListView), const Offset(0, -320));
        await tester.pumpAndSettle();

        final appBarTitleFinder = find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Starlight Over the Quiet Valley'),
        );
        expect(appBarTitleFinder, findsOneWidget);
        final titleText = tester.widget<Text>(appBarTitleFinder);
        expect(titleText.maxLines, equals(1));
        expect(titleText.overflow, equals(TextOverflow.ellipsis));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'localizes Novel Reader Settings, Chapters, and More sheets in zh_CN and ja locales',
      (tester) async {
        await _setViewport(tester, const Size(360, 800));
        await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);

        for (final (locale, expectedReadingMode, expectedChapters, expectedScrollMode) in const [
          (Locale('zh', 'CN'), '阅读模式', '目录', '滚动模式'),
          (Locale('ja'), '閲覧モード', '目次', 'スクロールモード'),
        ]) {
          final store = _makeStore();
          await tester.pumpWidget(
            _wrapApp(
              NovelViewerPage(
                key: UniqueKey(),
                id: 3001,
                novelStore: store,
              ),
              locale: locale,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byIcon(Icons.text_fields_rounded));
          await tester.pumpAndSettle();
          expect(find.text(expectedReadingMode), findsOneWidget);
          expect(find.text('Reading Mode'), findsNothing);
          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await tester.pumpAndSettle();

          await tester.tap(find.byIcon(Icons.toc_outlined));
          await tester.pumpAndSettle();
          expect(find.text(expectedChapters), findsOneWidget);
          expect(find.text('Chapters'), findsNothing);
          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await tester.pumpAndSettle();

          await tester.tap(find.byIcon(Icons.more_vert));
          await tester.pumpAndSettle();
          expect(find.text(expectedScrollMode), findsOneWidget);
          expect(find.text('Scroll mode'), findsNothing);
          Navigator.of(tester.element(find.byType(BottomSheet))).pop();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
    );

    test(
      'skips immersiveSticky on unfolded foldables/large screens while keeping it on compact phones and E-Ink tablets',
      () {
        final compactPhone = AppFoldableSpec.resolve(const Size(392, 852));
        final unfoldedFoldable = AppFoldableSpec.resolve(const Size(884, 768));
        final mediumUnfolded = AppFoldableSpec.resolve(const Size(680, 768));

        expect(
          NovelViewerPage.shouldUseImmersiveSystemUiFor(
            isEInk: false,
            foldable: compactPhone,
          ),
          isTrue,
        );
        expect(
          NovelViewerPage.shouldUseImmersiveSystemUiFor(
            isEInk: false,
            foldable: unfoldedFoldable,
          ),
          isFalse,
        );
        expect(
          NovelViewerPage.shouldUseImmersiveSystemUiFor(
            isEInk: false,
            foldable: mediumUnfolded,
          ),
          isFalse,
        );
        expect(
          NovelViewerPage.shouldUseImmersiveSystemUiFor(
            isEInk: true,
            foldable: unfoldedFoldable,
          ),
          isTrue,
        );
      },
    );
  });
}
