import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/main.dart' show novelHistoryStore, userSetting;
import 'package:pixez/models/novel_persist.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/history/novel_history_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

Novel _makeTestNovel({
  int id = 2001,
  String title =
      'A Very Long Fantasy Novel Title That Should Gracefully Ellipsize Without Any RenderFlex Overflow',
  String authorName = 'Author With A Reasonably Long Display Name',
  int textLength = 14820,
  int totalBookmarks = 2450,
  int xRestrict = 0,
  int aiType = 1,
  String? seriesTitle = 'Chronicles of the Floating Archipelago',
}) {
  return Novel(
    id: id,
    title: title,
    caption: 'Test novel caption.',
    restrict: 0,
    xRestrict: xRestrict,
    isOriginal: true,
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/m.jpg',
      large: 'https://example.com/l.jpg',
    ),
    createDate: DateTime(2026, 1, 15),
    tags: <Tag>[
      Tag(name: 'Fantasy', translatedName: 'ファンタジー', addedByUploadedUser: true),
      Tag(name: 'Original', translatedName: 'オリジナル', addedByUploadedUser: true),
      Tag(name: 'Adventure', translatedName: null, addedByUploadedUser: false),
      Tag(name: 'SlowBurn', translatedName: null, addedByUploadedUser: false),
      Tag(name: 'Worldbuilding', translatedName: null, addedByUploadedUser: false),
      Tag(name: 'ExtraTagHidden', translatedName: null, addedByUploadedUser: false),
    ],
    pageCount: 3,
    textLength: textLength,
    user: User(
      id: 77,
      name: authorName,
      account: 'novel_author',
      profileImageUrls: ProfileImageUrls(medium: 'https://example.com/u.jpg'),
      isFollowed: false,
    ),
    series: Series(id: seriesTitle != null ? 55 : null, title: seriesTitle),
    isBookmarked: false,
    totalBookmarks: totalBookmarks,
    totalView: 18400,
    visible: true,
    totalComments: 42,
    isMuted: false,
    isMypixivOnly: false,
    isXRestricted: xRestrict > 0,
    NovelAIType: aiType,
  );
}

Widget _wrapMaterial(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool isAmoled = false,
}) {
  return MaterialApp(
    scaffoldMessengerKey: rootScaffoldMessengerKey,
    theme: AppThemeBuilder.build(
      brightness: brightness,
      seedColor: const Color(0xFF42A5F5),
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
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.contentMode = 0;
    userSetting.novelFontsize = 16.0;
    Constants.type = 0;
    novelHistoryStore.data.clear();
  });

  tearDown(() {
    novelHistoryStore.data.clear();
    Constants.type = 0;
    userSetting.contentMode = 0;
  });

  group('NovelCard', () {
    testWidgets(
      'renders MD3 surfaceContainerLow 12dp clipped card with zero overflow at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        bool cardTapped = false;
        bool authorTapped = false;
        final novel = _makeTestNovel(xRestrict: 1);

        for (final (brightness, isAmoled) in const [
          (Brightness.light, false),
          (Brightness.dark, false),
          (Brightness.dark, true),
        ]) {
          final theme = AppThemeBuilder.build(
            brightness: brightness,
            seedColor: const Color(0xFF42A5F5),
            useDynamicColor: false,
            dynamicScheme: null,
            isAmoled: isAmoled,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('en'),
              home: Scaffold(
                body: ListView(
                  children: [
                    NovelCard(
                      id: novel.id,
                      novel: novel,
                      titlePrefix: '#1 ',
                      coverOverride: const SizedBox.expand(),
                      onTap: () => cardTapped = true,
                      onAuthorTap: () => authorTapped = true,
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final card = tester.widget<Card>(find.byType(Card));
          expect(card.color, equals(theme.colorScheme.surfaceContainerLow));
          expect(card.clipBehavior, equals(Clip.antiAlias));
          expect(find.textContaining('#1 '), findsOneWidget);
          expect(find.text(novel.user.name), findsOneWidget);
          expect(find.text('R-18'), findsOneWidget);
          expect(find.text('14.8k'), findsOneWidget);
          expect(find.text('2450'), findsOneWidget);
          expect(find.text('Fantasy'), findsOneWidget);
          // Tag list is capped for high density.
          expect(find.text('ExtraTagHidden'), findsNothing);
          expect(tester.takeException(), isNull);
        }

        await tester.tap(find.text(novel.user.name));
        await tester.pumpAndSettle();
        expect(authorTapped, isTrue);

        await tester.tap(find.textContaining('#1 '));
        await tester.pumpAndSettle();
        expect(cardTapped, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders safely under FluentApp dark and light trees with no Material Theme ancestor',
      (tester) async {
        final novel = _makeTestNovel(aiType: 2);

        await tester.pumpWidget(
          fluent.FluentApp(
            themeMode: ThemeMode.dark,
            darkTheme: fluent.FluentThemeData.dark(),
            home: ListView(
              children: [
                NovelCard(
                  id: novel.id,
                  novel: novel,
                  coverOverride: const SizedBox.expand(),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('AI'), findsOneWidget);
        expect(find.text(novel.user.name), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          fluent.FluentApp(
            themeMode: ThemeMode.light,
            theme: fluent.FluentThemeData.light(),
            home: ListView(
              children: [
                NovelCard(
                  id: novel.id,
                  novel: novel,
                  coverOverride: const SizedBox.expand(),
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('NovelHistoryBody & NovelHistory', () {
    testWidgets(
      'renders reusable empty state without outer Scaffold and populated cards with zero overflow at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // Empty state inside a host Scaffold (simulating HistoryPage TabBarView).
        await tester.pumpWidget(
          _wrapMaterial(
            const Scaffold(body: NovelHistoryBody(autoFetch: false)),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppEmptyState), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(NovelHistoryBody),
            matching: find.byType(Scaffold),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);

        // Seed history entries with long strings and empty pictureUrl (no network).
        novelHistoryStore.data.addAll([
          NovelPersist(
            novelId: 3001,
            userId: 101,
            pictureUrl: '',
            time: 1700000000000,
            title:
                'Long Novel History Entry Title Designed To Verify Zero Overflow On 360px Viewports',
            userName: 'Long Author Name For History Verification',
          ),
          NovelPersist(
            novelId: 3002,
            userId: 102,
            pictureUrl: '',
            time: 1700000001000,
            title: 'Second Chapter Chronicle',
            userName: 'Author Two',
          ),
        ]);
        await tester.pumpAndSettle();

        expect(find.byType(AppEmptyState), findsNothing);
        expect(find.byType(Card), findsNWidgets(2));
        expect(find.text('Second Chapter Chronicle'), findsOneWidget);
        expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'NovelHistoryBody renders safely under FluentApp with no Material Theme ancestor',
      (tester) async {
        novelHistoryStore.data.add(
          NovelPersist(
            novelId: 4001,
            userId: 201,
            pictureUrl: '',
            time: 1700000002000,
            title: 'Fluent Tree History Entry',
            userName: 'Fluent Author',
          ),
        );

        await tester.pumpWidget(
          fluent.FluentApp(
            themeMode: ThemeMode.dark,
            darkTheme: fluent.FluentThemeData.dark(),
            home: const NovelHistoryBody(autoFetch: false),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Fluent Tree History Entry'), findsOneWidget);
        expect(find.text('Fluent Author'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'standalone NovelHistory renders AppBar clear action without FAB',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        novelHistoryStore.data.add(
          NovelPersist(
            novelId: 5001,
            userId: 301,
            pictureUrl: '',
            time: 1700000003000,
            title: 'Standalone History Entry',
            userName: 'Author Standalone',
          ),
        );

        await tester.pumpWidget(_wrapMaterial(const NovelHistory()));
        await tester.pumpAndSettle();

        expect(find.byType(NovelHistory), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(find.byIcon(Icons.delete_sweep_outlined), findsOneWidget);
        expect(find.text('Standalone History Entry'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Novel mode switching', () {
    testWidgets(
      'switching ContentMode to novel updates Constants.type and renders novel tab at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);
        final novel = _makeTestNovel();

        await tester.pumpWidget(
          _wrapMaterial(
            MainShell(
              initialIndex: 0,
              contentModeController: controller,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.generate(
                4,
                (i) => (_) => Center(child: Text('illust-$i')),
              ),
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (i) => (_) => ListView(
                  children: [
                    NovelCard(
                      id: novel.id,
                      novel: novel,
                      coverOverride: const SizedBox.expand(),
                    ),
                  ],
                ),
              ),
              settingsTabBuilder: (_) => const Center(child: Text('settings')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(Constants.type, equals(0));
        expect(find.text('illust-0'), findsOneWidget);

        await tester.tap(find.text('Novel'));
        await tester.pumpAndSettle();

        expect(controller.value, equals(ContentMode.novel));
        expect(Constants.type, equals(1));
        expect(find.byType(NovelCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shouldShowNovelInlineModeSwitcher avoids duplicate switcher inside MainShell compact mode',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        bool? standaloneResult;
        bool? insideShellWithTopBar;
        bool? insideShellWithoutTopBar;

        await tester.pumpWidget(
          _wrapMaterial(
            Scaffold(
              body: Builder(
                builder: (context) {
                  standaloneResult = shouldShowNovelInlineModeSwitcher(context);
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        expect(standaloneResult, isTrue);

        final c1 = ContentModeController(ContentMode.novel);
        addTearDown(c1.dispose);
        await tester.pumpWidget(
          _wrapMaterial(
            MainShell(
              key: const ValueKey('shell_with_top_bar'),
              initialIndex: 0,
              initialContentMode: ContentMode.novel,
              contentModeController: c1,
              showCompactTopSwitcher: true,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.filled(
                4,
                (_) => const SizedBox.shrink(),
              ),
              novelTabBuilders: List<WidgetBuilder>.filled(
                4,
                (context) {
                  insideShellWithTopBar = shouldShowNovelInlineModeSwitcher(
                    context,
                  );
                  return const SizedBox.shrink();
                },
              ),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        );
        expect(insideShellWithTopBar, isFalse);

        final c2 = ContentModeController(ContentMode.novel);
        addTearDown(c2.dispose);
        await tester.pumpWidget(
          _wrapMaterial(
            MainShell(
              key: const ValueKey('shell_without_top_bar'),
              initialIndex: 0,
              initialContentMode: ContentMode.novel,
              contentModeController: c2,
              showCompactTopSwitcher: false,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.filled(
                4,
                (_) => const SizedBox.shrink(),
              ),
              novelTabBuilders: List<WidgetBuilder>.filled(
                4,
                (context) {
                  insideShellWithoutTopBar = shouldShowNovelInlineModeSwitcher(
                    context,
                  );
                  return const SizedBox.shrink();
                },
              ),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        );
        expect(insideShellWithoutTopBar, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Foldable responsive novel grids', () {
    test('novelResponsiveCrossAxisCount maps compact, medium/expanded, and desktop widths', () {
      expect(novelResponsiveCrossAxisCount(360), equals(1));
      expect(novelResponsiveCrossAxisCount(599), equals(1));
      expect(novelResponsiveCrossAxisCount(600), equals(2));
      expect(novelResponsiveCrossAxisCount(674), equals(2));
      expect(novelResponsiveCrossAxisCount(840), equals(2));
      expect(novelResponsiveCrossAxisCount(1079), equals(2));
      expect(novelResponsiveCrossAxisCount(1080), equals(3));
    });

    for (final viewport in const [Size(840, 674), Size(674, 841)]) {
      testWidgets(
        'renders 2-column responsive NovelCard WaterfallFlow and NovelHistoryBody at ${viewport.width.toInt()}x${viewport.height.toInt()} with zero overflow',
        (tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final novels = [
            _makeTestNovel(id: 6001, title: 'First Unfolded Chronicle'),
            _makeTestNovel(id: 6002, title: 'Second Unfolded Chronicle'),
          ];

          await tester.pumpWidget(
            _wrapMaterial(
              Scaffold(
                body: Builder(
                  builder: (context) => buildResponsiveNovelListView(
                    itemCount: novels.length,
                    tokens: AppTokens.of(context),
                    itemBuilder: (context, index, isGrid) => NovelCard(
                      id: novels[index].id,
                      novel: novels[index],
                      coverOverride: const SizedBox.expand(),
                      margin: isGrid ? EdgeInsets.zero : null,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(WaterfallFlow), findsOneWidget);
          final firstCard = tester.getRect(find.byType(NovelCard).at(0));
          final secondCard = tester.getRect(find.byType(NovelCard).at(1));
          expect(secondCard.left, greaterThanOrEqualTo(firstCard.right));
          expect(tester.takeException(), isNull);

          // Also verify CustomScrollView sliver helper & NovelHistoryBody 2-col layout.
          await tester.pumpWidget(
            _wrapMaterial(
              Scaffold(
                body: Builder(
                  builder: (context) => CustomScrollView(
                    slivers: [
                      buildResponsiveNovelSliver(
                        itemCount: novels.length,
                        tokens: AppTokens.of(context),
                        itemBuilder: (context, index, isGrid) => NovelCard(
                          id: novels[index].id,
                          novel: novels[index],
                          coverOverride: const SizedBox.expand(),
                          margin: isGrid ? EdgeInsets.zero : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(SliverWaterfallFlow), findsOneWidget);
          expect(tester.takeException(), isNull);

          novelHistoryStore.data.addAll([
            NovelPersist(
              novelId: 7001,
              userId: 101,
              pictureUrl: '',
              time: 1700000000000,
              title: 'Unfolded History One',
              userName: 'Author One',
            ),
            NovelPersist(
              novelId: 7002,
              userId: 102,
              pictureUrl: '',
              time: 1700000001000,
              title: 'Unfolded History Two',
              userName: 'Author Two',
            ),
          ]);
          await tester.pumpWidget(
            _wrapMaterial(
              const Scaffold(body: NovelHistoryBody(autoFetch: false)),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(WaterfallFlow), findsOneWidget);
          final h0 = tester.getRect(find.byType(Card).at(0));
          final h1 = tester.getRect(find.byType(Card).at(1));
          expect(h1.left, greaterThanOrEqualTo(h0.right));
          expect(tester.takeException(), isNull);
          novelHistoryStore.data.clear();
        },
      );
    }
  });
}
