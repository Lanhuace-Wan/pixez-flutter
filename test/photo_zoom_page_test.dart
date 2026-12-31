import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/system_ui_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Uint8List _createWhitePngBytes({int width = 412, int height = 915}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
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

class _WhiteImageHttpAdapter implements HttpClientAdapter {
  _WhiteImageHttpAdapter(this.pngBytes);

  final Uint8List pngBytes;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      pngBytes,
      200,
      headers: {
        Headers.contentTypeHeader: ['image/png'],
        Headers.contentLengthHeader: [pngBytes.length.toString()],
      },
    );
  }
}

Illusts _buildIllust({int pageCount = 1}) {
  final metaPages = pageCount > 1
      ? List.generate(
          pageCount,
          (i) => MetaPages(
            imageUrls: MetaPagesImageUrls(
              squareMedium: 'https://example.com/p${i}_sq.png',
              medium: 'https://example.com/p${i}_med.png',
              large: 'https://example.com/p${i}_large.png',
              original: 'https://example.com/p${i}_orig.png',
            ),
          ),
        )
      : <MetaPages>[];

  return Illusts(
    id: 987654,
    title: 'Pure White Artwork',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/single_sq.png',
      medium: 'https://example.com/single_med.png',
      large: 'https://example.com/single_large.png',
    ),
    caption: '',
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
    tags: [],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: pageCount,
    width: 412,
    height: 915,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/single_orig.png',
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

Widget _wrapApp(Widget home, {GlobalKey? boundaryKey}) {
  Widget child = MaterialApp(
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
    child = RepaintBoundary(key: boundaryKey, child: child);
  }
  return MediaQuery(
    data: const MediaQueryData(
      size: Size(412, 915),
      padding: EdgeInsets.only(top: 24, bottom: 16),
      disableAnimations: false,
    ),
    child: child,
  );
}

Future<void> _pumpImageFrames(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      break;
    }
  }
  await tester.pump(const Duration(milliseconds: 300));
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
    final file = File(outputPath);
    await file.writeAsBytes(byteData!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late Uint8List whitePngBytes;
  final List<String> systemUiModes = [];
  final List<Object?> systemUiOverlays = [];

  setUpAll(() async {
    await _loadMaterialFontsIfAvailable();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    whitePngBytes = _createWhitePngBytes();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
        systemUiModes.add(call.arguments.toString());
      } else if (call.method == 'SystemChrome.setEnabledSystemUIOverlays') {
        systemUiOverlays.add(call.arguments);
      }
      return null;
    });

    tempDir = Directory.systemTemp.createTempSync('pixez_photo_zoom_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );

    apiClient.httpClient = Dio()
      ..httpClientAdapter = _WhiteImageHttpAdapter(whitePngBytes);
    PixivCacheManager.initialize(apiClient.httpClient);

    // Pre-populate disk cache with pure-white PNG so artwork renders deterministically.
    await pixivCacheManager!.putFile(
      'https://example.com/single_large.png',
      whitePngBytes,
      fileExtension: 'png',
    );
    for (var i = 0; i < 3; i++) {
      await pixivCacheManager!.putFile(
        'https://example.com/p${i}_large.png',
        whitePngBytes,
        fileExtension: 'png',
      );
    }
    await pixivCacheManager!.putFile(
      'https://example.com/p0_orig.png',
      whitePngBytes,
      fileExtension: 'png',
    );
  });

  setUp(() {
    systemUiModes.clear();
    systemUiOverlays.clear();
    SystemUiHelper.resetStateForTest();
    userSetting.zoomQuality = 0;
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets(
    'Single-page bright artwork renders scrimmed MD3 top and bottom bars, leading top-left back button, non-interactive counter, and localized tooltips',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final illust = _buildIllust(pageCount: 1);
      final store = IllustStore(illust.id, illust);
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(
        _wrapApp(
          PhotoZoomPage(index: 0, illusts: illust, illustStore: store),
          boundaryKey: boundaryKey,
        ),
      );
      await _pumpImageFrames(tester);

      // Back button is in the leading top-left slot.
      final backFinder = find.byIcon(Icons.arrow_back);
      expect(backFinder, findsOneWidget);
      final backPos = tester.getTopLeft(backFinder);
      expect(backPos.dx, lessThan(80.0));
      expect(backPos.dy, lessThan(100.0));

      // Page indicator is in the top bar and NOT an IconButton.
      final galleryIconFinder = find.byIcon(Icons.photo_library_outlined);
      expect(galleryIconFinder, findsOneWidget);
      expect(
        find.ancestor(
          of: galleryIconFinder,
          matching: find.byType(IconButton),
        ),
        findsNothing,
      );
      expect(find.text('1/1'), findsOneWidget);
      expect(tester.getTopLeft(find.text('1/1')).dy, lessThan(100.0));

      // Bottom bar controls exist near the bottom.
      expect(find.byIcon(Icons.save_alt), findsOneWidget);
      expect(find.byIcon(Icons.share), findsOneWidget);
      expect(find.byIcon(Icons.hd_outlined), findsOneWidget);
      expect(find.byIcon(Icons.fullscreen), findsOneWidget);
      expect(
        tester.getTopLeft(find.byIcon(Icons.save_alt)).dy,
        greaterThan(750.0),
      );

      // Every PixEzIconButton has a non-empty localized semanticLabel, and
      // buttons with visual tooltips enabled expose non-empty tooltips.
      final iconButtons = tester.widgetList<PixEzIconButton>(
        find.byType(PixEzIconButton),
      );
      expect(iconButtons.length, greaterThanOrEqualTo(5));
      for (final button in iconButtons) {
        expect(button.semanticLabel.trim(), isNotEmpty);
      }
      expect(find.byTooltip('Back'), findsOneWidget);
      expect(find.byTooltip('Save'), findsOneWidget);
      expect(find.byTooltip('Share'), findsOneWidget);
      expect(find.byTooltip('Source'), findsOneWidget);
      expect(find.byTooltip('Fullscreen'), findsOneWidget);
      if (ClipboardPlugin.supported) {
        expect(find.byTooltip('Copy'), findsOneWidget);
      }

      // Gradient scrims exist for both top and bottom bars and are wrapped in IgnorePointer.
      final gradientBoxes = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) {
        final dec = box.decoration;
        return dec is BoxDecoration && dec.gradient is LinearGradient;
      }).toList();
      expect(gradientBoxes.length, greaterThanOrEqualTo(2));
      for (final box in gradientBoxes) {
        final gradient = (box.decoration as BoxDecoration).gradient!
            as LinearGradient;
        expect(gradient.colors.last, Colors.transparent);
      }

      await _captureScreenshot(
        tester,
        boundaryKey,
        '/tmp/photo_zoom_chrome_visible.png',
      );
    },
  );

  testWidgets(
    'Tap-to-toggle chrome hides and restores bars with immersiveSticky/edgeToEdge and dispose restores edgeToEdge',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final illust = _buildIllust(pageCount: 1);
      final store = IllustStore(illust.id, illust);
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(
        _wrapApp(
          PhotoZoomPage(index: 0, illusts: illust, illustStore: store),
          boundaryKey: boundaryKey,
        ),
      );
      await _pumpImageFrames(tester);

      // Single-tap center of artwork hides chrome.
      await tester.tapAt(const Offset(206, 457));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byIcon(Icons.fullscreen_exit), findsNothing);
      expect(systemUiOverlays, contains(isEmpty));

      final backOpacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byIcon(Icons.arrow_back),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      final fullscreenOpacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byIcon(Icons.fullscreen),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(backOpacity.opacity, 0.0);
      expect(fullscreenOpacity.opacity, 0.0);

      final backIgnore = tester.widget<IgnorePointer>(
        find
            .ancestor(
              of: find.byIcon(Icons.arrow_back),
              matching: find.byType(IgnorePointer),
            )
            .first,
      );
      expect(backIgnore.ignoring, isTrue);

      await _captureScreenshot(
        tester,
        boundaryKey,
        '/tmp/photo_zoom_fullscreen.png',
      );

      // Single-tap again restores chrome and edgeToEdge.
      systemUiModes.clear();
      await tester.tapAt(const Offset(206, 457));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(systemUiModes, contains('SystemUiMode.edgeToEdge'));
      final restoredBackOpacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byIcon(Icons.arrow_back),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(restoredBackOpacity.opacity, 1.0);

      // Enter fullscreen via button, then unmount to verify dispose() restores edgeToEdge.
      await tester.tap(find.byTooltip('Fullscreen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      systemUiModes.clear();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(systemUiModes, contains('SystemUiMode.edgeToEdge'));
    },
  );

  testWidgets(
    'Multi-page gallery reuses one PageController, updates counter on swipe, and HD toggle updates active state and cache',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final illust = _buildIllust(pageCount: 3);
      final store = IllustStore(illust.id, illust);
      final boundaryKey = GlobalKey();

      // Pre-populate original URL for page 0 in cache so toggling HD turns shareShow on.
      await tester.runAsync(() async {
        await pixivCacheManager!.putFile(
          illust.metaPages[0].imageUrls!.original,
          whitePngBytes,
          fileExtension: 'png',
        );
      });

      await tester.pumpWidget(
        _wrapApp(
          PhotoZoomPage(index: 0, illusts: illust, illustStore: store),
          boundaryKey: boundaryKey,
        ),
      );
      await _pumpImageFrames(tester);

      expect(find.text('1/3'), findsOneWidget);

      final galleryBefore = tester.widget<PhotoViewGallery>(
        find.byType(PhotoViewGallery),
      );
      final controllerBefore = galleryBefore.pageController;
      expect(controllerBefore, isNotNull);

      // Toggle HD on.
      await tester.tap(find.byTooltip('Source'));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }

      // HD icon switches to filled Icons.hd with selected state.
      expect(find.byIcon(Icons.hd), findsOneWidget);
      final hdButton = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.hd),
          matching: find.byType(IconButton),
        ),
      );
      expect(hdButton.isSelected, isTrue);

      // Share button becomes full opacity because original URL is cached.
      final shareOpacity = tester.widget<AnimatedOpacity>(
        find
            .ancestor(
              of: find.byIcon(Icons.share),
              matching: find.byType(AnimatedOpacity),
            )
            .first,
      );
      expect(shareOpacity.opacity, 1.0);

      await _captureScreenshot(
        tester,
        boundaryKey,
        '/tmp/photo_zoom_multipage_hd.png',
      );

      // PageController instance is reused across rebuilds.
      final galleryAfterHd = tester.widget<PhotoViewGallery>(
        find.byType(PhotoViewGallery),
      );
      expect(identical(galleryAfterHd.pageController, controllerBefore), isTrue);

      // Swipe to page 2.
      await tester.fling(
        find.byType(PhotoViewGallery),
        const Offset(-300, 0),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('2/3'), findsOneWidget);
      final galleryAfterSwipe = tester.widget<PhotoViewGallery>(
        find.byType(PhotoViewGallery),
      );
      expect(
        identical(galleryAfterSwipe.pageController, controllerBefore),
        isTrue,
      );
    },
  );

  testWidgets(
    '_buildLoading renders 40x40 indeterminate CircularProgressIndicator when expectedTotalBytes is null and determinate when known',
    (tester) async {
      final illust = _buildIllust(pageCount: 1);
      final store = IllustStore(illust.id, illust);

      await tester.pumpWidget(
        _wrapApp(
          PhotoZoomPage(index: 0, illusts: illust, illustStore: store),
        ),
      );
      await tester.pump();

      final photoView = tester.widget<PhotoView>(find.byType(PhotoView));
      expect(photoView.loadingBuilder, isNotNull);

      // Test event == null -> indeterminate (value == null) in 40x40 box.
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => photoView.loadingBuilder!(context, null),
          ),
        ),
      );
      final nullEventIndicator = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(nullEventIndicator.value, isNull);
      expect(nullEventIndicator.color, Colors.white);
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(40.0, 40.0),
      );

      // Test expectedTotalBytes == null -> indeterminate (value == null).
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => photoView.loadingBuilder!(
              context,
              const ImageChunkEvent(
                cumulativeBytesLoaded: 50,
                expectedTotalBytes: null,
              ),
            ),
          ),
        ),
      );
      final unknownTotalIndicator = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(unknownTotalIndicator.value, isNull);

      // Test known total -> determinate progress.
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => photoView.loadingBuilder!(
              context,
              const ImageChunkEvent(
                cumulativeBytesLoaded: 50,
                expectedTotalBytes: 100,
              ),
            ),
          ),
        ),
      );
      final knownTotalIndicator = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(knownTotalIndicator.value, 0.5);
    },
  );

  testWidgets(
    'Entering fullscreen excludes all overlay buttons and page counter from focus traversal and semantics and clears focus',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final illust = _buildIllust(pageCount: 1);
        final store = IllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(
            PhotoZoomPage(index: 0, illusts: illust, illustStore: store),
          ),
        );
        await _pumpImageFrames(tester);

        List<String> collectSemanticsStrings() {
          final root = tester
              .binding
              .renderViews
              .first
              .owner!
              .semanticsOwner!
              .rootSemanticsNode!;
          final labels = <String>[];
          void visit(SemanticsNode node) {
            if (node.label.isNotEmpty) labels.add(node.label);
            if (node.tooltip.isNotEmpty) labels.add(node.tooltip);
            node.visitChildren((child) {
              visit(child);
              return true;
            });
          }
          visit(root);
          return labels;
        }

        final expectedLabels = <String>[
          'Back',
          '1/1',
          'Save',
          'Share',
          'HD quality',
          'Fullscreen',
          if (ClipboardPlugin.supported) 'Copy',
        ];

        // Visible state: all overlay controls and page counter are in semantics.
        final visibleSemantics = collectSemanticsStrings().join('\n');
        for (final label in expectedLabels) {
          expect(visibleSemantics, contains(label));
        }

        // Focus the Fullscreen overlay button before entering fullscreen.
        final fullscreenButtonFocus = Focus.of(
          tester.element(find.byIcon(Icons.fullscreen)),
        );
        fullscreenButtonFocus.requestFocus();
        await tester.pump();
        expect(fullscreenButtonFocus.hasPrimaryFocus, isTrue);

        // Activate Fullscreen button: focus must be cleared and all overlay nodes excluded.
        await tester.tap(find.byTooltip('Fullscreen'));
        await tester.pump();

        expect(fullscreenButtonFocus.hasPrimaryFocus, isFalse);
        final hiddenSemantics = collectSemanticsStrings().join('\n');
        for (final label in expectedLabels) {
          expect(hiddenSemantics, isNot(contains(label)));
        }

        // None of the overlay buttons can acquire focus while fullscreen is active.
        final overlayIcons = <IconData>[
          Icons.arrow_back,
          Icons.save_alt,
          Icons.share,
          Icons.hd_outlined,
          Icons.fullscreen,
          if (ClipboardPlugin.supported) Icons.copy,
        ];
        for (final icon in overlayIcons) {
          final node = Focus.of(tester.element(find.byIcon(icon)));
          node.requestFocus();
          await tester.pump();
          expect(node.hasPrimaryFocus, isFalse);
        }

        // Exit fullscreen by tapping the artwork: semantics and focusability return.
        await tester.tapAt(const Offset(206, 457));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pump(const Duration(milliseconds: 350));

        final restoredSemantics = collectSemanticsStrings().join('\n');
        for (final label in expectedLabels) {
          expect(restoredSemantics, contains(label));
        }
        fullscreenButtonFocus.requestFocus();
        await tester.pump();
        expect(fullscreenButtonFocus.hasPrimaryFocus, isTrue);
      } finally {
        semantics.dispose();
      }
    },
  );
}
