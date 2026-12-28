import 'dart:convert';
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

class _FakeHttpClientAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    if (path.endsWith('.jpg') || path.endsWith('.png')) {
      final pngBytes = Uint8List.fromList(const <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
        0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
        0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
      ]);
      return ResponseBody.fromBytes(
        pngBytes,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _StubNovelStore extends NovelStore {
  _StubNovelStore({
    required int id,
    required Novel novelData,
    required NovelWebResponse webResponse,
    required List<NovelSpansData> initialSpans,
    bool initialPositionBooked = false,
  }) : super(id, novelData) {
    novelTextResponse = webResponse;
    spans = initialSpans;
    positionBooked = initialPositionBooked;
  }

  @override
  Future<void> fetch() async {}

  @override
  fetchOffset() async {}

  @override
  bookPosition(double offset) async {
    positionBooked = true;
    bookedOffset = offset;
  }

  @override
  deleteBookPosition() async {
    positionBooked = false;
  }
}

Novel _sampleNovel({bool isBookmarked = false}) {
  return Novel(
    id: 4242,
    title: 'A Very Long Novel Title That Should Ellipsize In The App Bar',
    caption: '<p>A cozy story about starlit libraries.</p>',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/cover_sq.jpg',
      medium: 'https://example.com/cover.jpg',
      large: 'https://example.com/cover_lg.jpg',
    ),
    createDate: DateTime.utc(2026, 1, 15),
    tags: [
      Tag(name: 'Fantasy', translatedName: 'ファンタジー', addedByUploadedUser: true),
      Tag(name: 'SliceOfLife', translatedName: null, addedByUploadedUser: true),
    ],
    pageCount: 2,
    textLength: 123,
    user: User(
      id: 77,
      name: 'AuthorName',
      account: 'author_acc',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.jpg',
      ),
      isFollowed: false,
    ),
    series: Series(id: 99, title: 'Starlight Chronicles'),
    isBookmarked: isBookmarked,
    totalBookmarks: 512,
    totalView: 4096,
    visible: true,
    totalComments: 18,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

NovelWebResponse _sampleWebResponse({
  String text =
      '[chapter:Chapter One: Dawn]The lantern flickered across the wooden desk.[newpage]A second page begins quietly.',
  PrevNovel? prevNovel,
  PrevNovel? nextNovel,
}) {
  return NovelWebResponse(
    id: '4242',
    title: 'A Very Long Novel Title That Should Ellipsize In The App Bar',
    seriesId: '99',
    seriesTitle: 'Starlight Chronicles',
    seriesIsWatched: false,
    userId: '77',
    coverUrl: 'https://example.com/cover.jpg',
    tags: ['Fantasy', 'SliceOfLife'],
    caption: 'A cozy story about starlit libraries.',
    cdate: '2026-01-15',
    rating: NovelRating(like: 100, bookmark: 512, view: 4096),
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

Widget _wrapWithApp(Widget home, {ThemeData? theme}) {
  return MaterialApp(
    theme: theme ??
        ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        ),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null;
    });
    final cacheTempDir = Directory.systemTemp.createTempSync(
      'pixez_novel_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => cacheTempDir.path,
    );

    apiClient.httpClient = Dio()..httpClientAdapter = _FakeHttpClientAdapter();
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  group('UserSetting novelFontsize clamping', () {
    test('clamps legacy 0.0 and oversized values on init and save', () async {
      final prefs = await Prefer.getInstance();
      await prefs.setDouble('novel_font_size', 0.0);
      final setting = UserSetting();
      await setting.init();
      expect(setting.novelFontsize, 12.0);
      expect(setting.novelTextStyle.fontSize, 12.0);

      await prefs.setDouble('novel_font_size', 99.0);
      await setting.init();
      expect(setting.novelFontsize, 32.0);
      expect(setting.novelTextStyle.fontSize, 32.0);

      await setting.setNovelFontsize(5.0);
      expect(setting.novelFontsize, 12.0);
      expect(setting.prefs.getDouble('novel_font_size'), 12.0);

      await setting.setNovelFontsize(64.0);
      expect(setting.novelFontsize, 32.0);
      expect(setting.prefs.getDouble('novel_font_size'), 32.0);

      await setting.setNovelFontsizeWithoutSave(0.0);
      expect(setting.novelFontsize, 12.0);

      await setting.setNovelFontsizeWithoutSave(99.0);
      expect(setting.novelFontsize, 32.0);

      await setting.setNovelFontsize(18.0);
      expect(setting.novelFontsize, 18.0);
    });
  });

  group('NovelSpansGenerator MD3 formatting', () {
    testWidgets(
      'parses [chapter:...] as NovelSpansType.chapter with titleLarge and [newpage] as Divider',
      (tester) async {
        final generator = NovelSpansGenerator();
        final webResponse = _sampleWebResponse();
        final spans = generator.buildSpans(webResponse);

        expect(spans.any((s) => s.type == NovelSpansType.chapter), isTrue);
        final chapterSpan = spans.firstWhere(
          (s) => s.type == NovelSpansType.chapter,
        );
        expect(chapterSpan.text, 'Chapter One: Dawn');
        expect(spans.any((s) => s.type == NovelSpansType.newPage), isTrue);

        late ThemeData capturedTheme;
        await tester.pumpWidget(
          _wrapWithApp(
            Builder(
              builder: (context) {
                capturedTheme = Theme.of(context);
                return Scaffold(
                  body: Column(
                    children: [
                      for (final s in spans)
                        Text.rich(
                          generator.novelSpansDatatoInlineSpan(context, s),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        final chapterText = tester.widget<Text>(
          find.text('Chapter One: Dawn'),
        );
        expect(
          chapterText.style?.fontSize,
          capturedTheme.textTheme.titleLarge?.fontSize,
        );
        expect(find.byType(Divider), findsOneWidget);
      },
    );
  });

  group('NovelBookmarkButton MD3 styling', () {
    testWidgets(
      'uses colorScheme.primary when bookmarked, onSurfaceVariant when unbookmarked, and exposes tooltips',
      (tester) async {
        final theme = ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        );

        await tester.pumpWidget(
          _wrapWithApp(
            Scaffold(
              body: Column(
                children: [
                  NovelBookmarkButton(novel: _sampleNovel(isBookmarked: false)),
                  NovelBookmarkButton(novel: _sampleNovel(isBookmarked: true)),
                ],
              ),
            ),
            theme: theme,
          ),
        );

        final unbookmarkedIcon = tester.widget<Icon>(
          find.byIcon(Icons.bookmark_border),
        );
        final bookmarkedIcon = tester.widget<Icon>(
          find.byIcon(Icons.bookmark),
        );
        expect(unbookmarkedIcon.color, theme.colorScheme.onSurfaceVariant);
        expect(bookmarkedIcon.color, theme.colorScheme.primary);

        final buttons = tester.widgetList<IconButton>(find.byType(IconButton));
        expect(buttons.length, 2);
        for (final button in buttons) {
          expect(button.tooltip, isNotNull);
          expect(button.tooltip!.isNotEmpty, isTrue);
        }
      },
    );
  });

  group('NovelViewerPage MD3 upgrade', () {
    setUp(() async {
      final prefs = await Prefer.getInstance();
      await prefs.setDouble('novel_font_size', 16.0);
      await userSetting.init();
    });

    testWidgets(
      'renders MD3 AppBar, character count in metadata, ActionChip tags without ~, and wide-screen 680px measure',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final theme = ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        );
        final novel = _sampleNovel(isBookmarked: true);
        final webResponse = _sampleWebResponse(
          prevNovel: null,
          nextNovel: PrevNovel(
            id: 4243,
            viewable: true,
            contentOrder: '2',
            title: 'Chapter Two: Dusk',
            coverUrl: 'https://example.com/next.jpg',
          ),
        );
        final generator = NovelSpansGenerator();
        final store = _StubNovelStore(
          id: novel.id,
          novelData: novel,
          webResponse: webResponse,
          initialSpans: generator.buildSpans(webResponse),
          initialPositionBooked: true,
        );

        await tester.pumpWidget(
          _wrapWithApp(
            NovelViewerPage(id: novel.id, novelStore: store),
            theme: theme,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 1. Scaffold does not extend body behind AppBar
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.extendBodyBehindAppBar, isFalse);

        // 2. AppBar displays novel title with ellipsis and scroll-under elevation
        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.backgroundColor, isNot(Colors.transparent));
        expect(appBar.scrolledUnderElevation, greaterThan(0));
        final appBarTitle = appBar.title as Text;
        expect(appBarTitle.data, novel.title);
        expect(appBarTitle.overflow, TextOverflow.ellipsis);
        expect(appBarTitle.maxLines, 1);

        // 3. Tooltips on all top app bar IconButtons & primary color for active saved-position
        final appBarIconButtons = tester.widgetList<IconButton>(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(IconButton),
          ),
        );
        expect(appBarIconButtons.length, 4);
        for (final button in appBarIconButtons) {
          expect(button.tooltip, isNotNull);
          expect(button.tooltip!.isNotEmpty, isTrue);
        }
        final historyButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.history),
            matching: find.byType(IconButton),
          ),
        );
        expect(historyButton.color, theme.colorScheme.primary);

        // 4. Character count moved into metadata row (_buildNumItem)
        expect(find.text('${webResponse.text.length}'), findsOneWidget);

        // 5. Tags render as MD3 ActionChip with secondaryContainer and no '~'
        final chips = tester.widgetList<ActionChip>(find.byType(ActionChip));
        expect(chips.length, 2);
        for (final chip in chips) {
          expect(chip.backgroundColor, theme.colorScheme.secondaryContainer);
        }
        expect(find.textContaining('~'), findsNothing);

        // 6. Body text has 1.65 line height and is constrained to <= 680px centered
        final proseFinder = find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan != null &&
              w.textSpan!.toPlainText().contains('lantern flickered'),
        );
        expect(proseFinder, findsOneWidget);
        final proseWidget = tester.widget<Text>(proseFinder);
        expect(proseWidget.style?.height, 1.65);

        final proseBox = tester.getRect(proseFinder);
        expect(proseBox.width, lessThanOrEqualTo(680.0));
        // Centered on 1000px viewport -> left margin ~160px
        expect(proseBox.left, closeTo(160.0, 2.0));

        // 7. Inline series navigation card appears before comment button
        final listView = find.byType(ListView);
        await tester.drag(listView, const Offset(0, -600));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Chapter Two: Dusk'), findsOneWidget);
        expect(find.text('No more'), findsOneWidget);
        expect(find.text('no more'), findsNothing);
      },
    );

    testWidgets(
      'overflow sheet localizes empty series tile and font slider is bounded 12..32 with 20 divisions and label',
      (tester) async {
        final novel = _sampleNovel();
        final webResponse = _sampleWebResponse(
          prevNovel: null,
          nextNovel: null,
        );
        final store = _StubNovelStore(
          id: novel.id,
          novelData: novel,
          webResponse: webResponse,
          initialSpans: NovelSpansGenerator().buildSpans(webResponse),
        );

        await tester.pumpWidget(
          _wrapWithApp(NovelViewerPage(id: novel.id, novelStore: store)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Open overflow menu
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Hardcoded 'no more' must not appear; localized 'No more' should be disabled
        expect(find.text('no more'), findsNothing);
        expect(find.text('No more'), findsWidgets);

        // Open font settings modal
        await tester.tap(find.byIcon(Icons.settings));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final slider = tester.widget<Slider>(find.byType(Slider));
        expect(slider.min, 12.0);
        expect(slider.max, 32.0);
        expect(slider.divisions, 20);
        expect(slider.label, '16px');
        expect(slider.value, 16.0);
      },
    );

    testWidgets(
      'virtualizes a 50k-character novel and scopes font-size updates without rebuilding AppBar or header',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 600));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final buffer = StringBuffer();
        for (var i = 0; i < 500; i++) {
          if (i == 1) {
            buffer.writeln();
          }
          buffer.writeln(
            'Paragraph ${i.toString().padLeft(3, '0')}: '
            'The lantern glowed steadily over the quiet wooden desk as rain '
            'tapped gently against the tall library windows.',
          );
        }
        buffer.write('FINAL_PARAGRAPH_MARKER: The dawn finally arrived.');
        final longText = buffer.toString();
        expect(longText.length, greaterThan(50000));

        final novel = _sampleNovel();
        final webResponse = _sampleWebResponse(text: longText);
        final spans = NovelSpansGenerator().buildSpans(webResponse);
        expect(spans.length, greaterThan(500));

        final store = _StubNovelStore(
          id: novel.id,
          novelData: novel,
          webResponse: webResponse,
          initialSpans: spans,
        );

        await tester.pumpWidget(
          _wrapWithApp(NovelViewerPage(id: novel.id, novelStore: store)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 1. Virtualization: only visible items are mounted, not all 500+ spans.
        final mountedSelectionAreas = tester
            .widgetList<SelectionArea>(find.byType(SelectionArea))
            .length;
        expect(mountedSelectionAreas, greaterThan(1));
        expect(mountedSelectionAreas, lessThan(40));

        final firstParagraphFinder = find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan != null &&
              w.textSpan!.toPlainText().contains('Paragraph 000:'),
        );
        final lastParagraphFinder = find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan != null &&
              w.textSpan!.toPlainText().contains('FINAL_PARAGRAPH_MARKER'),
        );
        expect(firstParagraphFinder, findsOneWidget);
        expect(lastParagraphFinder, findsNothing);

        // 2. Normal prose chunks have zero extra vertical padding so consecutive
        // lines keep original line spacing.
        final normalPadding = tester.widget<Padding>(
          find
              .ancestor(
                of: firstParagraphFinder,
                matching: find.byType(Padding),
              )
              .first,
        );
        expect(
          normalPadding.padding,
          const EdgeInsets.symmetric(horizontal: 16.0),
        );

        // 3. Scoped font-size rebuilds: updating novelFontsize updates visible
        // prose Text.rich without rebuilding AppBar or header widgets.
        final appBarBefore = tester.widget<AppBar>(find.byType(AppBar));
        final headerTitleBefore = tester.widget<Text>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text(novel.title),
          ),
        );
        expect(tester.widget<Text>(firstParagraphFinder).style?.fontSize, 16.0);

        await userSetting.setNovelFontsizeWithoutSave(24.0);
        await tester.pump();

        expect(tester.widget<Text>(firstParagraphFinder).style?.fontSize, 24.0);
        final appBarAfter = tester.widget<AppBar>(find.byType(AppBar));
        final headerTitleAfter = tester.widget<Text>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text(novel.title),
          ),
        );
        expect(identical(appBarBefore, appBarAfter), isTrue);
        expect(identical(headerTitleBefore, headerTitleAfter), isTrue);

        // 4. Settings sheet slider reads/writes userSetting.novelFontsize
        // directly and persists the updated value on dismiss.
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.byIcon(Icons.settings));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final sliderFinder = find.byType(Slider);
        expect(tester.widget<Slider>(sliderFinder).value, 24.0);
        await tester.drag(sliderFinder, const Offset(-80, 0));
        await tester.pump();
        final updatedFontSize = tester.widget<Slider>(sliderFinder).value;
        expect(updatedFontSize, isNot(24.0));
        expect(userSetting.novelFontsize, updatedFontSize);
        expect(
          tester.widget<Text>(firstParagraphFinder).style?.fontSize,
          updatedFontSize,
        );
        expect(
          identical(appBarBefore, tester.widget<AppBar>(find.byType(AppBar))),
          isTrue,
        );

        // Dismiss bottom sheet and confirm persistence to SharedPreferences.
        Navigator.of(tester.element(sliderFinder)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          userSetting.prefs.getDouble('novel_font_size'),
          updatedFontSize,
        );
      },
    );
  });
}
