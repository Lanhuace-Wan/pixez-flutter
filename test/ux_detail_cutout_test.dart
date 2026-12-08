import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file/file.dart' show File;
import 'package:file/memory.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/detail_jump_button.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show muteStore, userSetting;
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/login/token_page.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/user_setting.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<int> _kTransparent1x1Png = <int>[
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
];

class _OfflineTestCacheManager implements CacheManager {
  _OfflineTestCacheManager() {
    final fs = MemoryFileSystem();
    _pngFile = fs.file('/test_cutout_1x1.png')
      ..writeAsBytesSync(_kTransparent1x1Png);
  }

  late final File _pngFile;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    return Stream<FileResponse>.value(
      FileInfo(
        _pngFile,
        FileSource.Cache,
        DateTime.now().add(const Duration(days: 1)),
        url,
      ),
    );
  }

  @override
  Future<FileInfo?> getFileFromCache(
    String key, {
    bool ignoreMemCache = false,
  }) async {
    return FileInfo(
      _pngFile,
      FileSource.Cache,
      DateTime.now().add(const Duration(days: 1)),
      key,
    );
  }

  @override
  Future<void> removeFile(String key) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OfflineApiAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{'illusts': <Object>[], 'next_url': null}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _OfflineIllustStore extends IllustStore {
  _OfflineIllustStore(super.id, super.illusts);

  @override
  Future<void> fetch() async {}
}

Illusts _makeTestIllust({
  int id = 9501,
  String title = 'Cutout Safe Artwork',
  int width = 800,
  int height = 600,
}) {
  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    caption: 'Sample caption text for cutout safety verification.',
    restrict: 0,
    user: User(
      id: 88,
      name: 'Cutout Artist',
      account: 'cutout_artist',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    tags: <Tags>[Tags(name: 'original', translatedName: 'Original')],
    tools: <String>[],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: width,
    height: height,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/orig.jpg',
    ),
    metaPages: <MetaPages>[],
    totalView: 100,
    totalBookmarks: 50,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

Widget _wrapApp(
  Widget home, {
  Brightness brightness = Brightness.light,
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1.0,
}) {
  final Widget themedChild = Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: padding,
        viewPadding: padding,
        textScaler: TextScaler.linear(textScale),
      ),
      child: home,
    ),
  );

  return MaterialApp(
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
    locale: const Locale('en'),
    home: themedChild,
  );
}

void main() {
  late HttpClientAdapter previousAdapter;
  const EdgeInsets asymmetricPadding = EdgeInsets.fromLTRB(44, 40, 24, 34);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    userSetting.prefs = prefs;
    userSetting.padMode = 0;
    userSetting.dragStartX = 0.0;
    userSetting.pictureQuality = 0;
    userSetting.zoomQuality = 0;
    userSetting.isBangs = true;
    userSetting.useDynamicColor = false;
    userSetting.seedColor = AppThemeBuilder.seedColorPresets.first;
    userSetting.hIsNotAllow = false;
    userSetting.hapticFeedback = false;
    Constants.type = 0;
    Leader.debugOverrideIsFluent = false;
    muteStore.banillusts.clear();
    muteStore.banUserIds.clear();
    muteStore.banTags.clear();
    pixivCacheManager = _OfflineTestCacheManager();
    previousAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _OfflineApiAdapter();
  });

  tearDown(() async {
    apiClient.httpClient.httpClientAdapter = previousAdapter;
    Leader.debugOverrideIsFluent = null;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('UserSetting isBangs default', () {
    test(
      'defaults isBangs to true when IS_BANGS_KEY is absent in SharedPreferences',
      () async {
        final freshSetting = UserSetting();
        expect(freshSetting.isBangs, isTrue);

        final prefs = await Prefer.getInstance();
        await prefs.remove('is_bangs');
        await freshSetting.init();
        expect(freshSetting.isBangs, isTrue);
      },
    );

    test(
      'retains explicit false preference when IS_BANGS_KEY is stored as false',
      () async {
        final prefs = await Prefer.getInstance();
        await prefs.setBool('is_bangs', false);
        final setting = UserSetting();
        await setting.init();
        expect(setting.isBangs, isFalse);
      },
    );
  });

  group('ThemePage touch targets & asymmetric cutout padding', () {
    testWidgets(
      'seed color swatches are >= 48x48dp and respect asymmetric MediaQuery padding in single-pane and two-pane layouts',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Single-pane layout (600x800) with asymmetric cutout & nav padding.
        tester.view.physicalSize = const Size(600, 800);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          _wrapApp(const ThemePage(), padding: asymmetricPadding),
        );
        await tester.pumpAndSettle();

        final ListView singleListView = tester.widget<ListView>(
          find.byType(ListView).first,
        );
        final EdgeInsets resolvedSinglePadding =
            (singleListView.padding! as EdgeInsets);
        expect(resolvedSinglePadding.left, greaterThanOrEqualTo(44.0 + 16.0));
        expect(resolvedSinglePadding.right, greaterThanOrEqualTo(24.0 + 16.0));
        expect(resolvedSinglePadding.bottom, greaterThanOrEqualTo(34.0));

        // Scroll to reveal the seed color swatch card.
        final Finder swatchFinder = find.bySemanticsLabel('#00ACC1');
        await tester.scrollUntilVisible(
          swatchFinder,
          200.0,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        final Rect firstSwatchRect = tester.getRect(swatchFinder);
        expect(firstSwatchRect.width, greaterThanOrEqualTo(48.0));
        expect(firstSwatchRect.height, greaterThanOrEqualTo(48.0));
        expect(firstSwatchRect.left, greaterThanOrEqualTo(44.0));
        expect(firstSwatchRect.right, lessThanOrEqualTo(600.0 - 24.0));

        // Switch to wide two-pane layout (900x700) with asymmetric padding.
        tester.view.physicalSize = const Size(900, 700);
        await tester.pumpWidget(
          _wrapApp(const ThemePage(), padding: asymmetricPadding),
        );
        await tester.pumpAndSettle();

        final List<ListView> paneLists = tester
            .widgetList<ListView>(find.byType(ListView))
            .toList();
        expect(paneLists.length, equals(2));
        final EdgeInsets primaryPad = paneLists[0].padding! as EdgeInsets;
        final EdgeInsets secondaryPad = paneLists[1].padding! as EdgeInsets;
        expect(primaryPad.left, greaterThanOrEqualTo(44.0 + 16.0));
        expect(primaryPad.bottom, greaterThanOrEqualTo(34.0));
        expect(secondaryPad.right, greaterThanOrEqualTo(24.0 + 16.0));
        expect(secondaryPad.bottom, greaterThanOrEqualTo(34.0));

        final Rect twoPaneSwatchRect = tester.getRect(
          find.bySemanticsLabel('#00ACC1'),
        );
        expect(twoPaneSwatchRect.width, greaterThanOrEqualTo(47.99));
        expect(twoPaneSwatchRect.height, greaterThanOrEqualTo(47.99));
        expect(twoPaneSwatchRect.left, greaterThanOrEqualTo(44.0));
        expect(twoPaneSwatchRect.right, lessThanOrEqualTo(900.0 - 24.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('IllustLightingPage cutout, scrim, and post-frame transition invariants', () {
    testWidgets(
      'top overlay scrim provides crisp white foreground and clears asymmetric cutouts in light and dark modes',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        tester.view.physicalSize = const Size(420, 840);
        tester.view.devicePixelRatio = 1.0;

        for (final brightness in const <Brightness>[
          Brightness.light,
          Brightness.dark,
        ]) {
          final illust = _makeTestIllust(id: 9502 + brightness.index);
          final store = _OfflineIllustStore(illust.id, illust);

          await tester.pumpWidget(
            _wrapApp(
              IllustLightingPage(id: illust.id, store: store),
              brightness: brightness,
              padding: asymmetricPadding,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          final Finder scrimFinder = find.byKey(
            const Key('illust_top_appbar_scrim'),
          );
          expect(scrimFinder, findsOneWidget);
          final DecoratedBox scrimBox = tester.widget<DecoratedBox>(
            scrimFinder,
          );
          final BoxDecoration decoration = scrimBox.decoration as BoxDecoration;
          expect(decoration.gradient, isA<LinearGradient>());

          final Finder backFinder = find.byType(CommonBackArea);
          final Finder jumpFinder = find.byType(DetailJumpButton);
          final Finder moreFinder = find.byIcon(Icons.more_vert);

          final Rect backRect = tester.getRect(backFinder);
          final Rect jumpRect = tester.getRect(jumpFinder);
          final Rect moreRect = tester.getRect(moreFinder);

          expect(backRect.top, greaterThanOrEqualTo(40.0));
          expect(backRect.left, greaterThanOrEqualTo(44.0));
          expect(jumpRect.top, greaterThanOrEqualTo(40.0));
          expect(moreRect.right, lessThanOrEqualTo(420.0 - 24.0));

          // Verify IconTheme & IconButtonTheme inside scrim force white foreground.
          final IconTheme iconTheme = tester.widget<IconTheme>(
            find
                .descendant(of: scrimFinder, matching: find.byType(IconTheme))
                .first,
          );
          expect(iconTheme.data.color, equals(Colors.white));

          final IconButtonTheme iconButtonTheme = tester
              .widget<IconButtonTheme>(
                find
                    .descendant(
                      of: scrimFinder,
                      matching: find.byType(IconButtonTheme),
                    )
                    .first,
              );
          expect(
            iconButtonTheme.data.style?.foregroundColor?.resolve(
              const <WidgetState>{},
            ),
            equals(Colors.white),
          );
          expect(
            iconButtonTheme.data.style?.backgroundColor?.resolve(
              const <WidgetState>{},
            ),
            equals(Colors.black.withValues(alpha: 0.38)),
          );

          // Vertical layout with default isBangs == true clears top cutout.
          final Rect imageRect = tester.getRect(find.byType(PixivImage).first);
          expect(imageRect.top, greaterThanOrEqualTo(40.0));
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'side-by-side panes respect top/left/right/bottom cutouts and transition post-frame cleanly',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _makeTestIllust(id: 9510, width: 800, height: 600);
        final store = _OfflineIllustStore(illust.id, illust);

        // Start compact vertical, then unfold live to side-by-side (verifies post-frame animation).
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          _wrapApp(
            IllustLightingPage(id: illust.id, store: store),
            padding: asymmetricPadding,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const Key('illust_vertical_layout')), findsOneWidget);

        tester.view.physicalSize = const Size(900, 700);
        await tester.pumpWidget(
          _wrapApp(
            IllustLightingPage(id: illust.id, store: store),
            padding: asymmetricPadding,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byKey(const Key('illust_side_artwork_pane')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('illust_side_detail_pane')), findsOneWidget);

        final Rect artworkRect = tester.getRect(
          find
              .descendant(
                of: find.byKey(const Key('illust_side_artwork_pane')),
                matching: find.byType(PixivImage),
              )
              .first,
        );
        expect(artworkRect.left, greaterThanOrEqualTo(44.0));
        expect(artworkRect.top, greaterThanOrEqualTo(40.0));
        expect(artworkRect.bottom, lessThanOrEqualTo(700.0 - 34.0));

        final Rect detailRect = tester.getRect(
          find.byType(IllustDetailContent),
        );
        expect(detailRect.top, greaterThanOrEqualTo(40.0));
        expect(detailRect.right, lessThanOrEqualTo(900.0 - 24.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Scrollable AlertDialog forms under tight IME + 1.4x font scale', () {
    testWidgets('TokenPage dialog does not overflow under 360x280 and 1.4x text scale', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      tester.view.physicalSize = const Size(360, 280);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        _wrapApp(Scaffold(body: TokenPage()), textScale: 1.4),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
