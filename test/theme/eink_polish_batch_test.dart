import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/illust.dart' as illust_model;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/picture/illust_detail_body.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PendingTestCacheManager implements CacheManager {
  final StreamController<FileResponse> _controller =
      StreamController<FileResponse>.broadcast();

  void close() {
    if (!_controller.isClosed) {
      _controller.close();
    }
  }

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => _controller.stream;

  @override
  Future<FileInfo?> getFileFromCache(
    String key, {
    bool ignoreMemCache = false,
  }) async => null;

  @override
  Future<void> removeFile(String key) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

_PendingTestCacheManager _installPendingCacheManager() {
  CacheManager? previousCacheManager;
  try {
    previousCacheManager = pixivCacheManager;
  } catch (_) {
    previousCacheManager = null;
  }
  final _PendingTestCacheManager cacheManager = _PendingTestCacheManager();
  pixivCacheManager = cacheManager;
  addTearDown(() {
    pixivCacheManager = previousCacheManager;
    cacheManager.close();
  });
  return cacheManager;
}

Novel _makeTestNovel({
  int id = 3001,
  int xRestrict = 1,
  int aiType = 1,
}) {
  return Novel(
    id: id,
    title: 'Dark E-Ink Contrast Novel',
    caption: 'Test novel caption.',
    restrict: 0,
    xRestrict: xRestrict,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    createDate: DateTime(2026, 2, 1),
    tags: <Tag>[
      Tag(name: 'Fantasy', translatedName: 'Fantasy', addedByUploadedUser: true),
    ],
    pageCount: 2,
    textLength: 4200,
    user: User(
      id: 42,
      name: 'Ink Author',
      account: 'ink_author',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    series: Series(id: null, title: null),
    isBookmarked: false,
    totalBookmarks: 120,
    totalView: 1500,
    visible: true,
    totalComments: 5,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: xRestrict > 0,
    NovelAIType: aiType,
  );
}

illust_model.Illusts _makeAiIllust() {
  return illust_model.Illusts(
    id: 9901,
    title: 'E-Ink AI Artwork',
    type: 'illust',
    imageUrls: illust_model.ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    caption: '',
    restrict: 0,
    user: illust_model.User(
      id: 88,
      name: 'AI Artist',
      account: 'ai_artist',
      profileImageUrls: illust_model.ProfileImageUrls(
        medium: '',
      ),
      isFollowed: false,
    ),
    tags: <illust_model.Tags>[
      illust_model.Tags(name: 'monochrome', translatedName: 'Monochrome'),
    ],
    tools: <String>[],
    createDate: '2026-01-01T00:00:00+09:00',
    pageCount: 1,
    width: 800,
    height: 1000,
    sanityLevel: 2,
    xRestrict: 0,
    metaSinglePage: illust_model.MetaSinglePage(
      originalImageUrl: 'https://example.com/o.jpg',
    ),
    metaPages: const <illust_model.MetaPages>[],
    totalView: 100,
    totalBookmarks: 50,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 2,
    totalComments: 0,
  );
}

Widget _wrapMaterial(
  Widget child, {
  required ThemeData theme,
  bool mediaQueryDisableAnimations = false,
}) {
  return MaterialApp(
    theme: theme,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    builder: (context, appChild) {
      if (!mediaQueryDisableAnimations) return appChild!;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: appChild!,
      );
    },
    home: child,
  );
}

void main() {
  const Color testSeed = Color(0xFF42A5F5);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.isAMOLED = false;
    userSetting.useDynamicColor = false;
    userSetting.themeMode = ThemeMode.system;
    userSetting.schemeVariantIndex = 0;
    userSetting.seedColor = testSeed;
  });

  tearDown(() {
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    userSetting.isAMOLED = false;
  });

  group('E1 — AppTokens badge contrast & ThemePage AMOLED dimming', () {
    test(
      'AppTokens.fromColorScheme(darkEInk, isEInk: true) yields black text on white/light-gray pills',
      () {
        final ThemeData darkEInkTheme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );
        final ColorScheme darkEInk = darkEInkTheme.colorScheme;
        final AppTokens darkTokens = AppTokens.fromColorScheme(
          darkEInk,
          isEInk: true,
        );

        expect(darkTokens.r18Badge, equals(const Color(0xFFFFFFFF)));
        expect(darkTokens.onR18Badge, equals(const Color(0xFF000000)));
        expect(darkTokens.aiBadge, equals(const Color(0xFFE0E0E0)));
        expect(darkTokens.onAiBadge, equals(const Color(0xFF000000)));

        final ThemeData lightEInkTheme = AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );
        final AppTokens lightTokens = AppTokens.fromColorScheme(
          lightEInkTheme.colorScheme,
          isEInk: true,
        );
        expect(lightTokens.r18Badge, equals(const Color(0xFF000000)));
        expect(lightTokens.onR18Badge, equals(const Color(0xFFFFFFFF)));
        expect(lightTokens.aiBadge, equals(const Color(0xFF1F1F1F)));
        expect(lightTokens.onAiBadge, equals(const Color(0xFFFFFFFF)));

        // Non-E-Ink defaults & copyWith/lerp/equality coverage
        final ColorScheme normalDark = ColorScheme.fromSeed(
          seedColor: testSeed,
          brightness: Brightness.dark,
        );
        final AppTokens normalTokens = AppTokens.fromColorScheme(normalDark);
        expect(normalTokens.onR18Badge, equals(const Color(0xFFFFFFFF)));
        expect(normalTokens.onAiBadge, equals(normalDark.onTertiary));

        final AppTokens modified = darkTokens.copyWith(
          onR18Badge: const Color(0xFF111111),
          onAiBadge: const Color(0xFF222222),
        );
        expect(modified, isNot(equals(darkTokens)));
        expect(modified.hashCode, isNot(equals(darkTokens.hashCode)));
        final AppTokens lerped = darkTokens.lerp(lightTokens, 1.0);
        expect(lerped.onR18Badge, equals(lightTokens.onR18Badge));
        expect(lerped.onAiBadge, equals(lightTokens.onAiBadge));
      },
    );

    testWidgets(
      'ThemePage disables AMOLED SwitchListTile in E-Ink mode while keeping 5 SwitchListTiles',
      (tester) async {
        userSetting.isEInkMode = true;
        final ThemeData theme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );

        await tester.pumpWidget(_wrapMaterial(const ThemePage(), theme: theme));
        await tester.pumpAndSettle();

        expect(find.byType(SwitchListTile), findsNWidgets(5));
        final SwitchListTile amoledTile = tester.widget<SwitchListTile>(
          find.ancestor(
            of: find.text('AMOLED'),
            matching: find.byType(SwitchListTile),
          ),
        );
        expect(amoledTile.onChanged, isNull);

        await userSetting.setIsEInkMode(false);
        await tester.pumpAndSettle();
        final SwitchListTile amoledTileEnabled = tester.widget<SwitchListTile>(
          find.ancestor(
            of: find.text('AMOLED'),
            matching: find.byType(SwitchListTile),
          ),
        );
        expect(amoledTileEnabled.onChanged, isNotNull);

        await userSetting.setIsEInkMode(true);
        await tester.pumpAndSettle();
        final SwitchListTile amoledTileRedimmed = tester.widget<SwitchListTile>(
          find.ancestor(
            of: find.text('AMOLED'),
            matching: find.byType(SwitchListTile),
          ),
        );
        expect(amoledTileRedimmed.onChanged, isNull);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('E2 — NullHero & PixivImage animation suppression', () {
    testWidgets(
      'NullHero returns child without Hero when disableAnimations or MediaQuery.disableAnimations is true',
      (tester) async {
        final ThemeData theme = AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
        );

        final Finder heroFinder = find.byWidgetPredicate(
          (Widget w) => w is Hero,
        );

        // Enabled animations + non-null tag -> Hero present (including _Md3Hero subclass).
        await tester.pumpWidget(
          _wrapMaterial(
            const NullHero(tag: 'hero-1', child: Text('Artwork')),
            theme: theme,
          ),
        );
        expect(heroFinder, findsOneWidget);
        expect(find.text('Artwork'), findsOneWidget);

        // Null tag -> no Hero.
        await tester.pumpWidget(
          _wrapMaterial(
            const NullHero(tag: null, child: Text('Artwork')),
            theme: theme,
          ),
        );
        expect(heroFinder, findsNothing);
        expect(find.text('Artwork'), findsOneWidget);

        // userSetting.disableAnimations == true -> no Hero.
        userSetting.disableAnimations = true;
        await tester.pumpWidget(
          _wrapMaterial(
            const NullHero(tag: 'hero-2', child: Text('Artwork')),
            theme: theme,
          ),
        );
        expect(heroFinder, findsNothing);
        expect(find.text('Artwork'), findsOneWidget);

        // MediaQuery.disableAnimations == true -> no Hero even when userSetting is false.
        userSetting.disableAnimations = false;
        await tester.pumpWidget(
          _wrapMaterial(
            const NullHero(tag: 'hero-3', child: Text('Artwork')),
            theme: theme,
            mediaQueryDisableAnimations: true,
          ),
        );
        expect(heroFinder, findsNothing);
        expect(find.text('Artwork'), findsOneWidget);

        // userSetting.isEInkMode == true -> no Hero even when disableAnimations is false.
        userSetting.isEInkMode = true;
        await tester.pumpWidget(
          _wrapMaterial(
            const NullHero(tag: 'hero-4', child: Text('Artwork')),
            theme: theme,
          ),
        );
        expect(heroFinder, findsNothing);
        expect(find.text('Artwork'), findsOneWidget);
      },
    );

    testWidgets(
      'PixivImage disables fade durations and spinner placeholder in E-Ink or disableAnimations mode',
      (tester) async {
        _installPendingCacheManager();

        userSetting.isEInkMode = true;
        final ThemeData theme = AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: PixivImage(
                'https://example.com/eink.jpg',
                width: 120,
                height: 120,
              ),
            ),
            theme: theme,
          ),
        );
        await tester.pump();

        final CachedNetworkImage image = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(image.fadeInDuration, equals(Duration.zero));
        expect(image.fadeOutDuration, equals(Duration.zero));
        expect(image.placeholderFadeInDuration, equals(Duration.zero));
        expect(find.byType(CircularProgressIndicator), findsNothing);
        final ColoredBox placeholderBox = tester.widget<ColoredBox>(
          find.descendant(
            of: find.byType(PixivImage),
            matching: find.byType(ColoredBox),
          ),
        );
        expect(
          placeholderBox.color,
          equals(theme.colorScheme.surfaceContainerLow),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('E1 & E3 — NovelCard, ModalSheet & AI Chip in Dark/Light E-Ink', () {
    testWidgets(
      'NovelCard renders cleanly in Dark E-Ink with onR18Badge/onAiBadge and 1dp card border',
      (tester) async {
        userSetting.isEInkMode = true;
        final ThemeData darkEInkTheme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );

        final Novel r18Novel = _makeTestNovel(id: 3001, xRestrict: 1, aiType: 1);
        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: ListView(
                children: [
                  NovelCard(
                    id: r18Novel.id,
                    novel: r18Novel,
                    coverOverride: const SizedBox.expand(),
                  ),
                ],
              ),
            ),
            theme: darkEInkTheme,
          ),
        );
        await tester.pumpAndSettle();

        final Text r18Text = tester.widget<Text>(find.text('R-18'));
        expect(r18Text.style?.color, equals(const Color(0xFF000000)));

        final Card card = tester.widget<Card>(find.byType(Card));
        final RoundedRectangleBorder shape =
            card.shape! as RoundedRectangleBorder;
        expect(shape.side.width, equals(1));
        expect(shape.side.color, equals(darkEInkTheme.colorScheme.outlineVariant));
        expect(tester.takeException(), isNull);

        // AI badge in Dark E-Ink also uses onAiBadge (#000000).
        final Novel aiNovel = _makeTestNovel(id: 3002, xRestrict: 0, aiType: 2);
        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: ListView(
                children: [
                  NovelCard(
                    id: aiNovel.id,
                    novel: aiNovel,
                    coverOverride: const SizedBox.expand(),
                  ),
                ],
              ),
            ),
            theme: darkEInkTheme,
          ),
        );
        await tester.pumpAndSettle();

        final Text aiText = tester.widget<Text>(find.text('AI'));
        expect(aiText.style?.color, equals(const Color(0xFF000000)));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showAppModalSheet applies 1dp outline border in E-Ink mode',
      (tester) async {
        userSetting.isEInkMode = true;
        final ThemeData eInkTheme = AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () {
                    showAppModalSheet<void>(
                      context: context,
                      builder: (_) => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('E-Ink Sheet Body'),
                      ),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
            theme: eInkTheme,
          ),
        );

        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();

        expect(find.text('E-Ink Sheet Body'), findsOneWidget);
        final BottomSheet sheet = tester.widget<BottomSheet>(
          find.byType(BottomSheet),
        );
        final RoundedRectangleBorder shape =
            sheet.shape! as RoundedRectangleBorder;
        expect(shape.side.width, equals(1));
        expect(shape.side.color, equals(eInkTheme.colorScheme.outline));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IllustDetailBody AI chip uses high-contrast monochrome outline style in E-Ink mode',
      (tester) async {
        userSetting.isEInkMode = true;
        final ThemeData eInkTheme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: SingleChildScrollView(
                child: IllustDetailBody(illust: _makeAiIllust()),
              ),
            ),
            theme: eInkTheme,
          ),
        );
        await tester.pump();

        final Chip aiChip = tester.widget<Chip>(find.byType(Chip).first);
        expect(
          aiChip.backgroundColor,
          equals(eInkTheme.colorScheme.surfaceContainerLow),
        );
        expect(
          aiChip.side,
          equals(BorderSide(color: eInkTheme.colorScheme.outline, width: 1)),
        );
        final Text label = aiChip.label as Text;
        expect(label.style?.color, equals(eInkTheme.colorScheme.onSurface));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IllustCard renders opaque Dark E-Ink AI badge with black text and 1dp card border',
      (tester) async {
        _installPendingCacheManager();

        userSetting.isEInkMode = true;
        userSetting.feedAIBadge = true;
        final ThemeData darkEInkTheme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );
        final illust_model.Illusts aiIllust = _makeAiIllust();
        final IllustStore illustStore = IllustStore(aiIllust.id, aiIllust);
        final LightingStore lightingStore = LightingStore(
          ApiSource(futureGet: () async => throw UnimplementedError()),
        );
        addTearDown(lightingStore.dispose);

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: SizedBox(
                width: 240,
                child: IllustCard(
                  store: illustStore,
                  lightingStore: lightingStore,
                ),
              ),
            ),
            theme: darkEInkTheme,
          ),
        );
        await tester.pump();

        final Text aiText = tester.widget<Text>(find.text('AI'));
        expect(aiText.style?.color, equals(const Color(0xFF000000)));
        final Container badgeContainer = tester.widget<Container>(
          find.ancestor(
            of: find.text('AI'),
            matching: find.byType(Container),
          ).first,
        );
        final BoxDecoration badgeDecoration =
            badgeContainer.decoration! as BoxDecoration;
        expect(badgeDecoration.color, equals(const Color(0xFFE0E0E0)));

        final Card card = tester.widget<Card>(find.byType(Card));
        final RoundedRectangleBorder shape =
            card.shape! as RoundedRectangleBorder;
        expect(shape.side.width, equals(1));
        expect(shape.side.color, equals(darkEInkTheme.colorScheme.outlineVariant));
        expect(find.byType(Hero), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'IllustDetailContent AI chip uses monochrome outline and suppresses Hero in E-Ink mode',
      (tester) async {
        userSetting.isEInkMode = true;
        final ThemeData eInkTheme = AppThemeBuilder.build(
          brightness: Brightness.dark,
          seedColor: testSeed,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
          isEInk: true,
        );

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: SingleChildScrollView(
                child: IllustDetailContent(
                  illusts: _makeAiIllust(),
                  loadAbout: () {},
                ),
              ),
            ),
            theme: eInkTheme,
          ),
        );
        await tester.pump();

        final Chip aiChip = tester.widget<Chip>(find.byType(Chip).first);
        expect(
          aiChip.backgroundColor,
          equals(eInkTheme.colorScheme.surfaceContainerLow),
        );
        expect(
          aiChip.side,
          equals(BorderSide(color: eInkTheme.colorScheme.outline, width: 1)),
        );
        final Text label = aiChip.label as Text;
        expect(label.style?.color, equals(eInkTheme.colorScheme.onSurface));
        expect(find.byType(Hero), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
