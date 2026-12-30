import 'dart:convert';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/collapsible_chrome_bar.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/md3_navigation_shell.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/book/tag/book_tag_page.dart';
import 'package:pixez/page/hello/hello_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/novel_rail.dart';
import 'package:pixez/page/novel/rank/novel_rank_page.dart';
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
    if (options.path.endsWith('.jpg') || options.path.endsWith('.png')) {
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
      jsonEncode({'illusts': [], 'novels': [], 'next_url': null}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

AccountPersist _fakeAccount() {
  return AccountPersist(
    id: 1,
    userId: '12345',
    userImage: 'https://example.com/avatar.png',
    passWord: 'pw',
    accessToken: 'token',
    deviceToken: 'device',
    refreshToken: 'refresh',
    name: 'TestUser',
    account: 'testuser',
    mailAddress: 'test@example.com',
    isPremium: 0,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

Widget _wrapApp(
  Widget child, {
  bool disableAnimations = false,
  EdgeInsets padding = EdgeInsets.zero,
}) {
  final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  final botToastBuilder = BotToastInit();
  return MaterialApp(
    theme: ThemeData(useMaterial3: true, colorScheme: colorScheme),
    builder: (context, child) {
      final mediaQuery = MediaQuery.of(context);
      return MediaQuery(
        data: mediaQuery.copyWith(
          disableAnimations: disableAnimations,
          padding: padding,
        ),
        child: botToastBuilder(context, child),
      );
    },
    navigatorObservers: [BotToastNavigatorObserver()],
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );
}

List<String> _collectSemanticsStrings(WidgetTester tester) {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({
      'mode_list': ['day', 'week', 'month'],
      'haptic_feedback': false,
      'language_num': 0,
    });
    await Prefer.init();
    await userSetting.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null;
    });
    final cacheTempDir = Directory.systemTemp.createTempSync(
      'pixez_md3_nav_test_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => cacheTempDir.path,
    );

    apiClient.httpClient = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'))
      ..httpClientAdapter = _FakeHttpClientAdapter();
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  Future<void> drainTimers(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  setUp(() async {
    await Prefer.setInt('language_num', 0);
    await Prefer.setStringList('mode_list', ['day', 'week', 'month']);
    fullScreenStore.fullscreen = false;
    accountStore.now = _fakeAccount();
    bookTagStore.bookTagList.clear();
  });

  group('Req 1 & 2: Top-level PageView swipe lock and logged-out HelloPage', () {
    testWidgets(
      'NovelRail PageView uses NeverScrollableScrollPhysics and ignores horizontal swipes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapApp(
            NovelRail(
              pages: const [
                Center(child: Text('Novel Tab 0')),
                Center(child: Text('Novel Tab 1')),
                Center(child: Text('Novel Tab 2')),
                Center(child: Text('Novel Tab 3')),
                Center(child: Text('Novel Tab 4')),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final pageView = tester.widget<PageView>(find.byType(PageView));
        expect(pageView.physics, isA<NeverScrollableScrollPhysics>());
        expect(find.text('Novel Tab 0'), findsOneWidget);

        // Horizontal drag must not switch top-level destination.
        await tester.drag(find.byType(PageView), const Offset(-300, 0));
        await tester.pumpAndSettle();
        expect(find.text('Novel Tab 0'), findsOneWidget);
        expect(find.text('Novel Tab 1'), findsNothing);

        // Selecting Rank destination switches cleanly.
        final l10n = AppLocalizations.of(
          tester.element(find.byType(NavigationBar)),
        )!;
        await tester.tap(find.text(l10n.rank));
        await tester.pumpAndSettle();
        expect(find.text('Novel Tab 1'), findsOneWidget);
      },
    );

    testWidgets(
      'HelloPage locks PageView swiping and renders localized Scaffold AppBar when logged out',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        accountStore.now = null;

        await tester.pumpWidget(_wrapApp(HelloPage()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final pageView = tester.widget<PageView>(find.byType(PageView));
        expect(pageView.physics, isA<NeverScrollableScrollPhysics>());

        // Horizontal drag must not switch away from initial page.
        await tester.drag(find.byType(PageView), const Offset(-300, 0));
        await tester.pump();
        expect(find.byType(AppBar), findsNothing);

        // Tap Rank destination -> logged-out view renders Scaffold + localized AppBar.
        final l10n = AppLocalizations.of(
          tester.element(find.byType(NavigationBar)),
        )!;
        await tester.tap(find.text(l10n.rank));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('rank(day)'), findsNothing);
        final rankAppBar = tester.widget<AppBar>(find.byType(AppBar));
        expect(rankAppBar.title, isA<Text>());
        expect((rankAppBar.title! as Text).data, l10n.rank);

        // Verify the AppBar is mounted inside a Scaffold.appBar, not a Column.
        final scaffoldFinder = find.ancestor(
          of: find.byType(AppBar),
          matching: find.byType(Scaffold),
        );
        expect(scaffoldFinder, findsAtLeastNWidgets(1));
        final innerScaffold = tester.widget<Scaffold>(scaffoldFinder.first);
        expect(innerScaffold.appBar, isNotNull);

        await drainTimers(tester);
      },
    );
  });

  group('Req 3: Md3NavigationShell wide-screen fullscreen rail collapse', () {
    for (final entry in <String, Size>{
      'Medium (768dp)': const Size(768, 1024),
      'Expanded (1024dp)': const Size(1024, 768),
    }.entries) {
      testWidgets(
        'Collapses NavigationRail and VerticalDivider in fullscreen at ${entry.key} and ignores pointer/semantics',
        (tester) async {
          final semantics = tester.ensureSemantics();
          try {
            await tester.binding.setSurfaceSize(entry.value);
            addTearDown(() => tester.binding.setSurfaceSize(null));

            var isFullscreen = false;
            late StateSetter setHostState;
            late AppLocalizations l10n;

            await tester.pumpWidget(
              _wrapApp(
                StatefulBuilder(
                  builder: (context, setState) {
                    setHostState = setState;
                    l10n = AppLocalizations.of(context)!;
                    return Md3NavigationShell(
                      destinations: Md3NavigationDestinations.illust(l10n),
                      selectedIndex: 0,
                      onDestinationSelected: (_) {},
                      isFullscreen: isFullscreen,
                      body: const Center(child: Text('Wide Body')),
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();

            final railAlignFinder = find.ancestor(
              of: find.byType(NavigationRail),
              matching: find.byType(AnimatedAlign),
            );
            final railClipFinder = find.ancestor(
              of: railAlignFinder.first,
              matching: find.byType(ClipRect),
            );
            final railIgnoreFinder = find.ancestor(
              of: railAlignFinder.first,
              matching: find.byType(IgnorePointer),
            );

            expect(tester.getSize(railClipFinder.first).width, greaterThan(0));
            expect(
              tester.widget<AnimatedAlign>(railAlignFinder.first).widthFactor,
              1.0,
            );
            expect(
              tester.widget<IgnorePointer>(railIgnoreFinder.first).ignoring,
              isFalse,
            );

            // Enter fullscreen: collapses rail + divider, ignores pointer, excludes semantics.
            setHostState(() => isFullscreen = true);
            await tester.pump();

            final exitAlign = tester.widget<AnimatedAlign>(
              railAlignFinder.first,
            );
            expect(exitAlign.widthFactor, 0.0);
            expect(exitAlign.duration, FullscreenMotionTokens.exitDuration);
            expect(exitAlign.curve, FullscreenMotionTokens.exitCurve);
            expect(
              tester.widget<IgnorePointer>(railIgnoreFinder.first).ignoring,
              isTrue,
            );

            await tester.pumpAndSettle();
            expect(tester.getSize(railClipFinder.first).width, 0.0);
            expect(
              tester
                  .getSize(find.byKey(const ValueKey('adaptive_navigation_shell_body')))
                  .width,
              entry.value.width,
            );

            final hiddenSemantics = _collectSemanticsStrings(tester).join('\n');
            expect(hiddenSemantics, isNot(contains(l10n.home)));
            expect(hiddenSemantics, isNot(contains(l10n.rank)));
            expect(tester.takeException(), isNull);
          } finally {
            semantics.dispose();
          }
        },
      );
    }

    testWidgets(
      'Wide-screen fullscreen rail uses Duration.zero when disableAnimations is true',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1024, 768));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapApp(
            disableAnimations: true,
            Builder(
              builder: (context) {
                final l10n = AppLocalizations.of(context)!;
                return Md3NavigationShell(
                  destinations: Md3NavigationDestinations.illust(l10n),
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  isFullscreen: true,
                  body: const Center(child: Text('Body')),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final railAlign = tester.widget<AnimatedAlign>(
          find
              .ancestor(
                of: find.byType(NavigationRail),
                matching: find.byType(AnimatedAlign),
              )
              .first,
        );
        expect(railAlign.duration, Duration.zero);
        expect(railAlign.widthFactor, 0.0);
      },
    );
  });

  group('Req 4 & 5: BookTagPage NavigationDrawer, trigger, and tooltips', () {
    testWidgets(
      'Opens NavigationDrawer from visible AppBar button, syncs active tag, auto-closes on tap, and exposes tooltips',
      (tester) async {
        bookTagStore.bookTagList.addAll(['landscape', 'portrait', 'scenery']);

        await tester.pumpWidget(_wrapApp(BookTagPage()));
        await tester.pump();

        final context = tester.element(find.byType(BookTagPage));
        final l10n = AppLocalizations.of(context)!;
        final materialL10n = MaterialLocalizations.of(context);

        // Edit and end-drawer trigger buttons are visible with localized tooltips.
        final editButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.edit),
            matching: find.byType(IconButton),
          ),
        );
        expect(editButton.tooltip, l10n.edit);

        final drawerButtonFinder = find.ancestor(
          of: find.byIcon(Icons.menu),
          matching: find.byType(IconButton),
        );
        expect(drawerButtonFinder, findsOneWidget);
        final drawerButton = tester.widget<IconButton>(drawerButtonFinder);
        expect(drawerButton.tooltip, materialL10n.openAppDrawerTooltip);

        // Tapping trigger opens MD3 NavigationDrawer with active tag index 0.
        await tester.tap(drawerButtonFinder);
        await tester.pumpAndSettle();

        expect(find.byType(NavigationDrawer), findsOneWidget);
        expect(find.byType(NavigationDrawerDestination), findsNWidgets(3));
        expect(
          tester.widget<NavigationDrawer>(find.byType(NavigationDrawer)).selectedIndex,
          0,
        );

        // Selecting second tag switches tab and closes drawer automatically.
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationDrawer),
            matching: find.text('portrait'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationDrawer), findsNothing);

        // Re-opening drawer shows updated selectedIndex == 1.
        await tester.tap(drawerButtonFinder);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NavigationDrawer>(find.byType(NavigationDrawer)).selectedIndex,
          1,
        );

        // Close drawer and enter edit mode to check close & save tooltips.
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();

        final closeButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.close),
            matching: find.byType(IconButton),
          ),
        );
        final saveButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.save),
            matching: find.byType(IconButton),
          ),
        );
        expect(closeButton.tooltip, l10n.close);
        expect(saveButton.tooltip, l10n.save);

        await drainTimers(tester);
      },
    );
  });

  group('Req 6: RankPage Scaffold.appBar, scroll-under elevation, and collapse', () {
    testWidgets(
      'Mounts AppBar inside Scaffold.appBar via CollapsibleChromeBar, triggers scroll-under elevation, and collapses cleanly',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(
            RankPage(),
            padding: const EdgeInsets.only(top: 24.0),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // RankPage mounts its AppBar inside Scaffold.appBar via CollapsibleChromeBar.
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.appBar, isNotNull);
        expect(
          find.descendant(
            of: find.byType(CollapsibleChromeBar),
            matching: find.byType(AppBar),
          ),
          findsOneWidget,
        );

        // Verify scroll-under elevation responds to vertical scroll notifications inside TabBarView.
        Material findAppBarMaterial() {
          return tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(AppBar),
                  matching: find.byType(Material),
                )
                .first,
          );
        }

        final initialElevation = findAppBarMaterial().elevation;
        final tabBarViewElement = tester.element(find.byType(TabBarView));
        ScrollUpdateNotification(
          metrics: FixedScrollMetrics(
            minScrollExtent: 0,
            maxScrollExtent: 500,
            pixels: 120,
            viewportDimension: 400,
            axisDirection: AxisDirection.down,
            devicePixelRatio: 1.0,
          ),
          context: tabBarViewElement,
          depth: 1,
        ).dispatch(tabBarViewElement);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(findAppBarMaterial().elevation, greaterThan(initialElevation));

        // Toggling fullscreen collapses CollapsibleChromeBar to height 0 without overflow.
        expect(
          tester.getSize(find.byType(CollapsibleChromeBar)).height,
          greaterThan(0),
        );
        fullScreenStore.fullscreen = true;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(tester.getSize(find.byType(CollapsibleChromeBar)).height, 0.0);
        expect(tester.takeException(), isNull);

        await drainTimers(tester);
      },
    );
  });

  group('Req 7 & 8: Preserved 48x48dp PainterAvatar and localized action tooltips', () {
    testWidgets(
      'NovelNewPage renders 48x48dp PainterAvatar with outlineVariant border and account tooltip',
      (tester) async {
        await tester.pumpWidget(_wrapApp(NovelNewPage()));
        await tester.pump();

        final context = tester.element(find.byType(NovelNewPage));
        final l10n = AppLocalizations.of(context)!;
        final colorScheme = Theme.of(context).colorScheme;

        final avatarFinder = find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(PainterAvatar),
        );
        expect(avatarFinder, findsOneWidget);

        final avatar = tester.widget<PainterAvatar>(avatarFinder);
        expect(avatar.tooltip, l10n.account);
        expect(avatar.border, Border.all(color: colorScheme.outlineVariant, width: 1.0));

        final avatarSize = tester.getSize(avatarFinder);
        expect(avatarSize.width, greaterThanOrEqualTo(48.0));
        expect(avatarSize.height, greaterThanOrEqualTo(48.0));

        await drainTimers(tester);
      },
    );

    testWidgets(
      'NovelRankPage date_range action exposes localized select_date tooltip',
      (tester) async {
        await tester.pumpWidget(_wrapApp(NovelRankPage()));
        await tester.pump();

        final context = tester.element(find.byType(NovelRankPage));
        final l10n = AppLocalizations.of(context)!;

        final dateButton = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.date_range),
            matching: find.byType(IconButton),
          ),
        );
        expect(dateButton.tooltip, l10n.select_date);

        await drainTimers(tester);
      },
    );
  });
}
