import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/illust.dart' as illust_model;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

Novel _makeTestNovel({
  int id = 9001,
  String title = 'Cutout Safe Novel Chronicle',
}) {
  return Novel(
    id: id,
    title: title,
    caption: 'Test caption',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    createDate: DateTime(2026, 2, 1),
    tags: <Tag>[
      Tag(name: 'Fantasy', translatedName: null, addedByUploadedUser: false),
    ],
    pageCount: 2,
    textLength: 4200,
    user: User(
      id: 42,
      name: 'Author Safe',
      account: 'author_safe',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    series: Series(id: null, title: null),
    isBookmarked: false,
    totalBookmarks: 120,
    totalView: 500,
    visible: true,
    totalComments: 4,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

class _OfflineApiAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{'novels': <Object>[], 'next_url': null}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _StubUserStore extends UserStore {
  _StubUserStore(super.id, super.userDetail, super.user);

  @override
  Future<void> firstFetch() async {
    // No-op in widget tests to avoid network calls.
  }
}

UserDetail _makeTestUserDetail({int id = 42, String name = 'Landscape Author'}) {
  final user = illust_model.User(
    id: id,
    name: name,
    account: 'landscape_author',
    profileImageUrls: illust_model.ProfileImageUrls(medium: ''),
    isFollowed: false,
    comment: 'Novel bio for landscape safe-area verification.',
  );
  return UserDetail(
    user: user,
    profile: Profile(
      webpage: null,
      gender: '',
      birth: '',
      birth_day: '',
      birth_year: null,
      region: '',
      address_id: null,
      country_code: '',
      job: '',
      job_id: null,
      total_follow_users: 12,
      total_mypixiv_users: 0,
      total_illusts: 0,
      total_manga: 0,
      total_novels: 5,
      total_illust_bookmarks_public: 0,
      total_illust_series: 0,
      total_novel_series: 1,
      background_image_url: null,
      twitter_account: null,
      twitter_url: null,
      pawoo_url: null,
      is_premium: false,
      is_using_custom_profile_image: false,
    ),
    profile_publicity: Profile_publicity(
      gender: 'public',
      region: 'public',
      birth_day: 'public',
      birth_year: 'public',
      job: 'public',
      pawoo: false,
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

Widget _wrapTestApp(
  Widget child, {
  EdgeInsets padding = EdgeInsets.zero,
  Size size = const Size(840, 674),
}) {
  return MaterialApp(
    theme: AppThemeBuilder.build(
      brightness: Brightness.light,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: false,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    builder: (context, inner) {
      final base = MediaQuery.of(context);
      return MediaQuery(
        data: base.copyWith(size: size, padding: padding, viewPadding: padding),
        child: inner ?? const SizedBox.shrink(),
      );
    },
    home: child,
  );
}

void main() {
  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    userSetting.prefs = await SharedPreferences.getInstance();
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _OfflineApiAdapter();
  });

  tearDown(() {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
  });

  group('NovelRecomPage cutout safe-area', () {
    testWidgets(
      'keeps pinned SliverAppBar clearing cutout padding when MainShellScope chromeShowsModeSwitcher is true',
      (tester) async {
        const viewportSize = Size(840, 674);
        const cutoutPadding = EdgeInsets.fromLTRB(44, 40, 24, 34);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final spec = AppFoldableSpec.resolve(
          viewportSize,
          const [],
          cutoutPadding,
        );

        await tester.pumpWidget(
          _wrapTestApp(
            MainShellScope(
              sizeClass: AppWindowSizeClass.expanded,
              foldableSpec: spec,
              chromeShowsModeSwitcher: true,
              child: const NovelRecomPage(),
            ),
            padding: cutoutPadding,
            size: viewportSize,
          ),
        );
        await tester.pump();

        final appBarFinder = find.byType(SliverAppBar);
        expect(appBarFinder, findsOneWidget);
        final sliverAppBar = tester.widget<SliverAppBar>(appBarFinder);
        expect(sliverAppBar.pinned, isTrue);
        expect(sliverAppBar.automaticallyImplyLeading, isFalse);
        expect(find.byType(ContentModeSwitcher), findsNothing);

        final innerAppBarFinder = find.descendant(
          of: appBarFinder,
          matching: find.byType(AppBar),
        );
        expect(innerAppBarFinder, findsOneWidget);
        final appBarRect = tester.getRect(innerAppBarFinder);
        expect(
          appBarRect.bottom,
          greaterThanOrEqualTo(cutoutPadding.top + kToolbarHeight),
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      },
    );
  });

  group('NovelUsersPage landscape cutout, safe-area & fallback states', () {
    testWidgets(
      'respects topInset + kToolbarHeight floor and horizontal SafeArea in landscape',
      (tester) async {
        const viewportSize = Size(840, 400);
        const cutoutPadding = EdgeInsets.fromLTRB(44, 40, 24, 34);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final detail = _makeTestUserDetail();
        final store = _StubUserStore(detail.user.id, detail, detail.user);

        await tester.pumpWidget(
          _wrapTestApp(
            NovelUsersPage(id: detail.user.id, userStore: store),
            padding: cutoutPadding,
            size: viewportSize,
          ),
        );
        await tester.pump();

        final appBarFinder = find.byType(SliverAppBar);
        expect(appBarFinder, findsOneWidget);
        final sliverAppBar = tester.widget<SliverAppBar>(appBarFinder);
        expect(
          sliverAppBar.expandedHeight,
          greaterThanOrEqualTo(cutoutPadding.top + kToolbarHeight),
        );

        final avatarFinder = find.byType(PainterAvatar);
        expect(avatarFinder, findsOneWidget);
        final avatarRect = tester.getRect(avatarFinder);
        expect(
          avatarRect.top,
          greaterThanOrEqualTo(cutoutPadding.top + kToolbarHeight),
        );
        expect(avatarRect.left, greaterThanOrEqualTo(cutoutPadding.left));

        final followBtnFinder = find.byType(FilledButton);
        expect(followBtnFinder, findsOneWidget);
        final followRect = tester.getRect(followBtnFinder);
        expect(
          followRect.right,
          lessThanOrEqualTo(viewportSize.width - cutoutPadding.right),
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'renders loading indicator and AppErrorState fallback cleanly',
      (tester) async {
        const viewportSize = Size(360, 800);
        tester.view.physicalSize = viewportSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final loadingStore = _StubUserStore(42, null, null);
        await tester.pumpWidget(
          _wrapTestApp(
            NovelUsersPage(id: 42, userStore: loadingStore),
            size: viewportSize,
          ),
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        loadingStore.errorMessage = 'Network timeout';
        await tester.pump();
        expect(find.byType(AppErrorState), findsOneWidget);
        expect(find.text('Network timeout'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('buildResponsiveNovelSliver safe-area padding', () {
    testWidgets(
      'incorporates horizontal and bottom MediaQuery.padding in both 1-col and 2-col modes',
      (tester) async {
        const cutoutPadding = EdgeInsets.fromLTRB(44, 40, 24, 34);
        final novels = [_makeTestNovel(id: 9001), _makeTestNovel(id: 9002)];

        // 1. Unfolded 2-column viewport (840x674).
        const wideSize = Size(840, 674);
        tester.view.physicalSize = wideSize;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapTestApp(
            Scaffold(
              body: Builder(
                builder: (context) {
                  final tokens = AppTokens.of(context);
                  return CustomScrollView(
                    slivers: [
                      buildResponsiveNovelSliver(
                        itemCount: novels.length,
                        tokens: tokens,
                        itemBuilder: (context, index, isGrid) => NovelCard(
                          id: novels[index].id,
                          novel: novels[index],
                          coverOverride: const SizedBox.expand(),
                          margin: isGrid ? EdgeInsets.zero : null,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            padding: cutoutPadding,
            size: wideSize,
          ),
        );
        await tester.pumpAndSettle();

        final wideSliverPadding = tester.widget<SliverPadding>(
          find.byType(SliverPadding),
        );
        final wideResolved = wideSliverPadding.padding.resolve(
          TextDirection.ltr,
        );
        final tokens = AppTokens.fallback;
        expect(wideResolved.left, equals(tokens.spacingMd + cutoutPadding.left));
        expect(
          wideResolved.right,
          equals(tokens.spacingMd + cutoutPadding.right),
        );
        expect(
          wideResolved.bottom,
          equals(tokens.spacingSm + cutoutPadding.bottom),
        );

        final firstWideRect = tester.getRect(find.byType(NovelCard).at(0));
        final secondWideRect = tester.getRect(find.byType(NovelCard).at(1));
        expect(firstWideRect.left, greaterThanOrEqualTo(cutoutPadding.left));
        expect(
          secondWideRect.right,
          lessThanOrEqualTo(wideSize.width - cutoutPadding.right),
        );

        // 2. Compact 1-column viewport (420x800).
        const compactSize = Size(420, 800);
        tester.view.physicalSize = compactSize;
        await tester.pumpWidget(
          _wrapTestApp(
            Scaffold(
              body: Builder(
                builder: (context) {
                  final t = AppTokens.of(context);
                  return CustomScrollView(
                    slivers: [
                      buildResponsiveNovelSliver(
                        itemCount: novels.length,
                        tokens: t,
                        itemBuilder: (context, index, isGrid) => NovelCard(
                          id: novels[index].id,
                          novel: novels[index],
                          coverOverride: const SizedBox.expand(),
                          margin: isGrid ? EdgeInsets.zero : null,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            padding: cutoutPadding,
            size: compactSize,
          ),
        );
        await tester.pumpAndSettle();

        final compactSliverPadding = tester.widget<SliverPadding>(
          find.byType(SliverPadding),
        );
        final compactResolved = compactSliverPadding.padding.resolve(
          TextDirection.ltr,
        );
        expect(compactResolved.left, equals(cutoutPadding.left));
        expect(compactResolved.right, equals(cutoutPadding.right));
        expect(
          compactResolved.bottom,
          equals(tokens.spacingSm + cutoutPadding.bottom),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('novelSeriesProvider Riverpod family isolation', () {
    test('scopes distinct auto-disposing providers per series id', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final p1 = novelSeriesProvider(101);
      final p2 = novelSeriesProvider(202);
      expect(p1, isNot(equals(p2)));
      expect(container.read(p1), isNull);
      expect(container.read(p2), isNull);
    });
  });

  group('MainShell-hosted NovelRecomPage AppBar surface continuity', () {
    testWidgets(
      'suppresses scrolledUnderElevation and surfaceTintColor under MainShell compact mode bar',
      (tester) async {
        const compactSize = Size(392, 852);
        await tester.pumpWidget(
          _wrapTestApp(
            MainShellScope(
              sizeClass: AppWindowSizeClass.compact,
              foldableSpec: AppFoldableSpec.resolve(compactSize),
              chromeShowsModeSwitcher: true,
              child: const NovelRecomPage(),
            ),
            size: compactSize,
          ),
        );
        await tester.pumpAndSettle();

        final sliverAppBar = tester.widget<SliverAppBar>(
          find.byType(SliverAppBar),
        );
        expect(sliverAppBar.scrolledUnderElevation, equals(0));
        expect(sliverAppBar.surfaceTintColor, equals(Colors.transparent));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
