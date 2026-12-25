import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/adaptive_navigation_shell.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/adaptive_grid_helper.dart';
import 'package:pixez/utils/illust_pane_layout.dart';
import 'package:pixez/utils/window_size_class.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class _TestShellHarness extends StatefulWidget {
  final ValueNotifier<Size> sizeNotifier;
  final int initialIndex;
  final ScrollController scrollController;

  const _TestShellHarness({
    required this.sizeNotifier,
    required this.scrollController,
    this.initialIndex = 0,
  });

  @override
  State<_TestShellHarness> createState() => _TestShellHarnessState();
}

class _TestShellHarnessState extends State<_TestShellHarness> {
  late int _selectedIndex;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _pageController = PageController(initialPage: _selectedIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Size>(
      valueListenable: widget.sizeNotifier,
      builder: (context, size, _) {
        return Center(
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: AdaptiveNavigationShell(
              destinations: const [
                AdaptiveNavigationDestination(
                  icon: Icon(Icons.home),
                  label: 'Home',
                ),
                AdaptiveNavigationDestination(
                  icon: Icon(Icons.leaderboard),
                  label: 'Rank',
                ),
                AdaptiveNavigationDestination(
                  icon: Icon(Icons.favorite),
                  label: 'Quick View',
                ),
                AdaptiveNavigationDestination(
                  icon: Icon(Icons.search),
                  label: 'Search',
                ),
                AdaptiveNavigationDestination(
                  icon: Icon(Icons.more_horiz),
                  label: 'More',
                ),
              ],
              selectedIndex: _selectedIndex,
              onDestinationSelected: (index) {
                setState(() {
                  _selectedIndex = index;
                });
                if (_pageController.hasClients) {
                  _pageController.jumpToPage(index);
                }
              },
              railTrailing: const CircleAvatar(radius: 18, child: Text('U')),
              body: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  const Center(child: Text('Tab 0')),
                  const Center(child: Text('Tab 1')),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final delegate = AdaptiveGridHelper.buildGridDelegate(
                        constraints.maxWidth,
                        crossCount: 2,
                        hCrossCount: 4,
                        crossAdapt: false,
                        hCrossAdapt: false,
                      ) as SliverWaterfallFlowDelegateWithFixedCrossAxisCount;
                      return Column(
                        children: [
                          Text('GridColumns:${delegate.crossAxisCount}'),
                          Expanded(
                            child: ListView.builder(
                              controller: widget.scrollController,
                              itemCount: 50,
                              itemBuilder: (context, i) => SizedBox(
                                height: 60,
                                child: Text('Item $i'),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const Center(child: Text('Tab 3')),
                  const Center(child: Text('Tab 4')),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TestIllustLayoutHarness extends StatelessWidget {
  final ValueNotifier<Size> sizeNotifier;
  final ValueNotifier<int> padModeNotifier;

  const _TestIllustLayoutHarness({
    required this.sizeNotifier,
    required this.padModeNotifier,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Size>(
      valueListenable: sizeNotifier,
      builder: (context, size, _) {
        return ValueListenableBuilder<int>(
          valueListenable: padModeNotifier,
          builder: (context, padMode, _) {
            return Center(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    if (IllustPaneLayout.shouldUseTwoPane(
                      constraints.maxWidth,
                      padMode: padMode,
                    )) {
                      final artworkWidth =
                          IllustPaneLayout.computeArtworkPaneWidth(
                        constraints.maxWidth,
                        0,
                      );
                      final detailWidth = constraints.maxWidth - artworkWidth;
                      return Row(
                        key: const ValueKey('two_pane_layout'),
                        children: [
                          SizedBox(
                            key: const ValueKey('artwork_pane'),
                            width: artworkWidth,
                            child: const Center(child: Text('Artwork')),
                          ),
                          Expanded(
                            key: const ValueKey('detail_pane'),
                            child: Center(
                              child: Text('Detail:${detailWidth.round()}'),
                            ),
                          ),
                        ],
                      );
                    }
                    return const Center(
                      key: ValueKey('single_pane_layout'),
                      child: Text('SinglePane'),
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

void main() {
  group('WindowSizeClass', () {
    test('classifies Compact, Medium, and Expanded strictly by width', () {
      expect(WindowSizeClass.fromWidth(320), WindowSizeClass.compact);
      expect(WindowSizeClass.fromWidth(550), WindowSizeClass.compact);
      expect(WindowSizeClass.fromWidth(599.9), WindowSizeClass.compact);

      expect(WindowSizeClass.fromWidth(600), WindowSizeClass.medium);
      expect(WindowSizeClass.fromWidth(768), WindowSizeClass.medium);
      expect(WindowSizeClass.fromWidth(839.9), WindowSizeClass.medium);

      expect(WindowSizeClass.fromWidth(840), WindowSizeClass.expanded);
      expect(WindowSizeClass.fromWidth(1024), WindowSizeClass.expanded);
    });
  });

  group('AdaptiveGridHelper', () {
    test('maps compact (<600dp) and wide (>=600dp) preferences cleanly', () {
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          550,
          crossCount: 2,
          hCrossCount: 4,
        ),
        2,
      );
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          599.9,
          crossCount: 2,
          hCrossCount: 4,
        ),
        2,
      );
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          600,
          crossCount: 2,
          hCrossCount: 4,
        ),
        4,
      );
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          768,
          crossCount: 2,
          hCrossCount: 4,
        ),
        4,
      );
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          1024,
          crossCount: 2,
          hCrossCount: 4,
        ),
        4,
      );
    });

    test('computes adaptive column count from container width', () {
      // 550 / 180 = 3.05 -> 3 columns
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          550,
          crossAdapt: true,
          crossAdapterWidth: 180,
          hCrossAdapt: true,
          hCrossAdapterWidth: 200,
        ),
        3,
      );
      // 768 / 200 = 3.84 -> 3 columns
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          768,
          crossAdapt: true,
          crossAdapterWidth: 180,
          hCrossAdapt: true,
          hCrossAdapterWidth: 200,
        ),
        3,
      );
      // 1024 / 200 = 5.12 -> 5 columns
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          1024,
          crossAdapt: true,
          crossAdapterWidth: 180,
          hCrossAdapt: true,
          hCrossAdapterWidth: 200,
        ),
        5,
      );
      // Never drops below 1
      expect(
        AdaptiveGridHelper.computeCrossAxisCount(
          80,
          crossAdapt: true,
          crossAdapterWidth: 180,
        ),
        1,
      );
    });
  });

  group('IllustPaneLayout', () {
    test('enforces >=360dp artwork and >=320dp detail pane floors', () {
      expect(IllustPaneLayout.minTwoPaneWidth, 680.0);
      expect(IllustPaneLayout.canShowTwoPane(550), isFalse);
      expect(IllustPaneLayout.canShowTwoPane(679.9), isFalse);
      expect(IllustPaneLayout.canShowTwoPane(680), isTrue);
      expect(IllustPaneLayout.canShowTwoPane(768), isTrue);
      expect(IllustPaneLayout.canShowTwoPane(1024), isTrue);

      // padMode == 0 (Auto)
      expect(IllustPaneLayout.shouldUseTwoPane(550, padMode: 0), isFalse);
      expect(IllustPaneLayout.shouldUseTwoPane(640, padMode: 0), isFalse);
      expect(IllustPaneLayout.shouldUseTwoPane(768, padMode: 0), isTrue);
      expect(IllustPaneLayout.shouldUseTwoPane(1024, padMode: 0), isTrue);

      // padMode == 1 (Single pane)
      expect(IllustPaneLayout.shouldUseTwoPane(1024, padMode: 1), isFalse);

      // padMode == 2 (Split pane) still falls back below 680dp
      expect(IllustPaneLayout.shouldUseTwoPane(550, padMode: 2), isFalse);
      expect(IllustPaneLayout.shouldUseTwoPane(768, padMode: 2), isTrue);

      // At 768dp with zero drag: 768*0.7 = 537.6 -> clamped to 768-320 = 448
      final w768 = IllustPaneLayout.computeArtworkPaneWidth(768, 0);
      expect(w768, 448.0);
      expect(768 - w768, 320.0);

      // Extreme negative drag never shrinks artwork below 360dp
      final wMinDrag = IllustPaneLayout.computeArtworkPaneWidth(1024, -1000);
      expect(wMinDrag, 360.0);
      expect(1024 - wMinDrag, greaterThanOrEqualTo(320.0));

      // Extreme positive drag never shrinks detail pane below 320dp
      final wMaxDrag = IllustPaneLayout.computeArtworkPaneWidth(1024, 1000);
      expect(wMaxDrag, 704.0);
      expect(1024 - wMaxDrag, 320.0);
    });
  });

  group('AdaptiveNavigationShell widget tests', () {
    testWidgets(
      'transitions across 550x360, 768x1024, and 1024x768 without losing tab or scroll state',
      (WidgetTester tester) async {
        final sizeNotifier = ValueNotifier<Size>(const Size(550, 360));
        final scrollController = ScrollController();
        addTearDown(() {
          sizeNotifier.dispose();
          scrollController.dispose();
        });

        await tester.binding.setSurfaceSize(const Size(1200, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: _TestShellHarness(
              sizeNotifier: sizeNotifier,
              scrollController: scrollController,
              initialIndex: 0,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Compact landscape (550x360dp): NavigationBar, no NavigationRail
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(tester.takeException(), isNull);

        // Switch to Tab 2 and scroll down
        await tester.tap(find.text('Quick View'));
        await tester.pumpAndSettle();
        expect(find.text('GridColumns:2'), findsOneWidget);

        scrollController.jumpTo(300.0);
        await tester.pump();
        expect(scrollController.offset, 300.0);

        // 2. Medium portrait tablet (768x1024dp): collapsed NavigationRail
        sizeNotifier.value = const Size(768, 1024);
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsOneWidget);
        final mediumRail =
            tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(mediumRail.extended, isFalse);
        expect(mediumRail.selectedIndex, 2);
        // Tab 2 container width is 768 - rail (~80dp) >= 600dp -> 4 columns
        expect(find.text('GridColumns:4'), findsOneWidget);
        expect(scrollController.offset, 300.0);
        expect(tester.takeException(), isNull);

        // 3. Expanded tablet/desktop (1024x768dp): extended NavigationRail
        sizeNotifier.value = const Size(1024, 768);
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsOneWidget);
        final expandedRail =
            tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(expandedRail.extended, isTrue);
        expect(expandedRail.selectedIndex, 2);
        expect(find.text('GridColumns:4'), findsOneWidget);
        expect(scrollController.offset, 300.0);
        expect(tester.takeException(), isNull);

        // 4. Short Expanded window (1024x360dp): no vertical overflow
        sizeNotifier.value = const Size(1024, 360);
        await tester.pumpAndSettle();
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 5. Resize back to Compact (550x360dp): NavigationBar, tab & scroll preserved
        sizeNotifier.value = const Size(550, 360);
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        final compactBar =
            tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(compactBar.selectedIndex, 2);
        expect(find.text('GridColumns:2'), findsOneWidget);
        expect(scrollController.offset, 300.0);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Supporting-pane layout transitions', () {
    testWidgets(
      'selects single pane at 550x360 and 640x800, and two-pane with >=360dp/320dp at 768x1024 and 1024x768',
      (WidgetTester tester) async {
        final sizeNotifier = ValueNotifier<Size>(const Size(550, 360));
        final padModeNotifier = ValueNotifier<int>(0);
        addTearDown(() {
          sizeNotifier.dispose();
          padModeNotifier.dispose();
        });

        await tester.binding.setSurfaceSize(const Size(1200, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            home: _TestIllustLayoutHarness(
              sizeNotifier: sizeNotifier,
              padModeNotifier: padModeNotifier,
            ),
          ),
        );
        await tester.pump();

        // Compact landscape (550x360dp): single pane
        expect(find.byKey(const ValueKey('single_pane_layout')), findsOneWidget);
        expect(find.byKey(const ValueKey('two_pane_layout')), findsNothing);

        // Medium too narrow for both min-width panes (640x800dp < 680dp): single pane
        sizeNotifier.value = const Size(640, 800);
        await tester.pump();
        expect(find.byKey(const ValueKey('single_pane_layout')), findsOneWidget);
        expect(find.byKey(const ValueKey('two_pane_layout')), findsNothing);

        // Medium portrait tablet (768x1024dp >= 680dp): two-pane
        sizeNotifier.value = const Size(768, 1024);
        await tester.pump();
        expect(find.byKey(const ValueKey('two_pane_layout')), findsOneWidget);
        expect(
          tester.getSize(find.byKey(const ValueKey('artwork_pane'))).width,
          greaterThanOrEqualTo(360.0),
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('detail_pane'))).width,
          greaterThanOrEqualTo(320.0),
        );

        // Expanded (1024x768dp): two-pane
        sizeNotifier.value = const Size(1024, 768);
        await tester.pump();
        expect(find.byKey(const ValueKey('two_pane_layout')), findsOneWidget);
        expect(
          tester.getSize(find.byKey(const ValueKey('artwork_pane'))).width,
          greaterThanOrEqualTo(360.0),
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('detail_pane'))).width,
          greaterThanOrEqualTo(320.0),
        );

        // Forced split pane (padMode == 2) on narrow 550x360 falls back to single pane
        padModeNotifier.value = 2;
        sizeNotifier.value = const Size(550, 360);
        await tester.pump();
        expect(find.byKey(const ValueKey('single_pane_layout')), findsOneWidget);
      },
    );
  });

  group('Localized layout mode labels', () {
    testWidgets('provides Auto, Single pane, and Split pane in en_US', (
      WidgetTester tester,
    ) async {
      late AppLocalizations l10n;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en', 'US'),
          home: Builder(
            builder: (context) {
              l10n = AppLocalizations.of(context)!;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      await tester.pump();

      expect(l10n.layout_mode_auto, 'Auto');
      expect(l10n.layout_mode_single_pane, 'Single pane');
      expect(l10n.layout_mode_split_pane, 'Split pane');
    });
  });
}
