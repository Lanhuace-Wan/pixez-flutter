import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/md3_navigation_shell.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

List<String> _collectSemanticsStrings(WidgetTester tester) {
  final root = tester
      .binding
      .renderViews
      .first
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!;
  final labels = <String>[];
  void visit(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    if (node.tooltip.isNotEmpty) labels.add(node.tooltip);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }
  visit(root);
  return labels;
}

List<FocusNode> _traversableDescendantsOf(Element ancestor) {
  return FocusManager.instance.rootScope.traversalDescendants.where((node) {
    final ctx = node.context;
    if (ctx == null) return false;
    var inside = identical(ctx, ancestor);
    if (!inside) {
      ctx.visitAncestorElements((el) {
        if (identical(el, ancestor)) {
          inside = true;
          return false;
        }
        return true;
      });
    }
    return inside;
  }).toList();
}

Widget _wrapWithApp(
  Widget child, {
  TargetPlatform platform = TargetPlatform.android,
  EdgeInsets padding = EdgeInsets.zero,
}) {
  final colorScheme = ColorScheme.fromSeed(seedColor: Colors.blue);
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      platform: platform,
      colorScheme: colorScheme,
    ),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: MediaQuery(
      data: MediaQueryData(padding: padding),
      child: child,
    ),
  );
}

void main() {
  testWidgets(
    'Compact NavigationBar renders at 80dp with opaque surfaceContainer, no blur, and paired icons',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var selectedIndex = 0;

      await tester.pumpWidget(
        _wrapWithApp(
          StatefulBuilder(
            builder: (context, setState) {
              final l10n = AppLocalizations.of(context)!;
              return Md3NavigationShell(
                destinations: Md3NavigationDestinations.illust(l10n),
                selectedIndex: selectedIndex,
                onDestinationSelected: (value) {
                  setState(() {
                    selectedIndex = value;
                  });
                },
                body: Center(child: Text('Page $selectedIndex')),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Renders NavigationBar, not NavigationRail, with no BackdropFilter blur.
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);

      // Uses MD3 default 80dp height and opaque surfaceContainer role.
      final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(navBar.height, isNull);
      expect(navBar.backgroundColor, isNull);
      expect(tester.getSize(find.byType(NavigationBar)).height, 80.0);

      final navBarMaterial = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(NavigationBar),
              matching: find.byType(Material),
            )
            .first,
      );
      final expectedColor = Theme.of(
        tester.element(find.byType(NavigationBar)),
      ).colorScheme.surfaceContainer;
      expect(navBarMaterial.color, expectedColor);
      expect(navBarMaterial.color!.a, 1.0);

      // Every destination specifies distinct outlined icon and filled selectedIcon.
      expect(navBar.destinations.length, 5);
      for (final dest in navBar.destinations) {
        final navDest = dest as NavigationDestination;
        final inactiveIcon = navDest.icon as Icon;
        final activeIcon = navDest.selectedIcon as Icon?;
        expect(activeIcon, isNotNull);
        expect(inactiveIcon.icon, isNot(equals(activeIcon!.icon)));
      }

      // Active tab (0) shows filled home icon; inactive tab (1) shows outlined leaderboard.
      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsNothing);
      expect(find.byIcon(Icons.leaderboard_outlined), findsOneWidget);
      expect(find.byIcon(Icons.leaderboard), findsNothing);

      // Tapping Rank switches active filled icon to leaderboard and Home back to outlined.
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NavigationBar)),
      )!;
      await tester.tap(find.text(l10n.rank));
      await tester.pumpAndSettle();

      expect(selectedIndex, 1);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
      expect(find.byIcon(Icons.home), findsNothing);
      expect(find.byIcon(Icons.leaderboard), findsOneWidget);
      expect(find.byIcon(Icons.leaderboard_outlined), findsNothing);
    },
  );

  testWidgets(
    'Compact NavigationBar slides out by padding.bottom + 80 in fullscreen mode',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const bottomPadding = 24.0;

      await tester.pumpWidget(
        _wrapWithApp(
          Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Md3NavigationShell(
                destinations: Md3NavigationDestinations.illust(l10n),
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                isFullscreen: true,
                extendBody: true,
                body: const Center(child: Text('Body')),
              );
            },
          ),
          padding: const EdgeInsets.only(bottom: bottomPadding),
        ),
      );
      await tester.pumpAndSettle();

      final animatedContainer = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(
        animatedContainer.transform,
        Matrix4.translationValues(0, bottomPadding + 80.0, 0),
      );
    },
  );

  testWidgets(
    'Compact NavigationBar uses FullscreenMotionTokens, IgnorePointer, and live bottom inset updates',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      bool isFullscreen = false;
      double bottomPadding = 24.0;
      late StateSetter setHostState;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: StatefulBuilder(
            builder: (context, setState) {
              setHostState = setState;
              final l10n = AppLocalizations.of(context)!;
              return MediaQuery(
                data: MediaQueryData(
                  size: const Size(400, 800),
                  padding: EdgeInsets.only(bottom: bottomPadding),
                ),
                child: Md3NavigationShell(
                  destinations: Md3NavigationDestinations.illust(l10n),
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  isFullscreen: isFullscreen,
                  extendBody: true,
                  body: const Center(child: Text('Body')),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      AnimatedContainer animatedContainer = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      IgnorePointer ignorePointer = tester.widget<IgnorePointer>(
        find.ancestor(
          of: find.byType(AnimatedContainer),
          matching: find.byType(IgnorePointer),
        ).first,
      );
      expect(animatedContainer.duration, FullscreenMotionTokens.enterDuration);
      expect(animatedContainer.curve, FullscreenMotionTokens.enterCurve);
      expect(ignorePointer.ignoring, isFalse);

      // Enter fullscreen: uses exit tokens, blocks pointer events, slides by padding + 80dp.
      setHostState(() => isFullscreen = true);
      await tester.pump();

      animatedContainer = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      ignorePointer = tester.widget<IgnorePointer>(
        find.ancestor(
          of: find.byType(AnimatedContainer),
          matching: find.byType(IgnorePointer),
        ).first,
      );
      expect(animatedContainer.duration, FullscreenMotionTokens.exitDuration);
      expect(animatedContainer.curve, FullscreenMotionTokens.exitCurve);
      expect(ignorePointer.ignoring, isTrue);
      expect(
        animatedContainer.transform,
        Matrix4.translationValues(0, 24.0 + 80.0, 0),
      );

      // Live bottom inset update recomputes slide offset immediately.
      setHostState(() => bottomPadding = 48.0);
      await tester.pump();

      animatedContainer = tester.widget<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(
        animatedContainer.transform,
        Matrix4.translationValues(0, 48.0 + 80.0, 0),
      );
    },
  );

  testWidgets(
    'Wide NavigationRail on 360dp landscape viewport places centered 40x40 trailing avatar without overlap or stretching on iOS',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const avatarFrameKey = ValueKey('test_rail_avatar_frame');

      await tester.pumpWidget(
        _wrapWithApp(
          Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Md3NavigationShell(
                destinations: Md3NavigationDestinations.illust(l10n),
                selectedIndex: 4,
                onDestinationSelected: (_) {},
                railTrailing: const Md3RailAvatarFrame(
                  key: avatarFrameKey,
                  child: CircleAvatar(child: Text('U')),
                ),
                body: const Center(child: Text('Wide Body')),
              );
            },
          ),
          platform: TargetPlatform.iOS,
        ),
      );
      await tester.pumpAndSettle();

      // No layout overflow errors occurred.
      expect(tester.takeException(), isNull);

      // Renders NavigationRail, not NavigationBar.
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.labelType, NavigationRailLabelType.all);
      expect(rail.trailing, isNotNull);
      expect(rail.destinations.length, 5);

      // Every rail destination specifies distinct outlined icon and filled selectedIcon.
      for (final dest in rail.destinations) {
        final inactiveIcon = dest.icon as Icon;
        final activeIcon = dest.selectedIcon as Icon;
        expect(inactiveIcon.icon, isNot(equals(activeIcon.icon)));
      }

      // Fifth destination is active (filled more_horiz).
      expect(find.byIcon(Icons.more_horiz), findsOneWidget);
      expect(find.byIcon(Icons.more_horiz_outlined), findsNothing);

      // Trailing avatar sits strictly below the fifth destination with zero overlap.
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NavigationRail)),
      )!;
      final fifthLabelRect = tester.getRect(find.text(l10n.more));
      final avatarContainerRect = tester.getRect(find.byKey(avatarFrameKey));
      expect(avatarContainerRect.top, greaterThanOrEqualTo(fifthLabelRect.bottom));

      // Circular border container is square (40x40 + 2px border each side = 44x44),
      // confirming no horizontal stretching on iOS.
      expect(avatarContainerRect.width, closeTo(44.0, 0.5));
      expect(avatarContainerRect.height, closeTo(44.0, 0.5));
    },
  );

  testWidgets(
    'Novel mode shell adapts to NavigationRail on wide screens, aligns fifth tab, and exposes localized FAB tooltip',
    (WidgetTester tester) async {
      var selectedIndex = 0;

      Widget buildNovelShell() {
        return _wrapWithApp(
          StatefulBuilder(
            builder: (context, setState) {
              final l10n = AppLocalizations.of(context)!;
              return Md3NavigationShell(
                destinations: Md3NavigationDestinations.novel(l10n),
                selectedIndex: selectedIndex,
                onDestinationSelected: (value) {
                  setState(() {
                    selectedIndex = value;
                  });
                },
                floatingActionButton: Md3NovelModeSwitchFab(
                  tooltip: l10n.illust_page,
                  onPressed: () {},
                ),
                body: Center(child: Text('Novel Page $selectedIndex')),
              );
            },
          ),
        );
      }

      // Compact portrait viewport: NavigationBar.
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildNovelShell());
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(NavigationBar)),
      )!;
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.getSize(find.byType(NavigationBar)).height, 80.0);

      // Fifth tab aligned with shared shell ("More" + more_horiz_outlined / more_horiz).
      expect(find.text(l10n.more), findsOneWidget);
      expect(find.byIcon(Icons.more_horiz_outlined), findsOneWidget);
      expect(find.byIcon(Icons.settings), findsNothing);

      // FAB includes a non-empty localized tooltip.
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.tooltip, l10n.illust_page);
      expect(fab.tooltip!.trim(), isNotEmpty);

      // Switch to wide landscape viewport: NavigationRail.
      await tester.binding.setSurfaceSize(const Size(800, 480));
      await tester.pumpWidget(buildNovelShell());
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      // Selecting fifth tab switches its icon from outlined to filled.
      await tester.tap(find.text(l10n.more));
      await tester.pumpAndSettle();

      expect(selectedIndex, 4);
      expect(find.byIcon(Icons.more_horiz), findsOneWidget);
      expect(find.byIcon(Icons.more_horiz_outlined), findsNothing);
      expect(find.text('Novel Page 4'), findsOneWidget);
    },
  );

  testWidgets(
    'Md3NavigationShell follows MD3 WindowSizeClass across Compact, Medium, and Expanded widths',
    (WidgetTester tester) async {
      Widget buildShell() {
        return _wrapWithApp(
          Builder(
            builder: (context) {
              final l10n = AppLocalizations.of(context)!;
              return Md3NavigationShell(
                destinations: Md3NavigationDestinations.illust(l10n),
                selectedIndex: 0,
                onDestinationSelected: (_) {},
                railTrailing: const Md3RailAvatarFrame(
                  child: CircleAvatar(child: Text('U')),
                ),
                body: const Center(child: Text('Body')),
              );
            },
          ),
        );
      }

      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Compact landscape (< 600dp): NavigationBar
      await tester.binding.setSurfaceSize(const Size(550, 360));
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      // Medium portrait tablet (600-839dp): collapsed NavigationRail
      await tester.binding.setSurfaceSize(const Size(768, 1024));
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsOneWidget);
      final mediumRail =
          tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(mediumRail.extended, isFalse);
      expect(mediumRail.labelType, NavigationRailLabelType.all);

      // Expanded tablet/desktop (>= 840dp): extended NavigationRail
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pumpWidget(buildShell());
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsOneWidget);
      final expandedRail =
          tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(expandedRail.extended, isTrue);
      expect(expandedRail.labelType, NavigationRailLabelType.none);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Compact NavigationBar excludes all five destinations from focus traversal and semantics in fullscreen and restores them on exit',
    (WidgetTester tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.binding.setSurfaceSize(const Size(400, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        bool isFullscreen = false;
        late StateSetter setHostState;
        late AppLocalizations l10n;

        await tester.pumpWidget(
          _wrapWithApp(
            StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                l10n = AppLocalizations.of(context)!;
                return Md3NavigationShell(
                  destinations: Md3NavigationDestinations.illust(l10n),
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  isFullscreen: isFullscreen,
                  extendBody: true,
                  body: const Center(child: Text('Body')),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final destinationLabels = [
          l10n.home,
          l10n.rank,
          l10n.quick_view,
          l10n.search,
          l10n.more,
        ];

        // Visible: all 5 destinations appear in semantics and focus traversal.
        final visibleSemantics = _collectSemanticsStrings(tester).join('\n');
        for (final label in destinationLabels) {
          expect(visibleSemantics, contains(label));
        }

        final navBarElement = tester.element(find.byType(NavigationBar));
        final visibleFocusNodes = _traversableDescendantsOf(navBarElement);
        expect(visibleFocusNodes.length, greaterThanOrEqualTo(5));

        final firstFocusableNode = visibleFocusNodes.first;
        firstFocusableNode.requestFocus();
        await tester.pump();
        expect(firstFocusableNode.hasPrimaryFocus, isTrue);

        // Fullscreen: focus is cleared, destinations leave focus traversal, and semantics are excluded.
        setHostState(() => isFullscreen = true);
        await tester.pump();

        expect(firstFocusableNode.hasPrimaryFocus, isFalse);
        expect(_traversableDescendantsOf(navBarElement), isEmpty);
        final hiddenSemantics = _collectSemanticsStrings(tester).join('\n');
        for (final label in destinationLabels) {
          expect(hiddenSemantics, isNot(contains(label)));
        }
        for (final node in visibleFocusNodes) {
          node.requestFocus();
        }
        await tester.pump();
        for (final node in visibleFocusNodes) {
          expect(node.hasPrimaryFocus, isFalse);
        }

        // Exit fullscreen: all 5 destinations are restored in semantics and focusable again.
        setHostState(() => isFullscreen = false);
        await tester.pumpAndSettle();

        final restoredSemantics = _collectSemanticsStrings(tester).join('\n');
        for (final label in destinationLabels) {
          expect(restoredSemantics, contains(label));
        }
        expect(
          _traversableDescendantsOf(navBarElement).length,
          greaterThanOrEqualTo(5),
        );
        firstFocusableNode.requestFocus();
        await tester.pump();
        expect(firstFocusableNode.hasPrimaryFocus, isTrue);
      } finally {
        semantics.dispose();
      }
    },
  );
}
