import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/detail_jump_button.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/component/pixez_button.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/fluent/page/comment/comment_page.dart' as fluent_comment;
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart' hide User, ProfileImageUrls;
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/picture/illust_detail_overflow_menu.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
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
    Map<String, dynamic> body = {'comments': [], 'next_url': null};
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

Illusts _sampleIllust({
  int id = 123456,
  bool isBookmarked = false,
}) {
  return Illusts(
    id: id,
    title: 'Sample Artwork',
    type: 'illust',
    imageUrls: ImageUrls(
      squareMedium: 'https://i.pximg.net/c/360x360_70/img-master/img/sample.jpg',
      medium: 'https://i.pximg.net/c/540x540_70/img-master/img/sample.jpg',
      large: 'https://i.pximg.net/img-master/img/sample_large.jpg',
    ),
    caption: 'Sample caption',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://i.pximg.net/user-profile/img/avatar.jpg',
      ),
      isFollowed: false,
    ),
    tags: [Tags(name: 'landscape', translatedName: 'Landscape')],
    tools: const [],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 1200,
    height: 1600,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://i.pximg.net/img-original/img/sample.png',
    ),
    metaPages: const [],
    totalView: 100,
    totalBookmarks: 50,
    isBookmarked: isBookmarked,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

Widget _wrapMaterial(Widget child) {
  return MaterialApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

Widget _wrapFluent(Widget child) {
  return fluent.FluentApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: fluent.NavigationView(
      content: fluent.ScaffoldPage(content: Center(child: child)),
    ),
  );
}

Future<void> _pumpAndCleanCacheTimers(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 11));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('pixez_a11y_buttons_test_');
    const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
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
    apiClient.httpClient.httpClientAdapter = fakeAdapter;
    accountStore.now = AccountPersist(
      userId: '100',
      userImage: '',
      passWord: '',
      accessToken: 'token',
      deviceToken: '',
      refreshToken: 'refresh',
      name: 'Tester',
      account: 'tester',
      mailAddress: 'tester@example.com',
      isPremium: 0,
      xRestrict: 0,
      isMailAuthorized: 1,
    );
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Shared Material wrappers (PixEzIconButton & PixEzFab)', () {
    testWidgets(
      'PixEzIconButton and PixEzIconButton.filledTonal expose semantics, tooltip, toggled state, and pass labeledTapTargetGuideline',
      (tester) async {
        final handle = tester.ensureSemantics();
        var tapped = 0;
        await tester.pumpWidget(
          _wrapMaterial(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixEzIconButton(
                  semanticLabel: 'HD quality',
                  tooltip: 'Source',
                  toggled: true,
                  icon: const Icon(Icons.hd),
                  onPressed: () => tapped++,
                ),
                PixEzIconButton.filledTonal(
                  semanticLabel: 'Save image',
                  showTooltip: false,
                  icon: const Icon(Icons.save_alt),
                  onPressed: () => tapped++,
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(find.byTooltip('Source'), findsOneWidget);
        expect(find.byTooltip('Save image'), findsNothing);

        final hdSemantics = tester
            .getSemantics(find.bySemanticsLabel('HD quality'))
            .getSemanticsData();
        expect(hdSemantics.flagsCollection.isButton, isTrue);
        expect(hdSemantics.flagsCollection.isToggled, Tristate.isTrue);

        final saveSemantics = tester
            .getSemantics(find.bySemanticsLabel('Save image'))
            .getSemanticsData();
        expect(saveSemantics.flagsCollection.isButton, isTrue);

        await tester.tap(find.bySemanticsLabel('HD quality'));
        await tester.tap(find.bySemanticsLabel('Save image'));
        expect(tapped, 2);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      },
    );

    testWidgets(
      'PixEzFab and PixEzFab.extended expose semantics, toggled state, showTooltip control, and pass labeledTapTargetGuideline',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _wrapMaterial(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixEzFab(
                  heroTag: 'bookmark_fab',
                  semanticLabel: 'Bookmarked',
                  showTooltip: false,
                  toggled: true,
                  onPressed: () {},
                  child: const Icon(Icons.favorite),
                ),
                const SizedBox(width: 16),
                PixEzFab.extended(
                  heroTag: 'extended_fab',
                  semanticLabel: 'Search by image',
                  onPressed: () {},
                  icon: const Icon(Icons.add_photo_alternate),
                  label: const Text('Search'),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(find.byTooltip('Bookmarked'), findsNothing);
        final bookmarkSemantics = tester
            .getSemantics(find.bySemanticsLabel('Bookmarked'))
            .getSemanticsData();
        expect(bookmarkSemantics.flagsCollection.isButton, isTrue);
        expect(bookmarkSemantics.flagsCollection.isToggled, Tristate.isTrue);

        final extendedSemantics = tester
            .getSemantics(find.bySemanticsLabel('Search by image'))
            .getSemanticsData();
        expect(extendedSemantics.flagsCollection.isButton, isTrue);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      },
    );

    test('PixEzIconButton and PixEzFab reject empty semanticLabel via assertion', () {
      expect(
        () => PixEzIconButton(
          semanticLabel: '',
          icon: const Icon(Icons.close),
          onPressed: () {},
        ),
        throwsAssertionError,
      );
      expect(
        () => PixEzFab(
          semanticLabel: '',
          onPressed: () {},
          child: const Icon(Icons.add),
        ),
        throwsAssertionError,
      );
    });
  });

  group('Shared Fluent wrappers (PixEzButton & PixEzFluentIconButton)', () {
    testWidgets(
      'PixEzButton and PixEzFluentIconButton expose button semantics, toggled state, and pass labeledTapTargetGuideline',
      (tester) async {
        final handle = tester.ensureSemantics();
        var taps = 0;
        await tester.pumpWidget(
          _wrapFluent(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixEzButton(
                  semanticLabel: 'Bookmark',
                  toolTips: 'Bookmark artwork',
                  toggled: false,
                  onPressed: () => taps++,
                  child: const Icon(fluent.FluentIcons.heart),
                ),
                const SizedBox(width: 12),
                PixEzFluentIconButton(
                  semanticLabel: 'Send reply',
                  toggled: true,
                  icon: const Icon(fluent.FluentIcons.send),
                  onPressed: () => taps++,
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        final bookmarkSemantics = tester
            .getSemantics(find.bySemanticsLabel('Bookmark'))
            .getSemanticsData();
        expect(bookmarkSemantics.flagsCollection.isButton, isTrue);
        expect(bookmarkSemantics.flagsCollection.isToggled, Tristate.isFalse);

        final sendSemantics = tester
            .getSemantics(find.bySemanticsLabel('Send reply'))
            .getSemanticsData();
        expect(sendSemantics.flagsCollection.isButton, isTrue);
        expect(sendSemantics.flagsCollection.isToggled, Tristate.isTrue);

        await tester.tap(find.bySemanticsLabel('Bookmark'));
        await tester.tap(find.bySemanticsLabel('Send reply'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(taps, 2);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      },
    );

    test('PixEzButton and PixEzFluentIconButton reject empty semanticLabel via assertion', () {
      expect(
        () => PixEzButton(
          semanticLabel: '',
          onPressed: () {},
          child: const Icon(fluent.FluentIcons.add),
        ),
        throwsAssertionError,
      );
      expect(
        () => PixEzFluentIconButton(
          semanticLabel: '',
          icon: const Icon(fluent.FluentIcons.add),
          onPressed: () {},
        ),
        throwsAssertionError,
      );
    });
  });

  group('Migrated stateful controls & screens', () {
    testWidgets(
      'CommonBackArea, DetailJumpButton, IllustDetailOverflowMenu, and AnimatedToggleFullscreenFAB pass labeledTapTargetGuideline and expose dynamic states',
      (tester) async {
        final handle = tester.ensureSemantics();
        final scrollController = ScrollController();
        final anchorKey = GlobalKey();
        final illust = _sampleIllust();
        final store = IllustStore(illust.id, illust);
        var fullscreen = true;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en', 'US'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  appBar: AppBar(
                    leading: const CommonBackArea(filledTonal: true),
                    actions: [
                      DetailJumpButton(
                        scrollController: scrollController,
                        anchorKey: anchorKey,
                        filledTonal: true,
                      ),
                      IllustDetailOverflowMenu(
                        illustId: illust.id,
                        illusts: illust,
                        illustStore: store,
                        filledTonal: true,
                      ),
                    ],
                  ),
                  floatingActionButton: AnimatedToggleFullscreenFAB(
                    isFullscreen: fullscreen,
                    toggleFullscreen: () =>
                        setState(() => fullscreen = !fullscreen),
                  ),
                  body: ListView(
                    controller: scrollController,
                    children: [
                      const SizedBox(height: 800),
                      SizedBox(key: anchorKey, height: 200),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Back'), findsOneWidget);
        expect(find.bySemanticsLabel('Jump down to details'), findsOneWidget);
        expect(find.bySemanticsLabel('More'), findsOneWidget);
        expect(find.bySemanticsLabel('Exit fullscreen'), findsOneWidget);

        final fsBefore = tester
            .getSemantics(find.bySemanticsLabel('Exit fullscreen'))
            .getSemanticsData();
        expect(fsBefore.flagsCollection.isToggled, Tristate.isTrue);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        scrollController.dispose();
        handle.dispose();
      },
    );

    testWidgets(
      'PhotoZoomPage labels all buttons, exposes HD toggled state, excludes decorative gallery icon, and passes labeledTapTargetGuideline',
      (tester) async {
        final handle = tester.ensureSemantics();
        final illust = _sampleIllust();
        final store = IllustStore(illust.id, illust);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en', 'US'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: PhotoZoomPage(
              index: 0,
              illusts: illust,
              illustStore: store,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.bySemanticsLabel('Back'), findsOneWidget);
        expect(find.bySemanticsLabel('Save'), findsOneWidget);
        expect(find.bySemanticsLabel('Share'), findsOneWidget);
        expect(find.bySemanticsLabel('HD quality'), findsOneWidget);
        expect(find.bySemanticsLabel('Fullscreen'), findsOneWidget);

        final hdBefore = tester
            .getSemantics(find.bySemanticsLabel('HD quality'))
            .getSemanticsData();
        expect(hdBefore.flagsCollection.isToggled, Tristate.isFalse);

        // Decorative gallery icon is wrapped in ExcludeSemantics.
        expect(
          find.ancestor(
            of: find.byIcon(Icons.photo_library_outlined),
            matching: find.byType(ExcludeSemantics),
          ),
          findsWidgets,
        );

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        handle.dispose();
        await _pumpAndCleanCacheTimers(tester);
      },
    );

    testWidgets(
      'Fluent CommentPage exposes localized labels and toggled state for emoji panel and send button',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          fluent.FluentApp(
            locale: const Locale('en', 'US'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: fluent.NavigationView(
              content: fluent_comment.CommentPage(id: 123456),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.bySemanticsLabel('Emoji panel'), findsOneWidget);
        expect(find.bySemanticsLabel('Send reply'), findsOneWidget);

        final emojiBefore = tester
            .getSemantics(find.bySemanticsLabel('Emoji panel'))
            .getSemanticsData();
        expect(emojiBefore.flagsCollection.isToggled, Tristate.isFalse);

        await tester.tap(find.bySemanticsLabel('Emoji panel'));
        await tester.pump(const Duration(milliseconds: 150));

        final emojiAfter = tester
            .getSemantics(find.bySemanticsLabel('Emoji panel'))
            .getSemanticsData();
        expect(emojiAfter.flagsCollection.isToggled, Tristate.isTrue);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        handle.dispose();
        await _pumpAndCleanCacheTimers(tester);
      },
    );
  });

  group('Static audit guard', () {
    test('lib/ has zero raw IconButton or FloatingActionButton usages outside shared wrappers', () {
      final result = Process.runSync(
        'python3',
        ['tool/check_button_semantics.py'],
      );
      expect(
        result.exitCode,
        0,
        reason: 'Button semantics lint failed:\n${result.stdout}\n${result.stderr}',
      );
    });
  });
}
