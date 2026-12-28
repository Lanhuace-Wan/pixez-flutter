import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/detail_jump_button.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_detail_top_bar.dart';
import 'package:pixez/page/picture/illust_multi_choice_save_sheet.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/tag_for_illust_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Uint8List _createSolidPngBytes() {
  final image = img.Image(width: 64, height: 64);
  img.fill(image, color: img.ColorRgb8(240, 240, 240));
  return Uint8List.fromList(img.encodePng(image));
}

class _StubImageHttpAdapter implements HttpClientAdapter {
  _StubImageHttpAdapter(this.pngBytes);

  final Uint8List pngBytes;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      pngBytes,
      200,
      headers: {
        Headers.contentTypeHeader: ['image/png'],
        Headers.contentLengthHeader: [pngBytes.length.toString()],
      },
    );
  }
}

Illusts _buildIllust({int pageCount = 3}) {
  final metaPages = pageCount > 1
      ? List.generate(
          pageCount,
          (i) => MetaPages(
            imageUrls: MetaPagesImageUrls(
              squareMedium: 'https://example.com/p${i}_sq.png',
              medium: 'https://example.com/p${i}_med.png',
              large: 'https://example.com/p${i}_large.png',
              original: 'https://example.com/p${i}_orig.png',
            ),
          ),
        )
      : <MetaPages>[];

  return Illusts(
    id: 12345678,
    title: 'MD3 Illustration Detail Title',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/single_sq.png',
      medium: 'https://example.com/single_med.png',
      large: 'https://example.com/single_large.png',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 77,
      name: 'Test Artist Name',
      account: 'test_artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/avatar.png',
      ),
      isFollowed: false,
    ),
    tags: [
      Tags(name: 'scenery', translatedName: 'Landscape'),
      Tags(name: 'original', translatedName: 'Original'),
    ],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: pageCount,
    width: 1920,
    height: 1080,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/single_orig.png',
    ),
    metaPages: metaPages,
    totalView: 9876543,
    totalBookmarks: 123456,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    totalComments: 42,
    illustAIType: 1,
  );
}

class _FakeLightingStore extends LightingStore {
  _FakeLightingStore({
    String? initialNextUrl,
    required this.onFetchNext,
  }) : super(ApiSource(futureGet: () async => Response(requestOptions: RequestOptions()))) {
    nextUrl = initialNextUrl;
  }

  final Future<bool> Function() onFetchNext;

  @override
  Future<bool> fetchNext() => onFetchNext();
}

Widget _wrapApp({
  required Widget home,
  Brightness brightness = Brightness.light,
  bool isAmoled = false,
  bool disableAnimations = false,
  Size? size,
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: brightness,
  );
  final theme = AppTheme.buildTheme(
    colorScheme: scheme,
    isAMOLED: isAmoled,
  );
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    builder: (context, child) {
      final baseMedia = MediaQuery.of(context);
      return MediaQuery(
        data: baseMedia.copyWith(
          disableAnimations: disableAnimations,
          size: size ?? baseMedia.size,
        ),
        child: child ?? const SizedBox.shrink(),
      );
    },
    home: home,
  );
}

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    tempDir = await Directory.systemTemp.createTemp('pixez_illust_md3_test_');
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      return tempDir.path;
    });

    final stubDio = Dio()..httpClientAdapter = _StubImageHttpAdapter(_createSolidPngBytes());
    apiClient.httpClient.httpClientAdapter = stubDio.httpClientAdapter;
    PixivCacheManager.initialize(stubDio);
    await muteStore.fetchBanIllusts();
    await muteStore.fetchBanTags();
    await bookTagStore.init();
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('IllustDetailTopBar and IllustDetailOverflowMenu', () {
    for (final mode in [
      (label: 'light', brightness: Brightness.light, amoled: false),
      (label: 'dark', brightness: Brightness.dark, amoled: false),
      (label: 'AMOLED', brightness: Brightness.dark, amoled: true),
    ]) {
      testWidgets(
        'renders scrim, tonal buttons, localized tooltips, and MD3 MenuAnchor tokens in ${mode.label} mode',
        (tester) async {
          final illust = _buildIllust();
          final illustStore = IllustStore(illust.id, illust);
          final scrollController = ScrollController();
          final anchorKey = GlobalKey();
          addTearDown(scrollController.dispose);

          await tester.pumpWidget(
            _wrapApp(
              brightness: mode.brightness,
              isAmoled: mode.amoled,
              home: Scaffold(
                body: Stack(
                  children: [
                    ListView(
                      controller: scrollController,
                      children: [
                        const SizedBox(height: 1200),
                        SizedBox(key: anchorKey, height: 100),
                      ],
                    ),
                    IllustDetailTopBar(
                      illustId: illust.id,
                      illusts: illust,
                      illustStore: illustStore,
                      detailAnchorKey: anchorKey,
                      scrollController: scrollController,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();

          final scaffoldContext = tester.element(find.byType(Scaffold));
          final theme = Theme.of(scaffoldContext);
          final colorScheme = theme.colorScheme;

          // Verify AMOLED pure black canvas is preserved.
          if (mode.amoled) {
            expect(theme.scaffoldBackgroundColor, const Color(0xFF000000));
            expect(colorScheme.surface, const Color(0xFF000000));
          }

          // Verify gradient scrim exists inside IllustDetailTopBar.
          final decoratedBox = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byType(IllustDetailTopBar),
              matching: find.byType(DecoratedBox),
            ).first,
          );
          final decoration = decoratedBox.decoration as BoxDecoration;
          expect(decoration.gradient, isA<LinearGradient>());

          // Verify localized tooltips and >=48dp touch targets on back, jump, overflow.
          expect(find.byTooltip('Back'), findsOneWidget);
          expect(find.byTooltip('User info'), findsOneWidget);
          expect(find.byTooltip('More'), findsOneWidget);

          for (final tooltip in ['Back', 'User info', 'More']) {
            final size = tester.getSize(find.byTooltip(tooltip));
            expect(size.width, greaterThanOrEqualTo(48.0));
            expect(size.height, greaterThanOrEqualTo(48.0));
          }

          // Verify MenuAnchor MD3 specs.
          final menuAnchor = tester.widget<MenuAnchor>(find.byType(MenuAnchor));
          final menuStyle = menuAnchor.style!;
          expect(
            menuStyle.backgroundColor?.resolve({}),
            colorScheme.surfaceContainer,
          );
          expect(menuStyle.elevation?.resolve({}), 3.0);
          expect(menuStyle.shadowColor?.resolve({}), colorScheme.shadow);
          expect(
            menuStyle.shape?.resolve({}),
            const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(4)),
            ),
          );
          if (mode.amoled) {
            expect(
              menuStyle.backgroundColor?.resolve({}),
              isNot(const Color(0xFF000000)),
            );
          }

          // Open overflow menu and verify author header & actions.
          await tester.tap(find.byTooltip('More'));
          await tester.pumpAndSettle();

          expect(find.text('Test Artist Name'), findsOneWidget);
          expect(find.text('Save selected'), findsOneWidget);
          expect(find.text('Copy illust info'), findsOneWidget);
          expect(find.text('Share'), findsOneWidget);
          expect(find.text('Link'), findsOneWidget);
          expect(find.text('Mute'), findsOneWidget);
          expect(find.text('Report'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'DetailJumpButton respects reduced motion when disableAnimations is true',
      (tester) async {
        final scrollController = ScrollController();
        final anchorKey = GlobalKey();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapApp(
            disableAnimations: true,
            home: Scaffold(
              body: Stack(
                children: [
                  SingleChildScrollView(
                    controller: scrollController,
                    child: Column(
                      children: [
                        const SizedBox(height: 1500),
                        SizedBox(key: anchorKey, height: 100, child: const Text('Anchor')),
                        const SizedBox(height: 500),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: DetailJumpButton(
                      anchorKey: anchorKey,
                      scrollController: scrollController,
                      filledTonal: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(scrollController.offset, 0.0);
        await tester.tap(find.byType(DetailJumpButton));
        await tester.pumpAndSettle();
        expect(scrollController.offset, greaterThan(0.0));
      },
    );

    testWidgets(
      'CommonBackArea preserves long-press-to-home interaction',
      (tester) async {
        await tester.pumpWidget(
          _wrapApp(
            home: const Scaffold(
              body: Center(child: CommonBackArea(filledTonal: true)),
            ),
          ),
        );
        await tester.pump();

        expect(find.byIcon(Icons.home), findsNothing);
        await tester.longPress(find.byType(CommonBackArea));
        await tester.pump();
        expect(find.byIcon(Icons.home), findsOneWidget);
      },
    );
  });

  group('Shared multi-page save sheet', () {
    testWidgets(
      'uses colorScheme.primary indicators, FilledButton.icon CTA, and respects reduced motion',
      (tester) async {
        final illust = _buildIllust(pageCount: 3);
        final illustStore = IllustStore(illust.id, illust);
        List<bool>? savedSelection;

        await tester.pumpWidget(
          _wrapApp(
            brightness: Brightness.dark,
            isAmoled: true,
            disableAnimations: true,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showIllustMultiChoiceSaveSheet(
                      context: context,
                      illust: illust,
                      illustStore: illustStore,
                      onSaveChoice: (_, selected) {
                        savedSelection = List<bool>.from(selected);
                      },
                    );
                  },
                  child: const Text('Open Save Sheet'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Save Sheet'));
        await tester.pumpAndSettle();

        final sheetContext = tester.element(find.byType(BottomSheet));
        final colorScheme = Theme.of(sheetContext).colorScheme;

        // Verify inherits buildAppBottomSheetTheme drag handle.
        final bottomSheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
        expect(bottomSheet.showDragHandle, isTrue);

        // Reduced motion: AnimatedContainer uses Duration.zero.
        final animatedContainer = tester.widget<AnimatedContainer>(
          find.byType(AnimatedContainer).first,
        );
        expect(animatedContainer.duration, Duration.zero);

        // Tap first thumbnail inside GridView and verify primary check badge.
        await tester.tap(
          find
              .descendant(
                of: find.byType(GridView),
                matching: find.byType(InkWell),
              )
              .first,
        );
        await tester.pumpAndSettle();

        final checkIcon = tester.widget<Icon>(find.byIcon(Icons.check));
        expect(checkIcon.color, colorScheme.onPrimary);

        // Verify Save button is a FilledButton (>=48dp height) and triggers save.
        final saveButtonFinder = find.widgetWithText(FilledButton, 'Save');
        expect(saveButtonFinder, findsOneWidget);
        expect(tester.getSize(saveButtonFinder).height, greaterThanOrEqualTo(48.0));

        await tester.tap(saveButtonFinder);
        await tester.pumpAndSettle();
        expect(savedSelection, [true, false, false]);
      },
    );
  });

  group('TagForIllustPage MD3 upgrades', () {
    testWidgets(
      'exposes tooltips, explicit switch label, keyboard submit, primary CheckboxListTile, and AppErrorView',
      (tester) async {
        final store = TagForIllustStore(999);
        store.tags.add(TagsR(name: 'existing_tag', isRegistered: false));
        store.checkList.add(false);

        await tester.pumpWidget(
          _wrapApp(
            home: Scaffold(
              body: TagForIllustPage(id: 999, store: store),
            ),
          ),
        );
        await tester.pump();

        final colorScheme = Theme.of(
          tester.element(find.byType(TagForIllustPage)),
        ).colorScheme;

        // Tooltips on select-all, add, confirm.
        expect(find.byTooltip('All'), findsOneWidget);
        expect(find.byTooltip('Add'), findsOneWidget);
        expect(find.byTooltip('OK'), findsOneWidget);

        // Explicit public/private label paired with Switch.
        expect(find.text('Public'), findsOneWidget);
        await tester.tap(find.byType(Switch));
        await tester.pump();
        expect(find.text('Private'), findsOneWidget);

        // TextField hintText/labelText and keyboard submit.
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.decoration?.labelText, 'Tag');
        expect(textField.decoration?.hintText, 'Tag');
        await tester.enterText(find.byType(TextField), 'new_keyboard_tag');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();

        expect(find.text('new_keyboard_tag'), findsOneWidget);

        // CheckboxListTile uses colorScheme.primary and >=48dp height.
        final checkboxTileFinder = find.byType(CheckboxListTile).first;
        final checkboxTile = tester.widget<CheckboxListTile>(checkboxTileFinder);
        expect(checkboxTile.activeColor, colorScheme.primary);
        expect(
          tester.getSize(checkboxTileFinder).height,
          greaterThanOrEqualTo(48.0),
        );

        // Error state renders AppErrorView instead of Text(':(').
        store.errorMessage = 'SocketException: failed host lookup';
        await tester.pump();
        expect(find.byType(AppErrorView), findsOneWidget);
        expect(find.text(':('), findsNothing);
      },
    );
  });

  group('IllustDetailContent MD3 metadata, comment target, and tag sheet', () {
    testWidgets(
      'wraps metadata cleanly on narrow viewport, provides >=48dp comment button, and shows confirmation snackbars on Ban and Bookmark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final illust = _buildIllust();
        final illustStore = IllustStore(illust.id, illust);

        await tester.pumpWidget(
          _wrapApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: IllustDetailContent(
                  illusts: illust,
                  illustStore: illustStore,
                  loadAbout: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);

        // Metadata icons use 16dp size and colorScheme.onSurfaceVariant.
        final colorScheme = Theme.of(
          tester.element(find.byType(IllustDetailContent)),
        ).colorScheme;
        final eyeIcon = tester.widget<Icon>(find.byIcon(Icons.remove_red_eye));
        expect(eyeIcon.size, 16.0);
        expect(eyeIcon.color, colorScheme.onSurfaceVariant);

        // Comment trigger is an MD3 button with >=48dp height.
        final commentButtonFinder = find.byIcon(Icons.comment);
        final textButtonFinder = find.ancestor(
          of: commentButtonFinder,
          matching: find.byType(TextButton),
        );
        expect(textButtonFinder, findsOneWidget);
        expect(
          tester.getSize(textButtonFinder).height,
          greaterThanOrEqualTo(48.0),
        );

        // Long-press tag opens MD3 modal bottom sheet (no SimpleDialog) and Ban shows snackbar.
        await tester.longPress(find.byType(ActionChip).first);
        await tester.pumpAndSettle();
        expect(find.byType(SimpleDialog), findsNothing);
        expect(find.byType(BottomSheet), findsOneWidget);

        await tester.tap(find.text('Mute'));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('scenery has been muted or reported'), findsOneWidget);

        // Dismiss snackbar, then long-press tag and Bookmark shows confirmation snackbar.
        ScaffoldMessenger.of(
          tester.element(find.byType(IllustDetailContent)),
        ).hideCurrentSnackBar();
        await tester.pumpAndSettle();

        await tester.longPress(find.byType(ActionChip).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Collections'));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Bookmarked: scenery'), findsOneWidget);
      },
    );
  });

  group('PictureListNextPage localized states and loading AppBar', () {
    testWidgets('shows AppBar and AppLoadingView while loading', (tester) async {
      final completer = Completer<bool>();
      final store = _FakeLightingStore(
        initialNextUrl: 'https://example.com/next',
        onFetchNext: () => completer.future,
      );

      await tester.pumpWidget(
        _wrapApp(home: PictureListNextPage(lightingStore: store)),
      );
      await tester.pump();

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(AppLoadingView), findsOneWidget);

      completer.complete(true);
      await tester.pump();
    });

    testWidgets('shows localized AppEmptyView when nextUrl is null', (tester) async {
      final store = _FakeLightingStore(
        initialNextUrl: null,
        onFetchNext: () async => true,
      );

      await tester.pumpWidget(
        _wrapApp(home: PictureListNextPage(lightingStore: store)),
      );
      await tester.pump();

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(AppEmptyView), findsOneWidget);
      expect(find.text('No more data'), findsOneWidget);
      expect(find.text('No More'), findsNothing);
    });

    testWidgets('shows localized AppErrorView when fetch fails', (tester) async {
      final store = _FakeLightingStore(
        initialNextUrl: 'https://example.com/next',
        onFetchNext: () async => false,
      );

      await tester.pumpWidget(
        _wrapApp(home: PictureListNextPage(lightingStore: store)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppBar), findsOneWidget);
      expect(find.byType(AppErrorView), findsOneWidget);
      expect(find.text('Failed to load. Click to retry'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Load Failed'), findsNothing);
    });
  });
}
