import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_badge.dart';
import 'package:pixez/component/new_version_chip.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/component/spotlight_card.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' show AccountPersist;
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/hello/new/illust/new_illust_page.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/hello/recom/recom_manga_page.dart';
import 'package:pixez/page/hello/recom/recom_spotlight_page.dart';
import 'package:pixez/page/hello/recom/recom_user_page.dart';
import 'package:pixez/page/hello/recom/recom_user_road.dart';
import 'package:pixez/page/hello/recom/recom_user_store.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

typedef _MockHandler = Future<ResponseBody> Function(RequestOptions options);

class _FlexibleMockAdapter implements HttpClientAdapter {
  _MockHandler? handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (handler != null) {
      return handler!(options);
    }
    return _jsonResponse({'illusts': [], 'user_previews': [], 'spotlight_articles': []});
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

Widget _wrapApp(
  Widget child, {
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  bool wrapInScaffold = true,
}) {
  return ProviderScope(
    child: MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: brightness,
        ),
      ),
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: widget!,
      ),
      home: wrapInScaffold ? Scaffold(body: child) : child,
    ),
  );
}

Map<String, dynamic> _illustJson({
  int id = 1001,
  String title = 'Test Illustration',
  String type = 'illust',
  int illustAIType = 1,
}) {
  return {
    'id': id,
    'title': title,
    'type': type,
    'image_urls': {
      'square_medium': 'https://example.com/sq.jpg',
      'medium': 'https://example.com/m.jpg',
      'large': 'https://example.com/l.jpg',
    },
    'caption': '',
    'restrict': 0,
    'user': {
      'id': 42,
      'name': 'Artist 42',
      'account': 'artist_42',
      'profile_image_urls': {'medium': 'https://example.com/p.jpg'},
      'is_followed': false,
    },
    'tags': [
      {'name': 'landscape', 'translated_name': 'Landscape'},
    ],
    'tools': [],
    'create_date': '2026-01-01T00:00:00+09:00',
    'page_count': 1,
    'width': 800,
    'height': 1000,
    'sanity_level': 2,
    'x_restrict': 0,
    'meta_single_page': {'original_image_url': 'https://example.com/o.jpg'},
    'meta_pages': [],
    'total_view': 100,
    'total_bookmarks': 50,
    'total_comments': 0,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'illust_ai_type': illustAIType,
  };
}

Illusts _makeIllust({
  int id = 1001,
  String title = 'Sample Artwork',
  String type = 'illust',
  int illustAIType = 1,
  List<MetaPages>? metaPages,
  IllustSeries? series,
}) {
  return Illusts(
    id: id,
    title: title,
    type: type,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist 42',
      account: 'artist_42',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/p.jpg'),
      isFollowed: false,
    ),
    tags: [Tags(name: 'landscape', translatedName: 'Landscape')],
    tools: [],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: metaPages?.length ?? 1,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/o.jpg',
    ),
    metaPages: metaPages ?? [],
    totalView: 100,
    totalBookmarks: 50,
    totalComments: 0,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: illustAIType,
    series: series,
  );
}

UserPreviews _makeUserPreview({int id = 10, String name = 'Creator 10'}) {
  return UserPreviews(
    user: User(
      id: id,
      name: name,
      account: 'creator_$id',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u$id.jpg'),
      isFollowed: false,
    ),
    illusts: [],
    novels: [],
    is_muted: false,
  );
}

void main() {
  final mockAdapter = _FlexibleMockAdapter();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      return Directory.systemTemp.path;
    });
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    PixivCacheManager.initialize(
      Dio()..httpClientAdapter = mockAdapter,
    );
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = mockAdapter;
  });

  setUp(() {
    mockAdapter.handler = null;
  });

  group('IllustCard MD3 & accessibility fixes', () {
    testWidgets(
      'renders AI and multi-page Md3Badge with inverseSurface/onInverseSurface (>= 4.5:1 contrast) and 48dp InkWell series link',
      (WidgetTester tester) async {
        userSetting.hIsNotAllow = false;
        userSetting.feedAIBadge = true;

        final illust = _makeIllust(
          illustAIType: 2,
          metaPages: [
            MetaPages(
              imageUrls: MetaPagesImageUrls(
                squareMedium: 'https://example.com/1s.jpg',
                medium: 'https://example.com/1m.jpg',
                large: 'https://example.com/1l.jpg',
                original: 'https://example.com/1o.jpg',
              ),
            ),
            MetaPages(
              imageUrls: MetaPagesImageUrls(
                squareMedium: 'https://example.com/2s.jpg',
                medium: 'https://example.com/2m.jpg',
                large: 'https://example.com/2l.jpg',
                original: 'https://example.com/2o.jpg',
              ),
            ),
          ],
          series: IllustSeries(id: 77, title: 'My Great Series'),
        );
        final store = IllustStore(illust.id, illust);
        final lightingStore = LightingStore(
          ApiForceSource(
            futureGet: (_) async => Response(requestOptions: RequestOptions()),
          ),
        );

        for (final brightness in [Brightness.light, Brightness.dark]) {
          await tester.pumpWidget(
            _wrapApp(
              SizedBox(
                width: 220,
                child: IllustCard(store: store, lightingStore: lightingStore),
              ),
              brightness: brightness,
            ),
          );
          await tester.pump();

          final badges = tester.widgetList<Md3Badge>(find.byType(Md3Badge)).toList();
          expect(badges.length, 2);
          expect(badges.map((b) => b.label), containsAll(['AI', '2']));

          final context = tester.element(find.byType(IllustCard));
          final colorScheme = Theme.of(context).colorScheme;
          for (final badge in badges) {
            expect(badge.backgroundColor, colorScheme.inverseSurface);
            expect(badge.foregroundColor, colorScheme.onInverseSurface);
            expect(
              _contrastRatio(badge.backgroundColor!, badge.foregroundColor!),
              greaterThanOrEqualTo(4.5),
            );
          }

          final seriesTextFinder = find.text('My Great Series');
          expect(seriesTextFinder, findsOneWidget);
          final seriesInkWellFinder = find.ancestor(
            of: seriesTextFinder,
            matching: find.byType(InkWell),
          );
          expect(seriesInkWellFinder, findsWidgets);
          final seriesSize = tester.getSize(seriesInkWellFinder.first);
          expect(seriesSize.height, greaterThanOrEqualTo(48.0));
        }
      },
    );

    testWidgets(
      'handles dismissing long-press save confirmation dialog without null error',
      (WidgetTester tester) async {
        userSetting.hIsNotAllow = false;
        userSetting.longPressSaveConfirm = true;
        addTearDown(() {
          userSetting.longPressSaveConfirm = false;
        });

        final illust = _makeIllust(title: 'Dismissable Save Art');
        final store = IllustStore(illust.id, illust);
        final lightingStore = LightingStore(
          ApiForceSource(
            futureGet: (_) async => Response(requestOptions: RequestOptions()),
          ),
        );

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 220,
              child: IllustCard(store: store, lightingStore: lightingStore),
            ),
          ),
        );
        await tester.pump();

        await tester.longPress(find.byType(IllustCard));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AlertDialog), findsOneWidget);

        // Dismiss by tapping outside the barrier (returns null)
        await tester.tapAt(const Offset(5, 5));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 15));
      },
    );
  });

  group('SpotlightCard MD3 fixes', () {
    testWidgets(
      'uses surfaceContainerLow, InkWell, and Card with Clip.antiAlias and 12dp rounded corners',
      (WidgetTester tester) async {
        final article = SpotlightArticle(
          id: 1,
          title: 'Spotlight Title',
          pureTitle: 'Pure Title',
          thumbnail: 'https://example.com/thumb.jpg',
          articleUrl: 'https://www.pixivision.net/en/a/1',
          publishDate: DateTime(2026, 1, 1),
        );

        await tester.pumpWidget(
          _wrapApp(
            Center(
              child: SizedBox(
                width: 180,
                child: SpotlightCard(spotlight: article),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.ancestor(
            of: find.byType(Card),
            matching: find.byType(InkWell),
          ),
          findsOneWidget,
        );

        final card = tester.widget<Card>(find.byType(Card));
        expect(card.clipBehavior, Clip.antiAlias);
        expect(
          card.shape,
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
        );

        final context = tester.element(find.byType(SpotlightCard));
        final expectedBg = Theme.of(context).colorScheme.surfaceContainerLow;
        final hasSurfaceContainerLow = tester
            .widgetList<Ink>(find.byType(Ink))
            .any((ink) =>
                ink.decoration is BoxDecoration &&
                (ink.decoration as BoxDecoration).color == expectedBg);
        expect(hasSurfaceContainerLow, isTrue);
      },
    );
  });

  group('NewVersionChip MD3 fixes', () {
    testWidgets(
      'uses colorScheme.error and colorScheme.onError tokens with localized text',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapApp(const Center(child: NewVersionChip()), locale: const Locale('en')),
        );
        await tester.pump();

        final badge = tester.widget<Md3Badge>(find.byType(Md3Badge));
        final context = tester.element(find.byType(NewVersionChip));
        final colorScheme = Theme.of(context).colorScheme;
        expect(badge.label, 'New');
        expect(badge.backgroundColor, colorScheme.error);
        expect(badge.foregroundColor, colorScheme.onError);

        await tester.pumpWidget(
          _wrapApp(const Center(child: NewVersionChip()), locale: const Locale('zh')),
        );
        await tester.pump();
        final zhBadge = tester.widget<Md3Badge>(find.byType(Md3Badge));
        expect(zhBadge.label, '新');
      },
    );
  });

  group('Recommendation feeds MD3 fixes', () {
    testWidgets(
      'RecomUserRoad rebuilds reactively via Observer, shows localized label and chevron, and uses radius 20 avatars',
      (WidgetTester tester) async {
        final store = RecomUserStore(null);

        await tester.pumpWidget(
          _wrapApp(
            SizedBox(
              width: 320,
              child: RecomUserRoad(recomUserStore: store),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Creators'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right), findsOneWidget);
        expect(find.byType(CircleAvatar), findsNothing);

        store.users.add(_makeUserPreview(id: 1, name: 'Reactive Creator'));
        await tester.pump();

        final avatarFinder = find.byType(CircleAvatar);
        expect(avatarFinder, findsOneWidget);
        final avatar = tester.widget<CircleAvatar>(avatarFinder);
        expect(avatar.radius, 20.0);
      },
    );

    testWidgets(
      'RecomUserPage renders AppLoadingView, AppErrorView with retry, and AppEmptyView',
      (WidgetTester tester) async {
        final store = RecomUserStore(null);
        store.isLoading = true;

        await tester.pumpWidget(
          _wrapApp(RecomUserPage(recomUserStore: store), wrapInScaffold: false),
        );
        await tester.pump();
        expect(find.byType(AppLoadingView), findsOneWidget);

        store.isLoading = false;
        store.error = Exception('Network timeout');
        await tester.pump();
        expect(find.byType(AppErrorView), findsOneWidget);

        store.error = null;
        store.hasLoaded = true;
        await tester.pump();
        expect(find.byType(AppEmptyView), findsOneWidget);
      },
    );

    testWidgets(
      'RecomSpolightPage removes dead NestedScrollView, passes store to RecomUserRoad, and renders AppErrorView instead of ":("',
      (WidgetTester tester) async {
        final calledPaths = <String>[];
        mockAdapter.handler = (options) async {
          calledPaths.add(options.path);
          if (options.path.contains('illust/recommended')) {
            throw DioException(
              requestOptions: options,
              message: 'Network error',
            );
          }
          if (options.path.contains('spotlight')) {
            return _jsonResponse({
              'spotlight_articles': [
                {
                  'id': 1,
                  'title': 'Bright Spotlight',
                  'pure_title': 'Bright',
                  'thumbnail': 'https://example.com/spot.jpg',
                  'article_url': 'https://www.pixivision.net/en/a/1',
                  'publish_date': '2026-01-01',
                  'category': 'illustration',
                  'subcategory_label': 'Illust',
                },
              ],
            });
          }
          return _jsonResponse({'user_previews': []});
        };

        await tester.pumpWidget(_wrapApp(RecomSpolightPage()));
        await tester.pump();
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }

        expect(find.byType(NestedScrollView), findsNothing);
        expect(find.text(':('), findsNothing);
        expect(calledPaths, isNotEmpty);
        expect(find.byType(AppErrorView, skipOffstage: false), findsOneWidget);

        final userRoad = tester.widget<RecomUserRoad>(find.byType(RecomUserRoad));
        expect(userRoad.recomUserStore, isNotNull);

        final spotlightCard = tester.widget<Card>(find.byType(Card).first);
        expect(spotlightCard.clipBehavior, Clip.antiAlias);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 15));
      },
    );

    testWidgets(
      'RecomMangaPage localizes title, renders AppEmptyView/AppErrorView/IllustCard, and disposes cleanly',
      (WidgetTester tester) async {
        mockAdapter.handler = (options) async {
          return _jsonResponse({
            'illusts': [_illustJson(id: 505, title: 'Sample Manga', type: 'manga')],
          });
        };

        await tester.pumpWidget(
          _wrapApp(const RecomMangaPage(), wrapInScaffold: false),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Manga'), findsOneWidget);
        expect(find.byType(IllustCard), findsOneWidget);

        // Unmount to verify EasyRefreshController disposes cleanly without error
        await tester.pumpWidget(_wrapApp(const SizedBox.shrink()));
        await tester.pump(const Duration(seconds: 15));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('RankPage MD3 & choice mode fixes', () {
    testWidgets(
      'adds tooltips, uses Icons.tune, wraps choice mode in Scaffold, pre-populates selections, and Cancel preserves saved tabs',
      (WidgetTester tester) async {
        await Prefer.setStringList('mode_list', ['day', 'week']);

        await tester.pumpWidget(_wrapApp(RankPage(), wrapInScaffold: false));
        await tester.pump();

        // Uses Icons.tune instead of Icons.undo
        expect(find.byIcon(Icons.undo), findsNothing);
        expect(find.byIcon(Icons.tune), findsOneWidget);
        expect(find.byIcon(Icons.date_range), findsOneWidget);

        final tuneButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.tune),
            matching: find.byType(IconButton),
          ),
        );
        expect(tuneButton.tooltip, 'Customize tabs');

        final dateButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.date_range),
            matching: find.byType(IconButton),
          ),
        );
        expect(dateButton.tooltip, 'Select date');

        // Enter choice mode without clearing saved tabs
        await tester.tap(find.byIcon(Icons.tune));
        await tester.pumpAndSettle();

        expect(find.byType(Scaffold), findsOneWidget);
        final saveButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.save),
            matching: find.byType(IconButton),
          ),
        );
        expect(saveButton.tooltip, 'Save');

        final cancelButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.close),
            matching: find.byType(IconButton),
          ),
        );
        expect(cancelButton.tooltip, 'Cancel');

        // Pre-populated selections should match 'day' (Daily) and 'week' (Weekly)
        final selectedChips = tester
            .widgetList<FilterChip>(find.byType(FilterChip))
            .where((c) => c.selected)
            .map((c) => (c.label as Text).data)
            .toList();
        expect(selectedChips, containsAll(['Daily', 'Weekly']));

        // Tap Cancel and verify saved tabs are preserved
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        expect(find.byType(TabBar), findsOneWidget);
        expect(find.text('Daily'), findsOneWidget);
        expect(find.text('Weekly'), findsOneWidget);
      },
    );
  });

  group('NewPage & NewIllustPage MD3 fixes', () {
    testWidgets(
      'NewPage AppBar account avatar has >= 48x48dp target and outlineVariant border',
      (WidgetTester tester) async {
        final previousAccount = accountStore.now;
        accountStore.now = AccountPersist(
          id: 1,
          userId: '12345',
          userImage: 'https://example.com/avatar.jpg',
          accessToken: 'tok',
          refreshToken: 'ref',
          deviceToken: 'dev',
          passWord: '',
          name: 'Test User',
          account: 'test_user',
          mailAddress: 'test@example.com',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );
        addTearDown(() {
          accountStore.now = previousAccount;
        });

        await tester.pumpWidget(_wrapApp(const NewPage(), wrapInScaffold: false));
        await tester.pump();

        final accountButtonFinder = find.byTooltip('Account');
        expect(accountButtonFinder, findsOneWidget);
        final buttonSize = tester.getSize(accountButtonFinder);
        expect(buttonSize.width, greaterThanOrEqualTo(48.0));
        expect(buttonSize.height, greaterThanOrEqualTo(48.0));

        final context = tester.element(accountButtonFinder);
        final expectedBorderColor = Theme.of(context).colorScheme.outlineVariant;
        final borderContainerFinder = find.descendant(
          of: accountButtonFinder,
          matching: find.byWidgetPredicate((widget) {
            if (widget is Container && widget.decoration is BoxDecoration) {
              final box = widget.decoration as BoxDecoration;
              return box.border is Border &&
                  (box.border as Border).top.color == expectedBorderColor;
            }
            return false;
          }),
        );
        expect(borderContainerFinder, findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 15));
      },
    );

    testWidgets(
      'NewIllustPage places SortGroup in Material bar above Expanded LightingList without overlap at 200% text scale',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapApp(
            const NewIllustPage(),
            textScale: 2.0,
          ),
        );
        await tester.pump();

        final sortGroupFinder = find.byType(SortGroup);
        final lightingListFinder = find.byType(LightingList);
        expect(sortGroupFinder, findsOneWidget);
        expect(lightingListFinder, findsOneWidget);

        final sortGroupRect = tester.getRect(sortGroupFinder);
        final lightingListRect = tester.getRect(lightingListFinder);
        expect(
          sortGroupRect.bottom,
          lessThanOrEqualTo(lightingListRect.top),
          reason: 'SortGroup bar must sit strictly above LightingList with zero overlap at 200% text scale',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 15));
      },
    );
  });
}
