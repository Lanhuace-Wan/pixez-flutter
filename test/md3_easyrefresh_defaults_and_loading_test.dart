import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/user_profile_header_sliver.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/about/update_page.dart';
import 'package:pixez/page/network/network_setting_page.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_row_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/search/search_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _StubIllustStore extends IllustStore {
  _StubIllustStore(super.id, super.illusts);

  @override
  Future<void> fetch() async {
    // Keep illusts == null to stay in loading state without hitting network.
  }
}

class _StubUserStore extends UserStore {
  _StubUserStore(super.id, super.userDetail, super.user);

  @override
  Future<void> firstFetch() async {
    // Keep userDetail == null to stay in loading state without hitting network.
  }
}

class _FakeReleaseAdapter implements HttpClientAdapter {
  _FakeReleaseAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

class _StubSearchAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({'trend_tags': []}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

Widget _wrapApp({
  required Widget child,
  ThemeData? theme,
  Locale locale = const Locale('en'),
}) {
  return MaterialApp(
    theme: theme ??
        AppTheme.buildTheme(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        ),
    locale: locale,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late HttpClientAdapter originalApiAdapter;
  late Header Function() originalDefaultHeaderBuilder;
  late Footer Function() originalDefaultFooterBuilder;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('pixez_md3_er_test_');
    databaseFactory.setDatabasesPath(tempDir.path);
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );

    originalApiAdapter = apiClient.httpClient.httpClientAdapter;
    originalDefaultHeaderBuilder = EasyRefresh.defaultHeaderBuilder;
    originalDefaultFooterBuilder = EasyRefresh.defaultFooterBuilder;
  });

  tearDown(() {
    EasyRefresh.defaultHeaderBuilder = originalDefaultHeaderBuilder;
    EasyRefresh.defaultFooterBuilder = originalDefaultFooterBuilder;
    apiClient.httpClient.httpClientAdapter = originalApiAdapter;
    accountStore.now = null;
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('PixezDefaultHeader & EasyRefresh defaults', () {
    testWidgets(
      'PixezDefault.header uses surfaceContainerHigh with tonal contrast in AMOLED dark mode',
      (tester) async {
        final amoledTheme = AppTheme.buildTheme(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
          isAMOLED: true,
        );
        late MaterialHeader header;

        await tester.pumpWidget(
          _wrapApp(
            theme: amoledTheme,
            child: Builder(
              builder: (context) {
                header = PixezDefault.header(context) as MaterialHeader;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(amoledTheme.scaffoldBackgroundColor, const Color(0xFF000000));
        expect(header.color, amoledTheme.colorScheme.primary);
        expect(
          header.backgroundColor,
          amoledTheme.colorScheme.surfaceContainerHigh,
        );
        expect(
          header.backgroundColor,
          isNot(equals(amoledTheme.scaffoldBackgroundColor)),
        );
      },
    );

    testWidgets(
      'configureEasyRefreshDefaults registers dynamic MD3 header and localized footer that update on theme/AMOLED and locale changes without overriding locator indicators',
      (tester) async {
        configureEasyRefreshDefaults();

        final defaultHeader = EasyRefresh.defaultHeaderBuilder();
        final defaultFooter = EasyRefresh.defaultFooterBuilder();
        expect(defaultHeader, isA<MaterialHeader>());
        expect(defaultFooter, isA<ClassicFooter>());

        final lightTheme = AppTheme.buildTheme(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        );
        final amoledTheme = AppTheme.buildTheme(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepOrange,
            brightness: Brightness.dark,
          ),
          isAMOLED: true,
        );

        final controller = EasyRefreshController(
          controlFinishRefresh: true,
          controlFinishLoad: true,
        );
        final listScrollController = ScrollController();
        addTearDown(controller.dispose);
        addTearDown(listScrollController.dispose);

        final themeNotifier = ValueNotifier<ThemeData>(lightTheme);
        final localeNotifier = ValueNotifier<Locale>(const Locale('en'));
        addTearDown(themeNotifier.dispose);
        addTearDown(localeNotifier.dispose);

        await tester.pumpWidget(
          ValueListenableBuilder<ThemeData>(
            valueListenable: themeNotifier,
            builder: (context, theme, _) {
              return ValueListenableBuilder<Locale>(
                valueListenable: localeNotifier,
                builder: (context, locale, _) {
                  return _wrapApp(
                    theme: theme,
                    locale: locale,
                    child: Scaffold(
                      body: EasyRefresh(
                        controller: controller,
                        onRefresh: () async {},
                        onLoad: () async {},
                        child: ListView.builder(
                          controller: listScrollController,
                          itemCount: 30,
                          itemBuilder: (_, i) => ListTile(title: Text('Item $i')),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
        await tester.pump();

        // Trigger header refresh and verify light theme surfaceContainerHigh
        controller.callRefresh();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final lightIndicator = tester.widget<RefreshProgressIndicator>(
          find.byType(RefreshProgressIndicator),
        );
        expect(
          lightIndicator.backgroundColor,
          lightTheme.colorScheme.surfaceContainerHigh,
        );
        expect(
          lightIndicator.color?.withValues(alpha: 1.0),
          lightTheme.colorScheme.primary,
        );

        // Switch to AMOLED dark theme at runtime and verify dynamic update
        themeNotifier.value = amoledTheme;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final amoledIndicator = tester.widget<RefreshProgressIndicator>(
          find.byType(RefreshProgressIndicator),
        );
        expect(
          amoledIndicator.backgroundColor,
          amoledTheme.colorScheme.surfaceContainerHigh,
        );
        expect(
          amoledIndicator.backgroundColor,
          isNot(equals(const Color(0xFF000000))),
        );
        expect(
          amoledIndicator.color?.withValues(alpha: 1.0),
          amoledTheme.colorScheme.primary,
        );

        controller.finishRefresh(IndicatorResult.success);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        // Verify explicit IndicatorPosition.locator is preserved
        late EasyRefresh locatorWidget;
        await tester.pumpWidget(
          _wrapApp(
            theme: amoledTheme,
            child: Builder(
              builder: (context) {
                locatorWidget = EasyRefresh.builder(
                  header: PixezDefault.header(
                    context,
                    position: IndicatorPosition.locator,
                  ),
                  footer: PixezDefault.footer(
                    context,
                    position: IndicatorPosition.locator,
                  ),
                  onRefresh: () async {},
                  onLoad: () async {},
                  childBuilder: (context, physics) => CustomScrollView(
                    physics: physics,
                    slivers: const [
                      HeaderLocator.sliver(),
                      SliverToBoxAdapter(child: SizedBox(height: 1200)),
                      FooterLocator.sliver(),
                    ],
                  ),
                );
                return Scaffold(body: locatorWidget);
              },
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(locatorWidget.header!.position, IndicatorPosition.locator);
        expect(locatorWidget.footer!.position, IndicatorPosition.locator);
      },
    );

    testWidgets(
      'EasyRefresh default footer resolves I18n dynamically when locale changes at runtime',
      (tester) async {
        configureEasyRefreshDefaults();

        final controller = EasyRefreshController(controlFinishLoad: true);
        final listScrollController = ScrollController();
        final localeNotifier = ValueNotifier<Locale>(const Locale('en'));
        addTearDown(controller.dispose);
        addTearDown(listScrollController.dispose);
        addTearDown(localeNotifier.dispose);

        await tester.pumpWidget(
          ValueListenableBuilder<Locale>(
            valueListenable: localeNotifier,
            builder: (context, locale, _) {
              return _wrapApp(
                locale: locale,
                child: Scaffold(
                  body: EasyRefresh(
                    controller: controller,
                    scrollController: listScrollController,
                    onLoad: () async {},
                    child: ListView.builder(
                      controller: listScrollController,
                      itemCount: 30,
                      itemBuilder: (_, i) => ListTile(title: Text('Item $i')),
                    ),
                  ),
                ),
              );
            },
          ),
        );
        await tester.pump();

        listScrollController.jumpTo(
          listScrollController.position.maxScrollExtent,
        );
        await tester.pump();
        final gesture = await tester.startGesture(const Offset(200, 400));
        await gesture.moveBy(const Offset(0, -160));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final enL10n = AppLocalizations.of(
          tester.element(find.byType(EasyRefresh)),
        )!;
        expect(find.text(enL10n.footer_loading), findsOneWidget);

        localeNotifier.value = const Locale('zh');
        await tester.pump();
        await tester.pump();

        final zhL10n = AppLocalizations.of(
          tester.element(find.byType(EasyRefresh)),
        )!;
        expect(zhL10n.footer_loading, isNot(equals(enL10n.footer_loading)));
        expect(find.text(zhL10n.footer_loading), findsOneWidget);

        await gesture.up();
        controller.finishLoad(IndicatorResult.noMore);
        await tester.pump(const Duration(milliseconds: 300));
      },
    );
  });

  group('Artwork detail & profile header loading indicators', () {
    testWidgets(
      'IllustVerticalPage renders AppLoadingView with default primary spinner when data is null',
      (tester) async {
        final store = _StubIllustStore(42, null);
        tester.view.physicalSize = const Size(400, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapApp(
            child: IllustLightingPage(id: 42, store: store),
          ),
        );
        await tester.pump();

        expect(find.byType(AppLoadingView), findsOneWidget);
        final indicator = tester.widget<CircularProgressIndicator>(
          find.descendant(
            of: find.byType(AppLoadingView),
            matching: find.byType(CircularProgressIndicator),
          ),
        );
        expect(indicator.color, isNull);
      },
    );

    testWidgets(
      'IllustRowPage renders AppLoadingView with default primary spinner when data is null',
      (tester) async {
        final store = _StubIllustStore(43, null);
        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrapApp(
            child: IllustRowPage(id: 43, store: store),
          ),
        );
        await tester.pump();

        expect(find.byType(AppLoadingView), findsOneWidget);
        final indicator = tester.widget<CircularProgressIndicator>(
          find.descendant(
            of: find.byType(AppLoadingView),
            matching: find.byType(CircularProgressIndicator),
          ),
        );
        expect(indicator.color, isNull);
      },
    );

    testWidgets(
      'UserProfileHeaderSliver renders primary-colored CircularProgressIndicator without secondary override when userDetail is null',
      (tester) async {
        final userStore = _StubUserStore(99, null, null);
        final tabController = TabController(length: 3, vsync: tester);
        final scrollController = ScrollController();
        addTearDown(tabController.dispose);
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapApp(
            child: Scaffold(
              body: NestedScrollView(
                controller: scrollController,
                headerSliverBuilder: (context, innerBoxIsScrolled) => [
                  UserProfileHeaderSliver(
                    userId: 99,
                    userStore: userStore,
                    tabController: tabController,
                    scrollController: scrollController,
                    innerBoxIsScrolled: innerBoxIsScrolled,
                    popupMenu: const SizedBox.shrink(),
                    onSaveBackground: (_) async {},
                    onSaveAvatar: () async {},
                    onFollowPressed: () async {},
                    onFollowConfirm: (_, __) {},
                  ),
                ],
                body: TabBarView(
                  controller: tabController,
                  children: const [
                    SizedBox.shrink(),
                    SizedBox.shrink(),
                    SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final indicatorFinder = find.descendant(
          of: find.byType(UserProfileHeaderSliver),
          matching: find.byType(CircularProgressIndicator),
        );
        expect(indicatorFinder, findsOneWidget);
        final indicator = tester.widget<CircularProgressIndicator>(
          indicatorFinder,
        );
        expect(indicator.color, isNull);
      },
    );
  });

  group('NetworkSettingPage 24dp check indicator', () {
    testWidgets(
      'NetworkSettingPage constrains _buildCheckIcon CircularProgressIndicator to 24x24 with strokeWidth 2.5',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(child: const NetworkSettingPage(autoCheck: false)),
        );
        await tester.pump();

        final indicators = tester
            .widgetList<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator),
            )
            .toList();
        expect(indicators, hasLength(2));
        for (final indicator in indicators) {
          expect(indicator.strokeWidth, 2.5);
        }

        final sizedBoxes = tester
            .widgetList<SizedBox>(
              find.ancestor(
                of: find.byType(CircularProgressIndicator),
                matching: find.byType(SizedBox),
              ),
            )
            .where((box) => box.width == 24 && box.height == 24)
            .toList();
        expect(sizedBoxes, hasLength(2));
      },
    );
  });

  group('UpdatePage loading and error retry', () {
    testWidgets(
      'UpdatePage shows AppLoadingView while fetching, AppErrorView on failure, and recovers via onRetry',
      (tester) async {
        var attempt = 0;
        final releaseFirstAttempt = Completer<void>();
        final dio = Dio();
        dio.httpClientAdapter = _FakeReleaseAdapter((options) async {
          attempt++;
          if (attempt == 1) {
            await releaseFirstAttempt.future;
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              error: 'SocketException: Failed host lookup',
            );
          }
          return ResponseBody.fromString(
            jsonEncode({
              'tag_name': 'v2.0.0',
              'body': 'Release notes for v2.0.0',
              'assets': [
                {
                  'browser_download_url':
                      'https://example.com/pixez-v2.0.0.apk',
                },
              ],
            }),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        await tester.pumpWidget(_wrapApp(child: UpdatePage(dio: dio)));
        await tester.pump();

        // Loading state uses AppLoadingView
        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(find.byType(AppErrorView), findsNothing);

        // Fail first attempt -> AppErrorView with retry button
        releaseFirstAttempt.complete();
        await tester.pumpAndSettle();

        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.byType(AppLoadingView), findsNothing);

        // Tap retry -> clears error, calls initData(), renders release info
        final l10n = AppLocalizations.of(
          tester.element(find.byType(UpdatePage)),
        )!;
        await tester.tap(find.text(l10n.retry));
        await tester.pumpAndSettle();

        expect(attempt, 2);
        expect(find.byType(AppErrorView), findsNothing);
        expect(find.text('v2.0.0'), findsOneWidget);
        expect(find.text('Release notes for v2.0.0'), findsOneWidget);
      },
    );
  });

  group('SearchPage RefreshIndicator surface container color', () {
    testWidgets(
      'SearchPage sets RefreshIndicator.backgroundColor to colorScheme.surfaceContainerHigh',
      (tester) async {
        apiClient.httpClient.httpClientAdapter = _StubSearchAdapter();
        accountStore.now = AccountPersist(
          id: 1,
          userId: '100',
          userImage: 'https://example.com/u.png',
          accessToken: 'token',
          refreshToken: 'refresh',
          deviceToken: 'device',
          passWord: 'pw',
          name: 'Tester',
          account: 'tester',
          mailAddress: 'tester@example.com',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );

        final amoledTheme = AppTheme.buildTheme(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
          ),
          isAMOLED: true,
        );

        await tester.pumpWidget(
          _wrapApp(theme: amoledTheme, child: const Scaffold(body: SearchPage())),
        );
        await tester.pumpAndSettle();

        final refreshIndicator = tester.widget<RefreshIndicator>(
          find.byType(RefreshIndicator),
        );
        expect(
          refreshIndicator.backgroundColor,
          amoledTheme.colorScheme.surfaceContainerHigh,
        );
        expect(
          refreshIndicator.backgroundColor,
          isNot(equals(amoledTheme.scaffoldBackgroundColor)),
        );
      },
    );
  });
}
