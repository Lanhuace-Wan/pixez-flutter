import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:bot_toast/bot_toast.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/theme/app_theme.dart';

class _RouteStabilityHarness extends StatefulWidget {
  const _RouteStabilityHarness({
    required this.themeModeNotifier,
    required this.seedColorNotifier,
  });

  final ValueNotifier<ThemeMode> themeModeNotifier;
  final ValueNotifier<Color> seedColorNotifier;

  @override
  State<_RouteStabilityHarness> createState() => _RouteStabilityHarnessState();
}

class _RouteStabilityHarnessState extends State<_RouteStabilityHarness> {
  final BotToastNavigatorObserver _botToastObserver =
      BotToastNavigatorObserver();
  final RouteObserver<PageRoute<dynamic>> _routeObserver =
      RouteObserver<PageRoute<dynamic>>();
  late final TransitionBuilder _botToastBuilder = BotToastInit();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.themeModeNotifier,
        widget.seedColorNotifier,
      ]),
      builder: (BuildContext context, Widget? _) {
        final Color seed = widget.seedColorNotifier.value;
        return MaterialApp(
          themeMode: widget.themeModeNotifier.value,
          theme: AppThemeBuilder.build(
            brightness: Brightness.light,
            seedColor: seed,
            useDynamicColor: false,
            dynamicScheme: null,
            isAmoled: false,
          ),
          darkTheme: AppThemeBuilder.build(
            brightness: Brightness.dark,
            seedColor: seed,
            useDynamicColor: false,
            dynamicScheme: null,
            isAmoled: false,
          ),
          navigatorObservers: <NavigatorObserver>[
            _botToastObserver,
            _routeObserver,
          ],
          builder: (BuildContext context, Widget? child) {
            return _botToastBuilder(context, child);
          },
          home: const _RootSettingsStubPage(),
        );
      },
    );
  }
}

class _RootSettingsStubPage extends StatelessWidget {
  const _RootSettingsStubPage();

  @override
  Widget build(BuildContext context) {
    // Subscribes to MediaQuery like SettingPage underneath pushed routes.
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings Stub')),
      body: Column(
        children: [
          Text('inset:$bottomInset'),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const _DetailFormStubPage(),
                ),
              );
            },
            child: const Text('push-detail'),
          ),
          ElevatedButton(
            onPressed: () {
              showAppModalSheet<void>(
                context: context,
                builder: (_) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('modal-sheet-body'),
                ),
              );
            },
            child: const Text('open-sheet'),
          ),
        ],
      ),
    );
  }
}

class _DetailFormStubPage extends StatefulWidget {
  const _DetailFormStubPage();

  @override
  State<_DetailFormStubPage> createState() => _DetailFormStubPageState();
}

class _DetailFormStubPageState extends State<_DetailFormStubPage> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Form')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _controller),
            ElevatedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('pop-detail'),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  group('Android route transition & Theme stability', () {
    test(
      'AppThemeBuilder uses FadeForwardsPageTransitionsBuilder on Android (never PredictiveBackPageTransitionsBuilder)',
      () {
        final theme = AppThemeBuilder.build(
          brightness: Brightness.light,
          seedColor: const Color(0xFF42A5F5),
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: false,
        );
        final builders = theme.pageTransitionsTheme.builders;
        expect(
          builders[TargetPlatform.android],
          isA<FadeForwardsPageTransitionsBuilder>(),
        );
        expect(
          builders[TargetPlatform.android],
          isNot(isA<PredictiveBackPageTransitionsBuilder>()),
        );
        expect(
          builders[TargetPlatform.iOS],
          isA<CupertinoPageTransitionsBuilder>(),
        );
        expect(
          builders[TargetPlatform.macOS],
          isA<CupertinoPageTransitionsBuilder>(),
        );
      },
    );

    testWidgets(
      'Android route push + IME inset resize + back pop + theme rebuild + second push/pop triggers zero framework assertions',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          tester.view.physicalSize = const Size(932, 704);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);

          final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);
          final seedColor = ValueNotifier<Color>(const Color(0xFF42A5F5));
          addTearDown(themeMode.dispose);
          addTearDown(seedColor.dispose);

          await tester.pumpWidget(
            _RouteStabilityHarness(
              themeModeNotifier: themeMode,
              seedColorNotifier: seedColor,
            ),
          );
          await tester.pumpAndSettle();

          // 1. Push detail route containing a TextField + Scaffold.
          await tester.tap(find.text('push-detail'));
          await tester.pumpAndSettle();
          expect(find.text('Detail Form'), findsOneWidget);

          // 2. Focus TextField and simulate IME opening & closing viewInsets frames.
          await tester.tap(find.byType(TextField));
          await tester.pump();
          tester.view.viewInsets = const FakeViewPadding(bottom: 320);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pump();

          // 3. Pop route immediately while viewInsets settle.
          await tester.tap(find.text('pop-detail'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          await tester.pumpAndSettle();
          expect(find.text('Settings Stub'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // 4. Rebuild MaterialApp with themeMode & seedColor mutations.
          themeMode.value = ThemeMode.dark;
          seedColor.value = const Color(0xFFE91E63);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // 5. Push route a second time, mutate theme mid-route, and pop cleanly.
          await tester.tap(find.text('push-detail'));
          await tester.pumpAndSettle();
          expect(find.text('Detail Form'), findsOneWidget);

          themeMode.value = ThemeMode.light;
          await tester.pump();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.text('Settings Stub'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );

    testWidgets(
      'Modal sheet survives live fold <-> unfold transition with zero framework assertions',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetDisplayFeatures);

          final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);
          final seedColor = ValueNotifier<Color>(const Color(0xFF42A5F5));
          addTearDown(themeMode.dispose);
          addTearDown(seedColor.dispose);

          await tester.pumpWidget(
            _RouteStabilityHarness(
              themeModeNotifier: themeMode,
              seedColorNotifier: seedColor,
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('open-sheet'));
          await tester.pumpAndSettle();
          expect(find.text('modal-sheet-body'), findsOneWidget);

          // Unfold into Book posture while sheet is open.
          tester.view.physicalSize = const Size(884, 768);
          tester.view.displayFeatures = const [
            DisplayFeature(
              bounds: Rect.fromLTWH(432, 0, 20, 768),
              type: DisplayFeatureType.hinge,
              state: DisplayFeatureState.postureFlat,
            ),
          ];
          await tester.pumpAndSettle();
          expect(find.text('modal-sheet-body'), findsOneWidget);
          expect(tester.takeException(), isNull);

          // Fold back to compact and dismiss.
          tester.view.physicalSize = const Size(360, 800);
          tester.view.displayFeatures = const <DisplayFeature>[];
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.text('modal-sheet-body'), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      },
    );
  });
}
