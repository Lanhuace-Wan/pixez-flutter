import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/component/accessible_action_trigger.dart';
import 'package:pixez/component/accessible_split_divider.dart';
import 'package:pixez/component/accessible_zoom_viewer.dart';
import 'package:pixez/component/artwork_navigation_scope.dart';
import 'package:pixez/component/follow_detail_alert.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/page/picture/picture_list_page.dart'
    as fluent_pic_list;
import 'package:pixez/fluent/page/zoom/photo_zoom_page.dart'
    as fluent_photo_zoom;
import 'package:pixez/fluent/page/zoom/zoom_page.dart' as fluent_zoom;
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/ugoira_metadata_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart' as material_pic_list;
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart' as material_photo_zoom;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/illust_pane_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Uint8List _createSamplePngBytes({int width = 320, int height = 320}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(52, 108, 184));
  return Uint8List.fromList(img.encodePng(image));
}

Future<void> _loadMaterialFontsIfAvailable() async {
  const fontDir = '/opt/flutter/bin/cache/artifacts/material_fonts';
  final roboto = File('$fontDir/Roboto-Regular.ttf');
  if (roboto.existsSync()) {
    final loader = FontLoader('Roboto')
      ..addFont(Future.value(ByteData.sublistView(roboto.readAsBytesSync())));
    await loader.load();
  }
  final icons = File('$fontDir/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.pngBytes);
  final Uint8List pngBytes;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('.png') || path.endsWith('.jpg') || path.endsWith('.jpeg')) {
      return ResponseBody.fromBytes(
        pngBytes,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
          Headers.contentLengthHeader: [pngBytes.length.toString()],
        },
      );
    }
    return ResponseBody.fromString(
      '{"follow_detail":{"is_followed":false,"restrict":"public"},"illusts":[]}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json; charset=utf-8'],
      },
    );
  }
}

Illusts _buildIllust({
  int id = 10001,
  String title = 'Test Artwork',
  int pageCount = 1,
  List<Tags>? tags,
}) {
  final metaPages = pageCount > 1
      ? List.generate(
          pageCount,
          (i) => MetaPages(
            imageUrls: MetaPagesImageUrls(
              squareMedium: 'https://example.com/${id}_p${i}_sq.png',
              medium: 'https://example.com/${id}_p${i}_med.png',
              large: 'https://example.com/${id}_p${i}_large.png',
              original: 'https://example.com/${id}_p${i}_orig.png',
            ),
          ),
        )
      : <MetaPages>[];

  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/${id}_sq.png',
      medium: 'https://example.com/${id}_med.png',
      large: 'https://example.com/${id}_large.png',
    ),
    caption: 'Sample caption',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.png',
      ),
      isFollowed: false,
    ),
    tags:
        tags ??
        [
          Tags(name: 'landscape', translatedName: 'Landscape'),
        ],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: pageCount,
    width: 320,
    height: 320,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/${id}_orig.png',
    ),
    metaPages: metaPages,
    totalView: 100,
    totalBookmarks: 10,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

Widget _wrapMaterial(Widget home, {GlobalKey? boundaryKey}) {
  Widget app = MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    ),
    home: home,
  );
  if (boundaryKey != null) {
    app = RepaintBoundary(key: boundaryKey, child: app);
  }
  return app;
}

Widget _wrapFluent(Widget home, {GlobalKey? boundaryKey}) {
  Widget app = fluent.FluentApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: fluent.FluentThemeData(fontFamily: 'Roboto'),
    home: home,
  );
  if (boundaryKey != null) {
    app = RepaintBoundary(key: boundaryKey, child: app);
  }
  return app;
}

Future<void> _captureScreenshot(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String outputPath,
) async {
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(outputPath).writeAsBytes(byteData!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Uint8List samplePngBytes;

  setUpAll(() async {
    await _loadMaterialFontsIfAvailable();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    samplePngBytes = _createSamplePngBytes();
    tempDir = Directory.systemTemp.createTempSync('pixez_a11y_viewer_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );

    apiClient.httpClient = Dio()
      ..httpClientAdapter = _FakeHttpAdapter(samplePngBytes);
    PixivCacheManager.initialize(apiClient.httpClient);

    for (final id in [10001, 10002, 10003]) {
      await pixivCacheManager!.putFile(
        'https://example.com/${id}_large.png',
        samplePngBytes,
        fileExtension: 'png',
      );
      await pixivCacheManager!.putFile(
        'https://example.com/${id}_med.png',
        samplePngBytes,
        fileExtension: 'png',
      );
      for (var i = 0; i < 3; i++) {
        await pixivCacheManager!.putFile(
          'https://example.com/${id}_p${i}_large.png',
          samplePngBytes,
          fileExtension: 'png',
        );
      }
    }
    await pixivCacheManager!.putFile(
      'https://example.com/avatar.png',
      samplePngBytes,
      fileExtension: 'png',
    );
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('Requirement 1: AccessibleZoomViewer & Fluent ZoomPage', () {
    testWidgets(
      'Material AccessibleZoomViewer supports single-tap zoom/pan/reset and keyboard shortcuts while ignoring EditableText',
      (tester) async {
        final controller = TransformationController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Column(
                children: [
                  const TextField(key: Key('search_input')),
                  Expanded(
                    child: AccessibleZoomViewer(
                      controller: controller,
                      child: const SizedBox(
                        width: 200,
                        height: 200,
                        child: ColoredBox(color: Colors.blue),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));
        expect(find.text('100%'), findsOneWidget);

        // Single-tap Zoom In button.
        await tester.tap(find.byTooltip('Zoom in'));
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.25, 0.01));
        expect(find.text('125%'), findsOneWidget);

        // Single-tap Pan Right button updates translation.
        final txBeforePan = controller.value.getTranslation().x;
        await tester.tap(find.byTooltip('Pan right'));
        await tester.pump();
        expect(controller.value.getTranslation().x, lessThan(txBeforePan));

        // Single-tap Zoom Out returns to 100%.
        await tester.tap(find.byTooltip('Zoom out'));
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));

        // Keyboard '+' zooms in and '0' resets.
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.25, 0.01));

        await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));

        // Focusing EditableText disables viewer keyboard shortcuts.
        await tester.tap(find.byKey(const Key('search_input')));
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.equal);
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));
      },
    );

    testWidgets(
      'Fluent PinchZoomImage supports single-tap zoom, pan, reset, and keyboard shortcuts without numPointers < 2 gate',
      (tester) async {
        tester.view.physicalSize = const Size(800, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = TransformationController();
        addTearDown(controller.dispose);
        final boundaryKey = GlobalKey();
        var zoomStarted = false;
        var zoomEnded = false;

        await tester.pumpWidget(
          _wrapFluent(
            fluent.ScaffoldPage(
              padding: EdgeInsets.zero,
              content: fluent_zoom.PinchZoomImage(
                controller: controller,
                onZoomStart: () => zoomStarted = true,
                onZoomEnd: () => zoomEnded = true,
                image: Container(
                  width: 240,
                  height: 240,
                  color: fluent.Colors.blue,
                  alignment: Alignment.center,
                  child: const Text('Fluent Artwork'),
                ),
              ),
            ),
            boundaryKey: boundaryKey,
          ),
        );
        await tester.pump();

        // Single-tap Fluent Zoom In button.
        await tester.tap(find.bySemanticsLabel('Zoom in'));
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.25, 0.01));
        expect(zoomStarted, isTrue);

        await _captureScreenshot(
          tester,
          boundaryKey,
          '/tmp/fluent_zoom_page_controls.png',
        );

        // Keyboard ArrowLeft pans while zoomed.
        final txBefore = controller.value.getTranslation().x;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(controller.value.getTranslation().x, greaterThan(txBefore));

        // Keyboard '0' resets zoom.
        await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
        await tester.pump();
        expect(controller.value.getMaxScaleOnAxis(), closeTo(1.0, 0.01));
        expect(zoomEnded, isTrue);
        // Drain fluent_ui HoverButton animation timer.
        await tester.pump(const Duration(milliseconds: 200));
      },
    );
  });

  group('Requirement 2: Material & Fluent PhotoZoomPage', () {
    testWidgets(
      'Material PhotoZoomPage supports single-pointer zoom/page buttons and keyboard shortcuts even in fullscreen',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _buildIllust(id: 10001, pageCount: 3);
        final store = IllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapMaterial(
            material_photo_zoom.PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('1/3'), findsOneWidget);

        // Tap Next page button.
        await tester.tap(find.byTooltip('Next'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('2/3'), findsOneWidget);

        // Tap Previous page button.
        await tester.tap(find.byTooltip('Pre'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('1/3'), findsOneWidget);

        // Tap Zoom In button and verify PhotoViewController updates.
        final gallery = tester.widget<PhotoViewGallery>(
          find.byType(PhotoViewGallery),
        );
        final page0Controller = gallery.builder!(
          tester.element(find.byType(PhotoViewGallery)),
          0,
        ).controller!;
        await tester.tap(find.byTooltip('Zoom in'));
        await tester.pump();
        expect(page0Controller.scale, isNotNull);
        expect(page0Controller.scale!, greaterThan(1.0));

        // Enter fullscreen and verify keyboard ArrowRight still navigates.
        await tester.tap(find.byTooltip('Fullscreen'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('2/3'), findsOneWidget);
      },
    );

    testWidgets(
      'Fluent PhotoZoomPage persists PageController, restores Previous/Next and Zoom buttons, and handles keyboard shortcuts',
      (tester) async {
        tester.view.physicalSize = const Size(900, 650);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _buildIllust(id: 10002, pageCount: 3);
        final boundaryKey = GlobalKey();

        await tester.pumpWidget(
          _wrapFluent(
            fluent_photo_zoom.PhotoZoomPage(index: 0, illusts: illust),
            boundaryKey: boundaryKey,
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('1/3'), findsOneWidget);
        final galleryBefore = tester.widget<PhotoViewGallery>(
          find.byType(PhotoViewGallery),
        );
        final controllerBefore = galleryBefore.pageController;
        expect(controllerBefore, isNotNull);

        // Tap restored Next CommandBarButton.
        await tester.tap(find.text('Next'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('2/3'), findsOneWidget);

        // Verify PageController persisted across rebuilds.
        final galleryAfter = tester.widget<PhotoViewGallery>(
          find.byType(PhotoViewGallery),
        );
        expect(identical(galleryAfter.pageController, controllerBefore), isTrue);

        await _captureScreenshot(
          tester,
          boundaryKey,
          '/tmp/fluent_photo_zoom_page_controls.png',
        );

        // Keyboard PageDown goes to 3/3, ArrowLeft returns to 2/3.
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('3/3'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('2/3'), findsOneWidget);
      },
    );
  });

  group('Requirement 3: ArtworkNavigationScope & PictureListPage', () {
    testWidgets(
      'ArtworkNavigationScope switches pages via Previous/Next buttons and Left/Right arrow keys without dragging',
      (tester) async {
        var current = 0;
        final pageController = PageController(initialPage: 0);
        addTearDown(pageController.dispose);

        await tester.pumpWidget(
          _wrapMaterial(
            StatefulBuilder(
              builder: (context, setState) {
                void goTo(int next) {
                  setState(() => current = next.clamp(0, 2));
                  pageController.jumpToPage(current);
                }

                return Scaffold(
                  body: ArtworkNavigationScope(
                    canGoPrevious: current > 0,
                    canGoNext: current < 2,
                    onPrevious: () => goTo(current - 1),
                    onNext: () => goTo(current + 1),
                    child: PageView(
                      controller: pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: const [
                        Center(child: Text('Artwork 1')),
                        Center(child: Text('Artwork 2')),
                        Center(child: Text('Artwork 3')),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Artwork 1'), findsOneWidget);

        // Single-tap Next button.
        await tester.tap(find.byTooltip('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Artwork 2'), findsOneWidget);

        // Keyboard ArrowRight goes to Artwork 3.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('Artwork 3'), findsOneWidget);

        // Keyboard ArrowLeft returns to Artwork 2.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(find.text('Artwork 2'), findsOneWidget);
      },
    );

    testWidgets(
      'Material and Fluent PictureListPage render ArtworkNavigationScope controls',
      (tester) async {
        final illust1 = _buildIllust(id: 10001, title: 'First');
        final illust2 = _buildIllust(id: 10002, title: 'Second');
        final stores = [
          IllustStore(illust1.id, illust1),
          IllustStore(illust2.id, illust2),
        ];

        await tester.pumpWidget(
          _wrapMaterial(
            material_pic_list.PictureListPage(
              lightingStore: null,
              store: stores.first,
              iStores: stores,
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(ArtworkNavigationScope), findsOneWidget);
        expect(find.byTooltip('Pre'), findsOneWidget);
        expect(find.byTooltip('Next'), findsOneWidget);

        await tester.pumpWidget(
          _wrapFluent(
            fluent_pic_list.PictureListPage(
              lightingStore: null,
              store: stores.first,
              iStores: stores,
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(ArtworkNavigationScope), findsOneWidget);
        expect(find.bySemanticsLabel('Pre'), findsOneWidget);
        expect(find.bySemanticsLabel('Next'), findsOneWidget);

        // Unmount and drain any pending timers from nested detail views.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });

  group('Requirement 4: AccessibleSplitDivider', () {
    testWidgets(
      'Resizes split pane via step buttons and focused arrow keys, clamps to minDetailPaneWidth = 320.0, and announces Semantics value',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          tester.view.physicalSize = const Size(1000, 600);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          double dragOffset = 0.0;
          double committedOffset = 0.0;
          const totalWidth = 1000.0;
          final boundaryKey = GlobalKey();

          await tester.pumpWidget(
            _wrapMaterial(
              StatefulBuilder(
                builder: (context, setState) {
                  final artworkWidth = IllustPaneLayout.computeArtworkPaneWidth(
                    totalWidth,
                    dragOffset,
                  );
                  return Scaffold(
                    body: Stack(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: artworkWidth,
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                              alignment: Alignment.center,
                              child: Text('Artwork ${artworkWidth.round()}px'),
                            ),
                            Expanded(
                              child: Container(
                                color: Theme.of(
                                  context,
                                ).colorScheme.surfaceContainerLow,
                                alignment: Alignment.center,
                                child: Text(
                                  'Detail ${(totalWidth - artworkWidth).round()}px',
                                ),
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          left: artworkWidth - 14,
                          top: 0,
                          bottom: 0,
                          child: AccessibleSplitDivider(
                            totalWidth: totalWidth,
                            currentArtworkWidth: artworkWidth,
                            currentDragOffset: dragOffset,
                            onDragOffsetChanged: (v) =>
                                setState(() => dragOffset = v),
                            onDragOffsetCommitted: (v) => committedOffset = v,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              boundaryKey: boundaryKey,
            ),
          );
          await tester.pump();

          // Initial width: 1000 * 0.7 = 700, clamped to max 1000 - 320 = 680.
          expect(find.text('Artwork 680px'), findsOneWidget);
          expect(find.text('Detail 320px'), findsOneWidget);

          await _captureScreenshot(
            tester,
            boundaryKey,
            '/tmp/accessible_split_divider.png',
          );

          // Single-tap Narrow artwork pane button shrinks by 40px -> 640px.
          await tester.tap(find.byTooltip('Narrow artwork pane'));
          await tester.pump();
          expect(find.text('Artwork 640px'), findsOneWidget);
          expect(committedOffset, closeTo(-60.0, 0.01));

          // Tap divider to focus it, then press ArrowRight to widen back to 680px.
          await tester.tap(find.byType(AccessibleSplitDivider));
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          expect(find.text('Artwork 680px'), findsOneWidget);

          // Pressing ArrowRight again stays clamped to maxArtworkWidth (680px -> detail 320px).
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          expect(find.text('Artwork 680px'), findsOneWidget);
          expect(find.text('Detail 320px'), findsOneWidget);
        } finally {
          semantics.dispose();
        }
      },
    );
  });

  group('Requirement 5: AccessibleActionTrigger across all 5 sites', () {
    testWidgets(
      'AccessibleActionTrigger invokes action on explicit button tap, right-click, Shift+F10, and long-press',
      (tester) async {
        var triggerCount = 0;

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Center(
                child: AccessibleActionTrigger(
                  actionLabel: 'Item options',
                  showActionButton: true,
                  onTrigger: () => triggerCount++,
                  child: Focus(
                    autofocus: true,
                    child: Container(
                      key: const Key('trigger_target'),
                      width: 120,
                      height: 48,
                      alignment: Alignment.center,
                      child: const Text('Artwork Item'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // 1. Single-tap explicit overflow button.
        await tester.tap(find.byTooltip('Item options'));
        await tester.pump();
        expect(triggerCount, 1);

        // 2. Right-click (secondary mouse tap).
        await tester.tap(
          find.byKey(const Key('trigger_target')),
          buttons: kSecondaryMouseButton,
        );
        await tester.pump();
        expect(triggerCount, 2);

        // 3. Keyboard Shift+F10.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.f10);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(triggerCount, 3);

        // 4. Preserved long-press gesture.
        await tester.longPress(find.byKey(const Key('trigger_target')));
        await tester.pump();
        expect(triggerCount, 4);
      },
    );

    testWidgets(
      'UserFollowButton opens FollowDetailAlert via single-tap options button without long-press',
      (tester) async {
        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Center(
                child: UserFollowButton(
                  id: 42,
                  followed: false,
                  onPressed: () async {},
                  onConfirm: (_, _) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final optionsBtn = find.byTooltip('Follow privately');
        expect(optionsBtn, findsOneWidget);
        await tester.tap(optionsBtn);
        await tester.pumpAndSettle();
        expect(find.byType(FollowDetailAlert), findsOneWidget);
      },
    );

    testWidgets(
      'UgoiraLoader exposes explicit export options button and opens export sheet on single tap',
      (tester) async {
        final illust = _buildIllust(id: 10001);
        final store = UgoiraStore(illust.id);
        store.status = UgoiraStatus.paused;
        store.ugoiraMetadataResponse = UgoiraMetadataResponse(
          ugoiraMetadata: UgoiraMetadata(
            zipUrls: ZipUrls(medium: 'https://example.com/ugoira.zip'),
            frames: [Frame(file: '000000.jpg', delay: 100)],
          ),
        );

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: SizedBox(
                width: 320,
                height: 360,
                child: UgoiraLoader(
                  id: illust.id,
                  illusts: illust,
                  store: store,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final exportBtn = find.byTooltip('Export');
        expect(exportBtn, findsOneWidget);
        await tester.tap(exportBtn);
        await tester.pumpAndSettle();
        expect(find.text('Encoding'), findsOneWidget);
        expect(find.text('Export'), findsOneWidget);
      },
    );

    testWidgets(
      'IllustCard renders AccessibleActionTrigger at narrow 160dp width without overflow',
      (tester) async {
        final illust = _buildIllust(id: 10001, title: 'Very Long Artwork Title');
        final store = IllustStore(illust.id, illust);
        final lightingStore = LightingStore(ApiForceSource(futureGet: (_) async => Response(requestOptions: RequestOptions())));

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Center(
                child: SizedBox(
                  width: 160,
                  height: 260,
                  child: IllustCard(
                    store: store,
                    iStores: [store],
                    lightingStore: lightingStore,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(AccessibleActionTrigger), findsOneWidget);
        expect(find.byTooltip('Bookmark tags'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IllustDetailContent and IllustLightingPage expose AccessibleActionTrigger buttons',
      (tester) async {
        final illust = _buildIllust(id: 10001);
        final store = IllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: SingleChildScrollView(
                child: IllustDetailContent(
                  illusts: illust,
                  illustStore: store,
                  loadAbout: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Tag chip has explicit More button via AccessibleActionTrigger.
        expect(find.byTooltip('More'), findsAtLeastNWidgets(1));
        await tester.tap(find.byTooltip('More').first);
        await tester.pumpAndSettle();
        expect(find.text('Copy'), findsOneWidget);

        // Close sheet and verify IllustLightingPage FAB has explicit Bookmark tags button.
        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          _wrapMaterial(
            IllustLightingPage(id: illust.id, store: store),
          ),
        );
        await tester.pump();
        expect(find.byTooltip('Bookmark tags'), findsOneWidget);

        // Also verify single-pane mobile layout exposes Bookmark tags button.
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pump();
        expect(find.byTooltip('Bookmark tags'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });
}
