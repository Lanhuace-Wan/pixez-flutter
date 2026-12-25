import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/picture/illust_detail_body.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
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
      // 1x1 transparent PNG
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

    if (path.contains('/v3/illust/comments')) {
      body = {
        'total_comments': 1,
        'comments': [
          {
            'id': 501,
            'comment': 'Great artwork!',
            'date': '2026-01-01T12:00:00+09:00',
            'user': {
              'id': 9001,
              'name': 'CommenterWithAVeryLongDisplayName',
              'account': 'commenter',
              'profile_image_urls': {
                'medium': 'https://example.com/avatar.jpg',
              },
            },
            'has_replies': false,
          }
        ],
        'next_url': null,
      };
    } else if (path.contains('/v2/illust/bookmark/detail')) {
      body = {
        'bookmark_detail': {
          'is_bookmarked': false,
          'tags': [
            {'name': 'landscape', 'is_registered': false},
          ],
          'restrict': 'public',
        }
      };
    } else if (path.contains('/v1/search/illust')) {
      body = {
        'illusts': [],
        'next_url': null,
      };
    } else if (path.contains('/v1/illust/detail')) {
      body = {
        'illust': _sampleIllust().toJson(),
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

class _TrackingNavigatorObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushedRoutes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute != null) {
      pushedRoutes.add(route);
    }
    super.didPush(route, previousRoute);
  }
}

class _FakeIllustStore extends IllustStore {
  int starCalls = 0;
  int fetchCalls = 0;

  _FakeIllustStore(super.id, super.illusts);

  @override
  Future<bool> star({
    String restrict = 'public',
    List<String>? tags,
    bool force = false,
  }) async {
    starCalls++;
    state = state == 2 ? 0 : 2;
    isBookmark = state == 2;
    return true;
  }

  @override
  Future<void> fetch() async {
    fetchCalls++;
  }
}

Illusts _sampleIllust({
  String caption = '',
  bool withSeries = true,
}) {
  return Illusts(
    id: 123456,
    title: 'A Very Long Illustration Title For Narrow Card Testing',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: caption,
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist Name',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/user.jpg',
      ),
      isFollowed: false,
    ),
    tags: [
      Tags(name: 'original', translatedName: 'Original'),
      Tags(name: 'scenery', translatedName: 'Scenery'),
    ],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 1200,
    sanityLevel: 2,
    xRestrict: 0,
    series: withSeries ? IllustSeries(id: 77, title: 'My Series Title') : null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/orig.jpg',
    ),
    metaPages: [],
    totalView: 1000,
    totalBookmarks: 250,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 3,
  );
}

AccountPersist _sampleAccount({int isPremium = 1}) {
  return AccountPersist(
    id: 1,
    userId: '10001',
    userImage: 'https://example.com/user.jpg',
    accessToken: 'token',
    refreshToken: 'refresh',
    deviceToken: 'device',
    passWord: 'pw',
    name: 'TestUser',
    account: 'test_user',
    mailAddress: 'artist@example.com',
    isPremium: isPremium,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

Widget _buildTestApp({
  required Widget home,
  Brightness brightness = Brightness.light,
  NavigatorObserver? navigatorObserver,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: brightness,
      ),
    ),
    navigatorObservers: [
      if (navigatorObserver != null) navigatorObserver,
    ],
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    // Stub haptic feedback & path_provider channels so tests run cleanly.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null;
    });
    final cacheTempDir = Directory.systemTemp.createTempSync('pixez_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => cacheTempDir.path,
    );

    apiClient.httpClient = Dio()..httpClientAdapter = _FakeHttpClientAdapter();
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  group('Requirement 1: StarIcon and IllustCard', () {
    testWidgets(
      'StarIcon has 48x48dp hit box, uses ColorScheme.error, and handles tap & long-press in light and dark themes',
      (tester) async {
        for (final brightness in [Brightness.light, Brightness.dark]) {
          int tapCount = 0;
          int longPressCount = 0;

          await tester.pumpWidget(
            _buildTestApp(
              brightness: brightness,
              home: Scaffold(
                body: Center(
                  child: StarIcon(
                    state: 2,
                    onTap: () => tapCount++,
                    onLongPress: () => longPressCount++,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final starFinder = find.byType(StarIcon);
          final size = tester.getSize(starFinder);
          expect(size.width, greaterThanOrEqualTo(48.0));
          expect(size.height, greaterThanOrEqualTo(48.0));

          expect(
            find.descendant(of: starFinder, matching: find.byType(Material)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: starFinder, matching: find.byType(InkResponse)),
            findsOneWidget,
          );

          final icon = tester.widget<Icon>(
            find.descendant(of: starFinder, matching: find.byType(Icon)),
          );
          final context = tester.element(starFinder);
          expect(icon.color, equals(Theme.of(context).colorScheme.error));
          expect(icon.color, isNot(equals(Colors.red)));

          await tester.tap(starFinder);
          await tester.pump();
          expect(tapCount, 1);

          await tester.longPress(starFinder);
          await tester.pump();
          expect(longPressCount, 1);
        }
      },
    );

    testWidgets(
      'IllustCard StarIcon edge tap toggles bookmark without pushing detail route, long-press opens TagForIllustPage, and no overflow at 360dp 2-column width',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final observer = _TrackingNavigatorObserver();
        final store = _FakeIllustStore(123456, _sampleIllust());
        final lightingStore = LightingStore(
          ApiForceSource(
            futureGet: (_) async => Response(
              requestOptions: RequestOptions(path: ''),
              data: {'illusts': []},
            ),
          ),
        );

        await tester.pumpWidget(
          _buildTestApp(
            navigatorObserver: observer,
            home: Scaffold(
              body: SizedBox(
                width: 172,
                child: IllustCard(
                  store: store,
                  lightingStore: lightingStore,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final starFinder = find.byType(StarIcon);
        final rect = tester.getRect(starFinder);
        expect(rect.width, greaterThanOrEqualTo(48.0));
        expect(rect.height, greaterThanOrEqualTo(48.0));

        // Tap near top-left edge of StarIcon.
        await tester.tapAt(rect.topLeft + const Offset(2, 2));
        await tester.pump();
        expect(store.starCalls, 1);
        expect(store.state, 2);
        expect(observer.pushedRoutes, isEmpty);

        // Tap near bottom-right edge of StarIcon.
        await tester.tapAt(rect.bottomRight - const Offset(2, 2));
        await tester.pump();
        expect(store.starCalls, 2);
        expect(store.state, 0);
        expect(observer.pushedRoutes, isEmpty);

        // Long-press StarIcon opens TagForIllustPage modal bottom sheet.
        await tester.longPress(starFinder);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(TagForIllustPage), findsOneWidget);
      },
    );
  });

  group('Requirements 2 & 3: IllustDetailContent and IllustDetailBody', () {
    testWidgets(
      'IllustDetailContent renders >=48dp series TextButton, caption refresh IconButton, and padded ActionChip tags with long-press dialog',
      (tester) async {
        final illust = _sampleIllust(caption: '', withSeries: true);
        final store = _FakeIllustStore(illust.id, illust)
          ..captionFetchError = true;

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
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
        expect(tester.takeException(), isNull);

        // Series link is a TextButton with >= 48x48dp hit box.
        final seriesButtonFinder = find.ancestor(
          of: find.text('My Series Title'),
          matching: find.byType(TextButton),
        );
        expect(seriesButtonFinder, findsOneWidget);
        final seriesSize = tester.getSize(seriesButtonFinder);
        expect(seriesSize.width, greaterThanOrEqualTo(48.0));
        expect(seriesSize.height, greaterThanOrEqualTo(48.0));

        // Caption retry is an IconButton with >= 48x48dp hit box and tooltip.
        final refreshButtonFinder = find.ancestor(
          of: find.byIcon(Icons.refresh),
          matching: find.byType(IconButton),
        );
        expect(refreshButtonFinder, findsOneWidget);
        final refreshSize = tester.getSize(refreshButtonFinder);
        expect(refreshSize.width, greaterThanOrEqualTo(48.0));
        expect(refreshSize.height, greaterThanOrEqualTo(48.0));
        expect(
          tester.widget<IconButton>(refreshButtonFinder).tooltip,
          equals('Retry'),
        );
        await tester.tap(refreshButtonFinder);
        await tester.pump();
        expect(store.fetchCalls, 1);

        // Tag pills are M3 ActionChips with padded 48dp hit box.
        final chipFinder = find.byType(ActionChip);
        expect(chipFinder, findsNWidgets(2));
        final firstChipWidget = tester.widget<ActionChip>(chipFinder.first);
        expect(
          firstChipWidget.materialTapTargetSize,
          MaterialTapTargetSize.padded,
        );
        final chipSize = tester.getSize(chipFinder.first);
        expect(chipSize.width, greaterThanOrEqualTo(48.0));
        expect(chipSize.height, greaterThanOrEqualTo(48.0));
        final chipVisualSize = tester.getSize(
          find.descendant(
            of: chipFinder.first,
            matching: find.byType(Material),
          ),
        );
        expect(chipVisualSize.height, equals(32.0));

        // Long-pressing tag chip opens _longPressTag dialog.
        await tester.longPress(chipFinder.first);
        await tester.pumpAndSettle();
        expect(find.byType(SimpleDialog), findsOneWidget);
        expect(find.text('Mute'), findsOneWidget);
      },
    );

    testWidgets(
      'IllustDetailBody renders padded ActionChip tags with >=48dp hit box and long-press dialog',
      (tester) async {
        final illust = _sampleIllust(caption: 'Hello world');

        await tester.pumpWidget(
          _buildTestApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: IllustDetailBody(illust: illust),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final chipFinder = find.byType(ActionChip);
        expect(chipFinder, findsNWidgets(2));
        final firstChipWidget = tester.widget<ActionChip>(chipFinder.first);
        expect(
          firstChipWidget.materialTapTargetSize,
          MaterialTapTargetSize.padded,
        );
        final chipSize = tester.getSize(chipFinder.first);
        expect(chipSize.width, greaterThanOrEqualTo(48.0));
        expect(chipSize.height, greaterThanOrEqualTo(48.0));
        final chipVisualSize = tester.getSize(
          find.descendant(
            of: chipFinder.first,
            matching: find.byType(Material),
          ),
        );
        expect(chipVisualSize.height, equals(32.0));

        await tester.longPress(chipFinder.first);
        await tester.pumpAndSettle();
        expect(find.byType(SimpleDialog), findsOneWidget);
        expect(find.text('Mute'), findsOneWidget);
      },
    );
  });

  group('Requirement 4: ResultIllustList search toolbar', () {
    testWidgets(
      'All four search toolbar triggers are >=48x48dp and fit without overflow on a 360dp viewport',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        accountStore.now = _sampleAccount(isPremium: 1);

        await tester.pumpWidget(
          _buildTestApp(
            home: const Scaffold(
              body: ResultIllustList(
                word: 'very_long_search_query_for_360dp_viewport',
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);

        for (final iconData in [
          Icons.date_range,
          Icons.format_list_numbered,
          Icons.sort,
          Icons.filter_alt_outlined,
        ]) {
          final buttonFinder = find.ancestor(
            of: find.byIcon(iconData),
            matching: find.byType(IconButton),
          );
          expect(buttonFinder, findsOneWidget);
          final size = tester.getSize(buttonFinder);
          expect(size.width, greaterThanOrEqualTo(48.0));
          expect(size.height, greaterThanOrEqualTo(48.0));
        }
      },
    );
  });

  group('Requirement 5: CommentPage actions', () {
    testWidgets(
      'Comment reply TextButton and overflow IconButton are >=48x48dp with localized tooltips',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _buildTestApp(
            home: const CommentPage(id: 123456),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);

        final replyButtonFinder = find.ancestor(
          of: find.text('Reply'),
          matching: find.byType(TextButton),
        );
        expect(replyButtonFinder, findsOneWidget);
        final replySize = tester.getSize(replyButtonFinder);
        expect(replySize.width, greaterThanOrEqualTo(48.0));
        expect(replySize.height, greaterThanOrEqualTo(48.0));

        final replyTooltipFinder = find.ancestor(
          of: replyButtonFinder,
          matching: find.byType(Tooltip),
        );
        expect(
          tester.widget<Tooltip>(replyTooltipFinder.first).message,
          equals('Reply'),
        );

        final overflowButtonFinder = find.ancestor(
          of: find.byIcon(Icons.more_horiz),
          matching: find.byType(IconButton),
        );
        expect(overflowButtonFinder, findsOneWidget);
        final overflowSize = tester.getSize(overflowButtonFinder);
        expect(overflowSize.width, greaterThanOrEqualTo(48.0));
        expect(overflowSize.height, greaterThanOrEqualTo(48.0));
        expect(
          tester.widget<IconButton>(overflowButtonFinder).tooltip,
          equals('More'),
        );

        // Tapping Reply updates target reply name.
        await tester.tap(replyButtonFinder);
        await tester.pump();
        expect(
          find.text('Reply to CommenterWithAVeryLongDisplayName'),
          findsOneWidget,
        );

        // Tapping overflow opens moderation bottom sheet.
        await tester.tap(overflowButtonFinder);
        await tester.pumpAndSettle();
        expect(find.text('Mute'), findsOneWidget);
        expect(find.text('Report'), findsOneWidget);
      },
    );
  });

  group('Requirement 6: SettingPage email Reveal/Hide toggle', () {
    testWidgets(
      'Reveal/Hide TextButton has >=48dp touch target, toggles email visibility, and never opens AccountSelectPage',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        accountStore.now = _sampleAccount();
        final observer = _TrackingNavigatorObserver();

        await tester.pumpWidget(
          _buildTestApp(
            navigatorObserver: observer,
            home: const SettingPage(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull);

        expect(find.text('******@example.com'), findsOneWidget);
        expect(find.text('artist@example.com'), findsNothing);

        final revealButtonFinder = find.ancestor(
          of: find.text('Reveal'),
          matching: find.byType(TextButton),
        );
        expect(revealButtonFinder, findsOneWidget);
        final revealSize = tester.getSize(revealButtonFinder);
        expect(revealSize.width, greaterThanOrEqualTo(48.0));
        expect(revealSize.height, greaterThanOrEqualTo(48.0));

        // Tap Reveal -> shows email, changes to Hide, does NOT push AccountSelectPage.
        await tester.tap(revealButtonFinder);
        await tester.pump();
        expect(find.text('artist@example.com'), findsOneWidget);
        expect(find.text('Hide'), findsOneWidget);
        expect(observer.pushedRoutes, isEmpty);

        // Tap Hide -> hides email again, does NOT push AccountSelectPage.
        final hideButtonFinder = find.ancestor(
          of: find.text('Hide'),
          matching: find.byType(TextButton),
        );
        expect(hideButtonFinder, findsOneWidget);
        await tester.tap(hideButtonFinder);
        await tester.pump();
        expect(find.text('******@example.com'), findsOneWidget);
        expect(find.text('Reveal'), findsOneWidget);
        expect(observer.pushedRoutes, isEmpty);
      },
    );
  });
}
