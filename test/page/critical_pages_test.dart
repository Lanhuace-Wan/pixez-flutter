import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/main.dart'
    show accountStore, bookTagStore, novelHistoryStore, userSetting;
import 'package:pixez/models/account.dart';
import 'package:pixez/models/board_info.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/page/book/tag/book_tag_page.dart';
import 'package:pixez/page/directory/save_mode_choice_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/history/history_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/novel/history/novel_history_page.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const Color testSeed = Color(0xFF42A5F5);

  Widget wrapMaterial(
    Widget child, {
    Brightness brightness = Brightness.light,
    bool isAmoled = false,
  }) {
    return ProviderScope(
      child: MaterialApp(
        scaffoldMessengerKey: rootScaffoldMessengerKey,
        theme: AppThemeBuilder.build(
          brightness: brightness,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: isAmoled,
        ),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: child,
      ),
    );
  }

  Future<void> setViewport(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.themeMode = ThemeMode.light;
    userSetting.isAMOLED = false;
    userSetting.useDynamicColor = false;
    userSetting.schemeVariantIndex = 0;
    userSetting.seedColor = testSeed;
    userSetting.networkMode = NetworkMode.compat;
    userSetting.oauthNetworkMode = NetworkMode.compat;
    userSetting.pictureSource = 'i.pximg.net';
    Constants.type = 0;
    Updater.result = Result.no;
    Updater.latestVersion = null;
    BoardInfo.boardDataLoaded = true;
    BoardInfo.boardList = [];
    accountStore.now = null;
    bookTagStore.bookTagList.clear();
    novelHistoryStore.data.clear();
  });

  tearDown(() {
    accountStore.now = null;
    bookTagStore.bookTagList.clear();
    novelHistoryStore.data.clear();
  });

  final viewports = <String, Size>{
    '360x800': const Size(360, 800),
    '1024x768': const Size(1024, 768),
  };

  group('ThemePage responsive & overflow checks', () {
    for (final entry in viewports.entries) {
      testWidgets('renders with zero overflow at ${entry.key}', (tester) async {
        await setViewport(tester, entry.value);
        await tester.pumpWidget(wrapMaterial(ThemePage()));
        await tester.pumpAndSettle();

        expect(find.byType(ThemePage), findsOneWidget);
        expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('SettingPage hierarchy & overflow checks', () {
    for (final entry in viewports.entries) {
      testWidgets(
        'renders 4 MD3 sections without buried Manga/Novel at ${entry.key} (guest)',
        (tester) async {
          await setViewport(tester, entry.value);
          await tester.pumpWidget(wrapMaterial(const SettingPage()));
          await tester.pumpAndSettle();

          expect(find.byType(SettingPage), findsOneWidget);
          expect(find.text('Theme'), findsOneWidget);
          expect(find.text('Browsing history'), findsOneWidget);
          expect(find.text('Network'), findsOneWidget);
          // Buried Manga & Novel links must be removed from SettingPage.
          expect(find.text('Manga'), findsNothing);
          expect(find.text('Novel'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'handles long account name & email with zero overflow at ${entry.key}',
        (tester) async {
          accountStore.now = AccountPersist(
            userId: '123456',
            userImage: '',
            accessToken: 'token',
            refreshToken: 'refresh',
            deviceToken: '',
            passWord: '',
            name: 'VeryLongPixivArtistDisplayNameThatMustEllipsizeCleanly',
            account: 'very_long_account_name',
            mailAddress: 'very.long.email.address.for.overflow.test@example.com',
            isPremium: 0,
            xRestrict: 0,
            isMailAuthorized: 1,
          );

          await setViewport(tester, entry.value);
          await tester.pumpWidget(wrapMaterial(const SettingPage()));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(
            find.text('VeryLongPixivArtistDisplayNameThatMustEllipsizeCleanly'),
            findsOneWidget,
          );
          expect(find.text('Reveal'), findsOneWidget);

          await tester.tap(find.text('Reveal'));
          await tester.pump();
          expect(find.text('Hide'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('NetworkPage contrast & overflow checks', () {
    for (final entry in viewports.entries) {
      testWidgets(
        'renders with secondaryContainer contrast and zero overflow at ${entry.key}',
        (tester) async {
          await setViewport(tester, entry.value);
          await tester.pumpWidget(
            wrapMaterial(const NetworkPage(automaticallyImplyLeading: true)),
          );
          await tester.pumpAndSettle();

          final element = tester.element(find.byType(NetworkPage));
          final colorScheme = Theme.of(element).colorScheme;

          // Scroll down to reveal Image Site card if needed.
          await tester.scrollUntilVisible(
            find.text('Default'),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          final defaultTile = tester.widget<ListTile>(
            find.ancestor(
              of: find.text('Default'),
              matching: find.byType(ListTile),
            ),
          );
          expect(defaultTile.selected, isTrue);
          expect(
            defaultTile.selectedTileColor,
            equals(colorScheme.secondaryContainer),
          );
          expect(
            defaultTile.selectedColor,
            equals(colorScheme.onSecondaryContainer),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('HistoryPage 2-tab & overflow checks', () {
    for (final entry in viewports.entries) {
      testWidgets(
        'renders [Illust | Novel] tabs without delete FAB and zero overflow at ${entry.key}',
        (tester) async {
          await setViewport(tester, entry.value);
          await tester.pumpWidget(
            wrapMaterial(const HistoryPage(autoFetch: false)),
          );
          await tester.pumpAndSettle();

          expect(find.byType(TabBar), findsOneWidget);
          expect(find.text('Illust'), findsOneWidget);
          expect(find.text('Novel'), findsOneWidget);
          // Clear-all moved from dangerous FAB to AppBar action.
          expect(find.byType(FloatingActionButton), findsNothing);
          expect(find.byIcon(Icons.delete_sweep_outlined), findsOneWidget);

          // Switch to Novel tab and verify NovelHistoryBody renders cleanly.
          await tester.tap(find.text('Novel'));
          await tester.pumpAndSettle();
          expect(find.byType(NovelHistoryBody), findsOneWidget);

          // Tapping Clear-All opens confirmation AlertDialog.
          await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Phase 5 secondary page guardrails', () {
    testWidgets('BookTagPage returns Scaffold without close FAB at 360x800', (
      tester,
    ) async {
      await setViewport(tester, const Size(360, 800));
      await tester.pumpWidget(wrapMaterial(const BookTagPage()));
      await tester.pumpAndSettle();

      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'SaveModeChoicePage uses MD3 SegmentedButton and semantic FAB colors',
      (tester) async {
        await setViewport(tester, const Size(360, 800));
        await tester.pumpWidget(
          wrapMaterial(const SaveModeChoicePage(isFirst: false)),
        );
        await tester.pumpAndSettle();

        final element = tester.element(find.byType(SaveModeChoicePage));
        final colorScheme = Theme.of(element).colorScheme;

        expect(find.byType(SegmentedButton<int>), findsOneWidget);
        final initialFab = tester.widget<FloatingActionButton>(
          find.byType(FloatingActionButton),
        );
        expect(initialFab.backgroundColor, equals(colorScheme.primaryContainer));

        await tester.tap(find.text('Traditional'));
        await tester.pumpAndSettle();

        final legacyFab = tester.widget<FloatingActionButton>(
          find.byType(FloatingActionButton),
        );
        expect(legacyFab.backgroundColor, equals(colorScheme.errorContainer));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('WP-5 foldable two-pane & readable container checks', () {
    testWidgets(
      'SettingPage uses AppReadableContainer on Compact/Medium and AppAdaptiveTwoPane on Expanded & Book hinge',
      (tester) async {
        await setViewport(tester, const Size(360, 800));
        await tester.pumpWidget(wrapMaterial(const SettingPage()));
        await tester.pumpAndSettle();
        expect(find.byType(AppReadableContainer), findsOneWidget);
        expect(find.byType(AppAdaptiveTwoPane), findsNothing);
        expect(tester.takeException(), isNull);

        await setViewport(tester, const Size(1024, 768));
        await tester.pumpWidget(wrapMaterial(const SettingPage()));
        await tester.pumpAndSettle();
        expect(find.byType(AppAdaptiveTwoPane), findsOneWidget);
        expect(find.text('Theme'), findsOneWidget);
        expect(find.text('Browsing history'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await setViewport(tester, const Size(840, 700));
        await tester.pumpWidget(
          wrapMaterial(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(840, 700),
                displayFeatures: <DisplayFeature>[
                  DisplayFeature(
                    bounds: Rect.fromLTWH(420, 0, 0, 700),
                    type: DisplayFeatureType.fold,
                    state: DisplayFeatureState.postureHalfOpened,
                  ),
                ],
              ),
              child: const SettingPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppAdaptiveTwoPane), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ThemePage uses AppReadableContainer on Compact and AppAdaptiveTwoPane on Expanded & Book hinge',
      (tester) async {
        await setViewport(tester, const Size(360, 800));
        await tester.pumpWidget(wrapMaterial(const ThemePage()));
        await tester.pumpAndSettle();
        expect(find.byType(AppReadableContainer), findsOneWidget);
        expect(find.byType(AppAdaptiveTwoPane), findsNothing);
        expect(tester.takeException(), isNull);

        await setViewport(tester, const Size(1024, 768));
        await tester.pumpWidget(wrapMaterial(const ThemePage()));
        await tester.pumpAndSettle();
        expect(find.byType(AppAdaptiveTwoPane), findsOneWidget);
        expect(find.byType(SegmentedButton<ThemeMode>), findsOneWidget);
        expect(tester.takeException(), isNull);

        await setViewport(tester, const Size(840, 700));
        await tester.pumpWidget(
          wrapMaterial(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(840, 700),
                displayFeatures: <DisplayFeature>[
                  DisplayFeature(
                    bounds: Rect.fromLTWH(420, 0, 0, 700),
                    type: DisplayFeatureType.fold,
                    state: DisplayFeatureState.postureHalfOpened,
                  ),
                ],
              ),
              child: const ThemePage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AppAdaptiveTwoPane), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingQualityPage renders inside AppReadableContainer with zero overflow',
      (tester) async {
        debugNetworkImageHttpClientProvider = () => _StubImageHttpClient();
        try {
          for (final entry in viewports.entries) {
            await setViewport(tester, entry.value);
            await tester.pumpWidget(wrapMaterial(const SettingQualityPage()));
            await tester.pumpAndSettle();
            expect(find.byType(AppReadableContainer), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        } finally {
          debugNetworkImageHttpClientProvider = null;
        }
      },
    );
  });
}

// Valid 1x1 transparent PNG used to satisfy NetworkImage loads in widget tests.
final Uint8List _kTransparentPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _StubImageHttpClient extends Fake implements HttpClient {
  @override
  bool autoUncompress = false;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _StubHttpClientRequest();
}

class _StubHttpClientRequest extends Fake implements HttpClientRequest {
  final HttpHeaders _headers = _StubHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  Future<HttpClientResponse> close() async => _StubHttpClientResponse();
}

class _StubHttpHeaders extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _StubHttpClientResponse extends Fake implements HttpClientResponse {
  @override
  int get statusCode => HttpStatus.ok;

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
}
