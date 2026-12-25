import 'dart:ui';

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/collapsible_chrome_bar.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/fullscreen_store.dart';

void main() {
  late FullScreenStore fullScreenStore;

  setUp(() {
    fullScreenStore = FullScreenStore();
  });

  group('FullscreenMotionTokens', () {
    test('defines Material 3 asymmetric easing and durations', () {
      expect(FullscreenMotionTokens.enterCurve, Curves.easeOutCubic);
      expect(FullscreenMotionTokens.exitCurve, Curves.easeInCubic);
      expect(
        FullscreenMotionTokens.enterDuration.inMilliseconds,
        inInclusiveRange(250, 300),
      );
      expect(
        FullscreenMotionTokens.exitDuration.inMilliseconds,
        inInclusiveRange(250, 300),
      );
      expect(FullscreenMotionTokens.navigationBarHeight, 68.0);
    });
  });

  group('AnimatedToggleFullscreenFAB', () {
    testWidgets(
      'disposes AnimationController cleanly without ticker leaks even mid-animation',
      (WidgetTester tester) async {
        bool isFullscreen = false;
        late StateSetter setHostState;

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en', 'US'),
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Scaffold(
                  floatingActionButton: AnimatedToggleFullscreenFAB(
                    isFullscreen: isFullscreen,
                    toggleFullscreen: () {},
                  ),
                  body: const SizedBox.expand(),
                );
              },
            ),
          ),
        );

        // Start enter animation, advance partway, then dispose the tree.
        setHostState(() => isFullscreen = true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Unmounting mid-animation must dispose _controller with no ticker leak.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'plays full reverse slide before hiding, uses localized tooltip, and ignores taps when hidden',
      (WidgetTester tester) async {
        bool isFullscreen = false;
        int toggleCalls = 0;
        int underlyingTaps = 0;
        late StateSetter setHostState;

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en', 'US'),
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Scaffold(
                  body: Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: GestureDetector(
                          key: const Key('underlying_card'),
                          onTap: () => underlyingTaps++,
                          child: const ColoredBox(color: Colors.blue),
                        ),
                      ),
                    ),
                  ),
                  floatingActionButton: AnimatedToggleFullscreenFAB(
                    isFullscreen: isFullscreen,
                    toggleFullscreen: () {
                      toggleCalls++;
                      setState(() => isFullscreen = !isFullscreen);
                    },
                  ),
                );
              },
            ),
          ),
        );

        // Initially hidden: FAB is not rendered and underlying card receives taps.
        expect(find.byType(FloatingActionButton), findsNothing);
        await tester.tap(find.byKey(const Key('underlying_card')));
        await tester.pump();
        expect(underlyingTaps, 1);

        // Enter fullscreen: FAB animates in with decelerate curve.
        setHostState(() => isFullscreen = true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(FloatingActionButton), findsOneWidget);

        final midEnterOffset = tester.getTopLeft(
          find.byType(FloatingActionButton),
        );
        await tester.pumpAndSettle();
        final restingOffset = tester.getTopLeft(
          find.byType(FloatingActionButton),
        );
        // Sliding upward from below means resting y < mid-enter y.
        expect(restingOffset.dy, lessThan(midEnterOffset.dy));

        // Verify localized tooltip is attached.
        final fab = tester.widget<FloatingActionButton>(
          find.byType(FloatingActionButton),
        );
        expect(fab.tooltip, 'Exit fullscreen');

        // Tap FAB to exit fullscreen: must stay mounted during reverse animation.
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pump();
        expect(toggleCalls, 1);
        expect(isFullscreen, isFalse);

        // Halfway through the 250ms reverse animation, FAB is still visible & sliding down.
        await tester.pump(const Duration(milliseconds: 125));
        expect(find.byType(FloatingActionButton), findsOneWidget);
        final midExitOffset = tester.getTopLeft(
          find.byType(FloatingActionButton),
        );
        expect(midExitOffset.dy, greaterThan(restingOffset.dy));

        // Complete reverse animation: FAB is now dismissed & hidden.
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(FloatingActionButton), findsNothing);

        // Underlying card is tappable again after FAB dismissal.
        await tester.tap(find.byKey(const Key('underlying_card')));
        await tester.pump();
        expect(underlyingTaps, 2);
      },
    );

    testWidgets(
      'coordinates with ScaffoldMessenger SnackBar and clears NavigationBar',
      (WidgetTester tester) async {
        final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

        await tester.pumpWidget(
          MaterialApp(
            scaffoldMessengerKey: scaffoldMessengerKey,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en', 'US'),
            home: Scaffold(
              extendBody: true,
              body: const SizedBox.expand(),
              floatingActionButton: AnimatedToggleFullscreenFAB(
                isFullscreen: true,
                toggleFullscreen: () {},
              ),
              bottomNavigationBar: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: NavigationBar(
                    height: FullscreenMotionTokens.navigationBarHeight,
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.home),
                        label: 'Home',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.leaderboard),
                        label: 'Rank',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final fabRectBefore = tester.getRect(find.byType(FloatingActionButton));
        final navRect = tester.getRect(find.byType(NavigationBar));
        // FAB sits above the NavigationBar without colliding.
        expect(fabRectBefore.bottom, lessThanOrEqualTo(navRect.top));

        // Show SnackBar while in fullscreen mode.
        scaffoldMessengerKey.currentState!.showSnackBar(
          const SnackBar(content: Text('Return again to exit')),
        );
        await tester.pumpAndSettle();

        final fabRectWithSnackBar = tester.getRect(
          find.byType(FloatingActionButton),
        );
        final snackBarRect = tester.getRect(find.byType(SnackBar));
        // Scaffold automatically shifts FAB above the SnackBar with zero overlap.
        expect(fabRectWithSnackBar.bottom, lessThanOrEqualTo(snackBarRect.top));
        expect(fabRectWithSnackBar.top, lessThan(fabRectBefore.top));
      },
    );
  });

  group('Dynamic bottom bar inset offset', () {
    testWidgets(
      'recomputes bottom bar slide offset immediately when MediaQuery bottom padding changes',
      (WidgetTester tester) async {
        double bottomInset = 24.0;
        late StateSetter setHostState;
        fullScreenStore.fullscreen = true;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return MediaQuery(
                  data: MediaQueryData(
                    size: const Size(400, 800),
                    padding: EdgeInsets.only(bottom: bottomInset),
                  ),
                  child: Scaffold(
                    extendBody: true,
                    body: const SizedBox.expand(),
                    bottomNavigationBar: Observer(
                      builder: (context) {
                        final isFullscreen = fullScreenStore.fullscreen;
                        final bottomSlideOffset =
                            MediaQuery.paddingOf(context).bottom +
                            FullscreenMotionTokens.navigationBarHeight;
                        return AnimatedContainer(
                          key: const Key('animated_nav_container'),
                          duration: isFullscreen
                              ? FullscreenMotionTokens.exitDuration
                              : FullscreenMotionTokens.enterDuration,
                          curve: isFullscreen
                              ? FullscreenMotionTokens.exitCurve
                              : FullscreenMotionTokens.enterCurve,
                          transform: Matrix4.translationValues(
                            0,
                            isFullscreen ? bottomSlideOffset : 0,
                            0,
                          ),
                          child: const SizedBox(
                            height: FullscreenMotionTokens.navigationBarHeight,
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        );

        AnimatedContainer container = tester.widget<AnimatedContainer>(
          find.byKey(const Key('animated_nav_container')),
        );
        expect(container.curve, FullscreenMotionTokens.exitCurve);
        expect(container.transform!.storage[13], 24.0 + 68.0);

        // Simulate switching Android gesture navigation / rotating device.
        setHostState(() => bottomInset = 48.0);
        await tester.pump();

        container = tester.widget<AnimatedContainer>(
          find.byKey(const Key('animated_nav_container')),
        );
        expect(container.transform!.storage[13], 48.0 + 68.0);
      },
    );
  });

  group('CollapsibleChromeBar', () {
    testWidgets(
      'collapses AppBar with TabBar cleanly without RenderFlex overflow and uses M3 curves',
      (WidgetTester tester) async {
        bool collapsed = false;
        late StateSetter setHostState;

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(400, 800),
                padding: EdgeInsets.only(top: 24),
              ),
              child: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return Scaffold(
                    body: DefaultTabController(
                      length: 3,
                      child: Column(
                        children: [
                          CollapsibleChromeBar(
                            collapsed: collapsed,
                            child: AppBar(
                              title: const TabBar(
                                isScrollable: true,
                                tabs: [
                                  Tab(text: 'Day'),
                                  Tab(text: 'Week'),
                                  Tab(text: 'Month'),
                                ],
                              ),
                              actions: [
                                IconButton(
                                  icon: const Icon(Icons.fullscreen),
                                  onPressed: () {},
                                ),
                                IconButton(
                                  icon: const Icon(Icons.date_range),
                                  onPressed: () {},
                                ),
                              ],
                            ),
                          ),
                          const Expanded(
                            child: TabBarView(
                              children: [
                                SizedBox.expand(),
                                SizedBox.expand(),
                                SizedBox.expand(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        final expandedHeight = tester
            .getSize(find.byType(CollapsibleChromeBar))
            .height;
        expect(expandedHeight, closeTo(kToolbarHeight + 24.0, 1.0));

        // Collapse chrome bar and step through animation frames.
        setHostState(() => collapsed = true);
        await tester.pump();
        final collapsingAlign = tester.widget<AnimatedAlign>(
          find.byType(AnimatedAlign),
        );
        expect(collapsingAlign.curve, FullscreenMotionTokens.exitCurve);
        expect(collapsingAlign.duration, FullscreenMotionTokens.exitDuration);

        for (int i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
        }
        expect(
          tester.getSize(find.byType(CollapsibleChromeBar)).height,
          closeTo(0.0, 0.01),
        );

        // Expand chrome bar back and verify decelerate enter curve.
        setHostState(() => collapsed = false);
        await tester.pump();
        final expandingAlign = tester.widget<AnimatedAlign>(
          find.byType(AnimatedAlign),
        );
        expect(expandingAlign.curve, FullscreenMotionTokens.enterCurve);
        expect(expandingAlign.duration, FullscreenMotionTokens.enterDuration);

        await tester.pumpAndSettle();
        expect(
          tester.getSize(find.byType(CollapsibleChromeBar)).height,
          closeTo(expandedHeight, 0.5),
        );
      },
    );
  });

  group('Bottom SliverPadding clearance under extendBody', () {
    testWidgets(
      'keeps final item and footer above NavigationBar and collapses in fullscreen',
      (WidgetTester tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(400, 600),
                padding: EdgeInsets.only(bottom: 20),
              ),
              child: Scaffold(
                extendBody: true,
                body: Observer(
                  builder: (context) {
                    final bottomPadding = fullScreenStore.fullscreen
                        ? 0.0
                        : MediaQuery.paddingOf(context).bottom;
                    return CustomScrollView(
                      controller: controller,
                      slivers: [
                        SliverList.builder(
                          itemCount: 15,
                          itemBuilder: (context, index) => SizedBox(
                            key: Key('item_$index'),
                            height: 60,
                            child: Text('Item $index'),
                          ),
                        ),
                        const SliverToBoxAdapter(
                          child: SizedBox(
                            key: Key('feed_footer'),
                            height: 40,
                            child: Center(child: Text('Footer')),
                          ),
                        ),
                        SliverPadding(
                          padding: EdgeInsets.only(bottom: bottomPadding),
                          sliver: const SliverToBoxAdapter(
                            child: SizedBox.shrink(),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                bottomNavigationBar: NavigationBar(
                  height: FullscreenMotionTokens.navigationBarHeight,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home),
                      label: 'Home',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.leaderboard),
                      label: 'Rank',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pumpAndSettle();

        final navTop = tester.getRect(find.byType(NavigationBar)).top;
        final footerBottom = tester
            .getRect(find.byKey(const Key('feed_footer')))
            .bottom;
        final lastItemBottom = tester
            .getRect(find.byKey(const Key('item_14')))
            .bottom;

        // Both final artwork row and footer sit completely above the NavigationBar.
        expect(lastItemBottom, lessThanOrEqualTo(navTop));
        expect(footerBottom, lessThanOrEqualTo(navTop));

        final normalMaxExtent = controller.position.maxScrollExtent;

        // Entering fullscreen removes the bottom SliverPadding clearance.
        fullScreenStore.toggle();
        await tester.pumpAndSettle();
        expect(controller.position.maxScrollExtent, lessThan(normalMaxExtent));
      },
    );
  });
}
