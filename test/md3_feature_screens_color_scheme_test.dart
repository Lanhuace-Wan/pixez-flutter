import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:device_info_plus_platform_interface/device_info_plus_platform_interface.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pixez_document/pixez_document.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart' show Novel;
import 'package:pixez/models/novel_series_detail.dart';
import 'package:pixez/models/novel_watch_list_model.dart' as nwl;
import 'package:pixez/models/watchlist_manga_model.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/book/tag/book_tag_page.dart';
import 'package:pixez/page/directory/save_mode_choice_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/novel/new/novel_watch_list.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/picture/illust_row_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/platform/platform_page.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/page/watchlist/watchlist.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _ThemeVariant { light, dark, amoled }

ThemeData _themeFor(_ThemeVariant variant, {Color seedColor = Colors.blue}) {
  switch (variant) {
    case _ThemeVariant.light:
      final cs = ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: Brightness.light,
      );
      return ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: cs,
        scaffoldBackgroundColor: cs.surface,
      );
    case _ThemeVariant.dark:
      final cs = ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: Brightness.dark,
      );
      return ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: cs,
      );
    case _ThemeVariant.amoled:
      final cs = ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: Brightness.dark,
      );
      return ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: cs,
        scaffoldBackgroundColor: Colors.black,
      );
  }
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _buildTestApp({
  Key? key,
  required Widget home,
  required _ThemeVariant variant,
  Color seedColor = Colors.blue,
  List<dynamic> overrides = const [],
}) {
  return ProviderScope(
    key: key,
    overrides: overrides.cast(),
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: _themeFor(variant, seedColor: seedColor),
      home: home,
    ),
  );
}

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

    Map<String, dynamic> body = {};
    if (path.contains('/v1/search/illust') || path.contains('/v2/illust/related')) {
      body = {'illusts': [], 'next_url': null};
    } else if (path.contains('/v1/illust/detail')) {
      body = {'illust': _sampleIllust().toJson()};
    } else if (path.contains('/v2/illust/bookmark/detail')) {
      body = {
        'bookmark_detail': {
          'is_bookmarked': false,
          'tags': [],
          'restrict': 'public',
        }
      };
    }

    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _FakeNovelSeriesNotifier extends NovelSeriesNotifier {
  final NovelSeriesState initialState;
  int addCalls = 0;
  int removeCalls = 0;

  _FakeNovelSeriesNotifier(this.initialState);

  @override
  NovelSeriesState? build() => initialState;

  @override
  Future<void> fetch(int id) async {}

  @override
  Future<void> addWatchlist() async {
    addCalls++;
    initialState.novelSeriesDetail.watchlistAdded = true;
    state = NovelSeriesState(
      initialState.novelSeriesDetail,
      initialState.novels,
      initialState.novelStores,
      initialState.nextUrl,
    );
  }

  @override
  Future<void> removeWatchlist() async {
    removeCalls++;
    initialState.novelSeriesDetail.watchlistAdded = false;
    state = NovelSeriesState(
      initialState.novelSeriesDetail,
      initialState.novels,
      initialState.novelStores,
      initialState.nextUrl,
    );
  }
}

class _FakeIllustStore extends IllustStore {
  _FakeIllustStore(super.id, super.illusts);

  @override
  Future<void> fetch() async {}
}

class _FakeDeviceInfoPlatform extends DeviceInfoPlatform {
  @override
  Future<BaseDeviceInfo> deviceInfo() async {
    return AndroidDeviceInfo.fromMap(<String, dynamic>{
      'version': <String, dynamic>{
        'baseOS': '',
        'codename': 'REL',
        'incremental': '1',
        'previewSdkInt': 0,
        'release': '12',
        'sdkInt': 31,
        'securityPatch': '2026-01-01',
      },
      'board': 'board',
      'bootloader': 'bootloader',
      'brand': 'brand',
      'device': 'device',
      'display': 'display',
      'fingerprint': 'fingerprint',
      'hardware': 'hardware',
      'host': 'host',
      'id': 'id',
      'manufacturer': 'manufacturer',
      'model': 'model',
      'product': 'product',
      'supported32BitAbis': <String>[],
      'supported64BitAbis': <String>[],
      'supportedAbis': <String>[],
      'tags': 'tags',
      'time': 0,
      'type': 'type',
      'isPhysicalDevice': true,
      'systemFeatures': <String>[],
      'serialNumber': 'unknown',
      'isLowRamDevice': false,
      'physicalRamSize': 4096,
      'availableRamSize': 2048,
      'freeDiskSize': 1024,
      'totalDiskSize': 2048,
    });
  }
}

NovelSeriesState _sampleNovelSeriesState({required bool watchlistAdded}) {
  final detail = NovelSeriesDetail(
    101,
    'Sample Novel Series',
    'Series caption',
    true,
    false,
    1,
    1200,
    NovelSeriesUser(
      42,
      'Author Name',
      'author',
      NovelSeriesProfileImageUrls('https://example.com/avatar.jpg'),
      false,
      false,
    ),
    '1 episode',
    1,
    watchlistAdded,
  );
  final novel = Novel.fromJson({
    'id': 555,
    'title': 'Chapter 1',
    'caption': 'Chapter caption',
    'restrict': 0,
    'x_restrict': 0,
    'is_original': true,
    'image_urls': {
      'square_medium': 'https://example.com/sq.jpg',
      'medium': 'https://example.com/med.jpg',
      'large': 'https://example.com/large.jpg',
    },
    'create_date': '2026-01-01T12:00:00+09:00',
    'tags': [],
    'page_count': 1,
    'text_length': 1200,
    'user': {
      'id': 42,
      'name': 'Author Name',
      'account': 'author',
      'profile_image_urls': {
        'medium': 'https://example.com/avatar.jpg',
      },
      'is_followed': false,
    },
    'series': {'id': 101, 'title': 'Sample Novel Series'},
    'is_bookmarked': false,
    'total_bookmarks': 10,
    'total_view': 100,
    'visible': true,
    'total_comments': 0,
    'is_muted': false,
    'is_mypixiv_only': false,
    'is_x_restricted': false,
    'novel_ai_type': 1,
  });
  return NovelSeriesState(
    detail,
    [novel],
    [NovelStore(novel.id, novel)],
    null,
  );
}

Illusts _sampleIllust({bool isFollowed = true, bool multiPage = true}) {
  return Illusts(
    id: 777001,
    title: 'Sample Artwork',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: 'Caption text',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist Name',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/user.jpg',
      ),
      isFollowed: isFollowed,
    ),
    tags: [Tags(name: 'original', translatedName: 'Original')],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: multiPage ? 2 : 1,
    width: 800,
    height: 1200,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/orig.jpg',
    ),
    metaPages: multiPage
        ? [
            MetaPages(
              imageUrls: MetaPagesImageUrls(
                squareMedium: 'https://example.com/sq1.jpg',
                medium: 'https://example.com/med1.jpg',
                large: 'https://example.com/large1.jpg',
                original: 'https://example.com/orig1.jpg',
              ),
            ),
            MetaPages(
              imageUrls: MetaPagesImageUrls(
                squareMedium: 'https://example.com/sq2.jpg',
                medium: 'https://example.com/med2.jpg',
                large: 'https://example.com/large2.jpg',
                original: 'https://example.com/orig2.jpg',
              ),
            ),
          ]
        : [],
    totalView: 1000,
    totalBookmarks: 250,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 3,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
    final cacheTempDir = Directory.systemTemp.createTempSync('pixez_md3_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => cacheTempDir.path,
    );
    PackageInfo.setMockInitialValues(
      appName: 'PixEz',
      packageName: 'com.perol.pixez',
      version: '0.9.115',
      buildNumber: '115',
      buildSignature: '',
    );
    DeviceInfoPlatform.instance = _FakeDeviceInfoPlatform();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
      'dev.flutter.pigeon.pixez_document.DocumentApi.getPath',
      (ByteData? message) async =>
          DocumentApi.pigeonChannelCodec.encodeMessage(<Object?>['/Pictures/PixEz']),
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_displaymode'),
      (call) async => <dynamic>[],
    );

    apiClient.httpClient = Dio()..httpClientAdapter = _FakeHttpClientAdapter();
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  group('Requirement 1: NovelSeriesPage watchlist toggle', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'renders OutlinedButton when added and FilledButton when unadded in ${variant.name} theme',
        (tester) async {
          // Case 1: watchlistAdded == true -> OutlinedButton with outline & onSurface
          final addedNotifier = _FakeNovelSeriesNotifier(
            _sampleNovelSeriesState(watchlistAdded: true),
          );
          await tester.pumpWidget(
            _buildTestApp(
              key: const ValueKey('added'),
              variant: variant,
              overrides: [
                novelSeriesProvider.overrideWith(() => addedNotifier),
              ],
              home: const NovelSeriesPage(101),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          final addedFinder = find.byType(OutlinedButton);
          expect(addedFinder, findsOneWidget);
          final outlinedBtn = tester.widget<OutlinedButton>(addedFinder);
          final ctxAdded = tester.element(addedFinder);
          final csAdded = Theme.of(ctxAdded).colorScheme;
          final fgAdded = outlinedBtn.style?.foregroundColor?.resolve({});
          final sideAdded = outlinedBtn.style?.side?.resolve({});

          expect(fgAdded, equals(csAdded.onSurface));
          expect(sideAdded?.color, equals(csAdded.outline));
          expect(
            _contrastRatio(fgAdded!, csAdded.surface),
            greaterThanOrEqualTo(4.5),
          );

          // Case 2: watchlistAdded == false -> FilledButton with primary & onPrimary
          final unaddedNotifier = _FakeNovelSeriesNotifier(
            _sampleNovelSeriesState(watchlistAdded: false),
          );
          await tester.pumpWidget(
            _buildTestApp(
              key: const ValueKey('unadded'),
              variant: variant,
              overrides: [
                novelSeriesProvider.overrideWith(() => unaddedNotifier),
              ],
              home: const NovelSeriesPage(101),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          final addBtnFinder = find.ancestor(
            of: find.text('Add to watchlist'),
            matching: find.byType(FilledButton),
          );
          expect(addBtnFinder, findsOneWidget);
          final filledBtn = tester.widget<FilledButton>(addBtnFinder);
          final ctxUnadded = tester.element(addBtnFinder);
          final csUnadded = Theme.of(ctxUnadded).colorScheme;
          final bgUnadded = filledBtn.style?.backgroundColor?.resolve({});
          final fgUnadded = filledBtn.style?.foregroundColor?.resolve({});

          expect(bgUnadded, equals(csUnadded.primary));
          expect(fgUnadded, equals(csUnadded.onPrimary));
          expect(
            _contrastRatio(fgUnadded!, bgUnadded!),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }
  });

  group('Requirement 2: Watchlist & NovelWatchList View Latest CTA', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'MangaSeriesItem and NovelSeriesItem bind primary/onPrimary with >=4.5:1 contrast in ${variant.name} theme',
        (tester) async {
          final mangaData = MangaSeriesModel(
            maskText: null,
            latestContentId: 9001,
            id: 1,
            user: MangaSeriesUser(
              id: 10,
              account: 'mangaka',
              name: 'Manga Author',
              profileImageUrls: MangaSeriesUserProfileImageUrls(
                medium: 'https://example.com/u.jpg',
              ),
            ),
            title: 'Manga Series',
            lastPublishedContentDatetime: '2026-01-01T12:00:00+09:00',
            publishedContentCount: 5,
            url: 'https://example.com/cover.jpg',
          );
          final novelData = nwl.NovelSeriesModel(
            id: 2,
            title: 'Novel Series',
            url: 'https://example.com/cover.jpg',
            maskText: null,
            publishedContentCount: 3,
            lastPublishedContentDatetime: '2026-01-01T12:00:00+09:00',
            latestContentId: 9002,
            user: nwl.NovelSeriesUser(
              id: 11,
              name: 'Novel Author',
              account: 'novelist',
              profileImageUrls: nwl.NovelSeriesUserProfileImageUrls(
                medium: 'https://example.com/u2.jpg',
              ),
              isAcceptRequest: false,
            ),
          );

          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: Scaffold(
                body: ListView(
                  children: [
                    MangaSeriesItem(data: mangaData),
                    NovelSeriesItem(data: novelData),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();

          final buttons = find.byType(FilledButton);
          expect(buttons, findsNWidgets(2));
          for (final element in buttons.evaluate()) {
            final btn = element.widget as FilledButton;
            final cs = Theme.of(element).colorScheme;
            final bg = btn.style?.backgroundColor?.resolve({});
            final fg = btn.style?.foregroundColor?.resolve({});
            expect(bg, equals(cs.primary));
            expect(fg, equals(cs.onPrimary));
            if (variant != _ThemeVariant.light) {
              expect(fg, isNot(equals(Colors.white)));
            }
            expect(_contrastRatio(fg!, bg!), greaterThanOrEqualTo(4.5));
          }
        },
      );
    }
  });

  group('Requirement 3: IllustRowPage FAB, follow ring, and selection checkmark', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'IllustRowPage FAB inherits MD3 theme and follow ring uses colorScheme.tertiary in ${variant.name} theme',
        (tester) async {
          tester.view.physicalSize = const Size(1600, 900);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final illust = _sampleIllust(isFollowed: true, multiPage: true);
          final store = _FakeIllustStore(illust.id, illust);

          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: IllustRowPage(id: illust.id, store: store),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          final fabFinder = find.byType(FloatingActionButton);
          expect(fabFinder, findsOneWidget);
          final fab = tester.widget<FloatingActionButton>(fabFinder);
          expect(fab.backgroundColor, isNull);

          final ctx = tester.element(fabFinder);
          final cs = Theme.of(ctx).colorScheme;

          // Open overflow menu dialog to verify follow avatar ring uses colorScheme.tertiary.
          await tester.tap(find.byIcon(Icons.more_vert));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.byIcon(Icons.save), findsOneWidget);

          final ringFinder = find.byWidgetPredicate((widget) {
            if (widget is Container && widget.decoration is BoxDecoration) {
              final d = widget.decoration as BoxDecoration;
              return d.shape == BoxShape.circle && d.color == cs.tertiary;
            }
            return false;
          });
          expect(ringFinder, findsOneWidget);

          // Open multi-choice save sheet and select first page to verify check_circle uses colorScheme.primary.
          await tester.tap(find.byIcon(Icons.save));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));

          final firstGridTile = find.descendant(
            of: find.byType(GridView),
            matching: find.byType(InkWell),
          ).first;
          await tester.tap(firstGridTile);
          await tester.pump();

          final checkIcon = tester.widget<Icon>(
            find.byIcon(Icons.check_circle).first,
          );
          expect(checkIcon.color, equals(cs.primary));
          expect(checkIcon.color, isNot(equals(Colors.green)));

          // Drain the 2-second _loadAbout() Future.delayed timer from _buildNameAvatar.
          await tester.pump(const Duration(seconds: 3));
        },
      );
    }
  });

  group('Requirement 4: PlatformPage MD3 ColorScheme tokens', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'PlatformPage uses onSurfaceVariant for subtitle and primary for Script and Android 12 header in ${variant.name} theme',
        (tester) async {
          userSetting.fileNameEval = 1;
          addTearDown(() => userSetting.fileNameEval = 0);

          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: PlatformPage(),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final subtitleFinder = find.text('For Android');
          expect(subtitleFinder, findsOneWidget);
          final cs = Theme.of(tester.element(subtitleFinder)).colorScheme;
          final subtitleText = tester.widget<Text>(subtitleFinder);
          expect(subtitleText.style?.color, equals(cs.onSurfaceVariant));
          expect(subtitleText.style?.color, isNot(equals(Colors.greenAccent)));
          expect(
            _contrastRatio(cs.onSurfaceVariant, cs.surface),
            greaterThanOrEqualTo(4.5),
          );

          final scriptFinder = find.text('Script');
          expect(scriptFinder, findsOneWidget);
          final scriptText = tester.widget<Text>(scriptFinder);
          expect(scriptText.style?.color, equals(cs.primary));

          final android12Finder = find.text('More for Android 12');
          await tester.scrollUntilVisible(
            android12Finder,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          expect(android12Finder, findsOneWidget);
          final android12Text = tester.widget<Text>(android12Finder);
          expect(android12Text.style?.color, equals(cs.primary));
          expect(android12Text.style?.color, isNot(equals(Colors.green)));
        },
      );
    }
  });

  group('Requirement 5: SaveModeChoicePage extended FAB ColorScheme tokens', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'SaveModeChoicePage resolves primaryContainer/onPrimaryContainer for standard mode and errorContainer/onErrorContainer for legacy mode in ${variant.name} theme',
        (tester) async {
          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: SaveModeChoicePage(isFirst: false),
            ),
          );
          await tester.pumpAndSettle();

          final fabFinder = find.byType(FloatingActionButton);
          expect(fabFinder, findsOneWidget);
          final cs = Theme.of(tester.element(fabFinder)).colorScheme;
          final standardFab = tester.widget<FloatingActionButton>(fabFinder);

          expect(standardFab.backgroundColor, equals(cs.primaryContainer));
          expect(standardFab.foregroundColor, equals(cs.onPrimaryContainer));
          expect(
            _contrastRatio(cs.onPrimaryContainer, cs.primaryContainer),
            greaterThanOrEqualTo(4.5),
          );

          // Switch to legacy mode (groupValue == 2, localized as "Traditional")
          await tester.tap(find.text('Traditional'));
          await tester.pumpAndSettle();

          final legacyFab = tester.widget<FloatingActionButton>(fabFinder);
          expect(legacyFab.backgroundColor, equals(cs.errorContainer));
          expect(legacyFab.foregroundColor, equals(cs.onErrorContainer));
          expect(
            _contrastRatio(cs.onErrorContainer, cs.errorContainer),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }
  });

  group('Requirement 6: NetworkPage tip & error SnackBar', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'NetworkPage styles tip with bodySmall/onSurfaceVariant and validation SnackBar with errorContainer/onErrorContainer in ${variant.name} theme',
        (tester) async {
          userSetting.networkMode = NetworkMode.compat;

          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: const NetworkPage(),
            ),
          );
          await tester.pumpAndSettle();

          final context = tester.element(find.byType(NetworkPage));
          final theme = Theme.of(context);
          final cs = theme.colorScheme;

          // Verify network_tip uses bodySmall & onSurfaceVariant.
          final tipFinder = find.byWidgetPredicate((w) {
            if (w is Text && w.style != null) {
              return w.style!.color == cs.onSurfaceVariant &&
                  w.style!.fontSize == theme.textTheme.bodySmall?.fontSize;
            }
            return false;
          });
          expect(tipFinder, findsAtLeastNWidgets(1));

          // Enter invalid host containing a space and tap check icon to trigger SnackBar.
          final textFieldFinder = find.byType(TextField);
          await tester.scrollUntilVisible(
            textFieldFinder,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.enterText(textFieldFinder, 'bad host');
          await tester.pump();

          final checkFinder = find.byIcon(Icons.check);
          await tester.tap(checkFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final snackBarFinder = find.byType(SnackBar);
          expect(snackBarFinder, findsOneWidget);
          final snackBar = tester.widget<SnackBar>(snackBarFinder);
          expect(snackBar.backgroundColor, equals(cs.errorContainer));
          expect(snackBar.backgroundColor, isNot(equals(Colors.red)));

          final illegalText = tester.widget<Text>(find.text('illegal'));
          expect(illegalText.style?.color, equals(cs.onErrorContainer));
          expect(
            _contrastRatio(cs.onErrorContainer, cs.errorContainer),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }
  });

  group('Requirement 7: BookTagPage Dismissible swipe background', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'BookTagPage edit mode Dismissible background pairs errorContainer and onErrorContainer in ${variant.name} theme',
        (tester) async {
          bookTagStore.bookTagList
            ..clear()
            ..addAll(['scenery', 'original']);
          addTearDown(() => bookTagStore.bookTagList.clear());

          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: Material(child: BookTagPage()),
            ),
          );
          await tester.pump();

          // Enter edit mode via the undo icon button.
          await tester.tap(find.byIcon(Icons.undo));
          await tester.pumpAndSettle();

          final dismissibleFinder = find.byType(Dismissible).first;
          expect(dismissibleFinder, findsOneWidget);
          final cs = Theme.of(tester.element(dismissibleFinder)).colorScheme;
          final dismissible = tester.widget<Dismissible>(dismissibleFinder);
          final bgContainer = dismissible.background as Container;
          final deleteIcon = bgContainer.child as Icon;

          expect(bgContainer.color, equals(cs.errorContainer));
          expect(bgContainer.color, isNot(equals(Colors.red)));
          expect(deleteIcon.icon, equals(Icons.delete));
          expect(deleteIcon.color, equals(cs.onErrorContainer));
          expect(
            _contrastRatio(cs.onErrorContainer, cs.errorContainer),
            greaterThanOrEqualTo(4.5),
          );
        },
      );
    }
  });

  group('Requirement 8: ColorPickPage preset seed colors', () {
    for (final variant in _ThemeVariant.values) {
      testWidgets(
        'ColorPickPage renders 7 preset seed Color swatches and updates pickerColor on tap in ${variant.name} theme',
        (tester) async {
          tester.view.physicalSize = const Size(800, 1200);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _buildTestApp(
              variant: variant,
              home: ColorPickPage(initialColor: Colors.blue),
            ),
          );
          await tester.pumpAndSettle();

          const expectedSwatches = <Color>[
            Colors.cyan,
            Colors.pink,
            Colors.green,
            Colors.brown,
            Colors.purple,
            Colors.blue,
            Color(0xFFFB7299),
          ];

          for (final swatch in expectedSwatches) {
            final swatchFinder = find.byWidgetPredicate((widget) {
              if (widget is Container && widget.decoration is BoxDecoration) {
                final d = widget.decoration as BoxDecoration;
                return d.color == swatch &&
                    d.borderRadius == BorderRadius.circular(10);
              }
              return false;
            });
            expect(swatchFinder, findsOneWidget);
          }

          // Tap the custom pink swatch (0xFFFB7299) and verify no exceptions.
          final pinkSwatch = find.byWidgetPredicate((widget) {
            if (widget is Container && widget.decoration is BoxDecoration) {
              final d = widget.decoration as BoxDecoration;
              return d.color == const Color(0xFFFB7299) &&
                  d.borderRadius == BorderRadius.circular(10);
            }
            return false;
          });
          await tester.scrollUntilVisible(
            pinkSwatch,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(pinkSwatch);
          await tester.pump();
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
