import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/bookmark_tag_filter_chip.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/follow_detail_alert.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/user_profile_header_sliver.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/book/tag/book_tag_page.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

    Map<String, dynamic> body = {'illusts': [], 'novels': [], 'user_previews': [], 'next_url': null};
    if (path.contains('follow/detail')) {
      body = {
        'follow_detail': {'is_followed': false, 'restrict': 'public'},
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

class _FakeUserStore extends UserStore {
  Completer<void>? followCompleter;
  int followCalls = 0;
  int followWithRestrictCalls = 0;

  _FakeUserStore(int id, UserDetail detail) : super(id, detail, detail.user);

  @override
  Future<void> firstFetch() async {
    // Keep seeded userDetail/user without making network requests.
  }

  @override
  Future<void> follow({bool needPrivate = false}) async {
    followCalls++;
    if (followCompleter != null) {
      await followCompleter!.future;
    }
    final next = !isFollow;
    isFollow = next;
    user?.isFollowed = next;
    userDetail?.user.isFollowed = next;
  }

  @override
  Future<void> followWithRestrict(bool follow, String restrict) async {
    followWithRestrictCalls++;
    isFollow = follow;
    user?.isFollowed = follow;
    userDetail?.user.isFollowed = follow;
  }
}

UserDetail _sampleUserDetail({
  int id = 42,
  String name = 'Kurogane Artist',
  bool isFollowed = false,
  String? backgroundUrl = 'https://example.com/banner.jpg',
}) {
  final user = User(
    id: id,
    name: name,
    account: 'kurogane_42',
    profileImageUrls: ProfileImageUrls(medium: 'https://example.com/avatar.jpg'),
    comment: 'Digital painter and novelist.',
    isFollowed: isFollowed,
  );
  return UserDetail(
    user: user,
    profile: Profile(
      webpage: 'https://example.com',
      gender: 'Secret',
      birth: '',
      birth_day: '',
      birth_year: 0,
      region: 'Tokyo',
      address_id: 1,
      country_code: 'JP',
      job: 'Illustrator',
      job_id: 1,
      total_follow_users: 128,
      total_mypixiv_users: 24,
      total_illusts: 50,
      total_manga: 5,
      total_novels: 12,
      total_illust_bookmarks_public: 99,
      total_illust_series: 2,
      total_novel_series: 3,
      background_image_url: backgroundUrl,
      twitter_account: 'kurogane_art',
      twitter_url: 'https://twitter.com/kurogane_art',
      pawoo_url: 'https://pawoo.net/@kurogane',
      is_premium: true,
      is_using_custom_profile_image: true,
    ),
    profile_publicity: Profile_publicity(
      gender: 'public',
      region: 'public',
      birth_day: 'private',
      birth_year: 'private',
      job: 'public',
      pawoo: true,
    ),
    workspace: Workspace(
      pc: '',
      monitor: '',
      tool: '',
      scanner: '',
      tablet: '',
      mouse: '',
      printer: '',
      desktop: '',
      music: '',
      desk: '',
      chair: '',
      comment: '',
    ),
  );
}

AccountPersist _sampleAccount({String userId = '10001'}) {
  return AccountPersist(
    id: 1,
    userId: userId,
    userImage: 'https://example.com/me.jpg',
    accessToken: 'token',
    refreshToken: 'refresh',
    deviceToken: 'device',
    passWord: '',
    name: 'TestUser',
    account: 'test_user',
    mailAddress: 'test@example.com',
    isPremium: 1,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

Widget _wrapApp(Widget home, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    ),
    builder: BotToastInit(),
    navigatorObservers: [BotToastNavigatorObserver()],
    localizationsDelegates: [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: locale,
    home: home,
  );
}

void main() {
  String? lastClipboardText;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (MethodCall methodCall) async {
      return Directory.systemTemp.path;
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>;
        lastClipboardText = args['text'] as String?;
        return null;
      }
      return null;
    });

    PixivCacheManager.initialize(
      Dio()..httpClientAdapter = _FakeHttpClientAdapter(),
    );
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = _FakeHttpClientAdapter();
  });

  setUp(() {
    lastClipboardText = null;
    accountStore.now = _sampleAccount(userId: '10001');
    muteStore.banUserIds.clear();
    bookTagStore.bookTagList.clear();
  });

  group('Shared MD3 Profile Header (UsersPage & NovelUsersPage)', () {
    testWidgets(
      'UsersPage renders shared header with top scrim, CommonBackArea, collapsed title on scroll, consistent TabBar, and localized block dialog',
      (WidgetTester tester) async {
        final detail = _sampleUserDetail(id: 42, name: 'Illust Master');
        final store = _FakeUserStore(42, detail);

        await tester.pumpWidget(_wrapApp(UsersPage(id: 42, userStore: store)));
        await tester.pumpAndSettle();

        expect(find.byType(UserProfileHeaderSliver), findsOneWidget);
        expect(find.byType(CommonBackArea), findsOneWidget);
        expect(find.byKey(const Key('profile_header_top_scrim')), findsOneWidget);

        // Verify top scrim uses a LinearGradient inside IgnorePointer
        final scrimContainer = tester.widget<Container>(
          find.byKey(const Key('profile_header_top_scrim')),
        );
        final decoration = scrimContainer.decoration as BoxDecoration?;
        expect(decoration?.gradient, isA<LinearGradient>());

        // Verify TabBar uses TabBarIndicatorSize.label
        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.indicatorSize, TabBarIndicatorSize.label);

        // Collapsed title starts hidden when expanded
        final collapsedTitleFinder = find.byKey(
          const Key('profile_header_collapsed_title'),
        );
        expect(collapsedTitleFinder, findsOneWidget);
        final initialOpacity = tester
            .widget<Opacity>(
              find.ancestor(
                of: collapsedTitleFinder,
                matching: find.byType(Opacity),
              ).first,
            )
            .opacity;
        expect(initialOpacity, equals(0.0));

        // Scroll past the banner to collapse the SliverAppBar completely
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -650));
        await tester.pumpAndSettle();

        final collapsedOpacity = tester
            .widget<Opacity>(
              find.ancestor(
                of: collapsedTitleFinder,
                matching: find.byType(Opacity),
              ).first,
            )
            .opacity;
        expect(collapsedOpacity, greaterThan(0.9));

        // Open overflow menu and verify localized block confirmation dialog
        await tester.tap(find.byType(PopupMenuButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mute this user'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Mute'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('CANCEL'), findsNothing);
      },
    );

    testWidgets(
      'NovelUsersPage renders shared header, UserFollowButton with loading state and long-press FollowDetailAlert, and localized block dialog',
      (WidgetTester tester) async {
        final detail = _sampleUserDetail(id: 88, name: 'Novel Author');
        final store = _FakeUserStore(88, detail);
        store.followCompleter = Completer<void>();

        await tester.pumpWidget(
          _wrapApp(NovelUsersPage(id: 88, userStore: store)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(UserProfileHeaderSliver), findsOneWidget);
        expect(find.byType(CommonBackArea), findsOneWidget);
        expect(find.byKey(const Key('profile_header_top_scrim')), findsOneWidget);
        expect(find.byType(UserFollowButton), findsOneWidget);

        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.indicatorSize, TabBarIndicatorSize.label);

        // Scroll past the banner to reveal collapsed artist title
        await tester.drag(find.byType(NestedScrollView), const Offset(0, -650));
        await tester.pumpAndSettle();
        final collapsedTitleFinder = find.byKey(
          const Key('profile_header_collapsed_title'),
        );
        final collapsedOpacity = tester
            .widget<Opacity>(
              find.ancestor(
                of: collapsedTitleFinder,
                matching: find.byType(Opacity),
              ).first,
            )
            .opacity;
        expect(collapsedOpacity, greaterThan(0.9));

        // Scroll back to top so UserFollowButton is visible
        await tester.drag(find.byType(NestedScrollView), const Offset(0, 650));
        await tester.pumpAndSettle();

        // Tap UserFollowButton and verify loading spinner while follow is in flight
        await tester.tap(find.byType(UserFollowButton));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(UserFollowButton),
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );

        // Complete follow future
        store.followCompleter!.complete();
        await tester.pumpAndSettle();
        expect(store.followCalls, 1);
        expect(find.text('Following'), findsOneWidget);

        // Long-press UserFollowButton to open FollowDetailAlert
        await tester.longPress(find.byType(UserFollowButton));
        await tester.pumpAndSettle();
        expect(find.byType(FollowDetailAlert), findsOneWidget);

        // Close dialog
        Navigator.of(tester.element(find.byType(FollowDetailAlert))).pop();
        await tester.pumpAndSettle();

        // Verify localized block dialog in NovelUsersPage
        await tester.tap(find.byType(PopupMenuButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mute this user'));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Mute'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('CANCEL'), findsNothing);
      },
    );

    testWidgets(
      'NovelUsersPage preserves self-follow guard SnackBar',
      (WidgetTester tester) async {
        final detail = _sampleUserDetail(id: 10001, name: 'Self Author');
        final store = _FakeUserStore(10001, detail);

        await tester.pumpWidget(
          _wrapApp(NovelUsersPage(id: 10001, userStore: store)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byType(UserFollowButton));
        await tester.pumpAndSettle();

        expect(store.followCalls, 0);
        expect(
          find.text('Who is the most beautiful person in the world?'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'UserProfileHeaderSliver excludes _CollapsedProfileTitle from semantics when expanded and announces it once collapsed',
      (WidgetTester tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final detail = _sampleUserDetail(
            id: 77,
            name: 'Unique Creator Name',
          );
          final store = _FakeUserStore(77, detail);

          await tester.pumpWidget(_wrapApp(UsersPage(id: 77, userStore: store)));
          await tester.pumpAndSettle();

          final collapsedTitleFinder = find.byKey(
            const Key('profile_header_collapsed_title'),
          );
          expect(collapsedTitleFinder, findsOneWidget);

          bool hasHeaderSemanticsLabel(String label) {
            final root = tester
                .binding
                .renderViews
                .first
                .owner!
                .semanticsOwner!
                .rootSemanticsNode!;
            var found = false;
            void visit(SemanticsNode node) {
              if (node.getSemanticsData().flagsCollection.isHeader &&
                  node.label.contains(label)) {
                found = true;
                return;
              }
              node.visitChildren((child) {
                visit(child);
                return !found;
              });
            }
            visit(root);
            return found;
          }

          // When expanded (opacity < 0.5), ChromeVisibilityGate hides collapsed title from semantics.
          final expandedGate = tester.widget<ChromeVisibilityGate>(
            find
                .ancestor(
                  of: collapsedTitleFinder,
                  matching: find.byType(ChromeVisibilityGate),
                )
                .first,
          );
          expect(expandedGate.hidden, isTrue);
          expect(hasHeaderSemanticsLabel('Unique Creator Name'), isFalse);

          // Scroll past banner to collapse SliverAppBar (opacity >= 0.5).
          await tester.drag(find.byType(NestedScrollView), const Offset(0, -650));
          await tester.pumpAndSettle();

          final collapsedGate = tester.widget<ChromeVisibilityGate>(
            find
                .ancestor(
                  of: collapsedTitleFinder,
                  matching: find.byType(ChromeVisibilityGate),
                )
                .first,
          );
          expect(collapsedGate.hidden, isFalse);
          expect(hasHeaderSemanticsLabel('Unique Creator Name'), isTrue);
        } finally {
          semantics.dispose();
        }
      },
    );
  });

  group('UserDetailPage MD3 Refactor', () {
    testWidgets(
      'renders metadata inside Card with ListTile rows, confirms Painter ID copy, and titles follower route',
      (WidgetTester tester) async {
        final detail = _sampleUserDetail(id: 987654, name: 'Metadata Artist');

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: UserDetailPage(userDetail: detail),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DataTable), findsNothing);
        expect(find.byType(Card), findsAtLeastNWidgets(2));
        expect(find.byType(ListTile), findsNWidgets(8));
        expect(find.byIcon(Icons.copy_outlined), findsOneWidget);

        // Tap Painter ID row to copy and verify clipboard + Toaster SnackBar feedback
        await tester.tap(find.text('987654'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(lastClipboardText, '987654');
        expect(find.text('Copied to clipboard'), findsOneWidget);

        // Let SnackBar dismiss cleanly
        Toaster.messengerKey.currentState?.clearSnackBars();
        await tester.pumpAndSettle();

        // Tap MyPixiv / Followers row and verify FollowList(isFollowMe: true) has a localized AppBar title
        await tester.tap(find.text('Total My Pixiv users'));
        await tester.pumpAndSettle();

        final followList = tester.widget<FollowList>(find.byType(FollowList));
        expect(followList.isFollowMe, isTrue);
        final appBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(appBar.title, isNotNull);
        expect(find.descendant(of: find.byType(AppBar), matching: find.text('Total My Pixiv users')), findsOneWidget);
      },
    );
  });

  group('Bookmark Tag Filter Chip & BookTagPage', () {
    testWidgets(
      'BookmarkPage and BookMarkNestedPage render shared BookmarkTagFilterChip using MD3 FilterChip',
      (WidgetTester tester) async {
        // Test BookmarkPage
        await tester.pumpWidget(
          _wrapApp(
            const Scaffold(
              body: BookmarkPage(id: 10001),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkTagFilterChip), findsOneWidget);
        expect(find.byType(FilterChip), findsOneWidget);
        expect(find.byIcon(Icons.tag), findsOneWidget);
        expect(find.byType(Chip), findsNothing);

        // Test BookMarkNestedPage
        final nestedStore = LightingStore(
          ApiForceSource(
            futureGet: (e) => apiClient.getBookmarksIllust(10001, 'public', null),
          ),
        );
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: NestedScrollView(
                headerSliverBuilder: (context, inner) => [
                  SliverOverlapAbsorber(
                    handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                      context,
                    ),
                    sliver: const SliverAppBar(pinned: true),
                  ),
                ],
                body: BookMarkNestedPage(
                  id: 10001,
                  store: nestedStore,
                  portal: 'BookTest',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkTagFilterChip), findsOneWidget);
        expect(find.byType(FilterChip), findsOneWidget);
        expect(find.byIcon(Icons.tag), findsOneWidget);
        expect(find.byIcon(Icons.sort), findsNothing);
        expect(find.byType(Chip), findsNothing);
      },
    );

    testWidgets(
      'BookTagPage has no close FAB, uses Icons.edit, and wraps edit mode in Scaffold',
      (WidgetTester tester) async {
        // Empty state
        await tester.pumpWidget(_wrapApp(BookTagPage()));
        await tester.pumpAndSettle();
        expect(find.byType(FloatingActionButton), findsNothing);

        // Populated state
        bookTagStore.bookTagList.addAll(['scenery', 'original']);
        await tester.pumpAndSettle();

        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byIcon(Icons.undo), findsNothing);
        expect(find.byIcon(Icons.edit), findsOneWidget);

        // Enter edit mode
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();

        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(AppBar), findsOneWidget);
        expect(find.byType(ReorderableListView), findsOneWidget);
        expect(find.byIcon(Icons.save), findsOneWidget);

        // Exit edit mode
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.edit), findsOneWidget);
      },
    );
  });
}
