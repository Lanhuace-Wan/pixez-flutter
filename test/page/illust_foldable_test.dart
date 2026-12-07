import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:dio/dio.dart';
import 'package:file/file.dart' show File;
import 'package:file/memory.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show muteStore, userSetting;
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_row_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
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
    _pngFile = fs.file('/test_1x1.png')..writeAsBytesSync(_kTransparent1x1Png);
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

class _TrackingIllustStore extends IllustStore {
  _TrackingIllustStore(super.id, super.illusts);

  int disposeCalls = 0;

  @override
  Future<void> fetch() async {}

  @override
  void dispose() {
    disposeCalls++;
    super.dispose();
  }
}

Illusts _makeTestIllust({
  int id = 9001,
  String title = 'Foldable Test Artwork',
  int pageCount = 1,
  int width = 800,
  int height = 1000,
}) {
  final List<MetaPages> metaPages = pageCount > 1
      ? List<MetaPages>.generate(
          pageCount,
          (int i) => MetaPages(
            imageUrls: MetaPagesImageUrls(
              squareMedium: 'https://example.com/sq_$i.jpg',
              medium: 'https://example.com/m_$i.jpg',
              large: 'https://example.com/l_$i.jpg',
              original: 'https://example.com/o_$i.jpg',
            ),
          ),
        )
      : <MetaPages>[];

  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    caption: 'Sample caption text for foldable layout test.',
    restrict: 0,
    user: User(
      id: 77,
      name: 'Foldable Artist',
      account: 'foldable_artist',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    tags: <Tags>[
      Tags(name: 'original', translatedName: 'Original'),
      Tags(name: 'landscape'),
    ],
    tools: <String>[],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: pageCount,
    width: width,
    height: height,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: pageCount == 1
        ? MetaSinglePage(originalImageUrl: 'https://example.com/orig.jpg')
        : null,
    metaPages: metaPages,
    totalView: 1234,
    totalBookmarks: 567,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 4,
  );
}

Widget _wrapApp(Widget home, {bool disableAnimations = false}) {
  final Widget app = MaterialApp(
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
    home: home,
  );

  if (!disableAnimations) {
    return app;
  }
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: app,
    ),
  );
}

void _configureViewport(
  WidgetTester tester,
  Size size, {
  List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.view.displayFeatures = displayFeatures;
}

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  late HttpClientAdapter previousAdapter;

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
    userSetting.isBangs = false;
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

  group('computeClampedArtworkPaneWidth', () {
    test('never returns negative or overflowing widths even on narrow screens', () {
      expect(
        computeClampedArtworkPaneWidth(totalWidth: 0, dragOffset: 0),
        equals(0.0),
      );
      final double narrow = computeClampedArtworkPaneWidth(
        totalWidth: 280,
        dragOffset: -500,
      );
      expect(narrow, greaterThan(0.0));
      expect(narrow, lessThan(280.0));

      final double clampedHigh = computeClampedArtworkPaneWidth(
        totalWidth: 900,
        dragOffset: 1000,
      );
      expect(clampedHigh, closeTo(619.0, 0.5));

      final double ratioScaled = computeClampedArtworkPaneWidth(
        totalWidth: 1001,
        dragOffset: -0.12,
        dividerWidth: 1.0,
      );
      expect(ratioScaled, closeTo(500.0, 0.5));
    });
  });

  group('IllustLightingPage foldable postures & live transitions', () {
    testWidgets(
      'preserves external IllustStore without disposing on live 400x800 -> 900x700 -> 400x800 fold/unfold and unmount',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        final illust = _makeTestIllust();
        final store = _TrackingIllustStore(illust.id, illust);

        // 1. Compact portrait (400x800)
        _configureViewport(tester, const Size(400, 800));
        await tester.pumpWidget(
          _wrapApp(
            IllustLightingPage(
              id: illust.id,
              store: store,
              heroString: 'hero_live_fold',
            ),
          ),
        );
        await _pumpFrames(tester);

        expect(find.byKey(const Key('illust_vertical_layout')), findsOneWidget);
        expect(find.byKey(const Key('illust_side_artwork_pane')), findsNothing);
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);

        // 2. Unfold live to Expanded wide (900x700)
        _configureViewport(tester, const Size(900, 700));
        await _pumpFrames(tester);

        expect(
          find.byKey(const Key('illust_side_artwork_pane')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('illust_side_detail_pane')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('illust_split_drag_handle')),
          findsOneWidget,
        );
        expect(find.text('Foldable Test Artwork'), findsOneWidget);
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);

        // Verify PixivImage receives pane-accurate width (strictly < 900)
        final pixivImages = tester
            .widgetList<PixivImage>(find.byType(PixivImage))
            .where((img) => img.width != null)
            .toList();
        expect(pixivImages, isNotEmpty);
        for (final img in pixivImages) {
          expect(img.width!, lessThan(900.0));
          expect(img.width!, greaterThan(200.0));
        }

        // 3. Fold back live to Compact portrait (400x800)
        _configureViewport(tester, const Size(400, 800));
        await _pumpFrames(tester);

        expect(find.byKey(const Key('illust_vertical_layout')), findsOneWidget);
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);

        // 4. Unmount route: externally supplied store MUST STILL NOT be disposed
        await tester.pumpWidget(_wrapApp(const Scaffold()));
        await _pumpFrames(tester);

        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'snaps cleanly around vertical hinge in Book mode (884x768 w=20 hinge and Z Fold 674x841 w=0 fold)',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        const hinge = DisplayFeature(
          bounds: Rect.fromLTWH(432, 0, 20, 768),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );
        _configureViewport(
          tester,
          const Size(884, 768),
          displayFeatures: const <DisplayFeature>[hinge],
        );

        final illust = _makeTestIllust();
        final store = _TrackingIllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(IllustLightingPage(id: illust.id, store: store)),
        );
        await _pumpFrames(tester);

        final Rect artworkRect = tester.getRect(
          find.byKey(const Key('illust_side_artwork_pane')),
        );
        final Rect gutterRect = tester.getRect(
          find.byKey(const Key('illust_side_hinge_gutter')),
        );
        final Rect detailRect = tester.getRect(
          find.byKey(const Key('illust_side_detail_pane')),
        );

        expect(artworkRect.right, lessThanOrEqualTo(hinge.bounds.left));
        expect(gutterRect.left, equals(432.0));
        expect(gutterRect.width, equals(20.0));
        expect(detailRect.left, greaterThanOrEqualTo(hinge.bounds.right));
        expect(find.byKey(const Key('illust_split_drag_handle')), findsNothing);
        expect(find.text('Foldable Test Artwork'), findsOneWidget);
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);

        // Transition live to zero-width OLED vertical fold (674x841, crease at x=337)
        const oledFold = DisplayFeature(
          bounds: Rect.fromLTWH(337, 0, 0, 841),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );
        _configureViewport(
          tester,
          const Size(674, 841),
          displayFeatures: const <DisplayFeature>[oledFold],
        );
        await _pumpFrames(tester);

        final Rect oledArtRect = tester.getRect(
          find.byKey(const Key('illust_side_artwork_pane')),
        );
        final Rect oledDetailRect = tester.getRect(
          find.byKey(const Key('illust_side_detail_pane')),
        );
        expect(oledArtRect.right, lessThan(337.0));
        expect(oledDetailRect.left, greaterThan(337.0));
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'separates artwork above and metadata below horizontal crease in Tabletop mode (674x840)',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        const horizontalFold = DisplayFeature(
          bounds: Rect.fromLTWH(0, 420, 674, 0),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );
        _configureViewport(
          tester,
          const Size(674, 840),
          displayFeatures: const <DisplayFeature>[horizontalFold],
        );

        final illust = _makeTestIllust();
        final store = _TrackingIllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(IllustLightingPage(id: illust.id, store: store)),
        );
        await _pumpFrames(tester);

        final Rect topRect = tester.getRect(
          find.byKey(const Key('illust_tabletop_top_pane')),
        );
        final Rect gutterRect = tester.getRect(
          find.byKey(const Key('illust_tabletop_hinge_gutter')),
        );
        final Rect bottomRect = tester.getRect(
          find.byKey(const Key('illust_tabletop_bottom_pane')),
        );
        final Rect titleRect = tester.getRect(
          find.text('Foldable Test Artwork'),
        );

        expect(topRect.bottom, lessThan(420.0));
        expect(gutterRect.top, lessThan(420.0));
        expect(gutterRect.bottom, greaterThan(420.0));
        expect(bottomRect.top, greaterThan(420.0));
        expect(titleRect.top, greaterThanOrEqualTo(bottomRect.top));
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IllustRowPage wrapper renders side-by-side cleanly without disposing external store',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        _configureViewport(tester, const Size(840, 640));
        final illust = _makeTestIllust(id: 9002, title: 'Row Compat Artwork');
        final store = _TrackingIllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(IllustRowPage(id: illust.id, store: store)),
        );
        await _pumpFrames(tester);

        expect(
          find.byKey(const Key('illust_side_artwork_pane')),
          findsOneWidget,
        );
        expect(find.text('Row Compat Artwork'), findsOneWidget);
        expect(store.disposeCalls, equals(0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PhotoZoomPage foldable & motion behavior', () {
    testWidgets(
      'renders tabletop split with image in upper half and docked controls in lower half',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        const horizontalFold = DisplayFeature(
          bounds: Rect.fromLTWH(0, 420, 674, 0),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );
        _configureViewport(
          tester,
          const Size(674, 840),
          displayFeatures: const <DisplayFeature>[horizontalFold],
        );

        final illust = _makeTestIllust(
          id: 9010,
          title: 'Tabletop Zoom Art',
          pageCount: 3,
        );
        final store = _TrackingIllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(
            PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
              heroTag: 'zoom_tabletop_hero',
            ),
            disableAnimations: true,
          ),
        );
        await _pumpFrames(tester);

        final Rect topRect = tester.getRect(
          find.byKey(const Key('photo_zoom_tabletop_top_pane')),
        );
        final Rect bottomRect = tester.getRect(
          find.byKey(const Key('photo_zoom_tabletop_bottom_pane')),
        );
        final Rect saveRect = tester.getRect(find.byIcon(Icons.save_alt));

        expect(topRect.bottom, lessThan(420.0));
        expect(bottomRect.top, greaterThan(420.0));
        expect(saveRect.top, greaterThanOrEqualTo(bottomRect.top));
        expect(find.text('1/3'), findsOneWidget);

        // Verify tabletop page navigation works cleanly under reduced motion
        // (uses jumpToPage instead of DrivenScrollActivity(Duration.zero)).
        await tester.tap(find.byIcon(Icons.chevron_right));
        await _pumpFrames(tester);
        expect(find.text('2/3'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.chevron_left));
        await _pumpFrames(tester);
        expect(find.text('1/3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'animates fullscreen chrome overlay cleanly on compact viewport and respects reduced motion',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        _configureViewport(tester, const Size(400, 800));
        final illust = _makeTestIllust(id: 9011, title: 'Compact Zoom Art');
        final store = _TrackingIllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(
            PhotoZoomPage(index: 0, illusts: illust, illustStore: store),
            disableAnimations: true,
          ),
        );
        await _pumpFrames(tester);

        expect(find.byIcon(Icons.fullscreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.fullscreen));
        await _pumpFrames(tester);

        expect(find.byIcon(Icons.fullscreen_exit), findsOneWidget);
        await tester.tap(find.byIcon(Icons.fullscreen_exit));
        await _pumpFrames(tester);

        expect(find.byIcon(Icons.fullscreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
