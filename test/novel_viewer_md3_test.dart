import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeImageHttpClientAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final pngBytes = Uint8List.fromList(const <int>[
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0A,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0D,
      0x0A,
      0x2D,
      0xB4,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ]);
    return ResponseBody.fromBytes(
      pngBytes,
      200,
      headers: {
        Headers.contentTypeHeader: ['image/png'],
      },
    );
  }
}

class _FakeNovelStore extends NovelStore {
  _FakeNovelStore(super.id, super.novel);

  @override
  Future<void> fetch() async {}

  @override
  Future<void> bookPosition(double offset) async {
    positionBooked = true;
    bookedOffset = offset;
  }

  @override
  Future<void> deleteBookPosition() async {
    positionBooked = false;
  }
}

Novel _sampleNovel({bool isBookmarked = false, int? seriesId = 77}) {
  return Novel(
    id: 1001,
    title: 'A Very Long Novel Title For Material Design 3 Verification',
    caption: '<p>A concise synopsis of this test novel.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/lg.jpg',
    ),
    createDate: DateTime(2026, 1, 15, 10, 30),
    tags: [
      Tag(name: 'ファンタジー', translatedName: 'Fantasy', addedByUploadedUser: true),
      Tag(name: 'オリジナル', translatedName: null, addedByUploadedUser: true),
    ],
    pageCount: 2,
    textLength: 120,
    user: User(
      id: 42,
      name: 'AuthorName',
      account: 'author_account',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.jpg',
      ),
      isFollowed: false,
    ),
    series: Series(id: seriesId, title: seriesId != null ? 'Chronicles' : null),
    isBookmarked: isBookmarked,
    totalBookmarks: 345,
    totalView: 6789,
    visible: true,
    totalComments: 12,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

NovelWebResponse _sampleWebResponse({
  String text = '[chapter:Act I: Awakening]First paragraph of prose.[newpage]Second page paragraph.',
  PrevNovel? prevNovel,
  PrevNovel? nextNovel,
}) {
  return NovelWebResponse(
    id: '1001',
    title: 'A Very Long Novel Title For Material Design 3 Verification',
    seriesId: '77',
    seriesTitle: 'Chronicles',
    seriesIsWatched: false,
    userId: '42',
    coverUrl: 'https://example.com/med.jpg',
    tags: ['ファンタジー', 'オリジナル'],
    caption: '<p>A concise synopsis of this test novel.</p>',
    cdate: '2026-01-15',
    rating: NovelRating(like: 10, bookmark: 345, view: 6789),
    text: text,
    marker: null,
    illusts: null,
    images: null,
    seriesNavigation: SeriesNavigation(
      prevNovel: prevNovel,
      nextNovel: nextNovel,
    ),
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

Widget _wrapWithApp(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6750A4),
        brightness: brightness,
      ),
    ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const novelFontSizeKey = 'novel_font_size';

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({novelFontSizeKey: 16.0});
    await Prefer.init();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
    final cacheTempDir = Directory.systemTemp.createTempSync('pixez_novel_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cacheTempDir.path,
        );
    apiClient.httpClient = Dio()
      ..httpClientAdapter = _FakeImageHttpClientAdapter();
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  setUp(() async {
    userSetting.prefs = await Prefer.getInstance();
    await userSetting.prefs.setDouble(novelFontSizeKey, 16.0);
    userSetting.novelFontsize = 16.0;
  });

  group('UserSetting novelFontsize clamping', () {
    test('clampNovelFontsize enforces [12.0, 32.0] bounds', () {
      expect(clampNovelFontsize(0.0), 12.0);
      expect(clampNovelFontsize(8.5), 12.0);
      expect(clampNovelFontsize(12.0), 12.0);
      expect(clampNovelFontsize(18.0), 18.0);
      expect(clampNovelFontsize(32.0), 32.0);
      expect(clampNovelFontsize(48.0), 32.0);
    });

    test(
      'setNovelFontsize and setNovelFontsizeWithoutSave clamp and persist',
      () async {
        await userSetting.setNovelFontsize(0.0);
        expect(userSetting.novelFontsize, 12.0);
        expect(userSetting.prefs.getDouble(novelFontSizeKey), 12.0);

        await userSetting.setNovelFontsize(64.0);
        expect(userSetting.novelFontsize, 32.0);
        expect(userSetting.prefs.getDouble(novelFontSizeKey), 32.0);

        await userSetting.setNovelFontsizeWithoutSave(4.0);
        expect(userSetting.novelFontsize, 12.0);
      },
    );

    test('legacy 0.0 preference clamps to 12.0 on read', () async {
      await userSetting.prefs.setDouble(novelFontSizeKey, 0.0);
      final loaded = clampNovelFontsize(
        userSetting.prefs.getDouble(novelFontSizeKey) ?? 16.0,
      );
      expect(loaded, 12.0);
    });
  });

  group('NovelSpansGenerator chapter and newpage spans', () {
    test(
      'parses [chapter:...] as NovelSpansType.chapter and [newpage] as newPage',
      () {
        final generator = NovelSpansGenerator();
        final response = _sampleWebResponse();
        final spans = generator.buildSpans(response);

        expect(
          spans.any(
            (s) =>
                s.type == NovelSpansType.chapter &&
                s.text == 'Act I: Awakening',
          ),
          isTrue,
        );
        expect(spans.any((s) => s.type == NovelSpansType.newPage), isTrue);
      },
    );

    testWidgets('renders chapter with titleLarge and newpage with Divider', (
      tester,
    ) async {
      final generator = NovelSpansGenerator();
      final chapterSpan = NovelSpansData(NovelSpansType.chapter, 'Chapter One');
      final newPageSpan = NovelSpansData(NovelSpansType.newPage, '');

      await tester.pumpWidget(
        _wrapWithApp(
          Scaffold(
            body: Builder(
              builder: (context) {
                return Column(
                  children: [
                    Text.rich(
                      generator.novelSpansDatatoInlineSpan(
                        context,
                        chapterSpan,
                      ),
                    ),
                    Text.rich(
                      generator.novelSpansDatatoInlineSpan(
                        context,
                        newPageSpan,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chapterText = tester.widget<Text>(find.text('Chapter One'));
      final context = tester.element(find.text('Chapter One'));
      final expectedTitleLarge = Theme.of(context).textTheme.titleLarge;
      expect(chapterText.style?.fontSize, expectedTitleLarge?.fontSize);
      expect(find.byType(Divider), findsOneWidget);
    });
  });

  group('NovelBookmarkButton MD3 styling', () {
    testWidgets(
      'uses onSurfaceVariant when unbookmarked and primary when bookmarked with tooltips',
      (tester) async {
        final unbookmarked = _sampleNovel(isBookmarked: false);
        await tester.pumpWidget(
          _wrapWithApp(
            Scaffold(body: NovelBookmarkButton(novel: unbookmarked)),
          ),
        );
        await tester.pumpAndSettle();

        final ctx1 = tester.element(find.byType(NovelBookmarkButton));
        final cs1 = Theme.of(ctx1).colorScheme;
        final btn1 = tester.widget<IconButton>(find.byType(IconButton));
        final icon1 = btn1.icon as Icon;
        expect(icon1.icon, Icons.bookmark_border);
        expect(icon1.color, cs1.onSurfaceVariant);
        expect(btn1.tooltip, isNotNull);
        expect(btn1.tooltip, isNotEmpty);

        final bookmarked = _sampleNovel(isBookmarked: true);
        await tester.pumpWidget(
          _wrapWithApp(Scaffold(body: NovelBookmarkButton(novel: bookmarked))),
        );
        await tester.pumpAndSettle();

        final ctx2 = tester.element(find.byType(NovelBookmarkButton));
        final cs2 = Theme.of(ctx2).colorScheme;
        final btn2 = tester.widget<IconButton>(find.byType(IconButton));
        final icon2 = btn2.icon as Icon;
        expect(icon2.icon, Icons.bookmark);
        expect(icon2.color, cs2.primary);
        expect(btn2.tooltip, isNotNull);
        expect(btn2.tooltip, isNotEmpty);
      },
    );
  });

  group('NovelViewerPage MD3 upgrade', () {
    _FakeNovelStore buildLoadedStore({
      bool positionBooked = false,
      bool isBookmarked = false,
      PrevNovel? prevNovel,
      PrevNovel? nextNovel,
    }) {
      final novel = _sampleNovel(isBookmarked: isBookmarked);
      final webResponse = _sampleWebResponse(
        prevNovel: prevNovel,
        nextNovel: nextNovel,
      );
      final store = _FakeNovelStore(novel.id, novel);
      store.novel = novel;
      store.novelTextResponse = webResponse;
      store.spans = NovelSpansGenerator().buildSpans(webResponse);
      store.positionBooked = positionBooked;
      return store;
    }

    testWidgets(
      'AppBar separates from body, displays novel title, tooltips, primary active states, and character count in header',
      (tester) async {
        final store = buildLoadedStore(
          positionBooked: true,
          isBookmarked: true,
        );

        await tester.pumpWidget(
          _wrapWithApp(NovelViewerPage(id: store.id, novelStore: store)),
        );
        await tester.pump(const Duration(milliseconds: 300));

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.extendBodyBehindAppBar, isFalse);

        final appBarFinder = find.byType(AppBar);
        expect(appBarFinder, findsOneWidget);
        final appBar = tester.widget<AppBar>(appBarFinder);
        expect(appBar.scrolledUnderElevation, greaterThan(0));

        // Title displays novel title with ellipsis, not raw character count.
        final titleText = appBar.title as Text;
        expect(titleText.data, store.novel!.title);
        expect(titleText.overflow, TextOverflow.ellipsis);

        // Character count appears in body metadata (_buildNumItem).
        final charCountStr = store.novelTextResponse!.text.length.toString();
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text(charCountStr),
          ),
          findsOneWidget,
        );

        // All AppBar IconButtons have tooltips.
        final appBarButtons = tester.widgetList<IconButton>(
          find.descendant(of: appBarFinder, matching: find.byType(IconButton)),
        );
        expect(appBarButtons.length, 4);
        for (final button in appBarButtons) {
          expect(button.tooltip, isNotNull);
          expect(button.tooltip, isNotEmpty);
        }

        // Saved-position button uses colorScheme.primary when positionBooked == true.
        final ctx = tester.element(appBarFinder);
        final cs = Theme.of(ctx).colorScheme;
        final historyButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.history),
            matching: find.byType(IconButton),
          ),
        );
        expect(historyButton.color, cs.primary);
      },
    );

    testWidgets(
      'body prose uses 1.65 line height, centered 680px max width on wide viewport, MD3 ActionChip tags without ~, and inline series nav card',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final store = buildLoadedStore(
          prevNovel: null,
          nextNovel: PrevNovel(
            id: 1002,
            viewable: true,
            contentOrder: '2',
            title: 'Chapter 2: The Journey',
            coverUrl: null,
          ),
        );

        await tester.pumpWidget(
          _wrapWithApp(NovelViewerPage(id: store.id, novelStore: store)),
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Tags render as MD3 ActionChip widgets with secondaryContainer and no '~'.
        final chips = tester
            .widgetList<ActionChip>(find.byType(ActionChip))
            .toList();
        expect(chips.length, 2);
        final ctx = tester.element(find.byType(Scaffold));
        final cs = Theme.of(ctx).colorScheme;
        for (final chip in chips) {
          expect(chip.backgroundColor, cs.secondaryContainer);
        }
        expect(find.textContaining('~'), findsNothing);

        // Scroll to bring prose and series nav into view.
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 300));

        // Verify chapter heading and visible Divider for [newpage].
        expect(find.text('Act I: Awakening'), findsOneWidget);
        expect(find.byType(Divider), findsWidgets);

        // Verify body prose Text.rich has height 1.65 and width <= 680px centered.
        final proseFinder = find.descendant(
          of: find.byType(SelectionArea),
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.textSpan != null && w.style?.height == 1.65,
          ),
        );
        expect(proseFinder, findsWidgets);
        final proseRect = tester.getRect(proseFinder.first);
        expect(proseRect.width, lessThanOrEqualTo(680.0));
        expect(proseRect.center.dx, closeTo(512.0, 1.0));

        // Verify inline series navigation card at bottom of body and no hardcoded "no more".
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Chapter 2: The Journey'), findsOneWidget);
        expect(find.text('No more'), findsOneWidget);
        expect(find.text('no more'), findsNothing);
      },
    );

    testWidgets(
      'font settings sheet uses bounded MD3 Slider (12..32, divisions: 20, px label) and overflow sheet localizes missing series',
      (tester) async {
        final store = buildLoadedStore(prevNovel: null, nextNovel: null);

        await tester.pumpWidget(
          _wrapWithApp(NovelViewerPage(id: store.id, novelStore: store)),
        );
        await tester.pump(const Duration(milliseconds: 300));

        // Open overflow menu.
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // Localized "No more" appears, never hardcoded "no more".
        expect(find.text('No more'), findsWidgets);
        expect(find.text('no more'), findsNothing);

        // Open Settings bottom sheet.
        await tester.tap(find.byIcon(Icons.settings));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        final slider = tester.widget<Slider>(find.byType(Slider));
        expect(slider.min, 12.0);
        expect(slider.max, 32.0);
        expect(slider.divisions, 20);
        expect(slider.value, 16.0);
        expect(slider.label, '16px');
      },
    );
  });
}
