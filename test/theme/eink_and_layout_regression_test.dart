import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/main.dart' show accountStore, fullScreenStore, userSetting;
import 'package:pixez/models/account.dart';
import 'package:pixez/models/board_info.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Minimal valid 1x1 transparent PNG for mocking external NetworkImage avatars.
final Uint8List _kTransparentPng = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _FakeHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeHttpRequest();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() async => _FakeHttpResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  int get contentLength => _kTransparentPng.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_kTransparentPng).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _OfflineApiAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{
        'illusts': const <Object>[],
        'novels': const <Object>[],
        'spotlight_articles': const <Object>[],
        'user_previews': const <Object>[],
        'marked_novels': const <Object>[],
        'next_url': null,
      }),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>['application/json; charset=utf-8'],
      },
    );
  }
}

void main() {
  const Color testSeed = Color(0xFF42A5F5);

  Widget wrapMaterial(
    Widget child, {
    EdgeInsets padding = EdgeInsets.zero,
    bool isEInk = false,
    bool disableAnimations = false,
    Brightness brightness = Brightness.light,
  }) {
    return MaterialApp(
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: AppThemeBuilder.build(
        brightness: brightness,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: false,
        isEInk: isEInk,
        disableAnimations: disableAnimations,
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      builder: (context, appChild) {
        final MediaQueryData base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            padding: padding,
            viewPadding: padding,
            disableAnimations: disableAnimations,
          ),
          child: appChild!,
        );
      },
      home: child,
    );
  }

  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mode_list': <String>['day', 'week'],
    });
    await Prefer.init();
    await Prefer.setStringList('mode_list', <String>['day', 'week']);
    await Prefer.setInt(NovelReaderPrefs.modeKey, 0);
    userSetting.prefs = await Prefer.getInstance();
    userSetting.contentMode = 0;
    userSetting.isReturnAgainToExit = false;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.novelReadingMode = 0;
    Constants.type = 0;
    fullScreenStore.fullscreen = false;
    accountStore.now = null;
    accountStore.feching = false;
    Updater.result = Result.no;
    Updater.latestVersion = null;
    BoardInfo.boardDataLoaded = true;
    BoardInfo.boardList = [];
    Leader.debugOverrideIsFluent = false;
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _OfflineApiAdapter();
  });

  tearDown(() {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    Leader.debugOverrideIsFluent = null;
    fullScreenStore.fullscreen = false;
    accountStore.now = null;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.novelReadingMode = 0;
    Constants.type = 0;
    userSetting.contentMode = 0;
  });

  group('AppBar-in-Column overflow & layout crash regressions', () {
    testWidgets(
      'Logged-in NewPage and RankPage inside MainShell (Compact 416x657 with cutout) have zero layout exceptions across Tab 4 <-> Tab 2 <-> Tab 1',
      (tester) async {
        tester.view.physicalSize = const Size(416, 657);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        accountStore.now = AccountPersist(
          id: 1,
          userId: '123456',
          userImage: '',
          accessToken: 'test',
          refreshToken: 'test',
          deviceToken: 'test',
          name: 'TestUser',
          account: 'test_account',
          mailAddress: 'test@example.com',
          passWord: '',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: <WidgetBuilder>[
                (_) => const Center(child: Text('tab-0')),
                (_) => RankPage(),
                (_) => const NewPage(),
                (_) => const Center(child: Text('tab-3')),
              ],
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('novel-$i')),
              ),
              settingsTabBuilder: (_) => const SettingPage(),
            ),
            padding: const EdgeInsets.only(top: 42, bottom: 24),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        Finder navIcon(IconData icon) => find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byIcon(icon),
        );

        // Tab 0 -> Tab 4 (SettingPage)
        await tester.tap(navIcon(Icons.person_outline));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Tab 4 -> Tab 2 (Logged-in NewPage with AppBar + Divider)
        await tester.tap(navIcon(Icons.favorite_outline));
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Tab 2 -> Tab 1 (RankPage with AnimatedSize + AppBar + Divider)
        await tester.tap(navIcon(Icons.leaderboard_outlined));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Tab 1 -> Tab 4 -> Tab 2 again
        await tester.tap(navIcon(Icons.person_outline));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(navIcon(Icons.favorite_outline));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('E-Ink color mode & no-transition animation mode', () {
    test('AppThemeBuilder builds pure high-contrast monochrome E-Ink Light & Dark palettes', () {
      final ThemeData lightEInk = AppThemeBuilder.build(
        brightness: Brightness.light,
        seedColor: testSeed,
        useDynamicColor: true,
        dynamicScheme: null,
        isAmoled: false,
        isEInk: true,
        disableAnimations: true,
      );

      expect(lightEInk.colorScheme.surface, equals(const Color(0xFFFFFFFF)));
      expect(lightEInk.colorScheme.onSurface, equals(const Color(0xFF000000)));
      expect(lightEInk.colorScheme.primary, equals(const Color(0xFF000000)));
      expect(lightEInk.colorScheme.onPrimary, equals(const Color(0xFFFFFFFF)));
      expect(lightEInk.colorScheme.surfaceTint, equals(Colors.transparent));
      expect(lightEInk.appBarTheme.scrolledUnderElevation, equals(0));
      expect(lightEInk.splashFactory, equals(NoSplash.splashFactory));
      final RoundedRectangleBorder cardShape =
          lightEInk.cardTheme.shape! as RoundedRectangleBorder;
      expect(cardShape.side, isNot(equals(BorderSide.none)));
      final AppTokens lightTokens = lightEInk.extension<AppTokens>()!;
      expect(lightTokens.favoriteActive, equals(const Color(0xFF000000)));

      final ThemeData darkEInk = AppThemeBuilder.build(
        brightness: Brightness.dark,
        seedColor: testSeed,
        useDynamicColor: true,
        dynamicScheme: null,
        isAmoled: false,
        isEInk: true,
        disableAnimations: false,
      );
      expect(darkEInk.colorScheme.surface, equals(const Color(0xFF000000)));
      expect(darkEInk.colorScheme.onSurface, equals(const Color(0xFFFFFFFF)));
      expect(darkEInk.colorScheme.primary, equals(const Color(0xFFFFFFFF)));
      expect(darkEInk.splashFactory, equals(NoSplash.splashFactory));
      final AppTokens darkTokens = darkEInk.extension<AppTokens>()!;
      expect(darkTokens.favoriteActive, equals(const Color(0xFFFFFFFF)));
    });

    test('UserSetting.setNovelReadingMode stays in sync with NovelReaderPrefs', () async {
      expect(NovelReaderPrefs.loadReadingMode(), equals(NovelReadingMode.scroll));

      await userSetting.setNovelReadingMode(1);
      expect(userSetting.novelReadingMode, equals(1));
      expect(NovelReaderPrefs.loadReadingMode(), equals(NovelReadingMode.paged));

      await NovelReaderPrefs.saveReadingMode(NovelReadingMode.scroll);
      expect(userSetting.novelReadingMode, equals(0));
      expect(NovelReaderPrefs.loadReadingMode(), equals(NovelReadingMode.scroll));
    });

    testWidgets(
      'SettingQualityPage exposes default novel reading mode, E-Ink color mode, and no transition animations',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await HttpOverrides.runZoned(() async {
          await tester.pumpWidget(wrapMaterial(const SettingQualityPage()));
          await tester.pumpAndSettle();

          final Finder modeTile = find.text('Default novel reading mode');
          await tester.scrollUntilVisible(
            modeTile,
            300,
            scrollable: find.byType(Scrollable).first,
          );
          expect(modeTile, findsOneWidget);
          await tester.ensureVisible(modeTile);
          await tester.pumpAndSettle();

          await tester.tap(modeTile);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Paged'));
          await tester.pumpAndSettle();
          expect(userSetting.novelReadingMode, equals(1));
          expect(
            NovelReaderPrefs.loadReadingMode(),
            equals(NovelReadingMode.paged),
          );

          final Finder eInkSwitch = find.text('E-Ink color mode');
          await tester.scrollUntilVisible(
            eInkSwitch,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(eInkSwitch);
          await tester.pumpAndSettle();
          expect(userSetting.isEInkMode, isTrue);

          final Finder animSwitch = find.text('No transition animations');
          await tester.scrollUntilVisible(
            animSwitch,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(animSwitch);
          await tester.pumpAndSettle();
          expect(userSetting.disableAnimations, isTrue);
          expect(tester.takeException(), isNull);
        }, createHttpClient: (_) => _FakeHttpOverrides().createHttpClient(null));
      },
    );

    testWidgets(
      'ThemePage toggles E-Ink color mode and no transition animations cleanly in single and two-pane layouts',
      (tester) async {
        tester.view.physicalSize = const Size(900, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(wrapMaterial(ThemePage()));
        await tester.pumpAndSettle();

        final Finder eInkTile = find.text('E-Ink color mode');
        await tester.scrollUntilVisible(
          eInkTile,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(eInkTile);
        await tester.pumpAndSettle();
        expect(userSetting.isEInkMode, isTrue);

        final Finder animTile = find.text('No transition animations');
        await tester.scrollUntilVisible(
          animTile,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(animTile);
        await tester.pumpAndSettle();
        expect(userSetting.disableAnimations, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
