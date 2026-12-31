import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_detail_top_bar.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_row_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Uint8List _createSolidPngBytes() {
  final image = img.Image(width: 32, height: 32);
  img.fill(image, color: img.ColorRgb8(210, 210, 210));
  return Uint8List.fromList(img.encodePng(image));
}

Map<String, dynamic> _illustJson(int id, {String? title}) {
  return {
    'id': id,
    'title': title ?? 'Related Illust $id',
    'type': 'illust',
    'image_urls': {
      'square_medium': 'https://example.com/img_${id}_sq.png',
      'medium': 'https://example.com/img_${id}_med.png',
      'large': 'https://example.com/img_${id}_large.png',
    },
    'caption': 'Caption for $id',
    'restrict': 0,
    'user': {
      'id': 1000 + id,
      'name': 'Artist $id',
      'account': 'artist_$id',
      'profile_image_urls': {
        'medium': 'https://example.com/avatar_$id.png',
      },
      'is_followed': false,
    },
    'tags': [
      {'name': 'scenery', 'translated_name': 'Landscape'},
    ],
    'tools': <String>[],
    'create_date': '2026-01-01T12:00:00+09:00',
    'page_count': 1,
    'width': 1000,
    'height': 800,
    'sanity_level': 2,
    'x_restrict': 0,
    'series': null,
    'meta_single_page': {
      'original_image_url': 'https://example.com/img_${id}_orig.png',
    },
    'meta_pages': <dynamic>[],
    'total_view': 1200,
    'total_bookmarks': 340,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'total_comments': 5,
    'illust_ai_type': 1,
  };
}

Illusts _buildMainIllust({int id = 999001}) {
  return Illusts.fromJson(
    _illustJson(id, title: 'Main Illustration Title'),
  );
}

class _StubDetailHttpAdapter implements HttpClientAdapter {
  _StubDetailHttpAdapter(this.pngBytes);

  final Uint8List pngBytes;
  Map<String, dynamic>? relatedPayload;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;

    if (path.contains('/v2/illust/related')) {
      final payload =
          relatedPayload ?? {'illusts': <dynamic>[], 'next_url': null};
      return ResponseBody.fromString(
        jsonEncode(payload),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    if (path.contains('/v1/illust/detail')) {
      return ResponseBody.fromString(
        jsonEncode({'illust': _illustJson(999001)}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    if (path.contains('/v3/illust/comments') ||
        path.contains('/v2/illust/comments')) {
      return ResponseBody.fromString(
        jsonEncode({'comments': <dynamic>[], 'next_url': null}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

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

class _CountingSharedPreferences implements SharedPreferences {
  _CountingSharedPreferences(this._delegate);

  final SharedPreferences _delegate;
  int dragStartXWriteCount = 0;
  double? lastDragStartXWritten;

  void resetCounts() {
    dragStartXWriteCount = 0;
    lastDragStartXWritten = null;
  }

  @override
  Future<bool> setDouble(String key, double value) {
    if (key == 'drag_start_x') {
      dragStartXWriteCount++;
      lastDragStartXWritten = value;
    }
    return _delegate.setDouble(key, value);
  }

  @override
  Future<bool> clear() => _delegate.clear();

  @override
  // ignore: deprecated_member_use
  Future<bool> commit() => _delegate.commit();

  @override
  bool containsKey(String key) => _delegate.containsKey(key);

  @override
  Object? get(String key) => _delegate.get(key);

  @override
  bool? getBool(String key) => _delegate.getBool(key);

  @override
  double? getDouble(String key) => _delegate.getDouble(key);

  @override
  int? getInt(String key) => _delegate.getInt(key);

  @override
  Set<String> getKeys() => _delegate.getKeys();

  @override
  String? getString(String key) => _delegate.getString(key);

  @override
  List<String>? getStringList(String key) => _delegate.getStringList(key);

  @override
  Future<void> reload() => _delegate.reload();

  @override
  Future<bool> remove(String key) => _delegate.remove(key);

  @override
  Future<bool> setBool(String key, bool value) =>
      _delegate.setBool(key, value);

  @override
  Future<bool> setInt(String key, int value) => _delegate.setInt(key, value);

  @override
  Future<bool> setString(String key, String value) =>
      _delegate.setString(key, value);

  @override
  Future<bool> setStringList(String key, List<String> value) =>
      _delegate.setStringList(key, value);
}

bool _hasDescendantOfType<T extends Widget>(Element root) {
  var found = false;
  void visitor(Element child) {
    if (found) return;
    if (child.widget is T) {
      found = true;
      return;
    }
    child.visitChildren(visitor);
  }

  root.visitChildren(visitor);
  return found;
}

Widget _wrapApp({required Widget home, Size? size}) {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  final theme = AppTheme.buildTheme(colorScheme: scheme, isAMOLED: false);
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
          disableAnimations: true,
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
  late _StubDetailHttpAdapter stubAdapter;
  late _CountingSharedPreferences countingPrefs;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    await userSetting.init();

    countingPrefs = _CountingSharedPreferences(userSetting.prefs);
    userSetting.prefs = countingPrefs;

    tempDir = await Directory.systemTemp.createTemp(
      'pixez_illust_observer_alloc_test_',
    );
    await databaseFactory.setDatabasesPath(tempDir.path);
    const pathProviderChannel = MethodChannel(
      'plugins.flutter.io/path_provider',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          return tempDir.path;
        });

    stubAdapter = _StubDetailHttpAdapter(_createSolidPngBytes());
    final stubDio = Dio(BaseOptions(baseUrl: 'https://app-api.pixiv.net'))
      ..httpClientAdapter = stubAdapter
      ..transformer = SyncTransformer();
    apiClient.httpClient = stubDio;
    PixivCacheManager.initialize(stubDio);
    await muteStore.fetchBanIllusts();
    await muteStore.fetchBanTags();
    await bookTagStore.init();
  });

  setUp(() {
    muteStore.banillusts.clear();
    muteStore.banUserIds.clear();
    muteStore.banTags.clear();
  });

  tearDown(() {
    debugOnIllustStoreCreate = null;
    debugOnRebuildDirtyWidget = null;
    stubAdapter.relatedPayload = null;
    countingPrefs.resetCounts();
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('IllustVerticalPage deferred allocation and scoped Observer', () {
    testWidgets(
      'defers IllustStore list allocation during grid scroll, scopes pagination rebuilds to SliverGrid, and allocates lazily on tap',
      (tester) async {
        const relatedCount = 18;
        final mainIllust = _buildMainIllust(id: 1001);
        final mainStore = IllustStore(mainIllust.id, mainIllust);
        stubAdapter.relatedPayload = null;

        tester.view.physicalSize = const Size(420, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapApp(
            size: const Size(420, 840),
            home: IllustVerticalPage(id: mainIllust.id, store: mainStore),
          ),
        );
        await tester.pump();
        await tester.pump();

        var illustStoreCreations = 0;
        debugOnIllustStoreCreate = (_) => illustStoreCreations++;

        var topBarScopeRebuilds = 0;
        var detailContentScopeRebuilds = 0;
        var photoListScopeRebuilds = 0;

        debugOnRebuildDirtyWidget = (Element e, bool _) {
          if (e.widget is IllustDetailTopBar ||
              _hasDescendantOfType<IllustDetailTopBar>(e)) {
            topBarScopeRebuilds++;
          }
          if (e.widget is IllustDetailContent ||
              _hasDescendantOfType<IllustDetailContent>(e)) {
            detailContentScopeRebuilds++;
          }
          if (e.widget is NullHero || _hasDescendantOfType<NullHero>(e)) {
            photoListScopeRebuilds++;
          }
        };

        // Trigger related-works pagination via EasyRefresh.onLoad with 18 items.
        stubAdapter.relatedPayload = {
          'illusts': List.generate(
            relatedCount,
            (i) => _illustJson(2000 + i, title: 'Related Work #$i'),
          ),
          'next_url': null,
        };
        tester.widget<EasyRefresh>(find.byType(EasyRefresh)).onLoad?.call();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }

        // Scroll down through the related-works SliverGrid to build all tiles.
        final scrollView = find.byType(CustomScrollView).first;
        for (var i = 0; i < 6; i++) {
          await tester.drag(scrollView, const Offset(0, -350));
          await tester.pump();
        }

        final sliverGrid = tester.widget<SliverGrid>(
          find.byType(SliverGrid, skipOffstage: false),
        );
        final gridChildCount =
            (sliverGrid.delegate as SliverChildBuilderDelegate).childCount;

        debugPrint(
          '[METRICS][IllustVerticalPage] pagination+scroll: '
          'illustStoreCreations=$illustStoreCreations, '
          'topBarScopeRebuilds=$topBarScopeRebuilds, '
          'detailContentScopeRebuilds=$detailContentScopeRebuilds, '
          'photoListScopeRebuilds=$photoListScopeRebuilds, '
          'gridChildCount=$gridChildCount',
        );

        expect(
          gridChildCount,
          relatedCount,
          reason: 'Related-works SliverGrid must update with all loaded items',
        );
        expect(
          illustStoreCreations,
          0,
          reason: 'Grid tile builds must not allocate IllustStore instances',
        );
        expect(
          topBarScopeRebuilds,
          0,
          reason: 'Related-works pagination must not rebuild IllustDetailTopBar',
        );
        expect(
          detailContentScopeRebuilds,
          0,
          reason:
              'Related-works pagination must not rebuild IllustDetailContent',
        );
        expect(
          photoListScopeRebuilds,
          0,
          reason: 'Related-works pagination must not rebuild photo list',
        );

        // Now tap a visible related-works tile and verify lazy allocation + navigation.
        final gridTiles = find.descendant(
          of: find.byType(SliverGrid),
          matching: find.byType(InkWell),
        );
        expect(gridTiles, findsWidgets);
        await tester.tap(gridTiles.last);
        await tester.pump();
        await tester.pump();
        if (Constants.isFluent) {
          // On Linux/Windows test hosts, Leader.push routes to FluentLeader.push
          // after onTap lazily builds List<IllustStore>.
          tester.takeException();
        } else {
          expect(find.byType(PictureListPage), findsOneWidget);
        }

        expect(
          illustStoreCreations,
          relatedCount,
          reason: 'Tapping a related tile should lazily allocate N IllustStores',
        );

        // Flush any cache cleanup timers before teardown.
        await tester.pump(const Duration(seconds: 12));
      },
    );

    testWidgets(
      'long-press save confirmation reads title directly without allocating IllustStore',
      (tester) async {
        final previousConfirm = userSetting.longPressSaveConfirm;
        userSetting.longPressSaveConfirm = true;
        addTearDown(() {
          userSetting.longPressSaveConfirm = previousConfirm;
        });

        final mainIllust = _buildMainIllust(id: 1002);
        final mainStore = IllustStore(mainIllust.id, mainIllust);
        stubAdapter.relatedPayload = null;

        tester.view.physicalSize = const Size(420, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          _wrapApp(
            size: const Size(420, 840),
            home: IllustVerticalPage(id: mainIllust.id, store: mainStore),
          ),
        );
        await tester.pump();
        await tester.pump();

        var illustStoreCreations = 0;
        debugOnIllustStoreCreate = (_) => illustStoreCreations++;

        stubAdapter.relatedPayload = {
          'illusts': [
            _illustJson(3001, title: 'Confirm Save Target Title'),
            _illustJson(3002, title: 'Second Related Title'),
          ],
          'next_url': null,
        };
        tester.widget<EasyRefresh>(find.byType(EasyRefresh)).onLoad?.call();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }

        final scrollView = find.byType(CustomScrollView).first;
        for (var i = 0; i < 4; i++) {
          await tester.drag(scrollView, const Offset(0, -300));
          await tester.pump();
        }

        final gridTiles = find.descendant(
          of: find.byType(SliverGrid),
          matching: find.byType(InkWell),
        );
        expect(gridTiles, findsWidgets);

        await tester.longPress(gridTiles.first);
        await tester.pump();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Confirm Save Target Title'), findsOneWidget);
        expect(
          illustStoreCreations,
          0,
          reason:
              'Long-press confirmation dialog should read title directly without allocating IllustStores',
        );

        // Cancel dialog cleanly.
        await tester.tap(
          find
              .descendant(
                of: find.byType(AlertDialog),
                matching: find.byType(TextButton),
              )
              .first,
        );
        await tester.pump();
        expect(find.byType(AlertDialog), findsNothing);

        await tester.pump(const Duration(seconds: 12));
      },
    );
  });

  group('IllustRowPage deferred allocation, scoped Observer, and divider drag', () {
    testWidgets(
      'defers IllustStore allocation and scopes pagination rebuilds to SliverGrid',
      (tester) async {
        const relatedCount = 18;
        final mainIllust = _buildMainIllust(id: 2001);
        final mainStore = IllustStore(mainIllust.id, mainIllust);
        stubAdapter.relatedPayload = null;
        userSetting.dragStartX = 0.0;

        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          userSetting.dragStartX = 0.0;
        });

        await tester.pumpWidget(
          _wrapApp(
            size: const Size(1200, 800),
            home: IllustRowPage(id: mainIllust.id, store: mainStore),
          ),
        );
        await tester.pump();
        await tester.pump();

        var illustStoreCreations = 0;
        debugOnIllustStoreCreate = (_) => illustStoreCreations++;

        var topBarScopeRebuilds = 0;
        var detailContentScopeRebuilds = 0;
        var photoListScopeRebuilds = 0;

        debugOnRebuildDirtyWidget = (Element e, bool _) {
          if (e.widget is IllustDetailTopBar ||
              _hasDescendantOfType<IllustDetailTopBar>(e)) {
            topBarScopeRebuilds++;
          }
          if (e.widget is IllustDetailContent ||
              _hasDescendantOfType<IllustDetailContent>(e)) {
            detailContentScopeRebuilds++;
          }
          if (e.widget is NullHero || _hasDescendantOfType<NullHero>(e)) {
            photoListScopeRebuilds++;
          }
        };

        // Trigger related-works pagination with 18 items and scroll right pane.
        stubAdapter.relatedPayload = {
          'illusts': List.generate(
            relatedCount,
            (i) => _illustJson(4000 + i, title: 'Row Related #$i'),
          ),
          'next_url': null,
        };
        tester.widget<EasyRefresh>(find.byType(EasyRefresh)).onLoad?.call();
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }

        // Scroll the detail (right) CustomScrollView to build all related tiles.
        final rightScrollView = find.byType(CustomScrollView).at(1);
        for (var i = 0; i < 6; i++) {
          await tester.drag(
            rightScrollView,
            const Offset(0, -350),
            warnIfMissed: false,
          );
          await tester.pump();
        }

        final sliverGrid = tester.widget<SliverGrid>(
          find.byType(SliverGrid, skipOffstage: false),
        );
        final gridChildCount =
            (sliverGrid.delegate as SliverChildBuilderDelegate).childCount;

        debugPrint(
          '[METRICS][IllustRowPage] pagination+scroll: '
          'illustStoreCreations=$illustStoreCreations, '
          'topBarScopeRebuilds=$topBarScopeRebuilds, '
          'detailContentScopeRebuilds=$detailContentScopeRebuilds, '
          'photoListScopeRebuilds=$photoListScopeRebuilds, '
          'gridChildCount=$gridChildCount',
        );

        expect(
          gridChildCount,
          relatedCount,
          reason: 'Related-works SliverGrid must update with all loaded items',
        );
        expect(
          illustStoreCreations,
          0,
          reason: 'Row grid tile builds must not allocate IllustStore instances',
        );
        expect(
          topBarScopeRebuilds,
          0,
          reason: 'Related-works pagination must not rebuild IllustDetailTopBar',
        );
        expect(
          detailContentScopeRebuilds,
          0,
          reason:
              'Related-works pagination must not rebuild IllustDetailContent',
        );
        expect(
          photoListScopeRebuilds,
          0,
          reason: 'Related-works pagination must not rebuild photo pane',
        );

        // Tap a visible related-works tile and verify lazy allocation + navigation.
        final gridTiles = find.descendant(
          of: find.byType(SliverGrid),
          matching: find.byType(InkWell),
        );
        expect(gridTiles, findsWidgets);
        await tester.tap(gridTiles.last);
        await tester.pump();
        await tester.pump();
        if (Constants.isFluent) {
          tester.takeException();
        } else {
          expect(find.byType(PictureListPage), findsOneWidget);
        }

        expect(
          illustStoreCreations,
          relatedCount,
          reason: 'Tapping a related tile should lazily allocate N IllustStores',
        );

        await tester.pump(const Duration(seconds: 12));
      },
    );

    testWidgets(
      'isolates 50 divider drag updates from app bar/detail rebuilds and defers SharedPreferences persistence to drag end/cancel',
      (tester) async {
        final mainIllust = _buildMainIllust(id: 2002);
        final mainStore = IllustStore(mainIllust.id, mainIllust);
        stubAdapter.relatedPayload = null;
        userSetting.dragStartX = 0.0;
        countingPrefs.resetCounts();

        tester.view.physicalSize = const Size(1200, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          userSetting.dragStartX = 0.0;
        });

        await tester.pumpWidget(
          _wrapApp(
            size: const Size(1200, 800),
            home: IllustRowPage(id: mainIllust.id, store: mainStore),
          ),
        );
        await tester.pump();
        await tester.pump();

        var topBarScopeRebuilds = 0;
        var detailContentScopeRebuilds = 0;

        debugOnRebuildDirtyWidget = (Element e, bool _) {
          if (e.widget is IllustDetailTopBar ||
              _hasDescendantOfType<IllustDetailTopBar>(e)) {
            topBarScopeRebuilds++;
          }
          if (e.widget is IllustDetailContent ||
              (e.widget is Observer &&
                  _hasDescendantOfType<IllustDetailContent>(e))) {
            detailContentScopeRebuilds++;
          }
        };

        final dividerFinder = find.byWidgetPredicate(
          (w) => w is GestureDetector && w.onHorizontalDragUpdate != null,
        );
        expect(dividerFinder, findsOneWidget);

        final dividerCenter = tester.getCenter(dividerFinder);
        final gesture = await tester.startGesture(dividerCenter);
        for (var i = 0; i < 50; i++) {
          await gesture.moveBy(const Offset(-2.0, 0));
          await tester.pump();
        }

        final writesDuringDrag = countingPrefs.dragStartXWriteCount;
        await gesture.up();
        await tester.pump();
        final writesAfterDragEnd = countingPrefs.dragStartXWriteCount;

        debugPrint(
          '[METRICS][IllustRowPage] 50 divider drags: '
          'topBarScopeRebuilds=$topBarScopeRebuilds, '
          'detailContentScopeRebuilds=$detailContentScopeRebuilds, '
          'writesDuringDrag=$writesDuringDrag, '
          'writesAfterDragEnd=$writesAfterDragEnd, '
          'persistedDragStartX=${countingPrefs.lastDragStartXWritten}',
        );

        expect(
          topBarScopeRebuilds,
          0,
          reason: 'Divider drags must not rebuild IllustDetailTopBar',
        );
        expect(
          detailContentScopeRebuilds,
          0,
          reason: 'Divider drags must not rebuild IllustDetailContent',
        );
        expect(
          writesDuringDrag,
          0,
          reason: 'Divider drag updates must not write SharedPreferences',
        );
        expect(
          writesAfterDragEnd,
          1,
          reason: 'Divider drag end must persist drag_start_x exactly once',
        );
        expect(countingPrefs.lastDragStartXWritten, isNotNull);
        expect(userSetting.dragStartX, countingPrefs.lastDragStartXWritten);

        // Verify interrupted drag (past touch slop then cancelled) also persists final offset.
        countingPrefs.resetCounts();
        final cancelCenter = tester.getCenter(dividerFinder);
        final cancelGesture = await tester.startGesture(cancelCenter);
        for (var i = 0; i < 12; i++) {
          await cancelGesture.moveBy(const Offset(3.0, 0));
          await tester.pump();
        }
        expect(countingPrefs.dragStartXWriteCount, 0);
        await cancelGesture.cancel();
        await tester.pump();
        expect(
          countingPrefs.dragStartXWriteCount,
          1,
          reason: 'Cancelled divider drag must still persist final offset',
        );
        expect(userSetting.dragStartX, countingPrefs.lastDragStartXWritten);

        await tester.pump(const Duration(seconds: 12));
      },
    );
  });
}
