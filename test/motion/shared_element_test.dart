import 'dart:ui' show Offset, Rect;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kTag = 'md3_shared_element_test_hero';
const Key _sourceKey = Key('md3_source_child');
const Key _destKey = Key('md3_dest_child');
const Key _homeMarkerKey = Key('md3_home_marker');
const Key _detailRootKey = Key('md3_detail_root');
const Key _openButtonKey = Key('md3_open_button');

const Rect _sourceRect = Rect.fromLTWH(40, 500, 120, 160);

class _DetailPage extends StatefulWidget {
  const _DetailPage();

  static int initCount = 0;

  @override
  State<_DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<_DetailPage> {
  @override
  void initState() {
    super.initState();
    _DetailPage.initCount++;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _detailRootKey,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: const <Widget>[
          Md3SharedElement(
            tag: _kTag,
            closedRadius: 0,
            openRadius: 0,
            child: SizedBox(
              height: 300,
              child: ColoredBox(key: _destKey, color: Color(0xFF2196F3)),
            ),
          ),
          Md3SharedElementContentReveal(child: Text('details below image')),
        ],
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: <Widget>[
          const Positioned(
            left: 8,
            top: 40,
            child: Text('home marker', key: _homeMarkerKey),
          ),
          Positioned.fromRect(
            rect: _sourceRect,
            child: const Md3SharedElement(
              tag: _kTag,
              closedRadius: 12,
              openRadius: 0,
              child: ColoredBox(key: _sourceKey, color: Color(0xFFF44336)),
            ),
          ),
          Positioned(
            left: 8,
            top: 100,
            child: Builder(
              builder: (BuildContext buttonContext) {
                return TextButton(
                  key: _openButtonKey,
                  onPressed: () {
                    Leader.pushSharedElement(buttonContext, const _DetailPage());
                  },
                  child: const Text('open'),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Widget _app() {
  return MaterialApp(
    theme: AppThemeBuilder.build(
      brightness: Brightness.light,
      seedColor: const Color(0xFF42A5F5),
      useDynamicColor: false,
      dynamicScheme: null,
      isAmoled: false,
    ),
    home: const _HomePage(),
  );
}

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_app());
  await tester.pump();
}

Future<void> _sendBackGesture(
  WidgetTester tester,
  String method, [
  Map<String, Object?>? arguments,
]) async {
  final ByteData message = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, arguments),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    message,
    (ByteData? _) {},
  );
}

Map<String, Object?> _backEvent(double progress) => <String, Object?>{
  'touchOffset': <double>[4.0, 400.0],
  'progress': progress,
  'swipeEdge': 0, // SwipeEdge.left
};

double _distanceToLine(Offset p, Offset a, Offset b) {
  final Offset ab = b - a;
  final double cross = (p.dx - a.dx) * ab.dy - (p.dy - a.dy) * ab.dx;
  return cross.abs() / ab.distance;
}

double _opacityAbove(WidgetTester tester, Finder finder) {
  double result = 1.0;
  for (final Opacity o in tester.widgetList<Opacity>(
    find.ancestor(of: finder, matching: find.byType(Opacity)),
  )) {
    result *= o.opacity;
  }
  return result;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    userSetting.prefs = prefs;
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    Leader.debugOverrideIsFluent = false;
    _DetailPage.initCount = 0;
  });

  tearDown(() {
    userSetting.isEInkMode = false;
    userSetting.disableAnimations = false;
    Leader.debugOverrideIsFluent = null;
  });

  testWidgets(
    'push flies the decoded SOURCE child along an arc with a lerped radius, '
    'keeps the background still and never re-creates the destination State',
    (WidgetTester tester) async {
      await _pumpApp(tester);
      final Offset homeMarkerBefore = tester.getTopLeft(
        find.byKey(_homeMarkerKey),
      );

      await tester.tap(find.byKey(_openButtonKey));
      await tester.pump(); // push + offstage measurement frame
      await tester.pump(); // flight starts (post-frame)
      final Route<dynamic> route = ModalRoute.of(
        tester.element(find.byKey(_detailRootKey, skipOffstage: false)),
      )!;
      expect(route, isA<Md3SharedElementPageRoute<dynamic>>());
      expect(
        (route as Md3SharedElementPageRoute<dynamic>).transitionDuration,
        AppMotion.long1,
      );
      expect(route.reverseTransitionDuration, AppMotion.medium3);
      final State midState = tester.state(
        find.byType(_DetailPage, skipOffstage: false),
      );

      await tester.pump(const Duration(milliseconds: 225)); // t ≈ 0.5

      // Exactly one onstage source child: the shuttle's (the card keeps its
      // child Offstage in the placeholder), and it is fully opaque.
      expect(find.byKey(_sourceKey), findsOneWidget);
      expect(_opacityAbove(tester, find.byKey(_sourceKey)), 1.0);
      // The destination child (not decoded / no image) is not shown yet.
      final Finder destOnstage = find.byKey(_destKey);
      expect(destOnstage, findsOneWidget);
      expect(_opacityAbove(tester, destOnstage), 0.0);

      // The shuttle clip: radius strictly between closed (12) and open (0).
      final Finder clip = find
          .ancestor(of: find.byKey(_sourceKey), matching: find.byType(ClipRRect))
          .first;
      final ClipRRect clipWidget = tester.widget<ClipRRect>(clip);
      final double radius = (clipWidget.borderRadius as BorderRadius)
          .topLeft
          .x;
      expect(radius, greaterThan(0.0));
      expect(radius, lessThan(12.0));
      expect(clipWidget.clipBehavior, Clip.antiAlias);

      // Arc path: the flight center is off the straight begin→end line.
      final Rect flight = tester.getRect(clip);
      const Rect endRect = Rect.fromLTWH(0, 0, 400, 300);
      final double offLine = _distanceToLine(
        flight.center,
        _sourceRect.center,
        endRect.center,
      );
      expect(offLine, greaterThan(4.0));
      expect(flight.width, greaterThan(_sourceRect.width));
      expect(flight.width, lessThan(endRect.width));

      // Background page stays perfectly still (no secondary slide).
      expect(
        tester.getTopLeft(find.byKey(_homeMarkerKey)),
        equals(homeMarkerBefore),
      );

      await tester.pumpAndSettle();
      expect(find.byKey(_destKey), findsOneWidget);
      expect(tester.getRect(find.byKey(_destKey)), endRect);
      expect(_DetailPage.initCount, 1);
      expect(
        tester.state(find.byType(_DetailPage)),
        same(midState),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Md3SharedElementContentReveal: offset 24 at t=0.2, 0 when settled',
    (WidgetTester tester) async {
      await _pumpApp(tester);
      await tester.tap(find.byKey(_openButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90)); // 90/450 = 0.2

      Transform revealTransform() => tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(Md3SharedElementContentReveal),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(revealTransform().transform.getTranslation().y, closeTo(24, 1e-6));

      await tester.pumpAndSettle();
      expect(revealTransform().transform.getTranslation().y, closeTo(0, 1e-6));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'instant (E-Ink): zero durations and no Hero anywhere',
    (WidgetTester tester) async {
      userSetting.isEInkMode = true;
      final Md3SharedElementPageRoute<void> detached =
          Md3SharedElementPageRoute<void>(
            builder: (_) => const SizedBox.shrink(),
          );
      expect(detached.transitionDuration, Duration.zero);
      expect(detached.reverseTransitionDuration, Duration.zero);

      await _pumpApp(tester);
      expect(find.byType(Hero), findsNothing);
      await tester.tap(find.byKey(_openButtonKey));
      await tester.pump();
      expect(find.byKey(_detailRootKey), findsOneWidget);
      expect(find.byType(Hero, skipOffstage: false), findsNothing);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(find.byKey(_detailRootKey)), Offset.zero);
      detached.dispose();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('reduced motion: 150ms fade only, no translation, no Hero', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await _pumpApp(tester);
    await tester.tap(find.byKey(_openButtonKey));
    await tester.pump();
    final Md3SharedElementPageRoute<dynamic> route =
        ModalRoute.of(
              tester.element(find.byKey(_detailRootKey, skipOffstage: false)),
            )!
            as Md3SharedElementPageRoute<dynamic>;
    expect(route.transitionDuration, const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 3));
    expect(find.byType(Hero, skipOffstage: false), findsNothing);
    expect(tester.getRect(find.byKey(_detailRootKey)), const Rect.fromLTWH(0, 0, 400, 800));
    final Iterable<FadeTransition> fades = tester.widgetList<FadeTransition>(
      find.ancestor(
        of: find.byKey(_detailRootKey),
        matching: find.byType(FadeTransition),
      ),
    );
    // The reduced path is a single opacity crossfade driven directly by the
    // route animation (AnimationController itself compresses the duration
    // further while the OS disable-animations flag is on).
    expect(
      fades.any((FadeTransition f) => identical(f.opacity, route.animation)),
      isTrue,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'predictive back: page scales < 1 with the gesture, reveals the page '
    'below, restores exactly on cancel and pops on commit',
    (WidgetTester tester) async {
      await _pumpApp(tester);
      await tester.tap(find.byKey(_openButtonKey));
      await tester.pumpAndSettle();
      const Rect full = Rect.fromLTWH(0, 0, 400, 800);
      expect(tester.getRect(find.byKey(_detailRootKey)), full);
      // Opaque settled route hides the page below.
      expect(find.byKey(_homeMarkerKey), findsNothing);

      await _sendBackGesture(tester, 'startBackGesture', _backEvent(0.0));
      await tester.pump();
      await _sendBackGesture(
        tester,
        'updateBackGestureProgress',
        _backEvent(0.5),
      );
      await tester.pump();

      final Rect mid = tester.getRect(find.byKey(_detailRootKey));
      expect(mid.width, closeTo(400 * 0.95, 0.01)); // scale 1 → 0.90 at p=1
      expect(mid.height, closeTo(800 * 0.95, 0.01));
      // Shifted toward the swipe direction (left edge ⇒ +x).
      expect(mid.center.dx, greaterThan(200.0));
      expect(find.byKey(_homeMarkerKey), findsOneWidget);
      final ClipRRect pageClip = tester.widget<ClipRRect>(
        find
            .ancestor(
              of: find.byKey(_detailRootKey),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(
        (pageClip.borderRadius as BorderRadius).topLeft.x,
        closeTo(14.0, 0.01),
      );

      await _sendBackGesture(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byKey(_detailRootKey)), full);
      expect(find.byKey(_homeMarkerKey), findsNothing);
      expect(_DetailPage.initCount, 1);

      // Commit: the route pops through a regular pop.
      await _sendBackGesture(tester, 'startBackGesture', _backEvent(0.0));
      await tester.pump();
      await _sendBackGesture(
        tester,
        'updateBackGestureProgress',
        _backEvent(0.6),
      );
      await tester.pump();
      await _sendBackGesture(tester, 'commitBackGesture');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // Hero flies back to the card: one onstage shuttle copy of the source
      // or destination child exists mid-flight.
      expect(
        find.byKey(_destKey).evaluate().length +
            find.byKey(_sourceKey).evaluate().length,
        greaterThanOrEqualTo(1),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(_detailRootKey), findsNothing);
      expect(find.byKey(_homeMarkerKey), findsOneWidget);
      expect(find.byKey(_sourceKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
