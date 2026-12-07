import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/foldable_layout.dart';

class _StatefulProbe extends StatefulWidget {
  const _StatefulProbe({super.key, required this.onInit, required this.label});

  final VoidCallback onInit;
  final String label;

  @override
  State<_StatefulProbe> createState() => _StatefulProbeState();
}

class _StatefulProbeState extends State<_StatefulProbe> {
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _counter++),
      child: Center(child: Text('${widget.label}:$_counter')),
    );
  }
}

void main() {
  group('AppFoldableSpec.resolve', () {
    test('classifies standard Compact / Medium / Expanded breakpoints', () {
      final compact = AppFoldableSpec.resolve(const Size(360, 800));
      expect(compact.posture, equals(AppFoldablePosture.compact));
      expect(compact.isCompact, isTrue);
      expect(compact.hasHinge, isFalse);
      expect(compact.allowExtendedRail, isFalse);
      expect(compact.preferTwoPane, isFalse);
      expect(compact.dialogAnchorPoint, isNull);

      final medium = AppFoldableSpec.resolve(const Size(700, 840));
      expect(medium.posture, equals(AppFoldablePosture.medium));
      expect(medium.isMedium, isTrue);
      expect(medium.allowExtendedRail, isFalse);
      expect(medium.preferTwoPane, isFalse);
      expect(medium.dialogAnchorPoint, isNull);

      final expanded = AppFoldableSpec.resolve(const Size(1024, 768));
      expect(expanded.posture, equals(AppFoldablePosture.expanded));
      expect(expanded.isExpanded, isTrue);
      expect(expanded.allowExtendedRail, isTrue);
      expect(expanded.preferTwoPane, isTrue);
      expect(expanded.dialogAnchorPoint, isNull);
    });

    test('handles Z Fold 475x751 flat vs half-opened portrait accurately', () {
      const flatFold = DisplayFeature(
        bounds: Rect.fromLTWH(237.5, 0, 0, 751),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureFlat,
      );
      final flatSpec = AppFoldableSpec.resolve(
        const Size(475, 751),
        const [flatFold],
      );
      expect(flatSpec.posture, equals(AppFoldablePosture.compact));
      expect(flatSpec.preferTwoPane, isFalse);
      expect(flatSpec.hasVerticalHinge, isFalse);

      const halfFold = DisplayFeature(
        bounds: Rect.fromLTWH(237.5, 0, 0, 751),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      );
      final bookSpec = AppFoldableSpec.resolve(
        const Size(475, 751),
        const [halfFold],
      );
      expect(bookSpec.posture, equals(AppFoldablePosture.book));
      expect(bookSpec.isBookMode, isTrue);
      expect(bookSpec.hasVerticalHinge, isTrue);
      expect(bookSpec.hingeGapWidth, equals(20.0));
      expect(bookSpec.preferTwoPane, isTrue);
      expect(bookSpec.allowExtendedRail, isFalse);
      expect(bookSpec.dialogAnchorPoint, isNotNull);
      expect(bookSpec.dialogAnchorPoint!.dx, greaterThan(237.5));
    });

    test('handles Z Fold 751x475 landscape flat without entering tabletop', () {
      const flatHorizontalFold = DisplayFeature(
        bounds: Rect.fromLTWH(0, 237.5, 751, 0),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureFlat,
      );
      final spec = AppFoldableSpec.resolve(
        const Size(751, 475),
        const [flatHorizontalFold],
      );
      expect(spec.posture, equals(AppFoldablePosture.medium));
      expect(spec.isTabletop, isFalse);
      expect(spec.hasHorizontalHinge, isFalse);
      expect(spec.preferArtworkTwoPane, isTrue);
    });

    test(
      'handles Z Fold 674x841 with zero-width vertical fold gutter (flat & book)',
      () {
        const foldFlat = DisplayFeature(
          bounds: Rect.fromLTWH(337, 0, 0, 841),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureFlat,
        );
        final flatSpec = AppFoldableSpec.resolve(
          const Size(674, 841),
          const [foldFlat],
        );
        expect(flatSpec.posture, equals(AppFoldablePosture.medium));
        expect(flatSpec.hasVerticalHinge, isTrue);
        expect(flatSpec.hingeGapWidth, equals(20.0));
        expect(flatSpec.leftPaneWidth, equals(327.0));
        expect(flatSpec.rightPaneWidth, equals(327.0));
        expect(flatSpec.preferTwoPane, isTrue);
        expect(flatSpec.allowExtendedRail, isFalse);
        expect(flatSpec.dialogAnchorPoint!.dx, greaterThan(337.0));

        const foldBook = DisplayFeature(
          bounds: Rect.fromLTWH(337, 0, 0, 841),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        );
        final bookSpec = AppFoldableSpec.resolve(
          const Size(674, 841),
          const [foldBook],
        );
        expect(bookSpec.posture, equals(AppFoldablePosture.book));
        expect(bookSpec.leftPaneWidth, equals(327.0));
        expect(bookSpec.rightPaneWidth, equals(327.0));
        expect(bookSpec.hingeGapWidth, equals(20.0));
      },
    );

    test('preserves exact hardware hinge geometry on 884x768 (w=20)', () {
      const hinge = DisplayFeature(
        bounds: Rect.fromLTWH(432, 0, 20, 768),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      );
      final spec = AppFoldableSpec.resolve(
        const Size(884, 768),
        const [hinge],
      );
      expect(spec.posture, equals(AppFoldablePosture.book));
      expect(spec.hasVerticalHinge, isTrue);
      expect(spec.leftPaneWidth, equals(432.0));
      expect(spec.rightPaneWidth, equals(432.0));
      expect(spec.hingeGapWidth, equals(20.0));
      expect(spec.allowExtendedRail, isFalse);
      expect(spec.dialogAnchorPoint!.dx, greaterThan(452.0));

      final rtlAnchor = spec.preferredModalAnchorPoint(TextDirection.rtl);
      expect(rtlAnchor, isNotNull);
      expect(rtlAnchor!.dx, lessThan(432.0));

      final sheetConstraints = spec.modalSheetConstraints();
      expect(sheetConstraints.maxWidth, equals(432.0));
    });

    test('resolves horizontal 674x840 tabletop posture cleanly', () {
      const horizontalFold = DisplayFeature(
        bounds: Rect.fromLTWH(0, 420, 674, 0),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      );
      final spec = AppFoldableSpec.resolve(
        const Size(674, 840),
        const [horizontalFold],
        const EdgeInsets.only(top: 24, bottom: 16),
      );
      expect(spec.posture, equals(AppFoldablePosture.tabletop));
      expect(spec.isTabletop, isTrue);
      expect(spec.hasHorizontalHinge, isTrue);
      expect(spec.hingeGapWidth, equals(16.0));
      expect(spec.topPaneHeight, equals(412.0));
      expect(spec.bottomPaneHeight, equals(412.0));
      expect(spec.allowExtendedRail, isFalse);
      expect(spec.dialogAnchorPoint, isNotNull);
      expect(spec.dialogAnchorPoint!.dy, greaterThan(420.0));

      final sheetConstraints = spec.modalSheetConstraints();
      expect(sheetConstraints.maxHeight, equals(396.0));
    });

    test('waterfallCrossAxisCount scales responsively and honors overrides', () {
      expect(AppFoldableSpec.waterfallCrossAxisCount(360), equals(2));
      expect(AppFoldableSpec.waterfallCrossAxisCount(475), equals(2));
      expect(AppFoldableSpec.waterfallCrossAxisCount(600), equals(3));
      expect(AppFoldableSpec.waterfallCrossAxisCount(840), equals(4));
      expect(AppFoldableSpec.waterfallCrossAxisCount(1200), equals(5));

      expect(
        AppFoldableSpec.waterfallCrossAxisCount(840, userOverride: 3),
        equals(3),
      );
      expect(
        AppFoldableSpec.waterfallCrossAxisCount(
          840,
          adapt: true,
          adaptWidth: 200,
        ),
        equals(4),
      );
      expect(
        AppFoldableSpec.resolveFeedCrossAxisCount(
          availableWidth: 680,
          adapt: false,
          adaptWidth: 200,
          fixedCount: 2,
        ),
        equals(3),
      );
      expect(
        AppFoldableSpec.resolveFeedCrossAxisCount(
          availableWidth: 680,
          adapt: false,
          adaptWidth: 200,
          fixedCount: 1,
        ),
        equals(1),
      );
    });
  });

  group('Fluent-safe widgets & reduced motion', () {
    testWidgets(
      'AppFoldableSpec.of, AppMotion, AppReadableContainer & AppAdaptiveTwoPane never throw without MediaQuery or Theme',
      (tester) async {
        late AppFoldableSpec capturedSpec;
        late Duration capturedDuration;

        await tester.pumpWidget(
          wrapWithView: false,
          Builder(
            builder: (context) {
              expect(MediaQuery.maybeOf(context), isNull);
              capturedSpec = AppFoldableSpec.of(context);
              capturedDuration = AppMotion.resolve(
                context,
                AppMotion.medium2,
              );
              return View(
                view: tester.view,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppReadableContainer(
                    child: AppAdaptiveTwoPane(
                      primary: const Text('primary'),
                      secondary: const Text('secondary'),
                    ),
                  ),
                ),
              );
            },
          ),
        );

        expect(tester.takeException(), isNull);
        expect(capturedSpec, equals(AppFoldableSpec.fallback));
        expect(capturedDuration, equals(AppMotion.medium2));
        expect(find.text('primary'), findsOneWidget);
      },
    );

    testWidgets('AppMotion collapses durations when disableAnimations is true', (
      tester,
    ) async {
      late Duration resolved;
      late AnimationStyle sheetStyle;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            disableAnimations: true,
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) {
                resolved = AppMotion.resolve(context, AppMotion.medium3);
                sheetStyle = AppMotion.sheetAnimationStyle(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      expect(resolved, equals(Duration.zero));
      expect(sheetStyle, equals(AnimationStyle.noAnimation));
    });

    testWidgets(
      'AppAdaptiveTwoPane preserves primary State across compact -> expanded -> book -> tabletop -> compact',
      (tester) async {
        int initCount = 0;

        Widget buildHost(AppFoldableSpec spec) {
          return Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              width: spec.viewportSize.width,
              height: spec.viewportSize.height,
              child: AppAdaptiveTwoPane(
                spec: spec,
                animationDuration: Duration.zero,
                primary: _StatefulProbe(
                  key: const ValueKey('primary_probe'),
                  label: 'primary',
                  onInit: () => initCount++,
                ),
                secondary: const Center(child: Text('secondary')),
              ),
            ),
          );
        }

        // Compact
        await tester.pumpWidget(
          buildHost(AppFoldableSpec.resolve(const Size(360, 800))),
        );
        expect(initCount, equals(1));
        await tester.tap(find.text('primary:0'));
        await tester.pump();
        expect(find.text('primary:1'), findsOneWidget);
        expect(find.text('secondary'), findsNothing);

        // Expanded
        await tester.pumpWidget(
          buildHost(AppFoldableSpec.resolve(const Size(1024, 768))),
        );
        await tester.pump();
        expect(initCount, equals(1));
        expect(find.text('primary:1'), findsOneWidget);
        expect(find.text('secondary'), findsOneWidget);

        // Book mode
        await tester.pumpWidget(
          buildHost(
            AppFoldableSpec.resolve(const Size(884, 768), const [
              DisplayFeature(
                bounds: Rect.fromLTWH(432, 0, 20, 768),
                type: DisplayFeatureType.hinge,
                state: DisplayFeatureState.postureFlat,
              ),
            ]),
          ),
        );
        await tester.pump();
        expect(initCount, equals(1));
        expect(find.text('primary:1'), findsOneWidget);
        expect(find.text('secondary'), findsOneWidget);

        // Tabletop mode
        await tester.pumpWidget(
          buildHost(
            AppFoldableSpec.resolve(const Size(674, 840), const [
              DisplayFeature(
                bounds: Rect.fromLTWH(0, 420, 674, 0),
                type: DisplayFeatureType.fold,
                state: DisplayFeatureState.postureHalfOpened,
              ),
            ]),
          ),
        );
        await tester.pump();
        expect(initCount, equals(1));
        expect(find.text('primary:1'), findsOneWidget);
        expect(find.text('secondary'), findsOneWidget);

        // Back to compact
        await tester.pumpWidget(
          buildHost(AppFoldableSpec.resolve(const Size(360, 800))),
        );
        await tester.pump();
        expect(initCount, equals(1));
        expect(find.text('primary:1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showAppModalSheet & showAppChoiceDialog render cleanly on hinged Book viewport',
      (tester) async {
        tester.view.physicalSize = const Size(884, 768);
        tester.view.devicePixelRatio = 1.0;
        tester.view.displayFeatures = const [
          DisplayFeature(
            bounds: Rect.fromLTWH(432, 0, 20, 768),
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.postureFlat,
          ),
        ];
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetDisplayFeatures);

        String? chosen;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemeBuilder.build(
              brightness: Brightness.light,
              seedColor: const Color(0xFF42A5F5),
              useDynamicColor: false,
              dynamicScheme: null,
              isAmoled: false,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: Row(
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        showAppModalSheet<void>(
                          context: context,
                          builder: (_) => const SizedBox(
                            height: 200,
                            child: Center(child: Text('hinged-sheet')),
                          ),
                        );
                      },
                      child: const Text('open-sheet'),
                    ),
                    ElevatedButton(
                      onPressed: () async {
                        chosen = await showAppChoiceDialog<String>(
                          context: context,
                          title: 'Pick',
                          options: const [
                            AppChoiceOption(value: 'a', label: 'Option A'),
                            AppChoiceOption(value: 'b', label: 'Option B'),
                          ],
                          selectedValue: 'a',
                          cancelLabel: 'Cancel',
                        );
                      },
                      child: const Text('open-dialog'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('open-sheet'));
        await tester.pumpAndSettle();
        expect(find.text('hinged-sheet'), findsOneWidget);
        Navigator.of(tester.element(find.text('hinged-sheet'))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('open-dialog'));
        await tester.pumpAndSettle();
        expect(find.text('Option B'), findsOneWidget);
        await tester.tap(find.text('Option B'));
        await tester.pumpAndSettle();

        expect(chosen, equals('b'));
        expect(tester.takeException(), isNull);
      },
    );
  });
}
