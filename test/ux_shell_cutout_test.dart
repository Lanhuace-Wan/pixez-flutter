import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/main.dart' show accountStore, fullScreenStore, userSetting;
import 'package:pixez/models/board_info.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/search/search_bar.dart'
    show buildSearchTransitionRoute;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const Color testSeed = Color(0xFF42A5F5);
  const EdgeInsets asymmetricCutoutPadding = EdgeInsets.fromLTRB(
    44,
    40,
    24,
    34,
  );

  Widget wrapMaterial(
    Widget child, {
    EdgeInsets padding = EdgeInsets.zero,
    TextDirection textDirection = TextDirection.ltr,
    List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
    Size? mediaSize,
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
        return Directionality(
          textDirection: textDirection,
          child: MediaQuery(
            data: base.copyWith(
              size: mediaSize ?? base.size,
              padding: padding,
              viewPadding: padding,
              displayFeatures: displayFeatures,
            ),
            child: appChild!,
          ),
        );
      },
      home: child,
    );
  }

  late HttpClientAdapter originalAdapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'mode_list': <String>['day'],
    });
    await Prefer.init();
    await Prefer.setStringList('mode_list', <String>['day']);
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.contentMode = 0;
    userSetting.isReturnAgainToExit = false;
    Constants.type = 0;
    fullScreenStore.fullscreen = false;
    accountStore.now = null;
    accountStore.feching = false;
    Updater.result = Result.no;
    Updater.latestVersion = null;
    BoardInfo.boardDataLoaded = true;
    BoardInfo.boardList = [];
    Leader.debugOverrideIsFluent = false;
    originalAdapter = apiClient.httpClient.httpClientAdapter;
    apiClient.httpClient.httpClientAdapter = _OfflineApiAdapter();
  });

  tearDown(() {
    apiClient.httpClient.httpClientAdapter = originalAdapter;
    Leader.debugOverrideIsFluent = null;
    fullScreenStore.fullscreen = false;
    Constants.type = 0;
    userSetting.contentMode = 0;
  });

  group('AppMotion & AppFoldableSpec local offset resolution', () {
    test('AppMotion.emphasized uses Curves.easeInOutCubicEmphasized', () {
      expect(AppMotion.emphasized, equals(Curves.easeInOutCubicEmphasized));
    });

    test(
      'AppFoldableSpec.resolve shifts vertical hinge by localOffsetX=81.0 into local coordinates',
      () {
        const DisplayFeature hardwareHinge = DisplayFeature(
          bounds: Rect.fromLTWH(432, 0, 20, 768),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );
        final AppFoldableSpec spec = AppFoldableSpec.resolve(
          const Size(803, 768),
          const <DisplayFeature>[hardwareHinge],
          EdgeInsets.zero,
          TextDirection.ltr,
          81.0,
        );

        expect(spec.posture, equals(AppFoldablePosture.book));
        expect(spec.hasVerticalHinge, isTrue);
        expect(spec.hingeBounds, equals(const Rect.fromLTWH(351, 0, 20, 768)));
        expect(spec.leftPaneWidth, equals(351.0));
        expect(spec.rightPaneWidth, equals(432.0));
        expect(spec.hingeGapWidth, equals(20.0));
        // dialogAnchorPoint stays in global window coordinates:
        // local right-pane center (371 + 432/2 = 587) + localOffsetX (81) = 668.
        expect(spec.dialogAnchorPoint, equals(const Offset(668.0, 384.0)));
      },
    );

    test(
      'AppFoldableSpec.resolve shifts zero-width vertical fold by localOffsetX=81.0',
      () {
        const DisplayFeature fold = DisplayFeature(
          bounds: Rect.fromLTWH(420, 0, 0, 700),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );
        final AppFoldableSpec spec = AppFoldableSpec.resolve(
          const Size(759, 700),
          const <DisplayFeature>[fold],
          EdgeInsets.zero,
          TextDirection.ltr,
          81.0,
        );

        expect(spec.posture, equals(AppFoldablePosture.book));
        expect(spec.hasVerticalHinge, isTrue);
        expect(spec.hingeBounds, equals(const Rect.fromLTWH(339, 0, 0, 700)));
        expect(spec.leftPaneWidth, equals(329.0));
        expect(spec.rightPaneWidth, equals(410.0));
        expect(spec.hingeGapWidth, equals(20.0));
      },
    );

    test(
      'AppFoldableSpec.resolve ignores features outside local pane bounds after offset shift',
      () {
        const DisplayFeature leftOutside = DisplayFeature(
          bounds: Rect.fromLTWH(20, 0, 20, 700),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );
        const DisplayFeature rightOutside = DisplayFeature(
          bounds: Rect.fromLTWH(920, 0, 20, 700),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );
        final AppFoldableSpec spec = AppFoldableSpec.resolve(
          const Size(759, 700),
          const <DisplayFeature>[leftOutside, rightOutside],
          EdgeInsets.zero,
          TextDirection.ltr,
          81.0,
        );

        expect(spec.hasHinge, isFalse);
        expect(spec.hingeBounds, isNull);
        expect(spec.posture, equals(AppFoldablePosture.medium));
      },
    );
  });

  group('MainShell safe-area inset propagation, rail restoration & FAB', () {
    testWidgets(
      'Compact (360x800) strips top+bottom on Tab 0, keeps zero layout shift across Tab 4 transitions, and has >=48dp switcher height',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        EdgeInsets? tab0Padding;
        EdgeInsets? settingsPadding;
        double? capturedStartOffset;

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Builder(
                  builder: (BuildContext tabContext) {
                    if (i == 0) {
                      tab0Padding = MediaQuery.paddingOf(tabContext);
                      capturedStartOffset = MainShellScope.maybeOf(
                        tabContext,
                      )?.contentStartOffset;
                    }
                    return Center(child: Text('tab-$i'));
                  },
                ),
              ),
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('novel-$i')),
              ),
              settingsTabBuilder: (_) => Builder(
                builder: (BuildContext tabContext) {
                  settingsPadding = MediaQuery.paddingOf(tabContext);
                  return const Center(child: Text('settings'));
                },
              ),
            ),
            padding: asymmetricCutoutPadding,
          ),
        );
        await tester.pumpAndSettle();

        expect(tab0Padding, equals(const EdgeInsets.fromLTRB(44, 0, 24, 0)));
        expect(capturedStartOffset, equals(0.0));

        // Compact ContentModeSwitcher must provide >=48dp touch target height.
        final Size switcherSize = tester.getSize(
          find.byType(ContentModeSwitcher),
        );
        expect(switcherSize.height, greaterThanOrEqualTo(48.0));

        // Standard displays omit the hard divider below the floating pill for
        // clean MD3 tonal breathing room.
        expect(find.byType(Divider), findsNothing);
        await tester.tap(find.text('Rankings'));
        await tester.pumpAndSettle();
        expect(find.byType(Divider), findsNothing);

        // Zero layout shift: sample every frame of the Tab 1 -> 4 and 4 -> 0
        // transitions; neither the outgoing nor the incoming slot content may
        // move vertically, and Tab 4 keeps its system top inset throughout.
        Finder slotRoot(String text) => find
            .ancestor(
              of: find.text(text, skipOffstage: false),
              matching: find.byType(Center, skipOffstage: false),
            )
            .first;

        Future<void> expectZeroShift(
          String outgoing,
          String incoming,
          String destinationLabel, {
          required double outgoingTop,
          required double incomingTop,
        }) async {
          expect(tester.getTopLeft(slotRoot(outgoing)).dy, outgoingTop);
          await tester.tap(find.text(destinationLabel));
          for (int frame = 0; frame < 30; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            expect(
              tester.getTopLeft(slotRoot(outgoing)).dy,
              moreOrLessEquals(outgoingTop, epsilon: 0.5),
              reason: 'outgoing "$outgoing" moved at frame $frame',
            );
            expect(
              tester.getTopLeft(slotRoot(incoming)).dy,
              moreOrLessEquals(incomingTop, epsilon: 0.5),
              reason: 'incoming "$incoming" moved at frame $frame',
            );
            expect(
              settingsPadding,
              equals(const EdgeInsets.fromLTRB(44, 40, 24, 0)),
            );
          }
          await tester.pumpAndSettle();
        }

        // Tab 1 sits below status bar (40) + mode bar (56), no hairline.
        await expectZeroShift(
          'tab-1',
          'settings',
          'More',
          outgoingTop: 96.0,
          incomingTop: 0.0,
        );
        expect(find.byType(ContentModeSwitcher), findsNothing);
        expect(
          settingsPadding,
          equals(const EdgeInsets.fromLTRB(44, 40, 24, 0)),
        );

        // Tab 0 sits below status bar (40) + mode bar (56), no hairline.
        await expectZeroShift(
          'settings',
          'tab-0',
          'Home',
          outgoingTop: 0.0,
          incomingTop: 96.0,
        );
        expect(find.byType(ContentModeSwitcher), findsOneWidget);
        expect(tab0Padding, equals(const EdgeInsets.fromLTRB(44, 0, 24, 0)));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Medium Rail LTR (700x800) strips left only, restores bottom to both content & NavigationRail, and exposes contentStartOffset',
      (tester) async {
        tester.view.physicalSize = const Size(700, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        EdgeInsets? contentPadding;
        double? contentStartOffset;

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Builder(
                  builder: (BuildContext tabContext) {
                    if (i == 0) {
                      contentPadding = MediaQuery.paddingOf(tabContext);
                      contentStartOffset = MainShellScope.maybeOf(
                        tabContext,
                      )?.contentStartOffset;
                    }
                    return Center(child: Text('tab-$i'));
                  },
                ),
              ),
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('novel-$i')),
              ),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
            padding: asymmetricCutoutPadding,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          contentPadding,
          equals(const EdgeInsets.fromLTRB(0, 40, 24, 34)),
        );
        // 44dp left cutout + 80dp compact rail + 1dp divider = 125.0dp.
        expect(contentStartOffset, equals(125.0));

        // NavigationRail receives restored outer bottom padding (34.0) instead of 0.
        final BuildContext railContext = tester.element(
          find.byType(NavigationRail),
        );
        expect(MediaQuery.paddingOf(railContext).bottom, equals(34.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Medium Rail RTL (700x800) strips right only and preserves left, top, bottom with contentStartOffset=0',
      (tester) async {
        tester.view.physicalSize = const Size(700, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        EdgeInsets? contentPadding;
        double? contentStartOffset;

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Builder(
                  builder: (BuildContext tabContext) {
                    if (i == 0) {
                      contentPadding = MediaQuery.paddingOf(tabContext);
                      contentStartOffset = MainShellScope.maybeOf(
                        tabContext,
                      )?.contentStartOffset;
                    }
                    return Center(child: Text('tab-$i'));
                  },
                ),
              ),
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('novel-$i')),
              ),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
            padding: asymmetricCutoutPadding,
            textDirection: TextDirection.rtl,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          contentPadding,
          equals(const EdgeInsets.fromLTRB(44, 40, 0, 34)),
        );
        expect(contentStartOffset, equals(0.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Fullscreen restores all 4 safe-area insets to content and offsets Exit-Fullscreen FAB by right+16 & bottom+16',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        EdgeInsets? contentPadding;

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 0,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Builder(
                  builder: (BuildContext tabContext) {
                    if (i == 0) {
                      contentPadding = MediaQuery.paddingOf(tabContext);
                    }
                    return Center(child: Text('tab-$i'));
                  },
                ),
              ),
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('novel-$i')),
              ),
              settingsTabBuilder: (_) => const SizedBox.shrink(),
            ),
            padding: asymmetricCutoutPadding,
          ),
        );
        await tester.pumpAndSettle();

        fullScreenStore.toggle();
        await tester.pumpAndSettle();

        expect(contentPadding, equals(asymmetricCutoutPadding));

        final Positioned fabPositioned = tester.widget<Positioned>(
          find.ancestor(
            of: find.byType(AnimatedToggleFullscreenFAB),
            matching: find.byType(Positioned),
          ),
        );
        expect(fabPositioned.right, equals(24.0 + 16.0));
        expect(fabPositioned.bottom, equals(34.0 + 16.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingPage inside MainShell on hinged 884x768 aligns hinge divider with physical crease and respects bottom/right safe area',
      (tester) async {
        tester.view.physicalSize = const Size(884, 768);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const DisplayFeature hardwareHinge = DisplayFeature(
          bounds: Rect.fromLTWH(432, 0, 20, 768),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        );

        await tester.pumpWidget(
          wrapMaterial(
            MainShell(
              initialIndex: 4,
              platformDelegate: const PlatformShellDelegate.test(),
              illustTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('tab-$i')),
              ),
              novelTabBuilders: List<WidgetBuilder>.generate(
                4,
                (int i) => (_) => Center(child: Text('novel-$i')),
              ),
              settingsTabBuilder: (_) => const SettingPage(),
            ),
            padding: const EdgeInsets.fromLTRB(0, 40, 24, 34),
            displayFeatures: const <DisplayFeature>[hardwareHinge],
            mediaSize: const Size(884, 768),
          ),
        );
        await tester.pumpAndSettle();

        final AppAdaptiveTwoPane twoPane = tester.widget<AppAdaptiveTwoPane>(
          find.byType(AppAdaptiveTwoPane),
        );
        expect(twoPane.spec, isNotNull);
        expect(twoPane.spec!.hasVerticalHinge, isTrue);
        // Verify exact physical-crease alignment regardless of NavigationRail's
        // intrinsic label width: global hinge left (432) == railLeft + leftPaneWidth,
        // and rightPaneWidth == 884 - 452 = 432.
        final Rect twoPaneRect = tester.getRect(find.byType(AppAdaptiveTwoPane));
        expect(
          twoPaneRect.left + twoPane.spec!.leftPaneWidth,
          closeTo(hardwareHinge.bounds.left, 0.01),
        );
        expect(
          twoPane.spec!.rightPaneWidth,
          closeTo(884.0 - hardwareHinge.bounds.right, 0.01),
        );

        // Verify both two-pane ListViews include bottom safe-area clearance and
        // the trailing pane includes right safe-area clearance.
        final List<ListView> listViews = tester
            .widgetList<ListView>(find.byType(ListView))
            .toList();
        expect(listViews.length, equals(2));
        final EdgeInsets primaryPad = listViews[0].padding! as EdgeInsets;
        final EdgeInsets secondaryPad = listViews[1].padding! as EdgeInsets;
        expect(primaryPad.bottom, greaterThanOrEqualTo(34.0));
        expect(secondaryPad.bottom, greaterThanOrEqualTo(34.0));
        expect(secondaryPad.right, greaterThanOrEqualTo(24.0));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('RankPage fullscreen top clearance & search transition', () {
    testWidgets(
      'RankPage in fullscreen preserves MediaQuery.paddingOf(context).top above TabBarView',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        fullScreenStore.fullscreen = true;

        await tester.pumpWidget(
          wrapMaterial(
            Scaffold(body: RankPage()),
            padding: asymmetricCutoutPadding,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.byType(AppBar), findsNothing);
        expect(find.byType(TabBarView), findsOneWidget);
        final Offset tabViewTopLeft = tester.getTopLeft(
          find.byType(TabBarView),
        );
        expect(tabViewTopLeft.dy, greaterThanOrEqualTo(40.0));

        // Drain EasyRefresh timers cleanly before teardown.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      },
    );

    testWidgets(
      'buildSearchTransitionRoute pushes and pops cleanly with reverse curve',
      (tester) async {
        await tester.pumpWidget(
          wrapMaterial(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        buildSearchTransitionRoute<void>(
                          context,
                          (_) => const Scaffold(body: Text('search-dest')),
                        ),
                      );
                    },
                    child: const Text('open-search'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('open-search'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(find.text('search-dest'), findsOneWidget);

        Navigator.of(tester.element(find.text('search-dest'))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(find.text('search-dest'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

class _OfflineApiAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(<String, Object?>{'illusts': <Object>[], 'next_url': null}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
