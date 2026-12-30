import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Tristate;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/component/illust_card.dart' as fluent_card;
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart' as novel_model;
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/theme/theme_page.dart';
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

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.dirPath);
  final String dirPath;

  @override
  Future<String?> getTemporaryPath() async => dirPath;

  @override
  Future<String?> getApplicationSupportPath() async => dirPath;

  @override
  Future<String?> getApplicationDocumentsPath() async => dirPath;
}

class _ControllableHttpAdapter implements HttpClientAdapter {
  Completer<void>? bookmarkCompleter;
  int novelBookmarkAddCalls = 0;
  int novelBookmarkDeleteCalls = 0;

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
    if (options.path.contains('/v2/novel/bookmark/add')) {
      novelBookmarkAddCalls++;
      if (bookmarkCompleter != null) {
        await bookmarkCompleter!.future;
      }
      return ResponseBody.fromString(
        jsonEncode({}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (options.path.contains('/v1/novel/bookmark/delete')) {
      novelBookmarkDeleteCalls++;
      if (bookmarkCompleter != null) {
        await bookmarkCompleter!.future;
      }
      return ResponseBody.fromString(
        jsonEncode({}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'illusts': [], 'next_url': null}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

Illusts _sampleIllust({int id = 999001, bool isBookmarked = false}) {
  return Illusts(
    id: id,
    title: 'Sample Artwork',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/user.jpg',
      ),
      isFollowed: false,
    ),
    tags: [Tags(name: 'art', translatedName: 'Art')],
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
    totalView: 100,
    totalBookmarks: 50,
    isBookmarked: isBookmarked,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

novel_model.Novel _sampleNovel({int id = 555001, bool isBookmarked = false}) {
  return novel_model.Novel(
    id: id,
    title: 'Accessible Novel',
    caption: 'A test novel',
    restrict: 0,
    xRestrict: 0,
    isOriginal: true,
    imageUrls: novel_model.ImageUrls(
      squareMedium: 'https://example.com/nsq.jpg',
      medium: 'https://example.com/nmed.jpg',
      large: 'https://example.com/nlarge.jpg',
    ),
    createDate: DateTime(2026, 1, 1),
    tags: [],
    pageCount: 1,
    textLength: 500,
    user: novel_model.User(
      id: 7,
      name: 'Author',
      account: 'author',
      profileImageUrls: novel_model.ProfileImageUrls(
        medium: 'https://example.com/author.jpg',
      ),
      isFollowed: false,
    ),
    series: novel_model.Series(id: null, title: null),
    isBookmarked: isBookmarked,
    totalBookmarks: 10,
    totalView: 100,
    visible: true,
    totalComments: 0,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: false,
    NovelAIType: 1,
  );
}

Widget _wrapMaterial(
  Widget child, {
  bool disableAnimations = false,
}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(useMaterial3: true),
    builder: (context, inner) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
        ),
        child: inner!,
      );
    },
    home: Scaffold(body: child),
  );
}

Widget _wrapFluent(
  Widget child, {
  bool disableAnimations = false,
}) {
  return fluent.FluentApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, inner) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
        ),
        child: inner!,
      );
    },
    home: fluent.NavigationView(
      content: fluent.ScaffoldPage(content: child),
    ),
  );
}

List<SemanticsNode> _collectButtonNodes(SemanticsNode root) {
  final result = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.getSemanticsData().flagsCollection.isButton) {
      result.add(node);
    }
    if (node.mergeAllDescendantsIntoThisNode) {
      return;
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late _ControllableHttpAdapter httpAdapter;
  late HttpClientAdapter originalAdapter;
  late List<Interceptor> originalInterceptors;
  late PathProviderPlatform originalPathProvider;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    tempDir = await Directory.systemTemp.createTemp('pixez_a11y_bookmark_test');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);

    httpAdapter = _ControllableHttpAdapter();
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    originalInterceptors = List<Interceptor>.from(
      apiClient.httpClient.interceptors,
    );
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = httpAdapter;

    final imageDio = Dio()..httpClientAdapter = httpAdapter;
    PixivCacheManager.initialize(imageDio);
  });

  tearDownAll(() async {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    apiClient.httpClient.interceptors
      ..clear()
      ..addAll(originalInterceptors);
    PathProviderPlatform.instance = originalPathProvider;
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  setUp(() {
    httpAdapter.bookmarkCompleter = null;
    httpAdapter.novelBookmarkAddCalls = 0;
    httpAdapter.novelBookmarkDeleteCalls = 0;
  });

  group('Acceptance Criterion 1: StarIcon non-color pending cue & toggle semantics', () {
    testWidgets(
      'StarIcon renders distinct non-color widgets for states 0, 1, 2 and exposes isToggled only when state == 2',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          int taps = 0;

          // State 0: unbookmarked
          await tester.pumpWidget(
            _wrapMaterial(
              Center(child: StarIcon(state: 0, onTap: () => taps++)),
            ),
          );
          await tester.pump();

          expect(find.byIcon(Icons.favorite_border), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.byIcon(Icons.favorite), findsNothing);
          expect(
            tester.widget<Tooltip>(find.byType(Tooltip)).message,
            'Collections',
          );
          final data0 =
              tester.getSemantics(find.byType(StarIcon)).getSemanticsData();
          expect(data0.flagsCollection.isButton, isTrue);
          expect(data0.flagsCollection.isToggled, Tristate.isFalse);
          expect(data0.flagsCollection.isEnabled, Tristate.isTrue);
          expect(data0.label, 'Collections');

          // State 1: pending (normal motion -> CircularProgressIndicator)
          await tester.pumpWidget(
            _wrapMaterial(
              Center(child: StarIcon(state: 1, onTap: () => taps++)),
            ),
          );
          await tester.pump();

          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          expect(find.byIcon(Icons.favorite), findsNothing);
          expect(find.byIcon(Icons.favorite_border), findsNothing);
          expect(
            tester.widget<Tooltip>(find.byType(Tooltip)).message,
            'Bookmarking...',
          );
          final data1 =
              tester.getSemantics(find.byType(StarIcon)).getSemanticsData();
          expect(data1.flagsCollection.isButton, isTrue);
          expect(data1.flagsCollection.isToggled, Tristate.isFalse);
          expect(data1.flagsCollection.isEnabled, Tristate.isFalse);
          expect(data1.label, 'Bookmarking...');

          // Pending state ignores duplicate taps.
          await tester.tap(find.byType(StarIcon));
          await tester.pump();
          expect(taps, 0);

          // State 1 with reduced motion -> static hourglass icon
          await tester.pumpWidget(
            _wrapMaterial(
              Center(child: StarIcon(state: 1, onTap: () => taps++)),
              disableAnimations: true,
            ),
          );
          await tester.pump();

          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.byIcon(Icons.hourglass_top), findsOneWidget);

          // State 2: bookmarked
          await tester.pumpWidget(
            _wrapMaterial(
              Center(child: StarIcon(state: 2, onTap: () => taps++)),
            ),
          );
          await tester.pump();

          expect(find.byIcon(Icons.favorite), findsOneWidget);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(
            tester.widget<Tooltip>(find.byType(Tooltip)).message,
            'Bookmarked',
          );
          final data2 =
              tester.getSemantics(find.byType(StarIcon)).getSemanticsData();
          expect(data2.flagsCollection.isButton, isTrue);
          expect(data2.flagsCollection.isToggled, Tristate.isTrue);
          expect(data2.flagsCollection.isEnabled, Tristate.isTrue);
          expect(data2.label, 'Bookmarked');
        } finally {
          handle.dispose();
        }
      },
    );
  });

  group('Acceptance Criterion 2: No duplicate button nodes inside FAB / Fluent IconButton', () {
    testWidgets(
      'StarIcon inside FloatingActionButton and PixEzFab produces a single button node with state label and toggled flag',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          // Raw FloatingActionButton wrapping StarIcon(state: 2)
          await tester.pumpWidget(
            _wrapMaterial(
              Center(
                child: FloatingActionButton(
                  onPressed: () {},
                  child: const StarIcon(state: 2),
                ),
              ),
            ),
          );
          await tester.pump();

          final rawFabNode =
              tester.getSemantics(find.byType(FloatingActionButton));
          final rawButtonNodes = _collectButtonNodes(rawFabNode);
          expect(rawButtonNodes, hasLength(1));
          final rawData = rawButtonNodes.single.getSemanticsData();
          expect(rawData.flagsCollection.isToggled, Tristate.isTrue);
          expect(rawData.label, contains('Bookmarked'));

          // PixEzFab wrapping StarIcon(state: 2)
          await tester.pumpWidget(
            _wrapMaterial(
              Center(
                child: PixEzFab(
                  semanticLabel: 'Bookmarked',
                  toggled: true,
                  showTooltip: false,
                  onPressed: () {},
                  child: const StarIcon(state: 2),
                ),
              ),
            ),
          );
          await tester.pump();

          final pixezFabNode = tester.getSemantics(find.byType(PixEzFab));
          final pixezButtonNodes = _collectButtonNodes(pixezFabNode);
          expect(pixezButtonNodes, hasLength(1));
          final pixezData = pixezButtonNodes.single.getSemanticsData();
          expect(pixezData.flagsCollection.isToggled, Tristate.isTrue);
          expect(pixezData.label, 'Bookmarked');
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'StarIcon inside Fluent IconButton and PixEzFluentIconButton produces a single button node with state label and toggled flag',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          // Raw Fluent IconButton wrapping StarIcon(state: 2)
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: fluent.IconButton(
                  onPressed: () {},
                  icon: const StarIcon(state: 2),
                ),
              ),
            ),
          );
          await tester.pump();

          final rawFluentNode =
              tester.getSemantics(find.byType(fluent.IconButton));
          final rawFluentButtons = _collectButtonNodes(rawFluentNode);
          expect(rawFluentButtons, hasLength(1));
          final rawData = rawFluentButtons.single.getSemanticsData();
          expect(rawData.flagsCollection.isToggled, Tristate.isTrue);
          expect(rawData.label, contains('Bookmarked'));

          // PixEzFluentIconButton wrapping StarIcon(state: 2)
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: PixEzFluentIconButton(
                  semanticLabel: 'Bookmarked',
                  toggled: true,
                  onPressed: () {},
                  icon: const StarIcon(state: 2),
                ),
              ),
            ),
          );
          await tester.pump();

          final wrappedNode =
              tester.getSemantics(find.byType(PixEzFluentIconButton));
          final wrappedButtons = _collectButtonNodes(wrappedNode);
          expect(wrappedButtons, hasLength(1));
          final wrappedData = wrappedButtons.single.getSemanticsData();
          expect(wrappedData.flagsCollection.isToggled, Tristate.isTrue);
          expect(wrappedData.label, 'Bookmarked');
        } finally {
          handle.dispose();
        }
      },
    );
  });

  group('Acceptance Criterion 3: Fluent IllustCard context menu bookmark item', () {
    testWidgets(
      'Fluent IllustCard context menu renders ProgressRing / static clock when pending and updates text & toggled semantics for state == 2',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final store = IllustStore(999001, _sampleIllust());
          final lightingStore = LightingStore(
            ApiForceSource(
              futureGet: (_) async => Response(
                requestOptions: RequestOptions(path: ''),
                data: {'illusts': []},
              ),
            ),
          );

          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: SizedBox(
                  width: 240,
                  height: 300,
                  child: fluent_card.IllustCard(
                    store: store,
                    lightingStore: lightingStore,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          // Open context menu via right-click on card.
          await tester.tap(
            find.byType(fluent_card.IllustCard),
            buttons: kSecondaryButton,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          // State 0: unbookmarked
          expect(find.text('Collections'), findsOneWidget);
          expect(find.byIcon(fluent.FluentIcons.heart), findsOneWidget);
          final state0Data =
              tester.getSemantics(find.text('Collections')).getSemanticsData();
          expect(state0Data.flagsCollection.isToggled, Tristate.isFalse);

          // State 1: pending -> ProgressRing & "Bookmarking..."
          store.state = 1;
          await tester.pump();

          final flyoutFinder = find.byType(fluent.MenuFlyout);
          expect(flyoutFinder, findsOneWidget);
          expect(find.text('Bookmarking...'), findsOneWidget);
          expect(
            find.descendant(
              of: flyoutFinder,
              matching: find.byType(fluent.ProgressRing),
            ),
            findsOneWidget,
          );
          final state1Data = tester
              .getSemantics(find.text('Bookmarking...'))
              .getSemanticsData();
          expect(state1Data.flagsCollection.isToggled, Tristate.isFalse);

          // State 2: bookmarked -> heart_fill, "Bookmarked", toggled: true
          store.state = 2;
          await tester.pump();

          expect(find.text('Bookmarked'), findsOneWidget);
          expect(
            find.descendant(
              of: flyoutFinder,
              matching: find.byIcon(fluent.FluentIcons.heart_fill),
            ),
            findsOneWidget,
          );
          final state2Data =
              tester.getSemantics(find.text('Bookmarked')).getSemanticsData();
          expect(state2Data.flagsCollection.isToggled, Tristate.isTrue);

          // Reduced motion check for pending state in context menu
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 200));

          store.state = 1;
          await tester.pumpWidget(
            _wrapFluent(
              Center(
                child: SizedBox(
                  width: 240,
                  height: 300,
                  child: fluent_card.IllustCard(
                    store: store,
                    lightingStore: lightingStore,
                  ),
                ),
              ),
              disableAnimations: true,
            ),
          );
          await tester.pump();

          await tester.tap(
            find.byType(fluent_card.IllustCard),
            buttons: kSecondaryButton,
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));

          final reducedFlyoutFinder = find.byType(fluent.MenuFlyout);
          expect(
            find.descendant(
              of: reducedFlyoutFinder,
              matching: find.byType(fluent.ProgressRing),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: reducedFlyoutFinder,
              matching: find.byIcon(fluent.FluentIcons.clock),
            ),
            findsOneWidget,
          );

          // Clean up cached image timers
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 11));
        } finally {
          handle.dispose();
        }
      },
    );
  });

  group('Acceptance Criterion 4: NovelBookmarkButton toggle semantics & pending cue', () {
    testWidgets(
      'NovelBookmarkButton exposes isToggled matching novel.isBookmarked, shows pending indicator while in-flight, and blocks duplicate taps',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final novel = _sampleNovel(isBookmarked: false);
          final completer = Completer<void>();
          httpAdapter.bookmarkCompleter = completer;

          await tester.pumpWidget(
            _wrapMaterial(
              Center(child: NovelBookmarkButton(novel: novel)),
            ),
          );
          await tester.pump();

          final finder = find.byType(NovelBookmarkButton);
          expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
          final initialData = tester.getSemantics(finder).getSemanticsData();
          expect(initialData.flagsCollection.isButton, isTrue);
          expect(initialData.flagsCollection.isToggled, Tristate.isFalse);
          expect(initialData.label, 'Collections');

          // Tap to start bookmark request; keep it in-flight.
          await tester.tap(finder);
          await tester.pump(const Duration(milliseconds: 10));

          expect(httpAdapter.novelBookmarkAddCalls, 1);
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          final pendingData = tester.getSemantics(finder).getSemanticsData();
          expect(pendingData.flagsCollection.isEnabled, Tristate.isFalse);
          expect(pendingData.label, 'Bookmarking...');

          // Second tap while pending is ignored.
          await tester.tap(finder);
          await tester.pump(const Duration(milliseconds: 10));
          expect(httpAdapter.novelBookmarkAddCalls, 1);

          // Complete the request.
          completer.complete();
          await tester.pumpAndSettle();

          expect(novel.isBookmarked, isTrue);
          expect(find.byType(CircularProgressIndicator), findsNothing);
          expect(find.byIcon(Icons.bookmark), findsOneWidget);
          final bookmarkedData = tester.getSemantics(finder).getSemanticsData();
          expect(bookmarkedData.flagsCollection.isToggled, Tristate.isTrue);
          expect(bookmarkedData.flagsCollection.isEnabled, Tristate.isTrue);
          expect(bookmarkedData.label, 'Bookmarked');
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'NovelBookmarkButton renders static hourglass icon during pending request under reduced motion',
      (tester) async {
        final novel = _sampleNovel(isBookmarked: false);
        final completer = Completer<void>();
        httpAdapter.bookmarkCompleter = completer;

        await tester.pumpWidget(
          _wrapMaterial(
            Center(child: NovelBookmarkButton(novel: novel)),
            disableAnimations: true,
          ),
        );
        await tester.pump();

        await tester.tap(find.byType(NovelBookmarkButton));
        await tester.pump(const Duration(milliseconds: 10));

        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byIcon(Icons.hourglass_top), findsOneWidget);

        completer.complete();
        await tester.pumpAndSettle();
      },
    );
  });

  group('Acceptance Criterion 5: ColorPickPage swatch labels, tooltips, and selection semantics', () {
    testWidgets(
      'ColorPickPage exposes button, selected, localized label, and matching Tooltip on all 7 swatches while keeping border and checkmark',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          const expectedLabels = [
            'Cyan',
            'Pink',
            'Green',
            'Brown',
            'Purple',
            'Blue',
            'Sakura Pink',
          ];

          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(useMaterial3: true),
              home: ColorPickPage(initialColor: ColorPickPage.skinList[1]),
            ),
          );
          await tester.pumpAndSettle();

          // Scroll down to ensure all 7 preset swatches are built in the SliverGrid.
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -600),
          );
          await tester.pumpAndSettle();

          // Checkmark badge is still shown for the selected swatch (Pink).
          expect(find.byIcon(Icons.check), findsOneWidget);

          for (var i = 0; i < expectedLabels.length; i++) {
            final label = expectedLabels[i];
            final tooltipFinder = find.byWidgetPredicate(
              (w) => w is Tooltip && w.message == label,
            );
            expect(
              tooltipFinder,
              findsOneWidget,
              reason: 'Expected Tooltip(message: "$label") for swatch $i',
            );

            final semanticsFinder = find.bySemanticsLabel(label);
            expect(
              semanticsFinder,
              findsOneWidget,
              reason: 'Expected Semantics(label: "$label") for swatch $i',
            );

            final data =
                tester.getSemantics(semanticsFinder).getSemanticsData();
            expect(data.flagsCollection.isButton, isTrue);
            expect(
              data.flagsCollection.isSelected,
              i == 1 ? Tristate.isTrue : Tristate.isFalse,
            );
          }

          // Tapping another swatch (e.g. Sakura Pink) updates selected semantics and checkmark.
          await tester.tap(find.bySemanticsLabel('Sakura Pink'));
          await tester.pumpAndSettle();

          expect(find.byIcon(Icons.check), findsOneWidget);
          expect(
            tester
                .getSemantics(find.bySemanticsLabel('Sakura Pink'))
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(find.bySemanticsLabel('Pink'))
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );
        } finally {
          handle.dispose();
        }
      },
    );
  });
}
