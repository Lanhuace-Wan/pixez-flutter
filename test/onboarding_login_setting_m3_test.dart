import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/Init/guide_page.dart';
import 'package:pixez/page/Init/init_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/login/login_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _ThrowingUrlLauncherPlatform extends UrlLauncherPlatform {
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    throw Exception('browser unavailable');
  }

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    throw Exception('browser unavailable');
  }
}

Widget _wrapWithApp(
  Widget home, {
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('en', 'US'),
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.blue,
        brightness: brightness,
      ),
    ),
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          return Directory.systemTemp.path;
        });
    PixivCacheManager.initialize(Dio());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    userSetting.languageNum = 0;
    userSetting.pictureSource = ImageHost;
    userSetting.networkMode = NetworkMode.compat;
    accountStore.now = null;
  });

  group('GuidePage', () {
    testWidgets(
      'localizes Back/Next/Finish and guards invisible Back button on step 0',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapWithApp(GuidePage()));
        await tester.pumpAndSettle();

        expect(find.text('BACK'), findsNothing);
        expect(find.text('NEXT'), findsNothing);
        expect(find.text('Next'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);

        final backButtonFinder = find.widgetWithText(TextButton, 'Back');
        final ignorePointer = tester.widget<IgnorePointer>(
          find.ancestor(
            of: backButtonFinder,
            matching: find.byType(IgnorePointer),
          ).first,
        );
        expect(ignorePointer.ignoring, isTrue);

        final excludeSemantics = tester.widget<ExcludeSemantics>(
          find.ancestor(
            of: backButtonFinder,
            matching: find.byType(ExcludeSemantics),
          ).first,
        );
        expect(excludeSemantics.excluding, isTrue);

        // Tapping the invisible Back area on step 0 must not trigger navigation.
        await tester.tap(backButtonFinder, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.text('Next'), findsOneWidget);

        // Advance to step 1 (final step).
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();

        expect(find.text('Finish'), findsOneWidget);
        expect(find.text('Next'), findsNothing);

        final step1IgnorePointer = tester.widget<IgnorePointer>(
          find.ancestor(
            of: backButtonFinder,
            matching: find.byType(IgnorePointer),
          ).first,
        );
        expect(step1IgnorePointer.ignoring, isFalse);

        final step1ExcludeSemantics = tester.widget<ExcludeSemantics>(
          find.ancestor(
            of: backButtonFinder,
            matching: find.byType(ExcludeSemantics),
          ).first,
        );
        expect(step1ExcludeSemantics.excluding, isFalse);

        // Tapping Back on step 1 returns to step 0.
        await tester.tap(backButtonFinder);
        await tester.pumpAndSettle();
        expect(find.text('Next'), findsOneWidget);
      },
    );
  });

  group('InitPage', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets(
        'renders full-width readable list with M3 selection roles in $brightness mode',
        (WidgetTester tester) async {
          await tester.binding.setSurfaceSize(const Size(400, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapWithApp(InitPage(), brightness: brightness),
          );
          await tester.pumpAndSettle();

          final listViewSize = tester.getSize(find.byType(ListView));
          expect(listViewSize.width, greaterThan(200));

          // Unselected items are not dimmed with 0.3 AnimatedOpacity.
          expect(find.byType(AnimatedOpacity), findsNothing);

          final context = tester.element(find.byType(ListView));
          final colorScheme = Theme.of(context).colorScheme;

          final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
          expect(tiles.first.selected, isTrue);
          expect(tiles.first.selectedTileColor, colorScheme.secondaryContainer);
          expect(tiles.first.selectedColor, colorScheme.onSecondaryContainer);

          final selectedText = tiles.first.title! as Text;
          expect(selectedText.style?.color, colorScheme.onSecondaryContainer);

          expect(tiles[1].selected, isFalse);
          final unselectedText = tiles[1].title! as Text;
          expect(unselectedText.style?.color, colorScheme.onSurface);
        },
      );
    }
  });

  group('NetworkPage', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets(
        'uses M3 secondaryContainer and onSecondaryContainer on selected host tile in $brightness mode',
        (WidgetTester tester) async {
          await tester.pumpWidget(
            _wrapWithApp(const NetworkPage(), brightness: brightness),
          );
          await tester.pumpAndSettle();

          final defaultTileFinder = find.widgetWithText(ListTile, 'Default');
          await tester.scrollUntilVisible(defaultTileFinder, 200);
          await tester.pumpAndSettle();

          final context = tester.element(defaultTileFinder);
          final colorScheme = Theme.of(context).colorScheme;
          final tile = tester.widget<ListTile>(defaultTileFinder);

          expect(tile.selected, isTrue);
          expect(tile.selectedTileColor, colorScheme.secondaryContainer);
          expect(tile.selectedColor, colorScheme.onSecondaryContainer);

          final titleText = tile.title! as Text;
          expect(titleText.style?.color, colorScheme.onSecondaryContainer);
        },
      );
    }
  });

  group('LoginPage', () {
    testWidgets(
      'uses M3 button hierarchy, localized Token, BottomAppBar tooltips/icons, and shows SnackBar on launch error',
      (WidgetTester tester) async {
        final originalLauncher = UrlLauncherPlatform.instance;
        UrlLauncherPlatform.instance = _ThrowingUrlLauncherPlatform();
        addTearDown(() {
          UrlLauncherPlatform.instance = originalLauncher;
        });

        await tester.pumpWidget(_wrapWithApp(LoginPage()));
        await tester.pumpAndSettle();

        // Login is primary FilledButton and account creation is FilledButton.tonal.
        expect(find.widgetWithText(FilledButton, 'Login'), findsOneWidget);
        expect(
          find.widgetWithText(FilledButton, "Don't have an account yet?"),
          findsOneWidget,
        );
        expect(find.widgetWithText(OutlinedButton, 'Token'), findsOneWidget);

        // BottomAppBar has tooltips and uses Icons.info_outline instead of Icons.message.
        expect(find.byIcon(Icons.message), findsNothing);
        expect(find.byIcon(Icons.info_outline), findsOneWidget);

        final settingsButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.settings),
        );
        expect(settingsButton.tooltip, 'Preferences');

        final aboutButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.info_outline),
        );
        expect(aboutButton.tooltip, 'About');

        // Tapping Terms when URL launcher throws shows visible SnackBar feedback.
        await tester.tap(find.text('Terms of use'));
        await tester.pumpAndSettle();

        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.textContaining('Failed'), findsOneWidget);
        expect(find.textContaining('browser unavailable'), findsOneWidget);
      },
    );
  });

  group('SettingPage', () {
    testWidgets(
      'uses Scaffold.appBar with title, single scroll view, accurate icons, and logout warning dialog',
      (WidgetTester tester) async {
        // Logged-out state checks
        await tester.pumpWidget(_wrapWithApp(const SettingPage()));
        await tester.pumpAndSettle();

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.appBar, isNotNull);
        expect(find.descendant(of: find.byType(AppBar), matching: find.text('Settings')), findsOneWidget);
        expect(find.byType(SingleChildScrollView), findsOneWidget);
        expect(find.byIcon(Icons.message), findsNothing);
        expect(find.byIcon(Icons.arrow_back), findsNothing);
        expect(find.byIcon(Icons.info_outline), findsOneWidget);
        expect(find.byIcon(Icons.login), findsOneWidget);

        // Logged-in state checks
        accountStore.now = AccountPersist(
          id: 1,
          userId: '12345',
          userImage: '',
          accessToken: 'a',
          refreshToken: 'r',
          deviceToken: '',
          passWord: '',
          name: 'Test User',
          account: 'testuser',
          mailAddress: 'test@example.com',
          isPremium: 0,
          xRestrict: 0,
          isMailAuthorized: 1,
        );
        await tester.pumpAndSettle();

        // Still only a single SingleChildScrollView when logged in.
        expect(find.byType(SingleChildScrollView), findsOneWidget);
        expect(find.byIcon(Icons.logout), findsOneWidget);
        expect(find.byIcon(Icons.arrow_back), findsNothing);

        // Tapping Logout opens AlertDialog with supporting warning text.
        final logoutTile = find.widgetWithText(ListTile, 'Logout');
        await tester.scrollUntilVisible(logoutTile, 200);
        await tester.tap(logoutTile);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(
          find.text(
            'This will log out and remove all saved accounts on this device.',
          ),
          findsOneWidget,
        );

        // Dismiss via Cancel without triggering deleteAll.
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  });
}
