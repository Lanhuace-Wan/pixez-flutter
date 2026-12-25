import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/collapsible_chrome_bar.dart';
import 'package:pixez/component/ugoira_painter.dart';
import 'package:pixez/er/fetcher.dart' show TaskBean;
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/page/picture/ugoira_loader.dart' as fluent_ugoira;
import 'package:pixez/fluent/page/task/job_page.dart' as fluent_job;
import 'package:pixez/fluent/page/zoom/zoom_page.dart' as fluent_zoom;
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/tags.dart' show TagsPersist;
import 'package:pixez/models/ugoira_metadata_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/page/search/search_page.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/page/zoom/zoom_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/motion_util.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// 1x1 transparent PNG bytes.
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
    if (options.path.contains('trending-tags')) {
      body = {'trend_tags': []};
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

Illusts _sampleIllust({int id = 123456, String title = 'Sample Ugoira'}) {
  return Illusts(
    id: id,
    title: title,
    type: 'ugoira',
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
    tags: [Tags(name: 'ugoira', translatedName: 'Ugoira')],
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

AccountPersist _sampleAccount() {
  return AccountPersist(
    id: 1,
    userId: '10001',
    userImage: 'https://example.com/user.jpg',
    accessToken: 'token',
    refreshToken: 'refresh',
    deviceToken: 'device',
    passWord: 'pw',
    name: 'TestUser',
    account: 'test_user',
    mailAddress: 'artist@example.com',
    isPremium: 1,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

UgoiraStore _createReadyUgoiraStore(Directory dir, {int frameCount = 3}) {
  final files = <File>[];
  final frames = <Frame>[];
  for (var i = 0; i < frameCount; i++) {
    final name = '00000$i.png';
    final file = File('${dir.path}/$name')..writeAsBytesSync(_pngBytes);
    files.add(file);
    frames.add(Frame(file: name, delay: 50));
  }
  final store = UgoiraStore(123456)
    ..drawPool = files
    ..ugoiraMetadataResponse = UgoiraMetadataResponse(
      ugoiraMetadata: UgoiraMetadata(
        zipUrls: ZipUrls(medium: 'https://example.com/ugoira.zip'),
        frames: frames,
      ),
    )
    ..status = UgoiraStatus.play;
  return store;
}

Widget _buildMaterialApp({
  required Widget home,
  bool disableAnimations = false,
  PageTransitionsTheme? pageTransitionsTheme,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(800, 800),
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      key: UniqueKey(),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        useMaterial3: true,
        pageTransitionsTheme: pageTransitionsTheme,
      ),
      home: home,
    ),
  );
}

Widget _buildFluentApp({
  required Widget home,
  bool disableAnimations = false,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(900, 800),
      disableAnimations: disableAnimations,
    ),
    child: fluent.FluentApp(
      locale: const Locale('en'),
      localizationsDelegates: [
        fluent.FluentLocalizations.delegate,
        ...AppLocalizations.localizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

class _TrackingPageTransitionsBuilder extends PageTransitionsBuilder {
  bool delegatedCalled = false;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    delegatedCalled = true;
    return FadeTransition(opacity: animation, child: child);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      return null;
    });
    tempDir = Directory.systemTemp.createTempSync('pixez_motion_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );

    apiClient.httpClient = Dio()..httpClientAdapter = _FakeHttpClientAdapter();
    PixivCacheManager.initialize(apiClient.httpClient);
  });

  tearDownAll(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('MotionUtil & ReducedMotionPageTransitionsBuilder', () {
    testWidgets(
      'resolveDuration returns normal duration normally and Duration.zero when disableAnimations is true',
      (tester) async {
        late Duration normalResult;
        late Duration reducedResult;

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: false),
            child: Builder(
              builder: (context) {
                normalResult = MotionUtil.resolveDuration(
                  context,
                  const Duration(milliseconds: 400),
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(normalResult, const Duration(milliseconds: 400));

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                reducedResult = MotionUtil.resolveDuration(
                  context,
                  const Duration(milliseconds: 400),
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(reducedResult, Duration.zero);
      },
    );

    testWidgets(
      'ReducedMotionPageTransitionsBuilder bypasses delegate when disableAnimations is true',
      (tester) async {
        final normalDelegate = _TrackingPageTransitionsBuilder();
        await tester.pumpWidget(
          _buildMaterialApp(
            disableAnimations: false,
            pageTransitionsTheme: PageTransitionsTheme(
              builders: {
                for (final p in TargetPlatform.values)
                  p: ReducedMotionPageTransitionsBuilder(
                    delegate: normalDelegate,
                  ),
              },
            ),
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const Scaffold(body: Text('Next')),
                    ),
                  );
                },
                child: const Text('Go'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Go'));
        await tester.pumpAndSettle();
        expect(normalDelegate.delegatedCalled, isTrue);

        final reducedDelegate = _TrackingPageTransitionsBuilder();
        await tester.pumpWidget(
          _buildMaterialApp(
            disableAnimations: true,
            pageTransitionsTheme: PageTransitionsTheme(
              builders: {
                for (final p in TargetPlatform.values)
                  p: ReducedMotionPageTransitionsBuilder(
                    delegate: reducedDelegate,
                  ),
              },
            ),
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const Scaffold(body: Text('Next')),
                    ),
                  );
                },
                child: const Text('Go'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Go'));
        await tester.pumpAndSettle();
        expect(reducedDelegate.delegatedCalled, isFalse);
        expect(find.text('Next'), findsOneWidget);
      },
    );
  });

  group('Material UgoiraLoader playback controls', () {
    testWidgets(
      'Pause holds frame and stops ticker, Play resumes from same frame, Stop resets to frame 0, and long-press export works while paused',
      (tester) async {
        final frameDir = Directory('${tempDir.path}/mat_ugoira')
          ..createSync(recursive: true);
        final store = _createReadyUgoiraStore(frameDir, frameCount: 3);
        final semanticsHandle = tester.ensureSemantics();

        await tester.pumpWidget(
          _buildMaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: UgoiraLoader(
                  id: 123456,
                  illusts: _sampleIllust(),
                  store: store,
                ),
              ),
            ),
          ),
        );

        // Let async file read & image decoding complete for all frames.
        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }

        final state = tester.state<UgoiraWidgetState>(
          find.byType(UgoiraWidget),
        );
        expect(state.isTickerActive, isTrue);
        expect(state.currentFrameIndex, greaterThan(0));

        // Verify >=48x48dp touch targets & tooltips.
        final pauseButton = find.byTooltip('Pause');
        final stopButton = find.byTooltip('Stop');
        expect(pauseButton, findsOneWidget);
        expect(stopButton, findsOneWidget);
        expect(tester.getSize(pauseButton).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(pauseButton).height, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(stopButton).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(stopButton).height, greaterThanOrEqualTo(48.0));

        // Pause playback.
        final pausedFrame = state.currentFrameIndex;
        await tester.tap(pauseButton);
        await tester.pump();

        expect(store.status, UgoiraStatus.paused);
        expect(state.isTickerActive, isFalse);
        expect(find.byTooltip('Play'), findsOneWidget);

        // Advance time while paused: frame must remain frozen.
        await tester.pump(const Duration(milliseconds: 250));
        expect(state.currentFrameIndex, pausedFrame);
        expect(state.isTickerActive, isFalse);

        // Verify toggled semantics on Play button while paused.
        final playSemantics = tester.getSemantics(find.byTooltip('Play'));
        expect(
          playSemantics.flagsCollection.isToggled,
          Tristate.isTrue,
        );

        // Long-press export menu still works while paused.
        await tester.longPressAt(
          tester.getTopLeft(find.byType(UgoiraWidget)) + const Offset(20, 20),
        );
        await tester.pumpAndSettle();
        expect(find.text('Encoding'), findsOneWidget);
        expect(find.text('Export'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Resume playback from the exact paused frame.
        await tester.tap(find.byTooltip('Play'));
        await tester.pump();
        expect(store.status, UgoiraStatus.play);
        expect(state.isTickerActive, isTrue);
        expect(state.currentFrameIndex, pausedFrame);

        // Allow pending async frame decode to complete and advance beyond pausedFrame.
        for (var i = 0; i < 10 && state.currentFrameIndex == pausedFrame; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(state.currentFrameIndex, isNot(pausedFrame));

        // Stop resets to frame 0 and stops ticker.
        await tester.tap(find.byTooltip('Stop'));
        await tester.pump();
        expect(store.status, UgoiraStatus.paused);
        expect(state.isTickerActive, isFalse);
        expect(state.currentFrameIndex, 0);
        semanticsHandle.dispose();
      },
    );
  });

  group('Fluent UgoiraLoader playback controls', () {
    testWidgets(
      'Overlay buttons and context menu support Pause, Play, Stop, Encode, and Export',
      (tester) async {
        final frameDir = Directory('${tempDir.path}/fluent_ugoira')
          ..createSync(recursive: true);
        final store = _createReadyUgoiraStore(frameDir, frameCount: 3);

        await tester.pumpWidget(
          _buildFluentApp(
            home: fluent.ScaffoldPage(
              content: SizedBox(
                width: 300,
                height: 300,
                child: fluent_ugoira.UgoiraLoader(
                  id: 123456,
                  illusts: _sampleIllust(),
                  store: store,
                ),
              ),
            ),
          ),
        );

        for (var i = 0; i < 12; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }

        final state = tester.state<UgoiraWidgetState>(
          find.byType(UgoiraWidget),
        );
        expect(state.isTickerActive, isTrue);
        expect(state.currentFrameIndex, greaterThan(0));

        // Tap overlay Pause button.
        final pausedFrame = state.currentFrameIndex;
        await tester.tap(find.byIcon(fluent.FluentIcons.pause));
        await tester.pump();
        expect(store.status, UgoiraStatus.paused);
        expect(state.isTickerActive, isFalse);
        await tester.pump(const Duration(milliseconds: 200));
        expect(state.currentFrameIndex, pausedFrame);

        // Right-click to open ContextMenu while paused.
        final topLeft =
            tester.getTopLeft(find.byType(UgoiraWidget)) + const Offset(20, 20);
        await tester.tapAt(topLeft, buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        expect(find.text('Play'), findsOneWidget);
        expect(find.text('Stop'), findsOneWidget);
        expect(find.text('Encoding'), findsOneWidget);
        expect(find.text('Export'), findsOneWidget);

        // Activate Play via ContextMenu (use pump, not pumpAndSettle, because ticker is now active).
        await tester.tap(find.text('Play'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(store.status, UgoiraStatus.play);
        expect(state.isTickerActive, isTrue);

        // Activate Stop via overlay button.
        await tester.tap(find.byIcon(fluent.FluentIcons.stop));
        await tester.pump(const Duration(milliseconds: 150));
        expect(store.status, UgoiraStatus.paused);
        expect(state.isTickerActive, isFalse);
        expect(state.currentFrameIndex, 0);
      },
    );
  });

  group('Material & Fluent JobPage auto-refresh and reduced-motion sort', () {
    setUp(() {
      fetcher.queue.clear();
      fetcher.urlPool.clear();
      fetcher.jobMaps.clear();
    });

    testWidgets(
      'Material JobPage pauses 1s timer, supports manual refresh, and snaps sort rotation under reduced motion',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();

        await tester.pumpWidget(
          _buildMaterialApp(
            disableAnimations: true,
            home: JobPage(),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }

        // Switch to Running tab.
        await tester.tap(find.text('Running'));
        await tester.pump();

        final pauseBtn = find.byTooltip('Pause auto-refresh');
        final manualBtn = find.byTooltip('Manual refresh');
        expect(pauseBtn, findsOneWidget);
        expect(manualBtn, findsOneWidget);
        expect(tester.getSize(pauseBtn).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(pauseBtn).height, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(manualBtn).width, greaterThanOrEqualTo(48.0));
        expect(tester.getSize(manualBtn).height, greaterThanOrEqualTo(48.0));

        // Add first running task and wait > 1s for auto-refresh.
        const url1 = 'https://example.com/job1.jpg';
        fetcher.urlPool.add(url1);
        fetcher.queue.add(
          TaskBean(
            url: url1,
            illusts: _sampleIllust(id: 1, title: 'Auto Job 1'),
            fileName: 'job1.jpg',
            savePath: '/tmp/job1.jpg',
          ),
        );
        await tester.pump(const Duration(milliseconds: 1100));
        expect(find.text('Auto Job 1'), findsOneWidget);

        // Pause auto-refresh.
        await tester.tap(pauseBtn);
        await tester.pump();
        final resumeBtn = find.byTooltip('Resume auto-refresh');
        expect(resumeBtn, findsOneWidget);
        expect(
          tester.getSemantics(resumeBtn).flagsCollection.isToggled,
          Tristate.isTrue,
        );

        // Add second running task and wait 2.5s: should NOT auto-refresh.
        const url2 = 'https://example.com/job2.jpg';
        fetcher.urlPool.add(url2);
        fetcher.queue.add(
          TaskBean(
            url: url2,
            illusts: _sampleIllust(id: 2, title: 'Manual Job 2'),
            fileName: 'job2.jpg',
            savePath: '/tmp/job2.jpg',
          ),
        );
        await tester.pump(const Duration(milliseconds: 2500));
        expect(find.text('Manual Job 2'), findsNothing);

        // Manual refresh updates immediately.
        await tester.tap(manualBtn);
        await tester.pump();
        expect(find.text('Manual Job 2'), findsOneWidget);

        // Sort button snaps rotation immediately under reduced motion.
        final sortBtn = find.byIcon(Icons.sort);
        await tester.tap(sortBtn);
        await tester.pump();
        // Second tap sets asc=false -> value=1.0 -> turns=0.5 synchronously.
        await tester.tap(sortBtn);
        await tester.pump();
        final rotation = tester.widget<RotationTransition>(
          find.ancestor(
            of: sortBtn,
            matching: find.byType(RotationTransition),
          ),
        );
        expect(rotation.turns.value, equals(0.5));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 150));
        semanticsHandle.dispose();
      },
    );

    testWidgets(
      'Fluent JobPage pauses 1s timer, supports manual refresh, and snaps sort rotation under reduced motion',
      (tester) async {
        await tester.pumpWidget(
          _buildFluentApp(
            disableAnimations: true,
            home: fluent_job.JobPage(),
          ),
        );
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }

        // Switch to Running tab.
        await tester.tap(find.text('Running'));
        await tester.pump();

        // Pause auto-refresh via CommandBarButton.
        await tester.tap(find.byIcon(fluent.FluentIcons.pause));
        await tester.pump();
        expect(find.byIcon(fluent.FluentIcons.play), findsOneWidget);

        // Add running task and wait 2.5s: should NOT auto-refresh while paused.
        const url1 = 'https://example.com/fluent_job1.jpg';
        fetcher.urlPool.add(url1);
        fetcher.queue.add(
          TaskBean(
            url: url1,
            illusts: _sampleIllust(id: 11, title: 'Fluent Manual Job'),
            fileName: 'fluent_job1.jpg',
            savePath: '/tmp/fluent_job1.jpg',
          ),
        );
        await tester.pump(const Duration(milliseconds: 2500));
        expect(find.text('Fluent Manual Job'), findsNothing);

        // Manual refresh updates immediately.
        await tester.tap(find.byIcon(fluent.FluentIcons.refresh));
        await tester.pump();
        expect(find.text('Fluent Manual Job'), findsOneWidget);

        // Sort button snaps rotation immediately under reduced motion.
        final sortIcon = find.byIcon(fluent.FluentIcons.sort_down);
        await tester.tap(sortIcon);
        await tester.pump();
        await tester.tap(sortIcon);
        await tester.pump();
        final rotation = tester.widget<RotationTransition>(
          find.ancestor(
            of: sortIcon,
            matching: find.byType(RotationTransition),
          ),
        );
        expect(rotation.turns.value, equals(0.5));
        // Let sqflite query and HoverButton tap-up timer complete cleanly.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 150));
      },
    );
  });

  group('Reduced-motion durations on audited screens', () {
    testWidgets(
      'RankPage fullscreen CollapsibleChromeBar uses Duration.zero when disableAnimations is true',
      (tester) async {
        await Prefer.setStringList('mode_list', ['day', 'week']);
        await tester.pumpWidget(
          _buildMaterialApp(
            disableAnimations: true,
            home: Scaffold(body: RankPage()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final align = tester.widget<AnimatedAlign>(
          find.descendant(
            of: find.byType(CollapsibleChromeBar),
            matching: find.byType(AnimatedAlign),
          ),
        );
        expect(align.duration, Duration.zero);
      },
    );

    testWidgets(
      'SearchPage tag expand AnimatedSwitcher uses Duration.zero when disableAnimations is true',
      (tester) async {
        accountStore.now = _sampleAccount();
        tagHistoryStore.tags.clear();
        for (var i = 0; i < 25; i++) {
          tagHistoryStore.tags.add(
            TagsPersist(name: 'tag_$i', translatedName: 'Tag $i'),
          );
        }

        await tester.pumpWidget(
          _buildMaterialApp(
            disableAnimations: true,
            home: const Scaffold(body: SearchPage()),
          ),
        );
        await tester.pump();

        final switcher = tester.widget<AnimatedSwitcher>(
          find.ancestor(
            of: find.byIcon(Icons.expand_more),
            matching: find.byType(AnimatedSwitcher),
          ),
        );
        expect(switcher.duration, Duration.zero);
        // Let tagHistoryStore.fetch() and trendTagsStore.fetch() finish cleanly.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      },
    );

    testWidgets(
      'Material and Fluent PinchZoomOverlayImage reverse() snaps immediately when disableAnimations is true',
      (tester) async {
        final matKey = GlobalKey<PinchZoomOverlayImageState>();
        await tester.pumpWidget(
          _buildMaterialApp(
            disableAnimations: true,
            home: Scaffold(
              body: PinchZoomOverlayImage(
                key: matKey,
                origin: const Offset(10, 20),
                width: 100,
                height: 100,
                image: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        );
        matKey.currentState!.updatePosition(const Offset(50, 80));
        matKey.currentState!.updateScale(2.5);
        await tester.pump();

        await matKey.currentState!.reverse();
        await tester.pump();
        expect(matKey.currentState!.position, const Offset(10, 20));
        expect(matKey.currentState!.scale, 1.0);

        final fluentKey = GlobalKey<fluent_zoom.PinchZoomOverlayImageState>();
        await tester.pumpWidget(
          _buildFluentApp(
            disableAnimations: true,
            home: fluent.ScaffoldPage(
              content: fluent_zoom.PinchZoomOverlayImage(
                key: fluentKey,
                origin: const Offset(15, 25),
                width: 100,
                height: 100,
                image: const SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        );
        fluentKey.currentState!.updatePosition(const Offset(60, 90));
        fluentKey.currentState!.updateScale(3.0);
        await tester.pump();

        await fluentKey.currentState!.reverse();
        await tester.pump();
        expect(fluentKey.currentState!.position, const Offset(15, 25));
        expect(fluentKey.currentState!.scale, 1.0);
      },
    );
  });
}
