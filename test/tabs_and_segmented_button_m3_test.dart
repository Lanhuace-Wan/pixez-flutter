import 'dart:convert';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/collapsible_chrome_bar.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/book/tag/book_tag_page.dart';
import 'package:pixez/page/directory/save_mode_choice_page.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/novel/bookmark/novel_bookmark_page.dart';
import 'package:pixez/page/novel/new/novel_new_list.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/quick/novel_quick_page.dart';
import 'package:pixez/page/novel/rank/novel_rank_page.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/page/user/bookmark/tag/user_bookmark_tag_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  final List<String> requestedPaths = [];
  final List<Map<String, dynamic>> requestedQueries = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedPaths.add(options.path);
    requestedQueries.add({
      ...options.queryParameters,
      ...options.uri.queryParameters,
    });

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

    Map<String, dynamic> body = {'illusts': [], 'novels': [], 'next_url': null};
    if (options.path.contains('bookmark-tags')) {
      body = {'bookmark_tags': [], 'next_url': null};
    } else if (options.path.contains('user')) {
      body = {'user_previews': [], 'next_url': null};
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

AccountPersist _fakeAccount({int isPremium = 0}) {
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
    isPremium: isPremium,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

Widget _wrap(Widget child, {ThemeMode themeMode = ThemeMode.light}) {
  final lightScheme = ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: Brightness.light,
  );
  final darkScheme = ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: Brightness.dark,
  );
  final botToastBuilder = BotToastInit();
  return MaterialApp(
    themeMode: themeMode,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: lightScheme,
      tabBarTheme: buildTabBarTheme(lightScheme),
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      colorScheme: darkScheme,
      tabBarTheme: buildTabBarTheme(darkScheme),
    ),
    builder: (context, child) => botToastBuilder(context, child),
    navigatorObservers: [BotToastNavigatorObserver()],
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeHttpClientAdapter fakeAdapter;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({
      'mode_list': ['day', 'week', 'month'],
      'haptic_feedback': false,
    });
    await Prefer.init();
    await userSetting.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null;
    });
    final cacheTempDir = Directory.systemTemp.createTempSync('pixez_tab_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => cacheTempDir.path,
    );

    fakeAdapter = _FakeHttpClientAdapter();
    apiClient.httpClient = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'))
      ..httpClientAdapter = fakeAdapter;
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  Future<void> drainTimers(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  setUp(() {
    fakeAdapter.requestedPaths.clear();
    fakeAdapter.requestedQueries.clear();
    fullScreenStore.fullscreen = false;
    accountStore.now = _fakeAccount();
    bookTagStore.bookTagList.clear();
  });

  group('Requirement 1: Shared TabBarThemeData', () {
    test('buildTabBarTheme maps ColorScheme tokens consistently for light and dark', () {
      final light = ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: Brightness.light,
      );
      final dark = ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: Brightness.dark,
      );

      final lightTabTheme = buildTabBarTheme(light);
      final darkTabTheme = buildTabBarTheme(dark);

      expect(lightTabTheme.indicatorSize, TabBarIndicatorSize.label);
      expect(darkTabTheme.indicatorSize, TabBarIndicatorSize.label);
      expect(lightTabTheme.indicatorColor, light.primary);
      expect(darkTabTheme.indicatorColor, dark.primary);
      expect(lightTabTheme.labelColor, light.primary);
      expect(darkTabTheme.labelColor, dark.primary);
      expect(lightTabTheme.unselectedLabelColor, light.onSurfaceVariant);
      expect(darkTabTheme.unselectedLabelColor, dark.onSurfaceVariant);
      expect(lightTabTheme.dividerColor, light.outlineVariant);
      expect(darkTabTheme.dividerColor, dark.outlineVariant);
    });
  });

  group('Requirements 2 & 3: TabBars in AppBar.bottom with titles and TabAlignment.start', () {
    testWidgets('NewPage (signed-out) puts TabBar in AppBar.bottom below title', (tester) async {
      accountStore.now = null;
      await tester.pumpWidget(_wrap(const NewPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.title, isNot(isA<TabBar>()));
      expect(appBar.bottom, isA<TabBar>());
    });

    testWidgets('NewPage (signed-in) puts scrollable TabBar in AppBar.bottom with TabAlignment.start', (tester) async {
      await tester.pumpWidget(_wrap(const NewPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());
      final tabBar = appBar.bottom! as TabBar;
      expect(tabBar.isScrollable, isTrue);
      expect(tabBar.tabAlignment, TabAlignment.start);
      await drainTimers(tester);
    });

    testWidgets('RankPage puts scrollable TabBar in AppBar.bottom inside CollapsibleChromeBar', (tester) async {
      await tester.pumpWidget(_wrap(Scaffold(body: RankPage())));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(CollapsibleChromeBar), findsOneWidget);
      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());

      final tabBar = appBar.bottom! as TabBar;
      expect(tabBar.isScrollable, isTrue);
      expect(tabBar.tabAlignment, TabAlignment.start);
      await drainTimers(tester);
    });

    testWidgets('BookTagPage puts scrollable TabBar in AppBar.bottom with TabAlignment.start', (tester) async {
      bookTagStore.bookTagList.addAll(['landscape', 'portrait']);
      await tester.pumpWidget(_wrap(BookTagPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());

      final tabBar = appBar.bottom! as TabBar;
      expect(tabBar.isScrollable, isTrue);
      expect(tabBar.tabAlignment, TabAlignment.start);
      await drainTimers(tester);
    });

    testWidgets('NovelNewPage puts scrollable TabBar in AppBar.bottom with TabAlignment.start', (tester) async {
      await tester.pumpWidget(_wrap(NovelNewPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());

      final tabBar = appBar.bottom! as TabBar;
      expect(tabBar.isScrollable, isTrue);
      expect(tabBar.tabAlignment, TabAlignment.start);
      await drainTimers(tester);
    });

    testWidgets('NovelQuickPage puts TabBar in AppBar.bottom below localized title', (tester) async {
      await tester.pumpWidget(_wrap(NovelQuickPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar).first);
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());
      await drainTimers(tester);
    });

    testWidgets('NovelRankPage puts scrollable TabBar in AppBar.bottom with TabAlignment.start', (tester) async {
      await tester.pumpWidget(_wrap(NovelRankPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());

      final tabBar = appBar.bottom! as TabBar;
      expect(tabBar.isScrollable, isTrue);
      expect(tabBar.tabAlignment, TabAlignment.start);
      await drainTimers(tester);
    });

    testWidgets('ResultPage puts TabBar in AppBar.bottom below search word title', (tester) async {
      await tester.pumpWidget(_wrap(const ResultPage(word: 'sunset')));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect((appBar.title! as Text).data, 'sunset');
      expect(appBar.bottom, isA<TabBar>());
      await drainTimers(tester);
    });

    testWidgets('UserBookmarkTagPage puts TabBar in AppBar.bottom below localized title', (tester) async {
      await tester.pumpWidget(_wrap(const UserBookmarkTagPage()));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());
      expect(appBar.bottom, isA<TabBar>());
      await drainTimers(tester);
    });
  });

  group('Requirement 5: ThemePage uses SegmentedButton<ThemeMode> without TabBar', () {
    testWidgets('ThemePage switches ThemeMode via SegmentedButton without TabBar', (tester) async {
      await userSetting.setThemeMode(ThemeMode.values.indexOf(ThemeMode.system));
      await tester.pumpWidget(_wrap(ThemePage()));
      await tester.pump();

      expect(find.byType(TabBar), findsNothing);
      final segFinder = find.byType(SegmentedButton<ThemeMode>);
      expect(segFinder, findsOneWidget);
      expect(tester.widget<SegmentedButton<ThemeMode>>(segFinder).selected, {ThemeMode.system});

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(userSetting.themeMode, ThemeMode.dark);
      expect(tester.widget<SegmentedButton<ThemeMode>>(segFinder).selected, {ThemeMode.dark});

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(userSetting.themeMode, ThemeMode.light);
      expect(tester.widget<SegmentedButton<ThemeMode>>(segFinder).selected, {ThemeMode.light});
    });
  });

  group('Requirement 6: SegmentedButton replaces CupertinoSlidingSegmentedControl', () {
    testWidgets('SaveModeChoicePage uses Material 3 SegmentedButton with localized AppBar title', (tester) async {
      await tester.pumpWidget(_wrap(SaveModeChoicePage(isFirst: false)));
      await tester.pump();

      final appBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(appBar.title, isA<Text>());

      final segFinder = find.byType(SegmentedButton<int>);
      expect(segFinder, findsOneWidget);
      expect(tester.widget<SegmentedButton<int>>(segFinder).selected, {0});

      await tester.tap(find.text('SAF'));
      await tester.pump();
      expect(tester.widget<SegmentedButton<int>>(segFinder).selected, {1});

      await tester.tap(find.text('Traditional'));
      await tester.pump();
      expect(tester.widget<SegmentedButton<int>>(segFinder).selected, {2});
    });

    testWidgets('NovelResultList filter sheet uses two SegmentedButtons and preserves premium check', (tester) async {
      accountStore.now = _fakeAccount(isPremium: 0);
      await tester.pumpWidget(_wrap(const Scaffold(body: NovelResultList(word: 'fantasy'))));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.filter_alt_outlined));
      await tester.pumpAndSettle();

      final segs = find.byType(SegmentedButton<int>);
      expect(segs, findsNWidgets(2));

      // Switch search target
      await tester.tap(find.text('Keywords'));
      await tester.pump();
      expect(tester.widget<SegmentedButton<int>>(segs.first).selected, {3});

      // Switch sort order (non-premium)
      await tester.tap(find.text('Older'));
      await tester.pump();
      expect(tester.widget<SegmentedButton<int>>(segs.last).selected, {1});

      // Non-premium tapping Popular closes the sheet without selecting popular_desc
      await tester.tap(find.text('Popular'));
      await tester.pumpAndSettle();
      expect(find.byType(SegmentedButton<int>), findsNothing);
    });
  });

  group('Requirement 7: Inline SortGroup on NovelBookmarkPage and NovelNewList', () {
    testWidgets('NovelBookmarkPage renders inline SortGroup without Icons.list modal sheet', (tester) async {
      await tester.pumpWidget(_wrap(const Scaffold(body: NovelBookmarkPage())));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byIcon(Icons.list), findsNothing);
      expect(find.byType(SortGroup), findsOneWidget);
      expect(find.byType(SegmentedButton<int>), findsOneWidget);

      await tester.tap(find.text('Private'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester.widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>)).selected,
        {1},
      );
      expect(
        fakeAdapter.requestedQueries.any((q) => q['restrict'] == 'private'),
        isTrue,
      );
      await drainTimers(tester);
    });

    testWidgets('NovelNewList renders inline SortGroup without Icons.list modal sheet', (tester) async {
      await tester.pumpWidget(_wrap(const Scaffold(body: NovelNewList())));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byIcon(Icons.list), findsNothing);
      expect(find.byType(SortGroup), findsOneWidget);
      expect(find.byType(SegmentedButton<int>), findsOneWidget);

      await tester.tap(find.text('Private'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        tester.widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>)).selected,
        {1},
      );
      expect(
        fakeAdapter.requestedQueries.any((q) => q['restrict'] == 'private'),
        isTrue,
      );
      await drainTimers(tester);
    });
  });
}
