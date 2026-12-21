import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_staggered_entrance.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Minimal valid 1x1 transparent PNG so the settings page's network avatar
// loads successfully (and leaves no failing/pending entry in the shared
// image cache for later tests in the same isolate).
final Uint8List _kTransparentPng = Uint8List.fromList(const <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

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

class _OfflineCacheManager implements CacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    return Stream<FileResponse>.error(Exception('offline test'));
  }

  @override
  Future<void> removeFile(String key) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget child, {bool reduceMotion = false}) {
  return MaterialApp(
    theme: AppThemeBuilder.build(
      brightness: Brightness.light,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: false,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en', 'US'),
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: inner ?? const SizedBox.shrink(),
    ),
    home: child,
  );
}

class _Item {
  _Item(this.id);
  final int id;
}

class _Harness extends StatefulWidget {
  const _Harness({super.key, required this.initialCount});

  final int initialCount;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness>
    with SingleTickerProviderStateMixin {
  late final Md3StaggerController stagger = Md3StaggerController(vsync: this);
  List<_Item> items = <_Item>[];
  int _serial = 0;

  List<_Item> _make(int n) => List<_Item>.generate(n, (_) => _Item(_serial++));

  @override
  void initState() {
    super.initState();
    // Mimics initState(): arm, then the fresh fetch delivers data.
    stagger.arm();
    items = _make(widget.initialCount);
  }

  void refresh() {
    stagger.arm();
    setState(() => items = _make(items.length));
  }

  void loadMore(int n) {
    setState(() => items = <_Item>[...items, ..._make(n)]);
  }

  void rebuild() => setState(() {});

  @override
  void dispose() {
    stagger.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    stagger.sync(context, items.isEmpty ? null : items.first);
    return ListView.builder(
      itemExtent: 40,
      itemCount: items.length,
      itemBuilder: (context, i) => Md3StaggeredEntrance(
        key: ValueKey<_Item>(items[i]),
        index: i,
        controller: stagger,
        child: SizedBox(height: 40, child: Text('item ${items[i].id}')),
      ),
    );
  }
}

Finder _entrance(int index) => find.byWidgetPredicate(
  (w) => w is Md3StaggeredEntrance && w.index == index,
);

Element? _onlyChild(Element parent) {
  Element? child;
  parent.visitChildElements((e) => child = e);
  return child;
}

/// The wrapper's own FadeTransition (null when the entrance is bare).
FadeTransition? _fade(WidgetTester tester, int index) {
  final Element? boundary = _onlyChild(tester.element(_entrance(index)));
  if (boundary == null || boundary.widget is! RepaintBoundary) return null;
  return _onlyChild(boundary)!.widget as FadeTransition;
}

/// The wrapper's own Transform (null when the entrance is bare).
Transform? _transform(WidgetTester tester, int index) {
  final Element? boundary = _onlyChild(tester.element(_entrance(index)));
  if (boundary == null || boundary.widget is! RepaintBoundary) return null;
  Element? e = _onlyChild(boundary); // FadeTransition
  for (var depth = 0; depth < 4 && e != null; depth++) {
    e = _onlyChild(e);
    if (e != null && e.widget is Transform) return e.widget as Transform;
  }
  return null;
}

double _opacity(WidgetTester tester, int index) =>
    _fade(tester, index)?.opacity.value ?? 1.0;

double _dy(WidgetTester tester, int index) =>
    _transform(tester, index)?.transform.getTranslation().y ?? 0.0;

Illusts _illust(int id) {
  return Illusts(
    id: id,
    title: 'Stagger $id',
    type: 'illust',
    imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
    caption: '',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(medium: ''),
      isFollowed: false,
    ),
    tags: <Tags>[Tags(name: 'original')],
    tools: <String>[],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 800,
    sanityLevel: 2,
    xRestrict: 0,
    metaPages: <MetaPages>[],
    totalView: 1,
    totalBookmarks: 1,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

Map<String, dynamic> _recommendJson(int count, {int base = 1000}) {
  final illusts = List<Illusts>.generate(count, (i) => _illust(base + i));
  return jsonDecode(
        jsonEncode(<String, Object?>{'illusts': illusts, 'next_url': null}),
      )
      as Map<String, dynamic>;
}

Map<String, dynamic> _novelJson(int id) => <String, dynamic>{
  'id': id,
  'title': 'Novel $id',
  'caption': '',
  'restrict': 0,
  'x_restrict': 0,
  'is_original': true,
  'image_urls': <String, dynamic>{
    'square_medium': '',
    'medium': '',
    'large': '',
  },
  'create_date': '2026-01-01T00:00:00+09:00',
  'tags': <Object>[],
  'page_count': 1,
  'text_length': 1200,
  'user': <String, dynamic>{
    'id': 7,
    'name': 'Author',
    'account': 'author',
    'profile_image_urls': <String, dynamic>{'medium': ''},
    'is_followed': false,
  },
  'series': <String, dynamic>{'id': null, 'title': null},
  'is_bookmarked': false,
  'total_bookmarks': 1,
  'total_view': 1,
  'visible': true,
  'total_comments': 0,
  'is_muted': false,
  'is_mypixiv_only': false,
  'is_x_restricted': false,
  'novel_ai_type': 1,
};

Response<dynamic> _response(Object data) =>
    Response<dynamic>(requestOptions: RequestOptions(path: '/'), data: data);

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 8 && finder.evaluate().isEmpty; i++) {
    await tester.pump();
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    userSetting.prefs = prefs;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.eInkPagedBrowsing = false;
    userSetting.staggeredListEntrance = false;
    pixivCacheManager = _OfflineCacheManager();
  });

  tearDown(() async {
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.eInkPagedBrowsing = false;
    userSetting.staggeredListEntrance = false;
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('Md3StaggeredEntrance controller contract', () {
    testWidgets('setting off: items are bare (no Fade/Transform wrapper)', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const _Harness(initialCount: 12)));
      expect(_fade(tester, 0), isNull);
      expect(_transform(tester, 0), isNull);
      expect(_opacity(tester, 0), 1.0);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'setting on: item 0 starts at offset 16 / opacity 0, item 7 later, item 8+ never animates',
      (tester) async {
        userSetting.staggeredListEntrance = true;
        await tester.pumpWidget(_wrap(const _Harness(initialCount: 12)));

        expect(_fade(tester, 0), isNotNull);
        expect(_opacity(tester, 0), closeTo(0.0, 1e-6));
        expect(_dy(tester, 0), closeTo(16.0, 1e-6));
        expect(_opacity(tester, 7), closeTo(0.0, 1e-6));
        // Index 8+ is wrapped (invariant depth) but already at rest.
        expect(_opacity(tester, 8), 1.0);
        expect(_dy(tester, 8), 0.0);
        expect(_opacity(tester, 11), 1.0);

        await tester.pump(); // ticker starts (elapsed 0)
        await tester.pump(const Duration(milliseconds: 100));
        expect(_opacity(tester, 0), greaterThan(0.3));
        expect(_dy(tester, 0), lessThan(12.0));
        expect(_opacity(tester, 7), closeTo(0.0, 1e-6));
        expect(_dy(tester, 7), closeTo(16.0, 1e-6));
        expect(_opacity(tester, 8), 1.0);

        await tester.pump(const Duration(milliseconds: 200)); // t=300ms
        expect(_opacity(tester, 7), greaterThan(0.0));
        expect(_opacity(tester, 0), greaterThan(_opacity(tester, 7)));

        await tester.pumpAndSettle();
        for (var i = 0; i < 12; i++) {
          expect(_opacity(tester, i), 1.0, reason: 'item $i');
          expect(_dy(tester, i), 0.0, reason: 'item $i');
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('rebuild never re-animates; load-more items never animate', (
      tester,
    ) async {
      userSetting.staggeredListEntrance = true;
      final key = GlobalKey<_HarnessState>();
      await tester.pumpWidget(_wrap(_Harness(key: key, initialCount: 3)));
      await tester.pumpAndSettle();
      expect(_opacity(tester, 0), 1.0);
      final int generation = key.currentState!.stagger.generation;
      expect(generation, 1);

      key.currentState!.rebuild();
      await tester.pump();
      expect(_opacity(tester, 0), 1.0);
      expect(key.currentState!.stagger.generation, generation);

      // Paging appends indices 3..7 (< 8) – they must still not animate.
      key.currentState!.loadMore(5);
      await tester.pump();
      for (var i = 0; i < 8; i++) {
        expect(_opacity(tester, i), 1.0, reason: 'item $i');
        expect(_dy(tester, i), 0.0, reason: 'item $i');
      }
      expect(key.currentState!.stagger.generation, generation);

      // Pull-to-refresh replaces the data set ⇒ a new generation animates.
      key.currentState!.refresh();
      await tester.pump();
      expect(key.currentState!.stagger.generation, generation + 1);
      expect(_opacity(tester, 0), closeTo(0.0, 1e-6));
      await tester.pumpAndSettle();
      expect(_opacity(tester, 0), 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('E-Ink, no-transition-animations and reduced motion disable it', (
      tester,
    ) async {
      userSetting.staggeredListEntrance = true;

      userSetting.isEInkMode = true;
      await tester.pumpWidget(_wrap(const _Harness(key: ValueKey('a'), initialCount: 10)));
      expect(_fade(tester, 0), isNull);
      userSetting.isEInkMode = false;

      userSetting.disableAnimations = true;
      await tester.pumpWidget(_wrap(const _Harness(key: ValueKey('b'), initialCount: 10)));
      expect(_fade(tester, 0), isNull);
      userSetting.disableAnimations = false;

      await tester.pumpWidget(
        _wrap(
          const _Harness(key: ValueKey('c'), initialCount: 10),
          reduceMotion: true,
        ),
      );
      expect(_fade(tester, 0), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('Feed integration', () {
    testWidgets(
      'LightingList: first fetch animates, rebuild does not, setting off/E-Ink stay bare',
      (tester) async {
        tester.view.physicalSize = const Size(400, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        userSetting.staggeredListEntrance = true;

        int calls = 0;
        final source = ApiSource(
          futureGet: () async {
            calls++;
            return _response(_recommendJson(12, base: calls * 100));
          },
        );
        Widget tree() => _wrap(Scaffold(body: LightingList(source: source)));

        await tester.pumpWidget(tree());
        await _pumpUntilFound(tester, _entrance(0));
        expect(_entrance(0), findsOneWidget);
        expect(_opacity(tester, 0), closeTo(0.0, 1e-6));
        expect(_dy(tester, 0), closeTo(16.0, 1e-6));

        await tester.pumpAndSettle();
        expect(_opacity(tester, 0), 1.0);
        expect(_dy(tester, 0), 0.0);

        // Rebuild (e.g. route return / tab switch keeps State) ⇒ no replay.
        await tester.pumpWidget(tree());
        await tester.pump();
        expect(_opacity(tester, 0), 1.0);
        expect(calls, 1);

        // Fresh tree with the setting off ⇒ bare items.
        userSetting.staggeredListEntrance = false;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(tree());
        await _pumpUntilFound(tester, _entrance(0));
        expect(_fade(tester, 0), isNull);
        await tester.pumpAndSettle();

        // E-Ink (non-paged) with the setting on ⇒ bare items.
        userSetting.staggeredListEntrance = true;
        userSetting.isEInkMode = true;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(tree());
        await _pumpUntilFound(tester, _entrance(0));
        expect(_fade(tester, 0), isNull);
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('NovelLightingList: first fetch animates then rests; E-Ink paged has none', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      userSetting.staggeredListEntrance = true;

      Future<Response> futureGet() async => _response(<String, dynamic>{
        'novels': List<Map<String, dynamic>>.generate(
          10,
          (i) => _novelJson(500 + i),
        ),
        'next_url': null,
      });

      await tester.pumpWidget(
        _wrap(Scaffold(body: NovelLightingList(futureGet: futureGet))),
      );
      await _pumpUntilFound(tester, _entrance(0));
      expect(_entrance(0), findsOneWidget);
      expect(_opacity(tester, 0), closeTo(0.0, 1e-6));
      expect(_dy(tester, 0), closeTo(16.0, 1e-6));
      await tester.pumpAndSettle();
      expect(_opacity(tester, 0), 1.0);
      expect(_dy(tester, 0), 0.0);

      userSetting.isEInkMode = true;
      userSetting.eInkPagedBrowsing = true;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _wrap(Scaffold(body: NovelLightingList(futureGet: futureGet))),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump();
      }
      expect(find.byType(Md3StaggeredEntrance), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  });

  group('Setting', () {
    test('setStaggeredListEntrance persists via Prefer and defaults off', () async {
      expect(userSetting.staggeredListEntrance, isFalse);
      await userSetting.setStaggeredListEntrance(true);
      expect(userSetting.staggeredListEntrance, isTrue);
      final prefs = await Prefer.getInstance();
      expect(prefs.getBool('staggered_list_entrance'), isTrue);
      expect(Prefer.getBool('staggered_list_entrance'), isTrue);
      await userSetting.setStaggeredListEntrance(false);
      expect(prefs.getBool('staggered_list_entrance'), isFalse);
    });

    testWidgets('settings page switch toggles and persists', (tester) async {
      tester.view.physicalSize = const Size(600, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // The settings page shows a network avatar; serve a valid PNG.
      await HttpOverrides.runZoned(() async {
      await tester.pumpWidget(_wrap(const SettingQualityPage()));
      await tester.pump();
      final title = find.text('Staggered list entrance');
      await tester.scrollUntilVisible(
        title,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(
        find.text(
          'Cards on the first screen fade in one by one after a refresh',
        ),
        findsOneWidget,
      );
      final tile = find.ancestor(
        of: title,
        matching: find.byType(SwitchListTile),
      );
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);

      await tester.tap(title);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(userSetting.staggeredListEntrance, isTrue);
      expect(userSetting.prefs.getBool('staggered_list_entrance'), isTrue);
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);

      await tester.tap(title);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(userSetting.staggeredListEntrance, isFalse);
      expect(userSetting.prefs.getBool('staggered_list_entrance'), isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      }, createHttpClient: (_) => _FakeHttpClient());
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    });
  });
}
