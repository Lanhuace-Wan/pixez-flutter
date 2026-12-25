import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/spotlight_card.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/models/watchlist_manga_model.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/directory/save_mode_choice_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/watchlist/watchlist.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PngHttpClientAdapter implements HttpClientAdapter {
  static final Uint8List _transparentPng = Uint8List.fromList(const <int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      _transparentPng,
      200,
      headers: {
        Headers.contentTypeHeader: ['image/png'],
      },
    );
  }
}

Widget _wrapWithPixEzTheme(
  Widget home, {
  Brightness brightness = Brightness.light,
  bool isAMOLED = false,
}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Colors.blue,
    brightness: brightness,
  );
  final theme = AppTheme.buildTheme(
    colorScheme: scheme,
    isAMOLED: brightness == Brightness.dark && isAMOLED,
  );
  return MaterialApp(
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: theme,
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      return Directory.systemTemp.path;
    });
    final dio = Dio()..httpClientAdapter = _PngHttpClientAdapter();
    PixivCacheManager.initialize(dio);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    userSetting.pictureSource = ImageHost;
    userSetting.networkMode = NetworkMode.compat;
  });

  group('Centralized MD3 ThemeData', () {
    test('light theme configures MD3 CardThemeData and AppBarTheme', () {
      final scheme = ColorScheme.fromSeed(seedColor: Colors.blue);
      final theme = AppTheme.buildTheme(colorScheme: scheme);

      expect(theme.useMaterial3, isTrue);
      expect(theme.cardTheme.clipBehavior, Clip.antiAlias);
      expect(theme.cardTheme.elevation, 1.0);
      expect(
        theme.cardTheme.shape,
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12.0)),
        ),
      );
      expect(theme.cardTheme.color, theme.colorScheme.surfaceContainerLow);

      expect(theme.appBarTheme.backgroundColor, theme.colorScheme.surface);
      expect(theme.appBarTheme.foregroundColor, theme.colorScheme.onSurface);
      expect(theme.appBarTheme.elevation, 0.0);
      expect(theme.appBarTheme.scrolledUnderElevation, 3.0);
      expect(theme.appBarTheme.surfaceTintColor, theme.colorScheme.surfaceTint);
    });

    test('dark and AMOLED themes configure MD3 CardThemeData and AppBarTheme', () {
      final scheme = ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: Brightness.dark,
      );
      final darkTheme = AppTheme.buildTheme(
        colorScheme: scheme,
        isAMOLED: false,
      );
      final amoledTheme = AppTheme.buildTheme(
        colorScheme: scheme,
        isAMOLED: true,
      );

      for (final theme in [darkTheme, amoledTheme]) {
        expect(theme.useMaterial3, isTrue);
        expect(theme.cardTheme.clipBehavior, Clip.antiAlias);
        expect(theme.cardTheme.elevation, 1.0);
        expect(
          theme.cardTheme.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12.0)),
          ),
        );
        expect(theme.cardTheme.color, theme.colorScheme.surfaceContainerLow);
        expect(theme.appBarTheme.elevation, 0.0);
        expect(theme.appBarTheme.scrolledUnderElevation, 3.0);
        expect(
          theme.appBarTheme.surfaceTintColor,
          theme.colorScheme.surfaceTint,
        );
      }

      // AMOLED keeps pure black scaffold and distinct card surface contrast.
      expect(amoledTheme.scaffoldBackgroundColor, Colors.black);
      expect(amoledTheme.appBarTheme.backgroundColor, Colors.black);
      expect(
        amoledTheme.cardTheme.color,
        isNot(amoledTheme.scaffoldBackgroundColor),
      );
      expect(darkTheme.appBarTheme.backgroundColor, scheme.surface);
    });

    testWidgets(
      'plain Card widgets inherit Clip.antiAlias, 12dp radius, and 1dp elevation',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithPixEzTheme(
            Scaffold(
              body: Card(
                child: SwitchListTile(
                  value: true,
                  onChanged: (_) {},
                  title: const Text('AMOLED'),
                ),
              ),
            ),
          ),
        );

        final cardMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(Card),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(cardMaterial.clipBehavior, Clip.antiAlias);
        expect(cardMaterial.elevation, 1.0);
        expect(
          cardMaterial.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12.0)),
          ),
        );
      },
    );
  });

  group('Legacy Card overrides and Scaffold.appBar placement', () {
    testWidgets(
      'SpotlightCard inherits MD3 1dp elevation, 12dp corners, and Clip.antiAlias',
      (WidgetTester tester) async {
        final article = SpotlightArticle(
          id: 1,
          title: 'Spotlight Title',
          pureTitle: 'Pure Title',
          thumbnail: 'https://example.com/thumb.png',
          articleUrl: 'https://example.com/article',
          publishDate: DateTime(2026, 1, 1),
        );

        await tester.pumpWidget(
          _wrapWithPixEzTheme(
            Scaffold(body: SpotlightCard(spotlight: article)),
          ),
        );

        final card = tester.widget<Card>(find.byType(Card));
        expect(card.elevation, isNull);
        expect(card.shape, isNull);

        final cardMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(Card),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(cardMaterial.clipBehavior, Clip.antiAlias);
        expect(cardMaterial.elevation, 1.0);
        expect(
          cardMaterial.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12.0)),
          ),
        );
      },
    );

    testWidgets(
      'SettingSelectMenu preserves filled 0dp secondaryContainer card with 12dp corners',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithPixEzTheme(
            Scaffold(
              body: SettingSelectMenu(
                index: 0,
                items: const ['Medium', 'Large'],
                onChange: (_) {},
              ),
            ),
          ),
        );

        final context = tester.element(find.byType(SettingSelectMenu));
        final colorScheme = Theme.of(context).colorScheme;
        final cardMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(Card),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(cardMaterial.elevation, 0.0);
        expect(cardMaterial.color, colorScheme.secondaryContainer);
        expect(cardMaterial.clipBehavior, Clip.antiAlias);
        expect(
          cardMaterial.shape,
          const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12.0)),
          ),
        );
      },
    );

    testWidgets(
      'SaveModeChoicePage uses Scaffold.appBar without full-screen wrapper Card',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithPixEzTheme(SaveModeChoicePage(isFirst: false)),
        );
        await tester.pumpAndSettle();

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.appBar, isA<AppBar>());
        expect(find.byType(Card), findsNothing);

        final appBar = scaffold.appBar! as AppBar;
        expect(appBar.elevation, isNull);
        expect(appBar.backgroundColor, isNull);
      },
    );

    testWidgets(
      'NetworkPage renders pinned AppBar in Scaffold.appBar rather than inside ListView',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapWithPixEzTheme(
            const NetworkPage(automaticallyImplyLeading: true),
          ),
        );
        await tester.pumpAndSettle();

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.appBar, isA<AppBar>());
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(AppBar),
          ),
          findsNothing,
        );

        final appBar = scaffold.appBar! as AppBar;
        expect(appBar.elevation, isNull);
        expect(appBar.backgroundColor, isNull);

        final appBarFinder = find.byType(AppBar);
        expect(tester.getTopLeft(appBarFinder).dy, 0.0);

        final materialBefore = tester.widget<Material>(
          find
              .descendant(
                of: appBarFinder,
                matching: find.byType(Material),
              )
              .first,
        );
        expect(materialBefore.elevation, 0.0);

        // Scroll ListView beneath the pinned AppBar.
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();

        expect(tester.getTopLeft(appBarFinder).dy, 0.0);
        final materialAfter = tester.widget<Material>(
          find
              .descendant(
                of: appBarFinder,
                matching: find.byType(Material),
              )
              .first,
        );
        expect(materialAfter.elevation, 3.0);
      },
    );
  });

  group('MangaSeriesItem narrow viewport layout', () {
    testWidgets(
      'renders long manga series title and author name on 320px width with zero RenderFlex overflow',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final series = MangaSeriesModel(
          maskText: null,
          latestContentId: 123456,
          id: 999,
          user: MangaSeriesUser(
            id: 42,
            account: 'long_author',
            name:
                'An Extremely Long Author Display Name That Would Overflow Without Constraints',
            profileImageUrls: null,
          ),
          title:
              'An Extraordinarily Long Manga Series Title That Must Wrap Or Truncate Cleanly Inside Narrow Viewports Without Any RenderFlex Overflow',
          lastPublishedContentDatetime: '2026-12-25T01:00:00+09:00',
          publishedContentCount: 42,
          url: 'https://example.com/cover.png',
        );

        await tester.pumpWidget(
          _wrapWithPixEzTheme(
            Scaffold(
              body: ListView(
                children: [MangaSeriesItem(data: series)],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        final titleText = tester.widget<Text>(find.text(series.title));
        expect(titleText.overflow, TextOverflow.ellipsis);
        expect(titleText.maxLines, 2);
      },
    );
  });
}
