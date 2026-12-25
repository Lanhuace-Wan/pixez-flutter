import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/file.dart' as fs;
import 'package:file/memory.dart' as memory_fs;
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart' as material_avatar;
import 'package:pixez/component/pixiv_image.dart' as material_image;
import 'package:pixez/fluent/component/painter_avatar.dart' as fluent_avatar;
import 'package:pixez/fluent/component/pixiv_image.dart' as fluent_image;
import 'package:pixez/fluent/page/zoom/zoom_page.dart' as fluent_zoom;
import 'package:pixez/page/zoom/zoom_page.dart' as material_zoom;

/// Fake [CacheManager] that serves real pre-encoded PNG files from an in-memory
/// [MemoryFileSystem] with zero network or disk I/O so Flutter's real image
/// decoder and [PaintingBinding.instance.imageCache] run end-to-end.
class _FakeImageCacheManager extends Fake implements CacheManager {
  _FakeImageCacheManager(this._filesByUrl, this._defaultFile);

  final Map<String, fs.File> _filesByUrl;
  final fs.File _defaultFile;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    final file = _filesByUrl[url] ?? _defaultFile;
    return Stream<FileResponse>.value(
      FileInfo(
        file,
        FileSource.Cache,
        DateTime.now().add(const Duration(days: 1)),
        url,
      ),
    );
  }
}

Uint8List _encodeSolidPng(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(64, 128, 255));
  return Uint8List.fromList(img.encodePng(image));
}

Future<ui.Image> _resolveProviderImage(ImageProvider provider) async {
  final stream = provider.resolve(ImageConfiguration.empty);
  late ImageStreamListener listener;
  ui.Image? resolved;
  Object? error;
  listener = ImageStreamListener(
    (ImageInfo info, bool synchronousCall) {
      resolved = info.image;
    },
    onError: (Object e, StackTrace? st) {
      error = e;
    },
  );
  stream.addListener(listener);
  try {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (resolved == null &&
        error == null &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    if (error != null) {
      throw error!;
    }
    if (resolved == null) {
      throw StateError('Timed out waiting for $provider to decode');
    }
    return resolved!;
  } finally {
    stream.removeListener(listener);
  }
}

Future<void> _pumpUntilImageDecoded(WidgetTester tester) async {
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  late memory_fs.MemoryFileSystem memFs;
  late fs.File artFile1200x1600;
  late fs.File avatarFile512x512;
  late _FakeImageCacheManager fakeCacheManager;

  setUpAll(() {
    memFs = memory_fs.MemoryFileSystem();
    artFile1200x1600 = memFs.file('/art_1200x1600.png')
      ..writeAsBytesSync(_encodeSolidPng(1200, 1600));
    avatarFile512x512 = memFs.file('/avatar_512x512.png')
      ..writeAsBytesSync(_encodeSolidPng(512, 512));

    fakeCacheManager = _FakeImageCacheManager(
      {
        'https://i.pximg.net/avatar_default.png': avatarFile512x512,
        'https://i.pximg.net/avatar_32.png': avatarFile512x512,
        'https://i.pximg.net/fluent_avatar_default.png': avatarFile512x512,
        'https://i.pximg.net/fluent_avatar_32.png': avatarFile512x512,
        'https://i.pximg.net/bench_avatar.png': avatarFile512x512,
      },
      artFile1200x1600,
    );
  });

  setUp(() {
    material_image.pixivCacheManager = fakeCacheManager;
    fluent_image.pixivCacheManager = fakeCacheManager;
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
    cache.maximumSizeBytes = 512 * 1024 * 1024;
    cache.maximumSize = 1000;
  });

  tearDown(() {
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
  });

  group('computePhysicalDecodeDimension & sanitizeDecodeDimension', () {
    test('guards null, zero, negative, infinity, and NaN safely', () {
      expect(material_image.computePhysicalDecodeDimension(null, 2.0), isNull);
      expect(material_image.computePhysicalDecodeDimension(0, 2.0), isNull);
      expect(material_image.computePhysicalDecodeDimension(-10, 2.0), isNull);
      expect(
        material_image.computePhysicalDecodeDimension(double.infinity, 2.0),
        isNull,
      );
      expect(
        material_image.computePhysicalDecodeDimension(
          double.negativeInfinity,
          2.0,
        ),
        isNull,
      );
      expect(
        material_image.computePhysicalDecodeDimension(double.nan, 2.0),
        isNull,
      );
      expect(material_image.computePhysicalDecodeDimension(100, 0), isNull);
      expect(material_image.computePhysicalDecodeDimension(100, -1.0), isNull);
      expect(
        material_image.computePhysicalDecodeDimension(100, double.infinity),
        isNull,
      );
      expect(
        material_image.computePhysicalDecodeDimension(100, double.nan),
        isNull,
      );

      expect(material_image.sanitizeDecodeDimension(null), isNull);
      expect(material_image.sanitizeDecodeDimension(0), isNull);
      expect(material_image.sanitizeDecodeDimension(-5), isNull);
      expect(material_image.sanitizeDecodeDimension(240), 240);
    });

    test('multiplies finite positive size by DPR and rounds up with ceil()', () {
      expect(material_image.computePhysicalDecodeDimension(100, 1.0), 100);
      expect(material_image.computePhysicalDecodeDimension(100.1, 1.5), 151);
      expect(material_image.computePhysicalDecodeDimension(60, 2.0), 120);
      expect(material_image.computePhysicalDecodeDimension(32, 3.0), 96);
    });
  });

  group('Material PixivImage decode bounds and eviction', () {
    testWidgets(
      'computes single-axis DPR-scaled memCacheWidth from explicit width and preserves aspect ratio',
      (tester) async {
        const url = 'https://i.pximg.net/material_explicit_width.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: MaterialApp(
              home: Scaffold(
                body: material_image.PixivImage(
                  url,
                  width: 180,
                  height: 240,
                  fade: false,
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, 360);
        expect(cached.memCacheHeight, isNull);

        final imageWidget = tester.widget<Image>(find.byType(Image));
        expect(imageWidget.image, isA<ResizeImage>());
        final decoded = await tester.runAsync(
          () => _resolveProviderImage(imageWidget.image),
        );
        expect(decoded!.width, 360);
        expect(decoded.height, 480);
      },
    );

    testWidgets(
      'computes single-axis memCacheHeight when only explicit height is finite',
      (tester) async {
        const url = 'https://i.pximg.net/material_explicit_height.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 1.5),
            child: MaterialApp(
              home: Scaffold(
                body: material_image.PixivImage(
                  url,
                  width: double.infinity,
                  height: 200,
                  fade: false,
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, isNull);
        expect(cached.memCacheHeight, 300);

        final imageWidget = tester.widget<Image>(find.byType(Image));
        final decoded = await tester.runAsync(
          () => _resolveProviderImage(imageWidget.image),
        );
        expect(decoded!.height, 300);
        expect(decoded.width, 225);
      },
    );

    testWidgets(
      'derives memCacheWidth via LayoutBuilder when width and height are null',
      (tester) async {
        const url = 'https://i.pximg.net/material_layout_builder_width.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 3.0),
            child: MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 180,
                  height: 240,
                  child: material_image.PixivImage(url, fade: false),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        expect(find.byType(LayoutBuilder), findsOneWidget);
        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, 540);
        expect(cached.memCacheHeight, isNull);

        final imageWidget = tester.widget<Image>(find.byType(Image));
        final decoded = await tester.runAsync(
          () => _resolveProviderImage(imageWidget.image),
        );
        expect(decoded!.width, 540);
        expect(decoded.height, 720);
      },
    );

    testWidgets(
      'derives memCacheHeight via LayoutBuilder when maxWidth is infinite and maxHeight is finite',
      (tester) async {
        const url = 'https://i.pximg.net/material_layout_builder_height.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  height: 150,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: material_image.PixivImage(url, fade: false),
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, isNull);
        expect(cached.memCacheHeight, 300);
      },
    );

    testWidgets(
      'handles unbounded constraints and invalid dimensions without throwing',
      (tester) async {
        const url = 'https://i.pximg.net/material_unbounded.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: MaterialApp(
              home: Scaffold(
                body: UnconstrainedBox(
                  child: material_image.PixivImage(url, fade: false),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, isNull);
        expect(cached.memCacheHeight, isNull);
      },
    );

    testWidgets(
      'disableResize: true skips resizing and decodes full source resolution',
      (tester) async {
        const url = 'https://i.pximg.net/material_disable_resize.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 180,
                  height: 240,
                  child: material_image.PixivImage(
                    url,
                    disableResize: true,
                    fade: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, isNull);
        expect(cached.memCacheHeight, isNull);

        final imageWidget = tester.widget<Image>(find.byType(Image));
        expect(imageWidget.image, isA<CachedNetworkImageProvider>());
        final decoded = await tester.runAsync(
          () => _resolveProviderImage(imageWidget.image),
        );
        expect(decoded!.width, 1200);
        expect(decoded.height, 1600);
      },
    );

    testWidgets(
      'enableMemoryCache: false evicts exact ResizeImage key on URL switch and disposal',
      (tester) async {
        const urlA = 'https://i.pximg.net/material_evict_a.png';
        const urlB = 'https://i.pximg.net/material_evict_b.png';

        Widget buildTree(String url) => MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2.0),
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 120,
                height: 120,
                child: material_image.PixivImage(
                  url,
                  enableMemoryCache: false,
                  fade: false,
                ),
              ),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(urlA));
        await _pumpUntilImageDecoded(tester);
        expect(PaintingBinding.instance.imageCache.currentSize, 1);

        // Switch URL: urlA must be evicted while urlB is loaded.
        await tester.pumpWidget(buildTree(urlB));
        await _pumpUntilImageDecoded(tester);
        expect(PaintingBinding.instance.imageCache.currentSize, 1);

        // Dispose widget: urlB must be evicted leaving zero retained entries.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(PaintingBinding.instance.imageCache.currentSize, 0);
        expect(PaintingBinding.instance.imageCache.currentSizeBytes, 0);
      },
    );

    testWidgets(
      'enableMemoryCache: false with disableResize: true evicts unwrapped provider on disposal',
      (tester) async {
        const url = 'https://i.pximg.net/material_evict_full.png';
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: MaterialApp(
              home: Scaffold(
                body: material_image.PixivImage(
                  url,
                  enableMemoryCache: false,
                  disableResize: true,
                  fade: false,
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);
        expect(PaintingBinding.instance.imageCache.currentSize, 1);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(PaintingBinding.instance.imageCache.currentSize, 0);
        expect(PaintingBinding.instance.imageCache.currentSizeBytes, 0);
      },
    );
  });

  group('Fluent PixivImage decode bounds and eviction', () {
    testWidgets(
      'derives DPR-scaled memCacheWidth via LayoutBuilder and evicts on URL switch and disposal',
      (tester) async {
        const urlA = 'https://i.pximg.net/fluent_evict_a.png';
        const urlB = 'https://i.pximg.net/fluent_evict_b.png';

        Widget buildTree(String url) => MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 3.0),
          child: fluent.FluentApp(
            home: Center(
              child: SizedBox(
                width: 150,
                height: 200,
                child: fluent_image.PixivImage(
                  url,
                  enableMemoryCache: false,
                  fade: false,
                ),
              ),
            ),
          ),
        );

        await tester.pumpWidget(buildTree(urlA));
        await _pumpUntilImageDecoded(tester);

        final cached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(cached.memCacheWidth, 450);
        expect(cached.memCacheHeight, isNull);

        final imageWidget = tester.widget<Image>(find.byType(Image));
        final decoded = await tester.runAsync(
          () => _resolveProviderImage(imageWidget.image),
        );
        expect(decoded!.width, 450);
        expect(decoded.height, 600);
        expect(PaintingBinding.instance.imageCache.currentSize, 1);

        // Switch URL
        await tester.pumpWidget(buildTree(urlB));
        await _pumpUntilImageDecoded(tester);
        expect(PaintingBinding.instance.imageCache.currentSize, 1);

        // Dispose
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(PaintingBinding.instance.imageCache.currentSize, 0);
        expect(PaintingBinding.instance.imageCache.currentSizeBytes, 0);
      },
    );

    testWidgets('Fluent disableResize: true decodes full source resolution', (
      tester,
    ) async {
      const url = 'https://i.pximg.net/fluent_disable_resize.png';
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2.0),
          child: fluent.FluentApp(
            home: SizedBox(
              width: 150,
              height: 200,
              child: fluent_image.PixivImage(
                url,
                disableResize: true,
                fade: false,
              ),
            ),
          ),
        ),
      );
      await _pumpUntilImageDecoded(tester);

      final cached = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(cached.memCacheWidth, isNull);
      expect(cached.memCacheHeight, isNull);

      final imageWidget = tester.widget<Image>(find.byType(Image));
      final decoded = await tester.runAsync(
        () => _resolveProviderImage(imageWidget.image),
      );
      expect(decoded!.width, 1200);
      expect(decoded.height, 1600);
    });
  });

  group('PainterAvatar and PixivProvider.url decode bounds', () {
    test('PixivProvider.url wraps with ResizeImage only when bounds provided', () {
      final bareMaterial = material_image.PixivProvider.url(
        'https://i.pximg.net/a.png',
      );
      expect(bareMaterial, isA<CachedNetworkImageProvider>());

      final resizedMaterial = material_image.PixivProvider.url(
        'https://i.pximg.net/a.png',
        maxWidth: 96,
        maxHeight: 96,
      );
      expect(resizedMaterial, isA<ResizeImage>());
      expect((resizedMaterial as ResizeImage).width, 96);
      expect(resizedMaterial.height, 96);

      final bareFluent = fluent_image.PixivProvider.url(
        'https://i.pximg.net/b.png',
      );
      expect(bareFluent, isA<CachedNetworkImageProvider>());

      final resizedFluent = fluent_image.PixivProvider.url(
        'https://i.pximg.net/b.png',
        maxWidth: 120,
        maxHeight: 120,
      );
      expect(resizedFluent, isA<ResizeImage>());
      expect((resizedFluent as ResizeImage).width, 120);
      expect(resizedFluent.height, 120);
    });

    testWidgets(
      'Material PainterAvatar decodes default 60x60 and custom 32x32 within physical bounds',
      (tester) async {
        // Default 60x60 @ DPR 2.0 -> 120x120
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: const MaterialApp(
              home: Scaffold(
                body: material_avatar.PainterAvatar(
                  url: 'https://i.pximg.net/avatar_default.png',
                  id: 1,
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final defaultCached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(defaultCached.memCacheWidth, 120);
        expect(defaultCached.memCacheHeight, 120);
        // Exactly one resized entry in cache (no secondary full-res 512x512 decode).
        expect(PaintingBinding.instance.imageCache.currentSize, 1);
        expect(
          PaintingBinding.instance.imageCache.currentSizeBytes,
          120 * 120 * 4,
        );

        // Custom 32x32 @ DPR 3.0 -> 96x96
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 3.0),
            child: const MaterialApp(
              home: Scaffold(
                body: material_avatar.PainterAvatar(
                  url: 'https://i.pximg.net/avatar_32.png',
                  id: 2,
                  size: Size(32, 32),
                ),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final customCached = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(customCached.memCacheWidth, 96);
        expect(customCached.memCacheHeight, 96);
        expect(PaintingBinding.instance.imageCache.currentSize, 1);
        expect(
          PaintingBinding.instance.imageCache.currentSizeBytes,
          96 * 96 * 4,
        );
      },
    );

    testWidgets(
      'Fluent PainterAvatar decodes default 60x60 and custom 32x32 within physical bounds',
      (tester) async {
        // Default 60x60 @ DPR 2.0 -> 120x120
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 2.0),
            child: const fluent.FluentApp(
              home: fluent_avatar.PainterAvatar(
                url: 'https://i.pximg.net/fluent_avatar_default.png',
                id: 1,
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        final circleAvatar = tester.widget<CircleAvatar>(
          find.byType(CircleAvatar),
        );
        expect(circleAvatar.backgroundImage, isA<ResizeImage>());
        final bgResize = circleAvatar.backgroundImage as ResizeImage;
        expect(bgResize.width, 120);
        expect(bgResize.height, 120);
        expect(
          PaintingBinding.instance.imageCache.currentSizeBytes,
          120 * 120 * 4,
        );

        // Custom 32x32 @ DPR 3.0 -> 96x96
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(devicePixelRatio: 3.0),
            child: const fluent.FluentApp(
              home: fluent_avatar.PainterAvatar(
                url: 'https://i.pximg.net/fluent_avatar_32.png',
                id: 2,
                size: Size(32, 32),
              ),
            ),
          ),
        );
        await _pumpUntilImageDecoded(tester);

        expect(PaintingBinding.instance.imageCache.currentSize, 1);
        expect(
          PaintingBinding.instance.imageCache.currentSizeBytes,
          96 * 96 * 4,
        );
      },
    );
  });

  group('ZoomPage opts out of layout-derived resize bounds', () {
    testWidgets('Material ZoomPage passes disableResize: true', (tester) async {
      const url = 'https://i.pximg.net/zoom_material.png';
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2.0),
          child: const MaterialApp(
            home: material_zoom.ZoomPage(url: url),
          ),
        ),
      );
      await _pumpUntilImageDecoded(tester);

      final pixivImage = tester.widget<material_image.PixivImage>(
        find.byType(material_image.PixivImage),
      );
      expect(pixivImage.disableResize, isTrue);

      final cached = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(cached.memCacheWidth, isNull);
      expect(cached.memCacheHeight, isNull);
    });

    testWidgets('Fluent ZoomPage passes disableResize: true', (tester) async {
      const url = 'https://i.pximg.net/zoom_fluent.png';
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2.0),
          child: const fluent.FluentApp(
            home: fluent_zoom.ZoomPage(url: url),
          ),
        ),
      );
      await _pumpUntilImageDecoded(tester);

      final pixivImage = tester.widget<fluent_image.PixivImage>(
        find.byType(fluent_image.PixivImage),
      );
      expect(pixivImage.disableResize, isTrue);

      final cached = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(cached.memCacheWidth, isNull);
      expect(cached.memCacheHeight, isNull);
    });
  });

  group('Before-and-after benchmark', () {
    testWidgets(
      'records baseline vs post-fix imageCache.currentSizeBytes and decoded dimensions on 50-item feed + detail',
      (tester) async {
        const dpr = 2.0;
        const itemCount = 50;
        const recomCount = 9;

        Future<({int peakBytes, int recomRetainedBytes, Size cardDecoded, Size avatarDecoded})>
        runSequence({required bool simulateBaseline}) async {
          final cache = PaintingBinding.instance.imageCache;
          cache.clear();
          cache.clearLiveImages();
          var peakBytes = 0;

          void recordPeak() {
            if (cache.currentSizeBytes > peakBytes) {
              peakBytes = cache.currentSizeBytes;
            }
          }

          // 1. Scroll through a 50-item 2-column feed (180x240 logical cards).
          final controller = ScrollController();
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(devicePixelRatio: dpr),
              child: MaterialApp(
                home: Scaffold(
                  body: SizedBox(
                    width: 390,
                    height: 844,
                    child: GridView.builder(
                      controller: controller,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.75,
                          ),
                      itemCount: itemCount,
                      itemBuilder: (context, index) => material_image.PixivImage(
                        'https://i.pximg.net/bench_feed_$index.png',
                        fit: BoxFit.fitWidth,
                        fade: false,
                        disableResize: simulateBaseline,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await _pumpUntilImageDecoded(tester);
          recordPeak();

          final firstCardImage = tester.widget<Image>(find.byType(Image).first);
          final cardUi = await tester.runAsync(
            () => _resolveProviderImage(firstCardImage.image),
          );
          final cardDecoded = Size(
            cardUi!.width.toDouble(),
            cardUi.height.toDouble(),
          );

          final maxExtent = controller.position.maxScrollExtent;
          for (var step = 1; step <= 10; step++) {
            controller.jumpTo(maxExtent * (step / 10));
            await _pumpUntilImageDecoded(tester);
            recordPeak();
          }
          controller.dispose();

          // 2. Navigate to detail view: main artwork (390px wide) + 32x32 avatar
          // + 3-column related-works grid (enableMemoryCache: false in post-fix).
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(devicePixelRatio: dpr),
              child: MaterialApp(
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        SizedBox(
                          width: 390,
                          height: 520,
                          child: material_image.PixivImage(
                            'https://i.pximg.net/bench_detail_main.png',
                            fade: false,
                            disableResize: simulateBaseline,
                          ),
                        ),
                        if (simulateBaseline)
                          CachedNetworkImage(
                            imageUrl: 'https://i.pximg.net/bench_avatar.png',
                            width: 32,
                            height: 32,
                            cacheManager: fakeCacheManager,
                            fadeInDuration: Duration.zero,
                            fadeOutDuration: Duration.zero,
                          )
                        else
                          const material_avatar.PainterAvatar(
                            url: 'https://i.pximg.net/bench_avatar.png',
                            id: 99,
                            size: Size(32, 32),
                          ),
                        SizedBox(
                          width: 390,
                          height: 390,
                          child: GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                ),
                            itemCount: recomCount,
                            itemBuilder: (context, index) =>
                                material_image.PixivImage(
                                  'https://i.pximg.net/bench_recom_$index.png',
                                  enableMemoryCache: simulateBaseline
                                      ? true
                                      : false,
                                  fade: false,
                                  disableResize: simulateBaseline,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await _pumpUntilImageDecoded(tester);
          recordPeak();

          // Measure decoded avatar dimensions.
          final ImageProvider avatarProvider = simulateBaseline
              ? CachedNetworkImageProvider(
                  'https://i.pximg.net/bench_avatar.png',
                  cacheManager: fakeCacheManager,
                )
              : ResizeImage(
                  CachedNetworkImageProvider(
                    'https://i.pximg.net/bench_avatar.png',
                    cacheManager: fakeCacheManager,
                  ),
                  width: 64,
                  height: 64,
                );
          final avatarUi = await tester.runAsync(
            () => _resolveProviderImage(avatarProvider),
          );
          final avatarDecoded = Size(
            avatarUi!.width.toDouble(),
            avatarUi.height.toDouble(),
          );

          // 3. Measure related-works retention in isolation after disposal.
          cache.clear();
          cache.clearLiveImages();
          await tester.pumpWidget(
            MediaQuery(
              data: const MediaQueryData(devicePixelRatio: dpr),
              child: MaterialApp(
                home: Scaffold(
                  body: SizedBox(
                    width: 390,
                    height: 390,
                    child: GridView.builder(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                          ),
                      itemCount: recomCount,
                      itemBuilder: (context, index) => material_image.PixivImage(
                        'https://i.pximg.net/bench_recom_iso_$index.png',
                        enableMemoryCache: simulateBaseline ? true : false,
                        fade: false,
                        disableResize: simulateBaseline,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await _pumpUntilImageDecoded(tester);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          final recomRetainedBytes = cache.currentSizeBytes;

          return (
            peakBytes: peakBytes,
            recomRetainedBytes: recomRetainedBytes,
            cardDecoded: cardDecoded,
            avatarDecoded: avatarDecoded,
          );
        }

        final baseline = await runSequence(simulateBaseline: true);
        final postFix = await runSequence(simulateBaseline: false);

        final reductionPct =
            ((baseline.peakBytes - postFix.peakBytes) / baseline.peakBytes) *
            100;

        // ignore: avoid_print
        print(
          'BENCHMARK_SUMMARY | '
          'baseline_peak_bytes=${baseline.peakBytes} '
          '(${(baseline.peakBytes / (1024 * 1024)).toStringAsFixed(2)} MiB) | '
          'postfix_peak_bytes=${postFix.peakBytes} '
          '(${(postFix.peakBytes / (1024 * 1024)).toStringAsFixed(2)} MiB) | '
          'reduction=${reductionPct.toStringAsFixed(1)}% | '
          'baseline_card=${baseline.cardDecoded.width.toInt()}x${baseline.cardDecoded.height.toInt()} | '
          'postfix_card=${postFix.cardDecoded.width.toInt()}x${postFix.cardDecoded.height.toInt()} | '
          'baseline_avatar=${baseline.avatarDecoded.width.toInt()}x${baseline.avatarDecoded.height.toInt()} | '
          'postfix_avatar=${postFix.avatarDecoded.width.toInt()}x${postFix.avatarDecoded.height.toInt()} | '
          'baseline_recom_retained=${baseline.recomRetainedBytes} | '
          'postfix_recom_retained=${postFix.recomRetainedBytes}',
        );

        expect(postFix.peakBytes, lessThan(baseline.peakBytes ~/ 4));
        expect(postFix.cardDecoded.width, lessThanOrEqualTo(390));
        expect(postFix.avatarDecoded.width, 64);
        expect(postFix.avatarDecoded.height, 64);
        expect(baseline.recomRetainedBytes, greaterThan(0));
        expect(postFix.recomRetainedBytes, 0);
      },
    );
  });
}
