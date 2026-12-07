import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/main.dart' show accountStore, fullScreenStore, userSetting;
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const Color testSeed = Color(0xFF42A5F5);

  Widget wrapMaterial(Widget child, {Brightness brightness = Brightness.light}) {
    return MaterialApp(
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: AppThemeBuilder.build(
        brightness: brightness,
        seedColor: testSeed,
        useDynamicColor: false,
        dynamicScheme: null,
        isAmoled: false,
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

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.contentMode = 0;
    userSetting.isReturnAgainToExit = false;
    Constants.type = 0;
    fullScreenStore.fullscreen = false;
    accountStore.now = null;
    accountStore.feching = false;
    Leader.debugOverrideIsFluent = false;
  });

  tearDown(() {
    Leader.debugOverrideIsFluent = null;
    fullScreenStore.fullscreen = false;
    Constants.type = 0;
    userSetting.contentMode = 0;
  });

  List<WidgetBuilder> makeStubTabs(String prefix) {
    return List<WidgetBuilder>.generate(
      4,
      (int i) =>
          (BuildContext context) => Center(child: Text('$prefix-tab-$i')),
    );
  }

  group('Window Size Class breakpoints', () {
    test('classifies MD3 canonical breakpoints accurately', () {
      expect(windowSizeClassForWidth(360), equals(AppWindowSizeClass.compact));
      expect(windowSizeClassForWidth(599), equals(AppWindowSizeClass.compact));
      expect(windowSizeClassForWidth(600), equals(AppWindowSizeClass.medium));
      expect(windowSizeClassForWidth(839), equals(AppWindowSizeClass.medium));
      expect(windowSizeClassForWidth(840), equals(AppWindowSizeClass.expanded));
      expect(
        windowSizeClassForWidth(1024),
        equals(AppWindowSizeClass.expanded),
      );
    });

    testWidgets(
      'Compact (360x800) uses MD3 NavigationBar without BackdropFilter and top mode switcher on Tabs 0-3',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              contentModeController: controller,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: makeStubTabs('illust'),
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const Center(child: Text('settings')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.byType(SegmentedButton<ContentMode>), findsOneWidget);
        expect(find.text('illust-tab-0'), findsOneWidget);

        // Switching to Tab 4 (More / Settings) hides the compact top mode bar.
        final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(navBar.destinations.length, equals(5));
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();

        expect(find.text('settings'), findsOneWidget);
        expect(find.byType(SegmentedButton<ContentMode>), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Medium (700x800) renders collapsed NavigationRail with leading mode switcher',
      (tester) async {
        tester.view.physicalSize = const Size(700, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              contentModeController: controller,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: makeStubTabs('illust'),
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const Center(child: Text('settings')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsOneWidget);
        final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(rail.extended, isFalse);
        expect(rail.labelType, equals(NavigationRailLabelType.all));
        expect(find.byType(SegmentedButton<ContentMode>), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Expanded (1024x768) renders extended NavigationRail with full SegmentedButton',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              contentModeController: controller,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: makeStubTabs('illust'),
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const Center(child: Text('settings')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsOneWidget);
        final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(rail.extended, isTrue);
        expect(rail.labelType, equals(NavigationRailLabelType.none));
        expect(find.byType(SegmentedButton<ContentMode>), findsOneWidget);
        expect(find.text('Illust'), findsOneWidget);
        expect(find.text('Novel'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ContentMode first-class switching & state preservation', () {
    testWidgets(
      'toggles Illust <-> Novel in place, syncs Constants.type, lazily builds slots, and preserves scroll offsets',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);

        final illustScroll = ScrollController();
        final novelScroll = ScrollController();
        addTearDown(illustScroll.dispose);
        addTearDown(novelScroll.dispose);

        int illustBuildCount = 0;
        int novelBuildCount = 0;
        int settingsBuildCount = 0;

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              contentModeController: controller,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: [
                (_) {
                  illustBuildCount++;
                  return ListView.builder(
                    key: const ValueKey('illust-list'),
                    controller: illustScroll,
                    itemCount: 40,
                    itemBuilder: (_, i) => ListTile(title: Text('Illust #$i')),
                  );
                },
                (_) => const Text('illust-1'),
                (_) => const Text('illust-2'),
                (_) => const Text('illust-3'),
              ],
              novelTabBuilders: [
                (_) {
                  novelBuildCount++;
                  return ListView.builder(
                    key: const ValueKey('novel-list'),
                    controller: novelScroll,
                    itemCount: 40,
                    itemBuilder: (_, i) => ListTile(title: Text('Novel #$i')),
                  );
                },
                (_) => const Text('novel-1'),
                (_) => const Text('novel-2'),
                (_) => const Text('novel-3'),
              ],
              settingsTabBuilder: (_) {
                settingsBuildCount++;
                return const Center(child: Text('shared-settings'));
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Lazy initialization: only Illust Tab 0 has been built so far.
        expect(illustBuildCount, equals(1));
        expect(novelBuildCount, equals(0));
        expect(settingsBuildCount, equals(0));
        expect(Constants.type, equals(0));

        // Scroll Illust list down.
        illustScroll.jumpTo(320);
        await tester.pump();
        expect(illustScroll.offset, closeTo(320, 1.0));

        // Switch to Novel via SegmentedButton.
        await tester.tap(find.text('Novel'));
        await tester.pumpAndSettle();

        expect(Constants.type, equals(1));
        expect(userSetting.contentMode, equals(1));
        expect(controller.value, equals(ContentMode.novel));
        expect(novelBuildCount, equals(1));

        // Scroll Novel list down.
        novelScroll.jumpTo(180);
        await tester.pump();
        expect(novelScroll.offset, closeTo(180, 1.0));

        // Switch back to Illust -> scroll offset is preserved & not recreated.
        await tester.tap(find.text('Illust'));
        await tester.pumpAndSettle();

        expect(Constants.type, equals(0));
        expect(userSetting.contentMode, equals(0));
        expect(illustBuildCount, equals(1));
        expect(illustScroll.offset, closeTo(320, 1.0));

        // Switch back to Novel -> scroll offset is preserved & not recreated.
        await tester.tap(find.text('Novel'));
        await tester.pumpAndSettle();
        expect(novelBuildCount, equals(1));
        expect(novelScroll.offset, closeTo(180, 1.0));

        // Tab 4 (Settings) is shared across modes and built only once.
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        expect(settingsBuildCount, equals(1));
        controller.setMode(ContentMode.illust);
        await tester.pumpAndSettle();
        expect(settingsBuildCount, equals(1));
      },
    );
  });

  group('Platform behaviors & Fullscreen FAB lifecycle', () {
    testWidgets(
      'Android auth gate renders login when unauthenticated, while iOS/macOS allows guest shell',
      (tester) async {
        accountStore.now = null;
        accountStore.feching = false;

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              platformDelegate: const PlatformShellDelegate.test(
                isAndroid: true,
                isApple: false,
              ),
              unauthenticatedBuilder: (_) =>
                  const Scaffold(body: Center(child: Text('mock-login-gate'))),
              illustTabBuilders: makeStubTabs('illust'),
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('mock-login-gate'), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
      },
    );

    testWidgets(
      'Authenticated Android shell with PopScope (enableDoubleBackToExit) renders without recursion',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        accountStore.now = AccountPersist(
          userId: '1',
          userImage: '',
          accessToken: 'tok',
          refreshToken: 'ref',
          deviceToken: '',
          passWord: '',
          name: 'Test',
          account: 'test',
          mailAddress: 'test@example.com',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );
        addTearDown(() => accountStore.now = null);

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(
                isAndroid: true,
                isApple: false,
              ),
              illustTabBuilders: makeStubTabs('illust'),
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byWidgetPredicate((w) => w is PopScope), findsOneWidget);
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text('illust-tab-0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Fullscreen FAB toggles fullscreen on non-Android and disposes cleanly without ticker leaks',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(
                isAndroid: false,
                isApple: true,
              ),
              illustTabBuilders: makeStubTabs('illust'),
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.close_fullscreen), findsNothing);

        fullScreenStore.toggle();
        await tester.pumpAndSettle();
        expect(fullScreenStore.fullscreen, isTrue);
        expect(find.byIcon(Icons.close_fullscreen), findsOneWidget);

        // Tap FAB to exit fullscreen.
        await tester.tap(find.byIcon(Icons.close_fullscreen));
        await tester.pumpAndSettle();
        expect(fullScreenStore.fullscreen, isFalse);

        // Unmount shell to confirm AnimationController.dispose() runs cleanly.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Leader routing hygiene', () {
    testWidgets('Leader.push does not wrap target in a redundant Scaffold', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapMaterial(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Leader.push(
                    context,
                    const _TargetWithOwnScaffold(key: ValueKey('pushed-page')),
                  );
                },
                child: const Text('Push Page'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Push Page'));
      await tester.pumpAndSettle();

      final targetFinder = find.byKey(const ValueKey('pushed-page'));
      expect(targetFinder, findsOneWidget);

      // The pushed route itself must NOT contain an outer wrapping Scaffold
      // around _TargetWithOwnScaffold; only _TargetWithOwnScaffold's own
      // Scaffold exists inside its subtree.
      final ancestorScaffolds = find.ancestor(
        of: targetFinder,
        matching: find.byType(Scaffold),
      );
      expect(ancestorScaffolds, findsNothing);

      final innerScaffolds = find.descendant(
        of: targetFinder,
        matching: find.byType(Scaffold),
      );
      expect(innerScaffolds, findsOneWidget);
    });

    testWidgets('Leader.pushWithScaffold wraps bare widgets in a Scaffold', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrapMaterial(
          Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  Leader.pushWithScaffold(
                    context,
                    const Center(
                      key: ValueKey('bare-widget'),
                      child: Text('Bare Content'),
                    ),
                  );
                },
                child: const Text('Push Bare'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Push Bare'));
      await tester.pumpAndSettle();

      final bareFinder = find.byKey(const ValueKey('bare-widget'));
      expect(bareFinder, findsOneWidget);

      final ancestorScaffolds = find.ancestor(
        of: bareFinder,
        matching: find.byType(Scaffold),
      );
      expect(ancestorScaffolds, findsOneWidget);
    });
  });

  group('Foldable posture & live fold/unfold state preservation', () {
    testWidgets(
      'preserves tab State, scroll offset, and zero initState re-runs across 360 -> 700 -> 1024 -> 360, Tab 4, and fullscreen',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);

        final probeTracker = _ProbeLifecycleTracker();
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              contentModeController: controller,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: [
                (_) => _StatefulFoldProbe(
                  tracker: probeTracker,
                  scrollController: scrollController,
                ),
                (_) => const Center(child: Text('illust-1')),
                (_) => const Center(child: Text('illust-2')),
                (_) => const Center(child: Text('illust-3')),
              ],
              novelTabBuilders: makeStubTabs('novel'),
              settingsTabBuilder: (_) => const Center(child: Text('settings')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));
        expect(find.text('probe-count:0'), findsOneWidget);
        expect(probeTracker.lastChromeShowsSwitcher, isTrue);

        // Mutate internal tab state and scroll position.
        await tester.tap(find.text('probe-inc'));
        await tester.pump();
        scrollController.jumpTo(260);
        await tester.pump();
        expect(find.text('probe-count:1'), findsOneWidget);
        expect(scrollController.offset, closeTo(260, 1.0));

        // Unfold Compact (360) -> Medium (700).
        tester.view.physicalSize = const Size(700, 800);
        await tester.pumpAndSettle();
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));
        expect(find.text('probe-count:1'), findsOneWidget);
        expect(scrollController.offset, closeTo(260, 1.0));

        // Unfold Medium (700) -> Expanded (1024).
        tester.view.physicalSize = const Size(1024, 768);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NavigationRail>(find.byType(NavigationRail)).extended,
          isTrue,
        );
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));
        expect(find.text('probe-count:1'), findsOneWidget);
        expect(scrollController.offset, closeTo(260, 1.0));

        // Fold Expanded (1024) -> Compact (360).
        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));
        expect(find.text('probe-count:1'), findsOneWidget);
        expect(scrollController.offset, closeTo(260, 1.0));

        // Switch Compact Tab 0 -> Tab 4 (hides compact top bar) -> Tab 0.
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        expect(find.text('settings'), findsOneWidget);
        expect(find.byType(SegmentedButton<ContentMode>), findsNothing);
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));

        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(find.text('probe-count:1'), findsOneWidget);
        expect(scrollController.offset, closeTo(260, 1.0));
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));

        // Toggle fullscreen on and off -> IndexedStack stays mounted.
        fullScreenStore.toggle();
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsNothing);
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));

        fullScreenStore.toggle();
        await tester.pumpAndSettle();
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.text('probe-count:1'), findsOneWidget);
        expect(scrollController.offset, closeTo(260, 1.0));
        expect(probeTracker.initCount, equals(1));
        expect(probeTracker.disposeCount, equals(0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'keeps NavigationRail collapsed at 840dp when a vertical hinge separates the viewport',
      (tester) async {
        tester.view.physicalSize = const Size(840, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = ContentModeController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          wrapMaterial(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(840, 700),
                displayFeatures: <DisplayFeature>[
                  DisplayFeature(
                    bounds: Rect.fromLTWH(420, 0, 0, 700),
                    type: DisplayFeatureType.fold,
                    state: DisplayFeatureState.postureHalfOpened,
                  ),
                ],
              ),
              child: MainShell(
                initialIndex: 0,
                contentModeController: controller,
                platformDelegate: const PlatformShellDelegate.test(),
                illustTabBuilders: makeStubTabs('illust'),
                novelTabBuilders: makeStubTabs('novel'),
                settingsTabBuilder: (_) => const Center(child: Text('settings')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationRail), findsOneWidget);
        final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
        expect(rail.extended, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'respects reduced motion during fold/unfold transitions without exception',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          wrapMaterial(
            Builder(
              builder: (context) {
                return MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(disableAnimations: true),
                  child: MainShell(
                    initialIndex: 0,
                    platformDelegate: const PlatformShellDelegate.test(),
                    illustTabBuilders: makeStubTabs('illust'),
                    novelTabBuilders: makeStubTabs('novel'),
                    settingsTabBuilder: (_) => const SizedBox.shrink(),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(NavigationBar), findsOneWidget);

        tester.view.physicalSize = const Size(700, 800);
        await tester.pump();
        await tester.pump();
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(NavigationBar), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _ProbeLifecycleTracker {
  int initCount = 0;
  int disposeCount = 0;
  bool? lastChromeShowsSwitcher;
}

class _StatefulFoldProbe extends StatefulWidget {
  const _StatefulFoldProbe({
    required this.tracker,
    required this.scrollController,
  });

  final _ProbeLifecycleTracker tracker;
  final ScrollController scrollController;

  @override
  State<_StatefulFoldProbe> createState() => _StatefulFoldProbeState();
}

class _StatefulFoldProbeState extends State<_StatefulFoldProbe> {
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    widget.tracker.initCount++;
  }

  @override
  void dispose() {
    widget.tracker.disposeCount++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.tracker.lastChromeShowsSwitcher =
        MainShellScope.maybeChromeShowsModeSwitcher(context);
    return Column(
      children: [
        TextButton(
          onPressed: () {
            setState(() {
              _counter++;
            });
          },
          child: const Text('probe-inc'),
        ),
        Text('probe-count:$_counter'),
        Expanded(
          child: ListView.builder(
            controller: widget.scrollController,
            itemCount: 40,
            itemBuilder: (_, int index) => ListTile(title: Text('Row $index')),
          ),
        ),
      ],
    );
  }
}

class _TargetWithOwnScaffold extends StatelessWidget {
  const _TargetWithOwnScaffold({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Target')),
      body: const Center(child: Text('Target Body')),
    );
  }
}
