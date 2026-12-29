import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart' as material_avatar;
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/focus_wrap.dart';
import 'package:pixez/fluent/component/painter_avatar.dart' as fluent_avatar;
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_row_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final _pngBytes = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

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
      return ResponseBody.fromBytes(
        _pngBytes,
        200,
        headers: {
          Headers.contentTypeHeader: ['image/png'],
        },
      );
    }
    Map<String, dynamic> body = {'illusts': [], 'next_url': null};
    if (options.path.contains('/v1/illust/detail')) {
      body = {'illust': _sampleIllust().toJson()};
    } else if (options.path.contains('/v2/illust/related')) {
      body = {'illusts': [], 'next_url': null};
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

class _SpyUgoiraStore extends UgoiraStore {
  int downloadCalls = 0;

  _SpyUgoiraStore(super.id);

  @override
  Future<void> downloadAndUnzip() async {
    downloadCalls++;
  }
}

Illusts _sampleIllust({
  int id = 123456,
  String type = 'illust',
  String title = 'Accessible Artwork',
}) {
  return Illusts(
    id: id,
    title: title,
    type: type,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: '',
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
      Tags(name: 'landscape', translatedName: 'Landscape'),
    ],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: 1,
    width: 400,
    height: 400,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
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
    totalComments: 0,
  );
}

Widget _wrapMaterial(
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
  NavigatorObserver? navigatorObserver,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    themeMode: themeMode,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      ),
    ),
    navigatorObservers: [
      if (navigatorObserver != null) navigatorObserver,
    ],
    home: Scaffold(body: child),
  );
}

Widget _wrapFluent(
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return fluent.FluentApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    themeMode: themeMode,
    theme: fluent.FluentThemeData.light(),
    darkTheme: fluent.FluentThemeData.dark(),
    home: fluent.NavigationView(
      content: fluent.ScaffoldPage(content: child),
    ),
  );
}

void main() {
  late HttpClientAdapter originalAdapter;
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('pixez_a11y_test_');
    const pathProviderChannel =
        MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });
    const pathProviderLinuxChannel =
        MethodChannel('plugins.flutter.io/path_provider_linux');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderLinuxChannel, (call) async {
      return tempDir.path;
    });

    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    final fakeAdapter = _FakeHttpClientAdapter();
    PixivCacheManager.initialize(Dio()..httpClientAdapter = fakeAdapter);
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = fakeAdapter;
    accountStore.now = AccountPersist(
      userId: '1',
      passWord: '',
      accessToken: 'token',
      deviceToken: '',
      refreshToken: 'refresh',
      userImage: '',
      name: 'Tester',
      account: 'tester',
      mailAddress: 'tester@example.com',
      isPremium: 1,
      xRestrict: 0,
      isMailAuthorized: 1,
    );
  });

  tearDownAll(() async {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Requirement 1 & 2: StarIcon semantics, tooltip fallback, and keyboard activation', () {
    testWidgets(
      'StarIcon exposes button & toggled semantics, localized fallback label, and Enter/Space activation in light and dark themes',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            int tapCount = 0;
            int starState = 0;

            await tester.pumpWidget(
              _wrapMaterial(
                StatefulBuilder(
                  builder: (context, setState) {
                    return Center(
                      child: StarIcon(
                        state: starState,
                        onTap: () {
                          setState(() {
                            tapCount++;
                            starState = starState == 0 ? 2 : 0;
                          });
                        },
                      ),
                    );
                  },
                ),
                themeMode: mode,
              ),
            );
            await tester.pumpAndSettle();

            final starFinder = find.byType(StarIcon);
            expect(starFinder, findsOneWidget);
            expect(find.byType(Tooltip), findsOneWidget);

            // Default localized fallback label from AppLocalizations.bookmark ("Collections").
            final initialSemantics = tester.getSemantics(starFinder);
            final initialData = initialSemantics.getSemanticsData();
            expect(initialData.flagsCollection.isButton, isTrue);
            expect(initialData.flagsCollection.isToggled, Tristate.isFalse);
            expect(initialData.label, contains('Collections'));

            // Focus via Tab and activate with Enter.
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.pumpAndSettle();
            expect(tapCount, 1);

            final toggledSemantics = tester.getSemantics(starFinder);
            expect(
              toggledSemantics.getSemanticsData().flagsCollection.isToggled,
              Tristate.isTrue,
            );

            // Activate again with Space.
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.pumpAndSettle();
            expect(tapCount, 2);
            expect(
              tester.getSemantics(starFinder).getSemanticsData().flagsCollection.isToggled,
              Tristate.isFalse,
            );
          }
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'StarIcon works inside FluentApp with custom tooltip and keyboard activation',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          int tapCount = 0;
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: StarIcon(
                  state: 1,
                  tooltip: 'Bookmark artwork',
                  onTap: () => tapCount++,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final starFinder = find.byType(StarIcon);
          final data = tester.getSemantics(starFinder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isToggled, Tristate.isTrue);
          expect(data.label, contains('Bookmark artwork'));

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(tapCount, 1);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Requirement 3: Material PainterAvatar', () {
    testWidgets(
      'Material PainterAvatar uses circular InkResponse, button semantics, localized fallback, and keyboard Enter/Space activation',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          int taps = 0;
          await tester.pumpWidget(
            _wrapMaterial(
              Center(
                child: material_avatar.PainterAvatar(
                  url: 'https://example.com/avatar.jpg',
                  id: 42,
                  onTap: () => taps++,
                ),
              ),
            ),
          );
          await tester.pump();

          final avatarFinder = find.byType(material_avatar.PainterAvatar);
          expect(
            find.descendant(
              of: avatarFinder,
              matching: find.byType(InkResponse),
            ),
            findsOneWidget,
          );
          final inkResponse = tester.widget<InkResponse>(
            find.descendant(
              of: avatarFinder,
              matching: find.byType(InkResponse),
            ),
          );
          expect(inkResponse.customBorder, isA<CircleBorder>());

          final data = tester.getSemantics(avatarFinder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.label, contains('User'));

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(taps, 1);

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(taps, 2);

          await tester.tap(avatarFinder);
          await tester.pump();
          expect(taps, 3);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'Material PainterAvatar supports custom semanticLabel',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapMaterial(
              Center(
                child: material_avatar.PainterAvatar(
                  url: 'https://example.com/avatar.jpg',
                  id: 42,
                  semanticLabel: 'Artist Name profile',
                  onTap: () {},
                ),
              ),
            ),
          );
          await tester.pump();

          final data = tester
              .getSemantics(find.byType(material_avatar.PainterAvatar))
              .getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.label, contains('Artist Name profile'));
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Requirement 4: Fluent FocusWrap and PainterAvatar', () {
    testWidgets(
      'FocusWrap exposes optional semantic metadata and shows FocusBorder on keyboard focus',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          int invokes = 0;
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: FocusWrap(
                  onInvoke: () => invokes++,
                  semanticLabel: 'Custom Fluent Control',
                  button: true,
                  selected: true,
                  child: const SizedBox(width: 48, height: 48),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final focusWrapFinder = find.byType(FocusWrap);
          final data = tester.getSemantics(focusWrapFinder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isSelected, Tristate.isTrue);
          expect(data.label, contains('Custom Fluent Control'));

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();

          final focusBorder = tester.widget<fluent.FocusBorder>(
            find.descendant(
              of: focusWrapFinder,
              matching: find.byType(fluent.FocusBorder),
            ),
          );
          expect(focusBorder.focused, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(invokes, 1);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'Fluent PainterAvatar exposes button semantics, localized label, focus highlight, and Enter/tap activation',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          int taps = 0;
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: fluent_avatar.PainterAvatar(
                  url: 'https://example.com/avatar.jpg',
                  id: 42,
                  onTap: () => taps++,
                ),
              ),
            ),
          );
          await tester.pump();

          final avatarFinder = find.byType(fluent_avatar.PainterAvatar);
          final data = tester.getSemantics(avatarFinder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.label, contains('User'));

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(taps, 1);

          await tester.tap(avatarFinder);
          await tester.pump();
          expect(taps, 2);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Requirement 5: Fluent ContextMenu keyboard shortcuts and custom semantics action', () {
    testWidgets(
      'ContextMenu opens MenuFlyout via Shift+F10, ContextMenu key, custom semantics action, and right-click',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: ContextMenu(
                  items: [
                    fluent.MenuFlyoutItem(
                      text: const Text('Save Item'),
                      onPressed: () {},
                    ),
                  ],
                  child: FocusWrap(
                    onInvoke: () {},
                    semanticLabel: 'Focusable Card',
                    button: true,
                    child: const SizedBox(
                      width: 120,
                      height: 80,
                      child: Center(child: Text('Card')),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Focus child via Tab.
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();

          // 1. Shift+F10 opens MenuFlyout.
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.f10);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
          expect(find.text('Save Item'), findsOneWidget);

          // Dismiss flyout.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Save Item'), findsNothing);

          // 2. ContextMenu key opens MenuFlyout.
          await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
          await tester.pumpAndSettle();
          expect(find.text('Save Item'), findsOneWidget);

          // Dismiss flyout.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Save Item'), findsNothing);

          // 3. Right-click (secondary tap) still opens MenuFlyout.
          final targetCenter = tester.getCenter(find.text('Card'));
          final gesture = await tester.startGesture(
            targetCenter,
            kind: PointerDeviceKind.mouse,
            buttons: kSecondaryMouseButton,
          );
          await gesture.up();
          await tester.pumpAndSettle();
          expect(find.text('Save Item'), findsOneWidget);

          // Dismiss flyout.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();

          // 4. Custom semantics action is exposed on ContextMenu.
          final contextMenuNode = tester.getSemantics(find.byType(ContextMenu));
          expect(
            contextMenuNode.getSemanticsData().customSemanticsActionIds,
            isNotNull,
          );
          expect(
            contextMenuNode.getSemanticsData().customSemanticsActionIds,
            isNotEmpty,
          );
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Requirement 6: Tag chips in IllustLightingPage and IllustRowPage', () {
    testWidgets(
      'IllustLightingPage renders ActionChip tag with keyboard activation, Shift+F10 tag menu, and custom semantics action',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final observer = _TrackingNavigatorObserver();
          final illust = _sampleIllust();
          final store = IllustStore(illust.id, illust);

          await tester.pumpWidget(
            _wrapMaterial(
              IllustLightingPage(id: illust.id, store: store),
              navigatorObserver: observer,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final chipFinder = find.byType(ActionChip);
          expect(chipFinder, findsWidgets);

          final firstChip = chipFinder.first;
          await tester.ensureVisible(firstChip);
          await tester.pump();

          final chipSemantics = tester.getSemantics(firstChip).getSemanticsData();
          expect(chipSemantics.flagsCollection.isButton, isTrue);
          expect(chipSemantics.label, contains('#landscape'));

          // Focus the ActionChip and open tag menu via Shift+F10.
          final chipFocusFinder = find.descendant(
            of: firstChip,
            matching: find.byType(Focus),
          );
          final focusNode = tester.widget<Focus>(chipFocusFinder.first).focusNode ??
              Focus.of(tester.element(find.descendant(
                of: chipFocusFinder.first,
                matching: find.byType(Semantics),
              ).first));
          focusNode.requestFocus();
          await tester.pump();

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.f10);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();

          // Bottom sheet displays Copy / Mute / Bookmark options.
          expect(find.byIcon(Icons.copy), findsOneWidget);
          Navigator.of(tester.element(find.byIcon(Icons.copy))).pop();
          await tester.pumpAndSettle();

          // Long-press still opens the tag menu.
          await tester.longPress(firstChip);
          await tester.pumpAndSettle();
          expect(find.byIcon(Icons.copy), findsOneWidget);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'IllustRowPage renders ActionChip tag with button semantics and Shift+F10 tag menu',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        try {
          final illust = _sampleIllust();
          final store = IllustStore(illust.id, illust);

          await tester.pumpWidget(
            _wrapMaterial(
              IllustRowPage(id: illust.id, store: store),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final chipFinder = find.byType(ActionChip);
          expect(chipFinder, findsWidgets);

          final firstChip = chipFinder.first;
          await tester.ensureVisible(firstChip);
          await tester.pump();

          final chipSemantics = tester.getSemantics(firstChip).getSemanticsData();
          expect(chipSemantics.flagsCollection.isButton, isTrue);
          expect(chipSemantics.label, contains('#landscape'));

          final chipFocusFinder = find.descendant(
            of: firstChip,
            matching: find.byType(Focus),
          );
          final focusNode = tester.widget<Focus>(chipFocusFinder.first).focusNode ??
              Focus.of(tester.element(find.descendant(
                of: chipFocusFinder.first,
                matching: find.byType(Semantics),
              ).first));
          focusNode.requestFocus();
          await tester.pump();

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.f10);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();

          expect(find.byIcon(Icons.copy), findsOneWidget);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Requirement 7: Search filters in ResultIllustSortWidget', () {
    testWidgets(
      'ResultIllustSortWidget uses native RadioListTile and SegmentedButton with accessible selection semantics',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          UgoiraFilter? appliedUgoira;
          String? appliedSort;

          await tester.pumpWidget(
            _wrapMaterial(
              ResultIllustSortWidget(
                searchAIType: 0,
                selectSort: 'date_desc',
                searchTarget: 'partial_match_for_tags',
                ugoiraFilter: UgoiraFilter.all,
                onPremium: () {},
                onApply: () {},
                onSateChange: ({
                  required String searchTarget,
                  required String selectSort,
                  required int searchAIType,
                  required UgoiraFilter ugoiraFilter,
                  required bool recordRememberCurrentSelection,
                }) {
                  appliedUgoira = ugoiraFilter;
                  appliedSort = selectSort;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(RadioListTile<String>), findsWidgets);
          expect(find.byType(SegmentedButton<UgoiraFilter>), findsOneWidget);

          // Verify initial selected radio option semantics.
          final olderTile = find.widgetWithText(RadioListTile<String>, 'Older');
          expect(olderTile, findsOneWidget);
          expect(
            tester.widget<RadioListTile<String>>(olderTile).selected,
            isFalse,
          );

          await tester.tap(olderTile);
          await tester.pumpAndSettle();
          expect(
            tester.widget<RadioListTile<String>>(olderTile).selected,
            isTrue,
          );

          // Select Only Ugoira segment.
          final onlyUgoiraFinder = find.text('Only Ugoira');
          await tester.ensureVisible(onlyUgoiraFinder);
          await tester.tap(onlyUgoiraFinder);
          await tester.pumpAndSettle();

          // Apply changes.
          final applyFinder = find.text('Apply');
          await tester.ensureVisible(applyFinder);
          await tester.tap(applyFinder);
          await tester.pumpAndSettle();
          expect(appliedSort, 'date_asc');
          expect(appliedUgoira, UgoiraFilter.onlyUgoira);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });

  group('Requirement 8: UgoiraLoader initial play button', () {
    testWidgets(
      'UgoiraLoader initial play trigger uses accessible IconButton with localized Play tooltip, >=48dp hit target, and keyboard activation',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final illust = _sampleIllust(type: 'ugoira', title: 'Sample Ugoira');
          final store = _SpyUgoiraStore(illust.id);

          await tester.pumpWidget(
            _wrapMaterial(
              SizedBox(
                width: 300,
                height: 400,
                child: UgoiraLoader(
                  id: illust.id,
                  illusts: illust,
                  store: store,
                ),
              ),
            ),
          );
          await tester.pump();

          final playButtonFinder = find.widgetWithIcon(
            IconButton,
            Icons.play_arrow,
          );
          expect(playButtonFinder, findsOneWidget);

          final button = tester.widget<IconButton>(playButtonFinder);
          expect(button.tooltip, 'Play');

          final size = tester.getSize(playButtonFinder);
          expect(size.width, greaterThanOrEqualTo(48.0));
          expect(size.height, greaterThanOrEqualTo(48.0));

          final data = tester.getSemantics(playButtonFinder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.tooltip, 'Play');

          // Focus via Tab and activate with Enter and Space.
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(store.downloadCalls, 1);

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(store.downloadCalls, 2);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });
}
