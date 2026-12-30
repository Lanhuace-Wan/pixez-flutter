import 'dart:convert';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/padded_text_link.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/user_profile_header_sliver.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart'
    hide ImageUrls, ProfileImageUrls, User;
import 'package:pixez/models/novel_series_detail.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/page/user/user_store.dart';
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

    return ResponseBody.fromString(
      jsonEncode({
        'illusts': [],
        'novels': [],
        'user_previews': [],
        'next_url': null,
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _FakeNovelStore extends NovelStore {
  _FakeNovelStore(int id, Novel novel, NovelWebResponse webResponse)
      : super(id, novel) {
    novelTextResponse = webResponse;
  }

  @override
  Future<void> fetch() async {}
}

class _FakeUserStore extends UserStore {
  _FakeUserStore(int id, UserDetail detail) : super(id, detail, detail.user);

  @override
  Future<void> firstFetch() async {}
}

class _StubNovelSeriesNotifier extends NovelSeriesNotifier {
  final NovelSeriesState? _seededState;

  _StubNovelSeriesNotifier(this._seededState);

  @override
  NovelSeriesState? build() => _seededState;

  @override
  Future<void> fetch(int id) async {}

  @override
  Future<void> onLoadNext() async {}
}

Widget _wrapApp(
  Widget child, {
  bool wrapInScaffold = true,
  double textScale = 1.0,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    ),
    builder: (context, widget) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: widget!,
    ),
    home: wrapInScaffold ? Scaffold(body: child) : child,
  );
}

Illusts _makeIllust({
  int id = 1001,
  String title = 'Test Illustration',
  IllustSeries? series,
}) {
  return Illusts(
    id: id,
    title: title,
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: 'Sample caption',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist Name',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.jpg',
      ),
      isFollowed: false,
    ),
    tags: [
      Tags(name: 'original', translatedName: 'Original'),
    ],
    tools: const [],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/orig.jpg',
    ),
    metaPages: const [],
    totalView: 100,
    totalBookmarks: 50,
    totalComments: 0,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    series: series,
  );
}

Novel _makeNovel({
  int id = 555,
  String title = 'Starlight Chronicles',
  String authorName = 'Author Name',
}) {
  return Novel.fromJson({
    'id': id,
    'title': title,
    'caption': 'Sample novel caption',
    'restrict': 0,
    'x_restrict': 0,
    'is_original': true,
    'image_urls': {
      'square_medium': 'https://example.com/sq.jpg',
      'medium': 'https://example.com/med.jpg',
      'large': 'https://example.com/large.jpg',
    },
    'create_date': '2026-01-01T12:00:00+09:00',
    'tags': [
      {
        'name': 'Fantasy',
        'translated_name': 'Fantasy',
        'added_by_uploaded_user': false,
      },
    ],
    'page_count': 1,
    'text_length': 4200,
    'user': {
      'id': 42,
      'name': authorName,
      'account': 'author',
      'profile_image_urls': {
        'medium': 'https://example.com/avatar.jpg',
      },
      'is_followed': false,
    },
    'series': {'id': 101, 'title': 'Sample Novel Series'},
    'is_bookmarked': false,
    'total_bookmarks': 128,
    'total_view': 1000,
    'visible': true,
    'total_comments': 5,
    'is_muted': false,
    'is_mypixiv_only': false,
    'is_x_restricted': false,
    'novel_ai_type': 1,
  });
}

NovelWebResponse _makeNovelWebResponse() {
  return NovelWebResponse(
    id: '555',
    title: 'Starlight Chronicles',
    seriesId: '101',
    seriesTitle: 'Sample Novel Series',
    seriesIsWatched: false,
    userId: '42',
    coverUrl: 'https://example.com/cover.jpg',
    tags: const ['Fantasy'],
    caption: 'A cozy story.',
    cdate: '2026-01-15',
    rating: NovelRating(like: 100, bookmark: 128, view: 1000),
    text: 'Chapter one begins here.',
    marker: null,
    illusts: null,
    images: null,
    seriesNavigation: SeriesNavigation(prevNovel: null, nextNovel: null),
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

UserDetail _makeUserDetail() {
  return UserDetail.fromJson({
    'user': {
      'id': 42,
      'name': 'Profile Author',
      'account': 'profile_author',
      'profile_image_urls': {
        'medium': 'https://example.com/avatar.jpg',
      },
      'comment': 'Hello world',
      'is_followed': false,
    },
    'profile': {
      'webpage': '',
      'gender': '',
      'birth': '',
      'birth_day': '',
      'birth_year': 0,
      'region': '',
      'address_id': 0,
      'country_code': '',
      'job': '',
      'job_id': 0,
      'total_follow_users': 123,
      'total_mypixiv_users': 0,
      'total_illusts': 10,
      'total_manga': 0,
      'total_novels': 2,
      'total_illust_bookmarks_public': 5,
      'total_illust_series': 1,
      'total_novel_series': 1,
      'background_image_url': null,
      'twitter_account': '',
      'twitter_url': null,
      'pawoo_url': null,
      'is_premium': false,
      'is_using_custom_profile_image': true,
    },
    'profile_publicity': {
      'gender': 'public',
      'region': 'public',
      'birth_day': 'public',
      'birth_year': 'public',
      'job': 'public',
      'pawoo': false,
    },
    'workspace': {
      'pc': '',
      'monitor': '',
      'tool': '',
      'scanner': '',
      'tablet': '',
      'mouse': '',
      'printer': '',
      'desktop': '',
      'music': '',
      'desk': '',
      'chair': '',
      'comment': '',
      'workspace_image_url': null,
    },
  });
}

AccountPersist _makeAccount() {
  return AccountPersist(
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
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalApiAdapter;
  late Directory tempDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    tempDir = await Directory.systemTemp.createTemp('pixez_target_size_test_');
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });

    originalApiAdapter = apiClient.httpClient.httpClientAdapter;
    final fakeAdapter = _FakeHttpClientAdapter();
    apiClient.httpClient.httpClientAdapter = fakeAdapter;
    final imageDio = Dio()..httpClientAdapter = fakeAdapter;
    PixivCacheManager.initialize(imageDio);
  });

  tearDownAll(() async {
    apiClient.httpClient.httpClientAdapter = originalApiAdapter;
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PaddedTextLink shared component', () {
    testWidgets(
      'enforces >= 48x48 dp hit target in compact and standard density, passes androidTapTargetGuideline, and supports keyboard/tap activation',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          int compactTaps = 0;
          int standardTaps = 0;

          await tester.pumpWidget(
            _wrapApp(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PaddedTextLink(
                    text: 'A',
                    onPressed: () => compactTaps++,
                  ),
                  PaddedTextLink(
                    text: 'B',
                    visualDensity: VisualDensity.standard,
                    onPressed: () => standardTaps++,
                  ),
                ],
              ),
            ),
          );
          await tester.pump();

          final links = find.byType(PaddedTextLink);
          expect(links, findsNWidgets(2));

          final compactSize = tester.getSize(links.at(0));
          expect(compactSize.width, greaterThanOrEqualTo(48.0));
          expect(compactSize.height, greaterThanOrEqualTo(48.0));

          final standardSize = tester.getSize(links.at(1));
          expect(standardSize.width, greaterThanOrEqualTo(48.0));
          expect(standardSize.height, greaterThanOrEqualTo(48.0));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

          await tester.tap(links.at(0));
          await tester.pump();
          expect(compactTaps, 1);

          await tester.tap(links.at(1));
          await tester.pump();
          expect(standardTaps, 1);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(compactTaps + standardTaps, greaterThanOrEqualTo(3));
        } finally {
          handle.dispose();
        }
      },
    );
  });

  group('PainterAvatar target size decoupling', () {
    testWidgets(
      'keeps visual avatar at 26x26 dp while enforcing 48x48 dp InkResponse hit target, border, tooltip, and androidTapTargetGuideline',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          int taps = 0;
          await tester.pumpWidget(
            _wrapApp(
              Center(
                child: PainterAvatar(
                  url: 'https://example.com/avatar.jpg',
                  id: 42,
                  size: const Size(26, 26),
                  border: Border.all(color: Colors.blue, width: 1.0),
                  tooltip: 'Account',
                  semanticLabel: 'Account',
                  onTap: () => taps++,
                ),
              ),
            ),
          );
          await tester.pump();

          final avatarFinder = find.byType(PainterAvatar);
          final avatarSize = tester.getSize(avatarFinder);
          expect(avatarSize.width, greaterThanOrEqualTo(48.0));
          expect(avatarSize.height, greaterThanOrEqualTo(48.0));

          final imageFinder = find.descendant(
            of: avatarFinder,
            matching: find.byType(CachedNetworkImage),
          );
          final visualSize = tester.getSize(imageFinder);
          expect(visualSize.width, 26.0);
          expect(visualSize.height, 26.0);

          expect(find.byTooltip('Account'), findsOneWidget);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

          await tester.tap(avatarFinder);
          await tester.pump();
          expect(taps, 1);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'supports interactive: false opt-out for nested parent InkWell rows without double hit targets',
      (WidgetTester tester) async {
        int parentTaps = 0;
        await tester.pumpWidget(
          _wrapApp(
            Center(
              child: InkWell(
                onTap: () => parentTaps++,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      PainterAvatar(
                        url: 'https://example.com/avatar.jpg',
                        id: 42,
                        size: Size(32, 32),
                        interactive: false,
                      ),
                      SizedBox(width: 8),
                      Text('Author Row'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final avatarFinder = find.byType(PainterAvatar);
        expect(tester.getSize(avatarFinder), const Size(32, 32));
        expect(
          find.descendant(of: avatarFinder, matching: find.byType(InkResponse)),
          findsNothing,
        );

        await tester.tap(avatarFinder, warnIfMissed: false);
        await tester.pump();
        expect(parentTaps, 1);
      },
    );
  });

  group('Migrated text links and app bar avatars', () {
    testWidgets(
      'IllustCard series link uses PaddedTextLink >= 48x48 dp, meets androidTapTargetGuideline, and navigates to IllustSeriesPage',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          userSetting.hIsNotAllow = false;
          final illust = _makeIllust(
            series: IllustSeries(id: 77, title: 'Series Link Title'),
          );
          final store = IllustStore(illust.id, illust);
          final lightingStore = LightingStore(
            ApiForceSource(
              futureGet: (_) async => Response(requestOptions: RequestOptions()),
            ),
          );

          await tester.pumpWidget(
            ProviderScope(
              child: _wrapApp(
                SizedBox(
                  width: 240,
                  child: IllustCard(store: store, lightingStore: lightingStore),
                ),
              ),
            ),
          );
          await tester.pump();

          final linkFinder = find.byType(PaddedTextLink);
          expect(linkFinder, findsOneWidget);
          final linkSize = tester.getSize(linkFinder);
          expect(linkSize.width, greaterThanOrEqualTo(48.0));
          expect(linkSize.height, greaterThanOrEqualTo(48.0));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

          await tester.tap(linkFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.byType(IllustSeriesPage), findsOneWidget);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'NovelCard author link uses PaddedTextLink >= 48x48 dp, meets androidTapTargetGuideline, separates author/card taps, and avoids overflow at 2.0 text scale',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          int cardTaps = 0;
          int authorTaps = 0;
          final novel = _makeNovel(
            title: 'A Compact Novel Title',
            authorName: 'Short',
          );

          for (final textScale in [1.0, 2.0]) {
            await tester.pumpWidget(
              _wrapApp(
                SingleChildScrollView(
                  child: NovelCard(
                    novel: novel,
                    showTextLength: true,
                    onTap: () => cardTaps++,
                    onAuthorTap: () => authorTaps++,
                  ),
                ),
                textScale: textScale,
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);

            final linkFinder = find.byType(PaddedTextLink);
            expect(linkFinder, findsOneWidget);
            final linkSize = tester.getSize(linkFinder);
            expect(linkSize.width, greaterThanOrEqualTo(48.0));
            expect(linkSize.height, greaterThanOrEqualTo(48.0));
            await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          }

          // Tapping author invokes onAuthorTap without triggering card onTap
          await tester.tap(find.byType(PaddedTextLink));
          await tester.pump();
          expect(authorTaps, 1);
          expect(cardTaps, 0);

          // Tapping card title invokes card onTap without triggering onAuthorTap
          await tester.tap(find.text('A Compact Novel Title'));
          await tester.pump();
          expect(cardTaps, 1);
          expect(authorTaps, 1);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'NovelViewerPage header series link uses PaddedTextLink >= 48x48 dp and meets androidTapTargetGuideline',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        try {
          final novel = _makeNovel();
          final store = _FakeNovelStore(
            novel.id,
            novel,
            _makeNovelWebResponse(),
          );

          await tester.pumpWidget(
            _wrapApp(
              NovelViewerPage(id: novel.id, novelStore: store),
              wrapInScaffold: false,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          final linkFinder = find.byType(PaddedTextLink);
          expect(linkFinder, findsOneWidget);
          final linkSize = tester.getSize(linkFinder);
          expect(linkSize.width, greaterThanOrEqualTo(48.0));
          expect(linkSize.height, greaterThanOrEqualTo(48.0));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'UserProfileHeaderSliver follow count uses PaddedTextLink >= 48x48 dp without overflow and navigates to FollowList',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        final previousAccount = accountStore.now;
        accountStore.now = _makeAccount();
        addTearDown(() {
          accountStore.now = previousAccount;
        });
        try {
          final detail = _makeUserDetail();
          final userStore = _FakeUserStore(42, detail);

          await tester.pumpWidget(
            _wrapApp(
              DefaultTabController(
                length: 3,
                child: Builder(
                  builder: (context) {
                    final tabController = DefaultTabController.of(context);
                    return NestedScrollView(
                      headerSliverBuilder: (context, innerBoxIsScrolled) => [
                        UserProfileHeaderSliver(
                          userId: 42,
                          userStore: userStore,
                          tabController: tabController,
                          scrollController: ScrollController(),
                          innerBoxIsScrolled: innerBoxIsScrolled,
                          popupMenu: const SizedBox.shrink(),
                          onSaveBackground: (_) async {},
                          onSaveAvatar: () async {},
                          onFollowPressed: () async {},
                          onFollowConfirm: (_, __) {},
                        ),
                      ],
                      body: const TabBarView(
                        children: [
                          SizedBox.shrink(),
                          SizedBox.shrink(),
                          SizedBox.shrink(),
                        ],
                      ),
                    );
                  },
                ),
              ),
              wrapInScaffold: true,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          final linkFinder = find.byType(PaddedTextLink);
          expect(linkFinder, findsOneWidget);
          final linkSize = tester.getSize(linkFinder);
          expect(linkSize.width, greaterThanOrEqualTo(48.0));
          expect(linkSize.height, greaterThanOrEqualTo(48.0));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

          await tester.tap(linkFinder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.byType(FollowList), findsOneWidget);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'NewPage, NovelNewPage, and NovelSeriesPage AppBar PainterAvatars enforce >= 48x48 dp targets with 26-30 dp visual circles',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();
        final previousAccount = accountStore.now;
        accountStore.now = _makeAccount();
        addTearDown(() {
          accountStore.now = previousAccount;
        });

        try {
          // 1. NewPage (26x26 visual, >= 48x48 hit target)
          await tester.pumpWidget(_wrapApp(const NewPage(), wrapInScaffold: false));
          await tester.pump();
          expect(tester.takeException(), isNull);

          final newPageAvatar = find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(PainterAvatar),
          );
          expect(newPageAvatar, findsOneWidget);
          expect(tester.getSize(newPageAvatar).width, greaterThanOrEqualTo(48.0));
          expect(tester.getSize(newPageAvatar).height, greaterThanOrEqualTo(48.0));
          final newPageVisual = find.descendant(
            of: newPageAvatar,
            matching: find.byType(CachedNetworkImage),
          );
          expect(tester.getSize(newPageVisual), const Size(26, 26));

          // 2. NovelNewPage (26x26 visual, >= 48x48 hit target)
          await tester.pumpWidget(_wrapApp(NovelNewPage(), wrapInScaffold: false));
          await tester.pump();
          expect(tester.takeException(), isNull);

          final novelNewAvatar = find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(PainterAvatar),
          );
          expect(novelNewAvatar, findsOneWidget);
          expect(tester.getSize(novelNewAvatar).width, greaterThanOrEqualTo(48.0));
          expect(tester.getSize(novelNewAvatar).height, greaterThanOrEqualTo(48.0));
          final novelNewVisual = find.descendant(
            of: novelNewAvatar,
            matching: find.byType(CachedNetworkImage),
          );
          expect(tester.getSize(novelNewVisual), const Size(26, 26));

          // 3. NovelSeriesPage (30x30 visual, >= 48x48 hit target inside AppBar title)
          final novel = _makeNovel();
          final seriesDetail = NovelSeriesDetail.fromJson({
            'id': 101,
            'title': 'Series Title',
            'caption': 'Series Caption',
            'is_original': true,
            'is_concluded': false,
            'content_count': 1,
            'total_character_count': 4200,
            'user': {
              'id': 42,
              'name': 'Author Name',
              'account': 'author',
              'profile_image_urls': {
                'medium': 'https://example.com/avatar.jpg',
              },
              'is_followed': false,
              'is_access_blocking_user': false,
            },
            'display_text': '1 episode',
            'novel_ai_type': 1,
            'watchlist_added': false,
          });
          final seededState = NovelSeriesState(
            seriesDetail,
            [novel],
            [NovelStore(novel.id, novel)],
            null,
          );

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                novelSeriesProvider.overrideWith(
                  () => _StubNovelSeriesNotifier(seededState),
                ),
              ],
              child: _wrapApp(
                const NovelSeriesPage(101),
                wrapInScaffold: false,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          final seriesAvatar = find.descendant(
            of: find.byType(AppBar),
            matching: find.byType(PainterAvatar),
          );
          expect(seriesAvatar, findsOneWidget);
          expect(tester.getSize(seriesAvatar).width, greaterThanOrEqualTo(48.0));
          expect(tester.getSize(seriesAvatar).height, greaterThanOrEqualTo(48.0));
          final seriesVisual = find.descendant(
            of: seriesAvatar,
            matching: find.byType(CachedNetworkImage),
          );
          expect(tester.getSize(seriesVisual), const Size(30, 30));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

          // Dispose cleanly
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 15));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'IllustDetailContent uses PaddedTextLink for series and interactive: false on nested PainterAvatar',
      (WidgetTester tester) async {
        final illust = _makeIllust(
          series: IllustSeries(id: 77, title: 'Detail Series Title'),
        );
        final userStore = _FakeUserStore(42, _makeUserDetail());

        await tester.pumpWidget(
          _wrapApp(
            SingleChildScrollView(
              child: IllustDetailContent(
                illusts: illust,
                userStore: userStore,
                loadAbout: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final seriesLink = find.byType(PaddedTextLink);
        expect(seriesLink, findsOneWidget);
        expect(tester.getSize(seriesLink).height, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(seriesLink).width, greaterThanOrEqualTo(48.0));

        final nestedAvatarFinder = find.byType(PainterAvatar);
        expect(nestedAvatarFinder, findsOneWidget);
        final nestedAvatar = tester.widget<PainterAvatar>(nestedAvatarFinder);
        expect(nestedAvatar.interactive, isFalse);
        expect(tester.getSize(nestedAvatarFinder), const Size(32, 32));
        expect(
          find.descendant(
            of: nestedAvatarFinder,
            matching: find.byType(InkResponse),
          ),
          findsNothing,
        );
      },
    );
  });
}
