import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/main.dart' show accountStore, fullScreenStore, userSetting;
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const Color testSeed = Color(0xFF42A5F5);
  const EdgeInsets statusBarPadding = EdgeInsets.only(top: 40);

  Widget wrapMaterial(
    Widget child, {
    EdgeInsets padding = statusBarPadding,
    bool disableAnimations = false,
  }) {
    return MaterialApp(
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      theme: AppThemeBuilder.build(
        brightness: Brightness.light,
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
      builder: (context, appChild) {
        final MediaQueryData base = MediaQuery.of(context);
        return MediaQuery(
          data: base.copyWith(
            padding: padding,
            viewPadding: padding,
            disableAnimations: disableAnimations,
          ),
          child: appChild!,
        );
      },
      home: child,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.contentMode = 0;
    userSetting.isReturnAgainToExit = false;
    userSetting.isEInkMode = false;
    Constants.type = 0;
    fullScreenStore.fullscreen = false;
    accountStore.now = null;
    accountStore.feching = false;
    Leader.debugOverrideIsFluent = false;
  });

  tearDown(() {
    Leader.debugOverrideIsFluent = null;
    fullScreenStore.fullscreen = false;
    userSetting.isEInkMode = false;
    Constants.type = 0;
    userSetting.contentMode = 0;
  });

  List<WidgetBuilder> stubTabs(String prefix) => List<WidgetBuilder>.generate(
    4,
    (int i) => (_) => Center(child: Text('$prefix-tab-$i')),
  );

  Widget buildShell(ContentModeController controller) {
    return MainShell(
      initialIndex: 0,
      contentModeController: controller,
      platformDelegate: const PlatformShellDelegate.test(),
      illustTabBuilders: stubTabs('illust'),
      novelTabBuilders: stubTabs('novel'),
      settingsTabBuilder: (_) => const Center(child: Text('settings')),
    );
  }

  Future<ContentModeController> pumpCompactShell(
    WidgetTester tester, {
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = ContentModeController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      wrapMaterial(buildShell(controller), disableAnimations: disableAnimations),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Finder slotRoot(String text) => find
      .ancestor(
        of: find.text(text, skipOffstage: false),
        matching: find.byType(Center, skipOffstage: false),
      )
      .first;

  HeroMode heroModeOf(WidgetTester tester, String text) {
    return tester.widget<HeroMode>(
      find
          .ancestor(
            of: find.text(text, skipOffstage: false),
            matching: find.byType(HeroMode, skipOffstage: false),
          )
          .first,
    );
  }

  Rect indicatorRect(WidgetTester tester) {
    final Finder paintFinder = find
        .descendant(
          of: find.byType(ContentModeSwitcher),
          matching: find.byType(CustomPaint),
        )
        .first;
    final dynamic render = tester.renderObject(paintFinder);
    final dynamic painter = render.painter;
    return painter.indicatorRect(render.size as Size) as Rect;
  }

  group('MainShell continuity motion', () {
    testWidgets(
      'Tab 0 -> 4 -> 0 keeps every slot pinned (zero per-frame layout shift) while the overlay mode bar fades',
      (tester) async {
        await pumpCompactShell(tester);

        // Tab 0: status bar (40) + mode bar (48) + hairline (1).
        expect(tester.getTopLeft(slotRoot('illust-tab-0')).dy, 96.0);
        final Finder barFade = find.ancestor(
          of: find.byType(ContentModeSwitcher),
          matching: find.byType(FadeTransition),
        );

        Future<void> sample(
          String outgoing,
          double outgoingTop,
          String incoming,
          double incomingTop, {
          required bool expectBarFadingOut,
        }) async {
          double? lastBarOpacity;
          for (int frame = 0; frame < 24; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(
              tester.getTopLeft(slotRoot(outgoing)).dy,
              moreOrLessEquals(outgoingTop, epsilon: 0.5),
              reason: 'outgoing moved at frame $frame',
            );
            expect(
              tester.getTopLeft(slotRoot(incoming)).dy,
              moreOrLessEquals(incomingTop, epsilon: 0.5),
              reason: 'incoming moved at frame $frame',
            );
            final Iterable<Element> barFades = barFade.evaluate();
            if (barFades.isNotEmpty) {
              final double opacity =
                  (barFades.first.widget as FadeTransition).opacity.value;
              if (lastBarOpacity != null) {
                if (expectBarFadingOut) {
                  expect(opacity, lessThanOrEqualTo(lastBarOpacity + 1e-9));
                } else {
                  expect(opacity, greaterThanOrEqualTo(lastBarOpacity - 1e-9));
                }
              }
              lastBarOpacity = opacity;
            }
          }
          await tester.pumpAndSettle();
        }

        await tester.tap(find.text('More'));
        await sample(
          'illust-tab-0',
          96.0,
          'settings',
          0.0,
          expectBarFadingOut: true,
        );
        expect(find.byType(ContentModeSwitcher), findsNothing);
        expect(find.text('settings'), findsOneWidget);

        await tester.tap(find.text('Home'));
        await sample(
          'settings',
          0.0,
          'illust-tab-0',
          96.0,
          expectBarFadingOut: false,
        );
        expect(find.byType(ContentModeSwitcher), findsOneWidget);
        expect(
          tester.widget<FadeTransition>(barFade.first).opacity.value,
          equals(1.0),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('HeroMode is enabled only for the active slot', (
      tester,
    ) async {
      await pumpCompactShell(tester);
      expect(heroModeOf(tester, 'illust-tab-0').enabled, isTrue);

      await tester.tap(find.text('Rankings'));
      await tester.pumpAndSettle();
      expect(heroModeOf(tester, 'illust-tab-1').enabled, isTrue);
      expect(heroModeOf(tester, 'illust-tab-0').enabled, isFalse);

      await tester.tap(find.text('Novel'));
      await tester.pumpAndSettle();
      expect(heroModeOf(tester, 'novel-tab-1').enabled, isTrue);
      expect(heroModeOf(tester, 'illust-tab-1').enabled, isFalse);
      expect(heroModeOf(tester, 'illust-tab-0').enabled, isFalse);
    });

    testWidgets(
      'Illust <-> Novel uses direction-aware Shared-Axis X; tab changes use Fade-Through without horizontal travel',
      (tester) async {
        await pumpCompactShell(tester);
        final double restX = tester.getCenter(slotRoot('illust-tab-0')).dx;

        // Illust -> Novel: incoming enters from the end side (+x), outgoing
        // leaves toward the start side (-x).
        await tester.tap(find.text('Novel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          tester.getCenter(slotRoot('novel-tab-0')).dx,
          greaterThan(restX + 1.0),
        );
        expect(
          tester.getCenter(slotRoot('illust-tab-0')).dx,
          lessThan(restX - 1.0),
        );
        await tester.pumpAndSettle();
        expect(tester.getCenter(slotRoot('novel-tab-0')).dx, restX);

        // Novel -> Illust: mirrored direction.
        await tester.tap(find.text('Illust'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          tester.getCenter(slotRoot('illust-tab-0')).dx,
          lessThan(restX - 1.0),
        );
        expect(
          tester.getCenter(slotRoot('novel-tab-0')).dx,
          greaterThan(restX + 1.0),
        );
        await tester.pumpAndSettle();

        // Bottom tab change: Fade-Through, no horizontal travel in any frame.
        await tester.tap(find.text('Rankings'));
        for (int frame = 0; frame < 24; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            tester.getCenter(slotRoot('illust-tab-1')).dx,
            moreOrLessEquals(restX, epsilon: 0.01),
          );
          expect(
            tester.getCenter(slotRoot('illust-tab-0')).dx,
            moreOrLessEquals(restX, epsilon: 0.01),
          );
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'reduced motion degrades the mode switch to an opacity-only crossfade',
      (tester) async {
        await pumpCompactShell(tester, disableAnimations: true);
        final double restX = tester.getCenter(slotRoot('illust-tab-0')).dx;

        await tester.tap(find.text('Novel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.getCenter(slotRoot('novel-tab-0')).dx, restX);
        expect(tester.getCenter(slotRoot('illust-tab-0')).dx, restX);
        final FadeTransition incomingFade = tester.widget<FadeTransition>(
          find
              .ancestor(
                of: find.text('novel-tab-0'),
                matching: find.byType(FadeTransition),
              )
              .first,
        );
        expect(incomingFade.opacity.value, inExclusiveRange(0.0, 1.0));

        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump();
        expect(find.text('illust-tab-0'), findsNothing);
        expect(find.text('novel-tab-0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'E-Ink (instant policy) swaps slots and chrome immediately with no transition frames',
      (tester) async {
        userSetting.isEInkMode = true;
        await pumpCompactShell(tester);

        await tester.tap(find.text('Novel'));
        await tester.pump();
        expect(find.text('novel-tab-0'), findsOneWidget);
        expect(find.text('illust-tab-0'), findsNothing);

        await tester.tap(find.text('More'));
        await tester.pump();
        expect(find.text('settings'), findsOneWidget);
        expect(find.text('novel-tab-0'), findsNothing);
        expect(find.byType(ContentModeSwitcher), findsNothing);

        await tester.tap(find.text('Home'));
        await tester.pump();
        expect(find.byType(ContentModeSwitcher), findsOneWidget);
        expect(find.text('novel-tab-0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ContentModeSwitcher sliding pill', () {
    Future<ContentModeController> pumpSwitcher(
      WidgetTester tester,
      ContentModeSwitcherLayout layout,
    ) async {
      final controller = ContentModeController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        wrapMaterial(
          Scaffold(
            body: Center(
              child: SizedBox(
                width: layout == ContentModeSwitcherLayout.expanded
                    ? 196
                    : null,
                child: ContentModeSwitcher(
                  controller: controller,
                  layout: layout,
                ),
              ),
            ),
          ),
          padding: EdgeInsets.zero,
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets(
      'indicator glides (with stretch) to the tapped segment and semantics expose the selected state',
      (tester) async {
        final SemanticsHandle semantics = tester.ensureSemantics();
        final controller = await pumpSwitcher(
          tester,
          ContentModeSwitcherLayout.compact,
        );
        expect(tester.getSize(find.byType(ContentModeSwitcher)).height, 48.0);

        final Rect start = indicatorRect(tester);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Illust')),
          containsSemantics(
            label: 'Illust',
            isSelected: true,
            isButton: true,
            isInMutuallyExclusiveGroup: true,
          ),
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Novel')),
          containsSemantics(label: 'Novel', isSelected: false, isButton: true),
        );

        await tester.tap(find.text('Novel'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        final Rect mid = indicatorRect(tester);
        expect(mid.left, greaterThan(start.left));
        expect(mid.width, greaterThan(start.width + 1.0));

        await tester.pumpAndSettle();
        final Rect end = indicatorRect(tester);
        expect(end.width, moreOrLessEquals(start.width, epsilon: 0.01));
        expect(end.left, moreOrLessEquals(start.right, epsilon: 0.01));
        expect(controller.value, ContentMode.novel);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Novel')),
          containsSemantics(label: 'Novel', isSelected: true),
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Illust')),
          containsSemantics(label: 'Illust', isSelected: false),
        );
        semantics.dispose();
      },
    );

    testWidgets('horizontal drag toggles the mode', (tester) async {
      final controller = await pumpSwitcher(
        tester,
        ContentModeSwitcherLayout.compact,
      );
      await tester.drag(
        find.byType(ContentModeSwitcher),
        const Offset(60, 0),
      );
      await tester.pumpAndSettle();
      expect(controller.value, ContentMode.novel);

      await tester.drag(
        find.byType(ContentModeSwitcher),
        const Offset(-60, 0),
      );
      await tester.pumpAndSettle();
      expect(controller.value, ContentMode.illust);
    });

    testWidgets(
      'iconOnly layout stacks segments vertically and slides the indicator down',
      (tester) async {
        final controller = await pumpSwitcher(
          tester,
          ContentModeSwitcherLayout.iconOnly,
        );
        final Size size = tester.getSize(find.byType(ContentModeSwitcher));
        expect(size.width, lessThanOrEqualTo(80.0));
        expect(size.height, greaterThanOrEqualTo(96.0));
        final Rect start = indicatorRect(tester);

        await tester.tap(find.byIcon(Icons.menu_book_outlined));
        await tester.pumpAndSettle();
        final Rect end = indicatorRect(tester);
        expect(controller.value, ContentMode.novel);
        expect(end.top, moreOrLessEquals(start.bottom, epsilon: 0.01));
        expect(end.left, start.left);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('expanded layout shows both labels across the full width', (
      tester,
    ) async {
      await pumpSwitcher(tester, ContentModeSwitcherLayout.expanded);
      expect(tester.getSize(find.byType(ContentModeSwitcher)).width, 196.0);
      expect(find.text('Illust'), findsOneWidget);
      expect(find.text('Novel'), findsOneWidget);
    });

    testWidgets('E-Ink switches the indicator instantly', (tester) async {
      userSetting.isEInkMode = true;
      final controller = await pumpSwitcher(
        tester,
        ContentModeSwitcherLayout.compact,
      );
      final Rect start = indicatorRect(tester);
      await tester.tap(find.text('Novel'));
      await tester.pump();
      expect(controller.value, ContentMode.novel);
      expect(tester.hasRunningAnimations, isFalse);
      expect(
        indicatorRect(tester).left,
        moreOrLessEquals(start.right, epsilon: 0.01),
      );
    });
  });
}
