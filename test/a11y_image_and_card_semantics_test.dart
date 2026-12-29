import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file/file.dart' as fs;
import 'package:file/memory.dart' as memory_fs;
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/illust_card.dart' as material_illust_card;
import 'package:pixez/component/painer_card.dart' as material_painter_card;
import 'package:pixez/component/pixiv_image.dart' as material_image;
import 'package:pixez/component/pixiv_image_shielded.dart';
import 'package:pixez/component/spotlight_card.dart' as material_spotlight_card;
import 'package:pixez/fluent/component/illust_card.dart' as fluent_illust_card;
import 'package:pixez/fluent/component/painer_card.dart' as fluent_painter_card;
import 'package:pixez/fluent/component/pixez_button.dart';
import 'package:pixez/fluent/component/pixiv_image.dart' as fluent_image;
import 'package:pixez/fluent/component/spotlight_card.dart'
    as fluent_spotlight_card;
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class _FakeCacheManager extends Fake implements CacheManager {
  _FakeCacheManager(
    this._defaultFile, {
    this.failingUrls = const <String>{},
  });

  final fs.File _defaultFile;
  final Set<String> failingUrls;
  final Map<String, int> requestCounts = <String, int>{};
  int failCountBeforeSuccess = 0;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    final attempt = (requestCounts[url] ?? 0) + 1;
    requestCounts[url] = attempt;
    if (failingUrls.contains(url) &&
        (failCountBeforeSuccess == 0 || attempt <= failCountBeforeSuccess)) {
      return Stream<FileResponse>.error(
        DioException(
          requestOptions: RequestOptions(path: url),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: url),
            statusCode: 503,
          ),
        ),
      );
    }
    return Stream<FileResponse>.value(
      FileInfo(
        _defaultFile,
        FileSource.Cache,
        DateTime.now().add(const Duration(days: 1)),
        url,
      ),
    );
  }

  @override
  Future<void> removeFile(String key) async {}
}

Uint8List _encodePng() {
  final image = img.Image(width: 8, height: 8);
  img.fill(image, color: img.ColorRgb8(80, 140, 220));
  return Uint8List.fromList(img.encodePng(image));
}

Widget _wrapMaterial(Widget child) {
  return MaterialApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

Widget _wrapFluent(Widget child) {
  return fluent.FluentApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: fluent.NavigationView(
      content: fluent.ScaffoldPage(content: Center(child: child)),
    ),
  );
}

Illusts _sampleIllust({
  int id = 1001,
  String title = 'Starry Harbor',
  String artist = 'Hokusai',
  bool isR18 = false,
  int width = 800,
  int height = 1000,
}) {
  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://i.pximg.net/c/360x360_70/img-master/img/$id.jpg',
      medium: 'https://i.pximg.net/c/540x540_70/img-master/img/$id.jpg',
      large: 'https://i.pximg.net/img-master/img/${id}_large.jpg',
    ),
    caption: 'caption',
    restrict: 0,
    user: User(
      id: 42,
      name: artist,
      account: 'artist_$id',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://i.pximg.net/user-profile/img/avatar.jpg',
      ),
      isFollowed: false,
    ),
    tags: [
      if (isR18) Tags(name: 'R-18', translatedName: 'R-18'),
      Tags(name: 'landscape', translatedName: 'Landscape'),
    ],
    tools: const [],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: width,
    height: height,
    sanityLevel: isR18 ? 6 : 2,
    xRestrict: isR18 ? 1 : 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://i.pximg.net/img-original/img/$id.png',
    ),
    metaPages: const [],
    totalView: 100,
    totalBookmarks: 50,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

LightingStore _dummyLightingStore() {
  return LightingStore(
    ApiSource(
      futureGet: () async => Response<dynamic>(
        requestOptions: RequestOptions(path: '/'),
        data: <String, dynamic>{},
      ),
    ),
  );
}

void main() {
  late memory_fs.MemoryFileSystem memFs;
  late fs.File sampleFile;
  late _FakeCacheManager fakeCacheManager;

  setUpAll(() {
    memFs = memory_fs.MemoryFileSystem();
    sampleFile = memFs.file('/sample.png')..writeAsBytesSync(_encodePng());
  });

  setUp(() {
    fakeCacheManager = _FakeCacheManager(sampleFile);
    material_image.pixivCacheManager = fakeCacheManager;
    fluent_image.pixivCacheManager = fakeCacheManager;
    userSetting.hIsNotAllow = false;
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
  });

  tearDown(() {
    userSetting.hIsNotAllow = false;
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
  });

  group('Material & Fluent PixivImage semantics', () {
    testWidgets('Material PixivImage applies semanticLabel, updates on didUpdateWidget, and supports excludeFromSemantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrapMaterial(
            material_image.PixivImage(
              'https://i.pximg.net/img/a.jpg',
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Artwork A',
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Artwork A'), findsOneWidget);

        // Update URL and semanticLabel to verify no stale F20 semantics.
        await tester.pumpWidget(
          _wrapMaterial(
            material_image.PixivImage(
              'https://i.pximg.net/img/b.jpg',
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Artwork B',
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Artwork A'), findsNothing);
        expect(find.bySemanticsLabel('Artwork B'), findsOneWidget);

        // Switch to excludeFromSemantics: true.
        await tester.pumpWidget(
          _wrapMaterial(
            material_image.PixivImage(
              'https://i.pximg.net/img/b.jpg',
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Artwork B',
              excludeFromSemantics: true,
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Artwork B'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(material_image.PixivImage),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('Fluent PixivImage applies semanticLabel, updates on didUpdateWidget, and supports excludeFromSemantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrapFluent(
            fluent_image.PixivImage(
              'https://i.pximg.net/img/fa.jpg',
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Fluent Artwork A',
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Fluent Artwork A'), findsOneWidget);

        await tester.pumpWidget(
          _wrapFluent(
            fluent_image.PixivImage(
              'https://i.pximg.net/img/fb.jpg',
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Fluent Artwork B',
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Fluent Artwork A'), findsNothing);
        expect(find.bySemanticsLabel('Fluent Artwork B'), findsOneWidget);

        await tester.pumpWidget(
          _wrapFluent(
            fluent_image.PixivImage(
              'https://i.pximg.net/img/fb.jpg',
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Fluent Artwork B',
              excludeFromSemantics: true,
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Fluent Artwork B'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(fluent_image.PixivImage),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('Fluent PixivImage error state shows localized Retry button and tooltip instead of ":(" and reloads on tap', (
      tester,
    ) async {
      const failedUrl = 'https://i.pximg.net/img/failing.jpg';
      final failingCache = _FakeCacheManager(
        sampleFile,
        failingUrls: {failedUrl},
      )..failCountBeforeSuccess = 1;
      fluent_image.pixivCacheManager = failingCache;

      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrapFluent(
            fluent_image.PixivImage(
              failedUrl,
              width: 200,
              height: 120,
              fade: false,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text(':('), findsNothing);
        expect(find.text('Retry'), findsOneWidget);

        final tooltipFinder = find.descendant(
          of: find.byType(fluent_image.PixivImage),
          matching: find.byType(fluent.Tooltip),
        );
        expect(tooltipFinder, findsOneWidget);
        final tooltip = tester.widget<fluent.Tooltip>(tooltipFinder);
        expect(tooltip.message, contains('Failed to load. Click to retry'));
        expect(tooltip.message, contains('HTTP 503'));

        expect(failingCache.requestCounts[failedUrl], 1);

        await tester.tap(find.text('Retry'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(failingCache.requestCounts[failedUrl], greaterThanOrEqualTo(2));
      } finally {
        handle.dispose();
      }
    });
  });

  group('PixivImageShielded semantics', () {
    testWidgets('updates semantics reactively when hIsNotAllow or url/label changes and respects excludeFromSemantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final r18Tags = [Tags(name: 'R-18', translatedName: 'R-18')];
        userSetting.hIsNotAllow = true;

        await tester.pumpWidget(
          _wrapMaterial(
            PixivImageShielded(
              'https://i.pximg.net/img/r18_1.jpg',
              tags: r18Tags,
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Sensitive Piece 1',
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('H is not allowed!'), findsOneWidget);
        expect(find.bySemanticsLabel('Sensitive Piece 1'), findsNothing);

        // Toggle hIsNotAllow off -> Observer switches to PixivImage with semanticLabel.
        userSetting.hIsNotAllow = false;
        await tester.pump();

        expect(find.bySemanticsLabel('H is not allowed!'), findsNothing);
        expect(find.bySemanticsLabel('Sensitive Piece 1'), findsOneWidget);

        // Update url and semanticLabel via parent rebuild -> no stale cached PixivImage.
        await tester.pumpWidget(
          _wrapMaterial(
            PixivImageShielded(
              'https://i.pximg.net/img/r18_2.jpg',
              tags: r18Tags,
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Sensitive Piece 2',
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Sensitive Piece 1'), findsNothing);
        expect(find.bySemanticsLabel('Sensitive Piece 2'), findsOneWidget);

        // Re-enable shielding with excludeFromSemantics: true.
        userSetting.hIsNotAllow = true;
        await tester.pumpWidget(
          _wrapMaterial(
            PixivImageShielded(
              'https://i.pximg.net/img/r18_2.jpg',
              tags: r18Tags,
              width: 120,
              height: 120,
              fade: false,
              semanticLabel: 'Sensitive Piece 2',
              excludeFromSemantics: true,
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('H is not allowed!'), findsNothing);
        expect(find.bySemanticsLabel('Sensitive Piece 2'), findsNothing);
      } finally {
        handle.dispose();
      }
    });
  });

  group('IllustCard semantics (Material & Fluent)', () {
    testWidgets('Material IllustCard exposes localized shielded button label and excludes unshielded thumbnail', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final r18Illust = _sampleIllust(
          id: 2001,
          title: 'Secret Sketch',
          artist: 'Alice',
          isR18: true,
        );
        final store = IllustStore(r18Illust.id, r18Illust);
        final lightingStore = _dummyLightingStore();
        userSetting.hIsNotAllow = true;

        await tester.pumpWidget(
          _wrapMaterial(
            SizedBox(
              width: 240,
              child: material_illust_card.IllustCard(
                store: store,
                lightingStore: lightingStore,
              ),
            ),
          ),
        );
        await tester.pump();

        final shieldedFinder = find.bySemanticsLabel(
          RegExp(r'H is not allowed!.*Secret Sketch.*Alice'),
        );
        expect(shieldedFinder, findsOneWidget);
        final shieldedNode = tester
            .getSemantics(shieldedFinder)
            .getSemanticsData();
        expect(shieldedNode.flagsCollection.isButton, isTrue);

        // Unshielded card excludes thumbnail while keeping visible text readable.
        userSetting.hIsNotAllow = false;
        await tester.pumpWidget(
          _wrapMaterial(
            SizedBox(
              width: 240,
              child: material_illust_card.IllustCard(
                store: store,
                lightingStore: lightingStore,
              ),
            ),
          ),
        );
        await tester.pump();

        final pixivImage = tester.widget<material_image.PixivImage>(
          find.byType(material_image.PixivImage),
        );
        expect(pixivImage.excludeFromSemantics, isTrue);
        expect(find.bySemanticsLabel(RegExp('Secret Sketch')), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('Alice')), findsOneWidget);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('Fluent IllustCard exposes localized shielded button label/tooltip and excludes unshielded thumbnail', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final r18Illust = _sampleIllust(
          id: 2002,
          title: 'Fluent Secret',
          artist: 'Bob',
          isR18: true,
        );
        final store = IllustStore(r18Illust.id, r18Illust);
        final lightingStore = _dummyLightingStore();
        userSetting.hIsNotAllow = true;

        await tester.pumpWidget(
          _wrapFluent(
            SizedBox(
              width: 240,
              height: 240,
              child: fluent_illust_card.IllustCard(
                store: store,
                lightingStore: lightingStore,
              ),
            ),
          ),
        );
        await tester.pump();

        final button = tester.widget<PixEzButton>(find.byType(PixEzButton));
        expect(button.semanticLabel, contains('H is not allowed!'));
        expect(button.semanticLabel, contains('Fluent Secret'));
        expect(button.semanticLabel, contains('Bob'));
        expect(button.toolTips, button.semanticLabel);

        final shieldedFinder = find.bySemanticsLabel(
          RegExp(r'H is not allowed!.*Fluent Secret.*Bob'),
        );
        expect(shieldedFinder, findsOneWidget);
        expect(
          tester
              .getSemantics(shieldedFinder)
              .getSemanticsData()
              .flagsCollection
              .isButton,
          isTrue,
        );

        // Unshielded Fluent IllustCard sets excludeFromSemantics on PixivImage.
        userSetting.hIsNotAllow = false;
        await tester.pumpWidget(
          _wrapFluent(
            SizedBox(
              width: 240,
              height: 360,
              child: fluent_illust_card.IllustCard(
                store: store,
                lightingStore: lightingStore,
              ),
            ),
          ),
        );
        await tester.pump();

        final pixivImage = tester.widget<fluent_image.PixivImage>(
          find.byType(fluent_image.PixivImage),
        );
        expect(pixivImage.excludeFromSemantics, isTrue);
      } finally {
        handle.dispose();
      }
    });
  });

  group('PainterCard semantics (Material & Fluent)', () {
    testWidgets('Material PainterCard exposes preview artwork title or shielded notice and excludes novel covers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        userSetting.hIsNotAllow = true;
        final preview = UserPreviews(
          user: User(
            id: 77,
            name: 'Creator A',
            account: 'creator_a',
            profileImageUrls: ProfileImageUrls(
              medium: 'https://i.pximg.net/user-profile/img/avatar.jpg',
            ),
            isFollowed: false,
          ),
          illusts: [
            _sampleIllust(id: 3001, title: 'Sunset Valley', isR18: false),
            _sampleIllust(id: 3002, title: 'Hidden R18', isR18: true),
          ],
          novels: [
            UserPreviewsNovel(
              id: 4001,
              title: 'Moonlit Chronicle',
              caption: 'Novel caption',
              imageUrls: ImageUrls(
                squareMedium: 'https://i.pximg.net/novel/4001.jpg',
                medium: 'https://i.pximg.net/novel/4001.jpg',
                large: 'https://i.pximg.net/novel/4001.jpg',
              ),
            ),
          ],
          is_muted: false,
        );

        // Illustration mode: unshielded preview gets artwork title, shielded gets localized no_h.
        await tester.pumpWidget(
          _wrapMaterial(
            SizedBox(
              width: 360,
              child: material_painter_card.PainterCard(
                user: preview,
                isNovel: false,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel(RegExp('Sunset Valley')), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('H is not allowed!')),
          findsOneWidget,
        );

        // Novel mode: cover image is excluded while overlaid title remains accessible.
        await tester.pumpWidget(
          _wrapMaterial(
            SizedBox(
              width: 360,
              child: material_painter_card.PainterCard(
                user: preview,
                isNovel: true,
              ),
            ),
          ),
        );
        await tester.pump();

        final novelImage = tester.widget<material_image.PixivImage>(
          find.byType(material_image.PixivImage),
        );
        expect(novelImage.excludeFromSemantics, isTrue);
        expect(
          find.bySemanticsLabel(RegExp('Moonlit Chronicle')),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });

    testWidgets('Fluent PainterCard wires artwork title and localized shielded label to previews', (
      tester,
    ) async {
      userSetting.hIsNotAllow = true;
      final preview = UserPreviews(
        user: User(
          id: 78,
          name: 'Creator B',
          account: 'creator_b',
          profileImageUrls: ProfileImageUrls(
            medium: 'https://i.pximg.net/user-profile/img/avatar.jpg',
          ),
          isFollowed: false,
        ),
        illusts: [
          _sampleIllust(id: 3003, title: 'Morning Breeze', isR18: false),
          _sampleIllust(id: 3004, title: 'Shielded Piece', isR18: true),
        ],
        novels: const [],
        is_muted: false,
      );

      await tester.pumpWidget(
        _wrapFluent(
          SizedBox(
            width: 360,
            height: 220,
            child: fluent_painter_card.PainterCard(
              user: preview,
              isNovel: false,
            ),
          ),
        ),
      );
      await tester.pump();

      final pixivImage = tester.widget<fluent_image.PixivImage>(
        find.byType(fluent_image.PixivImage),
      );
      expect(pixivImage.semanticLabel, 'Morning Breeze');

      final shieldedImage = tester.widget<Image>(
        find.byWidgetPredicate(
          (w) => w is Image && w.semanticLabel == 'H is not allowed!',
        ),
      );
      expect(shieldedImage.semanticLabel, 'H is not allowed!');
    });
  });

  group('SpotlightCard semantics (Material & Fluent)', () {
    final sampleSpotlight = SpotlightArticle(
      id: 9001,
      title: 'Spring Showcase',
      pureTitle: 'Cherry Blossoms',
      thumbnail: 'https://i.pximg.net/spotlight/9001.jpg',
      articleUrl: 'https://www.pixivision.net/en/a/9001',
      publishDate: DateTime(2026, 4, 1),
    );

    testWidgets('Material SpotlightCard uses PixivImage with excludeFromSemantics while keeping title readable', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrapMaterial(
            SizedBox(
              width: 200,
              child: material_spotlight_card.SpotlightCard(
                spotlight: sampleSpotlight,
              ),
            ),
          ),
        );
        await tester.pump();

        final pixivImage = tester.widget<material_image.PixivImage>(
          find.byType(material_image.PixivImage),
        );
        expect(pixivImage.excludeFromSemantics, isTrue);
        expect(find.bySemanticsLabel(RegExp('Spring Showcase')), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('Cherry Blossoms')), findsOneWidget);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('Fluent SpotlightCard uses PixivImage with excludeFromSemantics while keeping PixEzButton label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrapFluent(
            SizedBox(
              width: 220,
              height: 220,
              child: fluent_spotlight_card.SpotlightCard(
                spotlight: sampleSpotlight,
              ),
            ),
          ),
        );
        await tester.pump();

        final pixivImage = tester.widget<fluent_image.PixivImage>(
          find.byType(fluent_image.PixivImage),
        );
        expect(pixivImage.excludeFromSemantics, isTrue);
        expect(find.bySemanticsLabel('Spring Showcase'), findsOneWidget);
      } finally {
        handle.dispose();
      }
    });
  });
}
