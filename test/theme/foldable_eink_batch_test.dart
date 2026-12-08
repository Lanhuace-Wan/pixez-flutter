import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:dio/dio.dart';
import 'package:file/file.dart' show File;
import 'package:file/memory.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/main.dart'
    show accountStore, fullScreenStore, muteStore, userSetting;
import 'package:pixez/models/account.dart' show AccountPersist;
import 'package:pixez/models/board_info.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<int> _kTransparent1x1Png = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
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

class _StubIllustStore extends IllustStore {
  _StubIllustStore(super.id, super.illusts);

  @override
  Future<void> fetch() async {}
}

Illusts _makeTestIllust({
  int id = 9100,
  String title = 'E-Ink Batch Test Artwork',
  int pageCount = 1,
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
    caption: 'Batch test caption.',
    restrict: 0,
    user: User(
      id: 88,
      name: 'Test Artist',
      account: 'test_artist',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    tags: <Tags>[Tags(name: 'original', translatedName: 'Original')],
    tools: <String>[],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: pageCount,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: pageCount == 1
        ? MetaSinglePage(originalImageUrl: 'https://example.com/orig.jpg')
        : null,
    metaPages: metaPages,
    totalView: 100,
    totalBookmarks: 50,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

void main() {
  const Color testSeed = Color(0xFF42A5F5);
  late HttpClientAdapter previousAdapter;

  Widget wrapMaterial(
    Widget child, {
    Brightness brightness = Brightness.light,
    bool isEInk = false,
    bool disableAnimations = false,
    List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
    Size? mediaSize,
  }) {
    return MaterialApp(
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: AppThemeBuilder.build(
        brightness: brightness,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: false,
        isEInk: isEInk,
        disableAnimations: disableAnimations,
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      builder: (context, appChild) {
        final MediaQueryData base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            size: mediaSize ?? base.size,
            displayFeatures: displayFeatures,
            disableAnimations: disableAnimations,
          ),
          child: appChild!,
        );
      },
      home: child,
    );
  }

  Widget buildMainShellWithSettings() {
    return MainShell(
      initialIndex: 4,
      platformDelegate: const PlatformShellDelegate.test(),
      illustTabBuilders: List<WidgetBuilder>.generate(
        4,
        (int i) => (_) => Center(child: Text('tab-$i')),
      ),
      novelTabBuilders: List<WidgetBuilder>.generate(
        4,
        (int i) => (_) => Center(child: Text('novel-$i')),
      ),
      settingsTabBuilder: (_) => const SettingPage(),
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mode_list': <String>['day'],
    });
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    await Prefer.setStringList('mode_list', <String>['day']);
    userSetting.prefs = prefs;
    userSetting.contentMode = 0;
    userSetting.isReturnAgainToExit = false;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.zoomQuality = 0;
    userSetting.hapticFeedback = false;
    Constants.type = 0;
    fullScreenStore.fullscreen = false;
    accountStore.now = null;
    accountStore.feching = false;
    Updater.result = Result.no;
    Updater.latestVersion = null;
    BoardInfo.boardDataLoaded = true;
    BoardInfo.boardList = [];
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
    fullScreenStore.fullscreen = false;
    Constants.type = 0;
    userSetting.contentMode = 0;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  Future<void> pumpUntilPhotoViewDecoded(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byType(Image).evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pump();
  }

  group('F2 — SettingPage unfolded Z Fold two-pane & E-Ink card border', () {
    testWidgets(
      'SettingPage inside 800x840 MainShell with 81dp rail (flat, 719dp content) renders AppAdaptiveTwoPane with both panes visible',
      (tester) async {
        tester.view.physicalSize = const Size(800, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapMaterial(
            buildMainShellWithSettings(),
            mediaSize: const Size(800, 840),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(AppAdaptiveTwoPane), findsOneWidget);
        expect(find.byType(AppReadableContainer), findsNothing);

        final Rect twoPaneRect = tester.getRect(find.byType(AppAdaptiveTwoPane));
        expect(twoPaneRect.width, lessThan(760.0));
        expect(twoPaneRect.width, greaterThanOrEqualTo(660.0));

        // Verify both primary and secondary panes are mounted side-by-side.
        final List<ListView> listViews = tester
            .widgetList<ListView>(find.byType(ListView))
            .toList();
        expect(listViews.length, equals(2));
        expect(find.text('Browsing history'), findsOneWidget);
        expect(find.text('Theme'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingPage inside 800x840 MainShell with 81dp rail and vertical hinge aligns two-pane split to physical crease',
      (tester) async {
        tester.view.physicalSize = const Size(800, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const DisplayFeature verticalHinge = DisplayFeature(
          bounds: Rect.fromLTWH(390, 0, 20, 840),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );

        await tester.pumpWidget(
          wrapMaterial(
            buildMainShellWithSettings(),
            displayFeatures: const <DisplayFeature>[verticalHinge],
            mediaSize: const Size(800, 840),
          ),
        );
        await tester.pumpAndSettle();

        final AppAdaptiveTwoPane twoPane = tester.widget<AppAdaptiveTwoPane>(
          find.byType(AppAdaptiveTwoPane),
        );
        expect(twoPane.spec, isNotNull);
        expect(twoPane.spec!.hasVerticalHinge, isTrue);

        final Rect twoPaneRect = tester.getRect(find.byType(AppAdaptiveTwoPane));
        expect(
          twoPaneRect.left + twoPane.spec!.leftPaneWidth,
          closeTo(verticalHinge.bounds.left, 0.01),
        );
        expect(
          twoPane.spec!.rightPaneWidth,
          closeTo(800.0 - verticalHinge.bounds.right, 0.01),
        );

        final List<ListView> listViews = tester
            .widgetList<ListView>(find.byType(ListView))
            .toList();
        expect(listViews.length, equals(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingPage stays single-pane when content width is below 660dp (700x800 with rail)',
      (tester) async {
        tester.view.physicalSize = const Size(700, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapMaterial(
            buildMainShellWithSettings(),
            mediaSize: const Size(700, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppAdaptiveTwoPane), findsNothing);
        expect(find.byType(AppReadableContainer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingPage stays single-pane on 800x840 horizontal-fold tabletop posture',
      (tester) async {
        tester.view.physicalSize = const Size(800, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const DisplayFeature horizontalFold = DisplayFeature(
          bounds: Rect.fromLTWH(0, 420, 800, 0),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );

        await tester.pumpWidget(
          wrapMaterial(
            buildMainShellWithSettings(),
            displayFeatures: const <DisplayFeature>[horizontalFold],
            mediaSize: const Size(800, 840),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppAdaptiveTwoPane), findsNothing);
        expect(find.byType(AppReadableContainer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingPage with authenticated account renders cleanly in two-pane 800x840 MainShell without overflow',
      (tester) async {
        accountStore.now = AccountPersist(
          userId: '10001',
          userImage: 'https://example.com/avatar.jpg',
          accessToken: 'tok',
          refreshToken: 'ref',
          deviceToken: '',
          passWord: '',
          name: 'Foldable Long Display Name User',
          account: 'foldable_user',
          mailAddress: 'foldable.long.email@example.com',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );
        addTearDown(() => accountStore.now = null);

        tester.view.physicalSize = const Size(800, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapMaterial(
            buildMainShellWithSettings(),
            mediaSize: const Size(800, 840),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppAdaptiveTwoPane), findsOneWidget);
        expect(find.text('Foldable Long Display Name User'), findsOneWidget);
        expect(find.text('Theme'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingPage cards preserve E-Ink 1dp outlineVariant border without overriding cardTheme shape',
      (tester) async {
        userSetting.isEInkMode = true;
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapMaterial(const SettingPage(), isEInk: true),
        );
        await tester.pumpAndSettle();

        final BuildContext ctx = tester.element(find.byType(SettingPage));
        final ThemeData theme = Theme.of(ctx);
        final RoundedRectangleBorder themeShape =
            theme.cardTheme.shape! as RoundedRectangleBorder;
        expect(themeShape.side.width, equals(1.0));
        expect(themeShape.side.color, equals(theme.colorScheme.outlineVariant));

        final Iterable<Card> cards = tester.widgetList<Card>(find.byType(Card));
        expect(cards, isNotEmpty);
        for (final Card card in cards) {
          expect(card.shape, isNull);
        }
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('F6 — Dialog anchorPoint on hinged Book viewport', () {
    testWidgets(
      'NetworkPage proxy showDialog anchors cleanly onto right sub-screen without spanning vertical hinge',
      (tester) async {
        tester.view.physicalSize = const Size(884, 768);
        tester.view.devicePixelRatio = 1.0;
        tester.view.displayFeatures = const <DisplayFeature>[
          DisplayFeature(
            bounds: Rect.fromLTWH(432, 0, 20, 768),
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.postureFlat,
          ),
        ];
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        await tester.pumpWidget(
          wrapMaterial(
            const NetworkPage(automaticallyImplyLeading: true),
            displayFeatures: tester.view.displayFeatures,
            mediaSize: const Size(884, 768),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.edit_outlined).first);
        await tester.pumpAndSettle();

        final Finder dialogFinder = find.byType(AlertDialog);
        expect(dialogFinder, findsOneWidget);
        final Rect dialogRect = tester.getRect(dialogFinder);
        expect(dialogRect.left, greaterThanOrEqualTo(452.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('E6 — PhotoZoomPage E-Ink surface, tap-zone paging & Hero omission', () {
    testWidgets(
      'PhotoZoomPage renders pure white surface background & black controls in Light E-Ink mode and omits Hero when disableAnimations is true',
      (tester) async {
        userSetting.isEInkMode = true;
        userSetting.disableAnimations = true;

        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _makeTestIllust(id: 9201, pageCount: 1);
        final store = _StubIllustStore(illust.id, illust);

        await tester.pumpWidget(
          wrapMaterial(
            PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
              heroTag: 'eink_single_hero',
            ),
            brightness: Brightness.light,
            isEInk: true,
            disableAnimations: true,
          ),
        );
        await pumpUntilPhotoViewDecoded(tester);

        final Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, equals(const Color(0xFFFFFFFF)));

        final PhotoView photoView = tester.widget<PhotoView>(
          find.byType(PhotoView),
        );
        expect(
          photoView.backgroundDecoration?.color,
          equals(const Color(0xFFFFFFFF)),
        );
        expect(photoView.heroAttributes, isNull);
        expect(find.byType(Image), findsAtLeastNWidgets(1));
        expect(find.byType(Hero), findsNothing);

        final Icon backIcon = tester.widget<Icon>(find.byIcon(Icons.arrow_back));
        expect(backIcon.color, equals(const Color(0xFF000000)));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PhotoZoomPage renders pure black surface background & pure white controls in Dark E-Ink mode',
      (tester) async {
        userSetting.isEInkMode = true;
        userSetting.disableAnimations = true;

        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _makeTestIllust(id: 9204, pageCount: 1);
        final store = _StubIllustStore(illust.id, illust);

        await tester.pumpWidget(
          wrapMaterial(
            PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
              heroTag: 'eink_dark_hero',
            ),
            brightness: Brightness.dark,
            isEInk: true,
            disableAnimations: true,
          ),
        );
        await pumpUntilPhotoViewDecoded(tester);

        final Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, equals(const Color(0xFF000000)));

        final PhotoView photoView = tester.widget<PhotoView>(
          find.byType(PhotoView),
        );
        expect(
          photoView.backgroundDecoration?.color,
          equals(const Color(0xFF000000)),
        );
        final Icon backIcon = tester.widget<Icon>(find.byIcon(Icons.arrow_back));
        expect(backIcon.color, equals(const Color(0xFFFFFFFF)));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PhotoZoomPage multi-page gallery in Light E-Ink mode supports instant left/right edge tap-zone paging, fullscreen tap paging, zoom bypass, and omits Hero when disableAnimations is true',
      (tester) async {
        userSetting.isEInkMode = true;
        userSetting.disableAnimations = true;

        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _makeTestIllust(id: 9202, pageCount: 3);
        final store = _StubIllustStore(illust.id, illust);

        await tester.pumpWidget(
          wrapMaterial(
            PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
              heroTag: 'eink_multi_hero',
            ),
            brightness: Brightness.light,
            isEInk: true,
            disableAnimations: true,
          ),
        );
        await pumpUntilPhotoViewDecoded(tester);

        final PhotoViewGallery gallery = tester.widget<PhotoViewGallery>(
          find.byType(PhotoViewGallery),
        );
        expect(
          gallery.backgroundDecoration?.color,
          equals(const Color(0xFFFFFFFF)),
        );
        expect(find.byType(Image), findsAtLeastNWidgets(1));
        expect(find.byType(Hero), findsNothing);
        expect(find.text('1/3'), findsOneWidget);

        // Tap right edge tap-zone -> instant jumpToPage to page 2.
        await tester.tap(find.byKey(const Key('photo_zoom_eink_next_zone')));
        await tester.pump();
        expect(find.text('2/3'), findsOneWidget);

        // Enter fullscreen -> chevron badges hide, but edge tap zones still page.
        await tester.tap(find.byIcon(Icons.fullscreen));
        await tester.pump();
        expect(find.byIcon(Icons.chevron_right), findsNothing);
        await tester.tap(find.byKey(const Key('photo_zoom_eink_next_zone')));
        await tester.pump();
        expect(find.text('3/3'), findsOneWidget);

        // Exit fullscreen and tap left edge -> back to page 2.
        await tester.tap(find.byIcon(Icons.fullscreen_exit));
        await tester.pump();
        await tester.tap(find.byKey(const Key('photo_zoom_eink_prev_zone')));
        await tester.pump();
        expect(find.text('2/3'), findsOneWidget);

        // Invoke scaleStateChangedCallback(zoomedIn) -> edge tap zones yield pointer events.
        gallery.scaleStateChangedCallback!(PhotoViewScaleState.zoomedIn);
        await tester.pump();
        final IgnorePointer nextIgnore = tester.widget<IgnorePointer>(
          find
              .ancestor(
                of: find.byKey(const Key('photo_zoom_eink_next_zone')),
                matching: find.byType(IgnorePointer),
              )
              .first,
        );
        expect(nextIgnore.ignoring, isTrue);

        // Restore initial scale -> edge tap zones re-enable and turn to page 1.
        gallery.scaleStateChangedCallback!(PhotoViewScaleState.initial);
        await tester.pump();
        await tester.tap(find.byKey(const Key('photo_zoom_eink_prev_zone')));
        await tester.pump();
        expect(find.text('1/3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'PhotoZoomPage preserves Hero and dark canvas when E-Ink and disableAnimations are both false',
      (tester) async {
        userSetting.isEInkMode = false;
        userSetting.disableAnimations = false;

        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _makeTestIllust(id: 9203, pageCount: 1);
        final store = _StubIllustStore(illust.id, illust);

        await tester.pumpWidget(
          wrapMaterial(
            PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
              heroTag: 'normal_single_hero',
            ),
            brightness: Brightness.light,
            isEInk: false,
            disableAnimations: false,
          ),
        );
        await pumpUntilPhotoViewDecoded(tester);

        final Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, equals(Colors.black));

        final PhotoView photoView = tester.widget<PhotoView>(
          find.byType(PhotoView),
        );
        expect(photoView.backgroundDecoration?.color, equals(Colors.black));
        expect(photoView.heroAttributes, isNotNull);
        expect(photoView.heroAttributes!.tag, equals('normal_single_hero'));
        expect(find.byType(Image), findsAtLeastNWidgets(1));
        final Hero hero = tester.widget<Hero>(find.byType(Hero));
        expect(hero.tag, equals('normal_single_hero'));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
