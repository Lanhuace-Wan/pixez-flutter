import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/hello/setting/copy_text_page.dart';
import 'package:pixez/page/hello/setting/save_eval_page.dart';
import 'package:pixez/page/hello/setting/save_format_page.dart';
import 'package:pixez/page/hello/setting/setting_cross_adapter_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez_js_eval/pixez_js_eval.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsEvalChannelName = 'dev.flutter.pigeon.pixez_js_eval.JsEvalApi.eval';

Widget _wrapApp(Widget home, {Size? size}) {
  final app = MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    locale: const Locale('en', 'US'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
    ),
    home: home,
  );
  if (size != null) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: app,
    );
  }
  return app;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    userSetting.prefs = await SharedPreferences.getInstance();
    userSetting.languageNum = 0;
    userSetting.crossAdapt = false;
    userSetting.hCrossAdapt = false;
    userSetting.crossCount = 2;
    userSetting.hCrossCount = 4;
    userSetting.crossAdapterWidth = 100;
    userSetting.hCrossAdapterWidth = 100;
    userSetting.feedPreviewQuality = 0;
    userSetting.pictureQuality = 0;
    userSetting.mangaQuality = 0;
    userSetting.zoomQuality = 0;
    userSetting.padMode = 0;
    userSetting.maxRunningTask = 2;
    userSetting.hIsNotAllow = true;
    userSetting.format = '{illust_id}_p{part}';
    userSetting.copyInfoText =
        'title:{title}\npainter:{user_name}\nillust id:{illust_id}';
    userSetting.fileNameEval = 1;
    userSetting.nameEval = null;
  });

  tearDown(() {
    final evalChannel = BasicMessageChannel<Object?>(
      _jsEvalChannelName,
      JsEvalApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(evalChannel, null);
  });

  group('SettingQualityPage MD3 controls & navigation', () {
    testWidgets(
      'SettingSelectMenu uses MenuAnchor, shows all items with check icon, pairs secondaryContainer/onSecondaryContainer, and meets 48dp height',
      (WidgetTester tester) async {
        int? selectedIndex;
        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: Center(
                child: SettingSelectMenu(
                  index: 1,
                  items: const ['Medium', 'High', 'Source'],
                  onChange: (index) {
                    selectedIndex = index;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MenuAnchor), findsOneWidget);

        final triggerRect = tester.getRect(find.byType(SettingSelectMenu));
        expect(triggerRect.height, greaterThanOrEqualTo(48.0));

        final context = tester.element(find.byType(SettingSelectMenu));
        final colorScheme = Theme.of(context).colorScheme;
        final card = tester.widget<Card>(find.byType(Card));
        expect(card.color, colorScheme.secondaryContainer);

        final labelText = tester.widget<Text>(find.text('High'));
        expect(labelText.style?.color, colorScheme.onSecondaryContainer);

        final arrowIcon = tester.widget<Icon>(
          find.byIcon(Icons.arrow_drop_down),
        );
        expect(arrowIcon.color, colorScheme.onSecondaryContainer);

        // Tap trigger to open menu and verify all 3 choices and active check icon are shown.
        await tester.tap(find.byType(SettingSelectMenu));
        await tester.pumpAndSettle();

        expect(find.byType(MenuItemButton), findsNWidgets(3));
        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(find.text('Medium'), findsOneWidget);
        expect(find.text('Source'), findsOneWidget);

        // Select 'Source' (index 2).
        await tester.tap(find.text('Source'));
        await tester.pumpAndSettle();

        expect(selectedIndex, 2);
      },
    );

    testWidgets(
      'renders MD3 section subheaders, distinct portrait/landscape titles, no bare Dividers, no duplicate language label, and wraps translators cleanly on narrow viewport',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(_wrapApp(SettingQualityPage()));
        await tester.pumpAndSettle();

        // No bare Dividers.
        expect(find.byType(Divider), findsNothing);

        // Section subheaders present.
        expect(find.text('General'), findsOneWidget);
        expect(find.text('Display & layout'), findsOneWidget);

        // Language tile has localized label and no duplicate active language label below it.
        expect(find.text('Language'), findsOneWidget);
        expect(find.text('en-US'), findsOneWidget);

        // Translators rendered inside Wrap without RenderFlex overflow.
        expect(find.byType(Wrap), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Scroll to portrait and landscape rows and verify distinct labels.
        await tester.scrollUntilVisible(
          find.text('Portrait columns'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Portrait columns'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Landscape columns'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Landscape columns'), findsOneWidget);

        // Scroll to remaining section headers.
        await tester.scrollUntilVisible(
          find.text('Bookmarks & downloads'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Bookmarks & downloads'), findsOneWidget);
      },
    );

    testWidgets(
      'tapping portrait row opens menu and re-selecting active Adapt opens SettingCrossAdpaterPage directly without restart toast',
      (WidgetTester tester) async {
        userSetting.crossAdapt = true;
        userSetting.hCrossAdapt = true;

        await tester.pumpWidget(_wrapApp(SettingQualityPage()));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Portrait columns'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        // Tap the full ListTile title to open the menu.
        await tester.tap(find.text('Portrait columns'));
        await tester.pumpAndSettle();

        // Active 'Adapt' option is visible in the menu with a check icon.
        final adaptMenuItem = find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Adapt'),
        );
        expect(adaptMenuItem, findsOneWidget);
        expect(find.byIcon(Icons.check), findsOneWidget);

        // Re-select 'Adapt' directly -> pushes SettingCrossAdpaterPage(h: false).
        await tester.tap(adaptMenuItem);
        await tester.pumpAndSettle();

        expect(find.byType(SettingCrossAdpaterPage), findsOneWidget);
        final page = tester.widget<SettingCrossAdpaterPage>(
          find.byType(SettingCrossAdpaterPage),
        );
        expect(page.h, isFalse);
        expect(find.text('Restart required'), findsNothing);
      },
    );

    testWidgets(
      're-selecting active Adapt on landscape row opens SettingCrossAdpaterPage(h: true) directly without restart toast',
      (WidgetTester tester) async {
        userSetting.hCrossAdapt = true;

        await tester.pumpWidget(_wrapApp(SettingQualityPage()));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Landscape columns'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Landscape columns'));
        await tester.pumpAndSettle();

        final adaptMenuItem = find.descendant(
          of: find.byType(MenuItemButton),
          matching: find.text('Adapt'),
        );
        expect(adaptMenuItem, findsOneWidget);

        await tester.tap(adaptMenuItem);
        await tester.pumpAndSettle();

        expect(find.byType(SettingCrossAdpaterPage), findsOneWidget);
        final page = tester.widget<SettingCrossAdpaterPage>(
          find.byType(SettingCrossAdpaterPage),
        );
        expect(page.h, isTrue);
        expect(find.text('Restart required'), findsNothing);
      },
    );
  });

  group('SettingCrossAdpaterPage MD3 slider & theming', () {
    testWidgets(
      'clamps out-of-range widths to [50, 2160], shows slider label & localized summary, persists on onChangeEnd and dispose, and themes preview tiles',
      (WidgetTester tester) async {
        userSetting.crossAdapterWidth = 4096;

        await tester.pumpWidget(
          _wrapApp(
            const SettingCrossAdpaterPage(h: false),
            size: const Size(400, 800),
          ),
        );
        await tester.pumpAndSettle();

        // Clamped to 2160 (not 4096).
        final slider = tester.widget<Slider>(find.byType(Slider));
        expect(slider.min, 50.0);
        expect(slider.max, 2160.0);
        expect(slider.value, 2160.0);
        expect(slider.label, '2160 dp');

        // Localized title and formatted summary (no raw float debug string).
        expect(find.text('Cross Adapter'), findsOneWidget);
        expect(find.textContaining('current:'), findsNothing);
        expect(find.textContaining('Width: 2160 dp'), findsOneWidget);

        // Preview tiles use colorScheme.surfaceContainerHighest and onSurfaceVariant.
        final context = tester.element(find.byType(SettingCrossAdpaterPage));
        final colorScheme = Theme.of(context).colorScheme;
        final tileText = tester.widget<Text>(find.text('0'));
        expect(tileText.style?.color, colorScheme.onSurfaceVariant);

        final tileContainer = tester.widget<Container>(
          find
              .ancestor(of: find.text('0'), matching: find.byType(Container))
              .first,
        );
        final decoration = tileContainer.decoration as BoxDecoration;
        expect(decoration.color, colorScheme.surfaceContainerHighest);

        // Drag slider to trigger onChangeEnd persistence immediately.
        await tester.drag(find.byType(Slider), const Offset(-200, 0));
        await tester.pumpAndSettle();

        final updatedSlider = tester.widget<Slider>(find.byType(Slider));
        expect(updatedSlider.value, lessThan(2160.0));
        expect(updatedSlider.value, greaterThanOrEqualTo(50.0));
        expect(userSetting.crossAdapterWidth, updatedSlider.value.round());
        expect(
          userSetting.prefs.getInt('cross_adapt_width'),
          updatedSlider.value.round(),
        );
      },
    );

    testWidgets('clamps below-minimum width to 50', (WidgetTester tester) async {
      userSetting.hCrossAdapterWidth = 10;

      await tester.pumpWidget(_wrapApp(const SettingCrossAdpaterPage(h: true)));
      await tester.pumpAndSettle();

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.value, 50.0);
      expect(slider.label, '50 dp');
    });
  });

  group('SaveFormatPage MD3 editing & validation', () {
    testWidgets(
      'inserts token chip before focus, exposes AppBar tooltips, and shows inline errorText without listener mutation or illegal text toast',
      (WidgetTester tester) async {
        await tester.pumpWidget(_wrapApp(SaveFormatPage()));
        await tester.pumpAndSettle();

        // AppBar tooltips are present and localized.
        final refreshButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.refresh),
        );
        final saveButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.save),
        );
        expect(refreshButton.tooltip, 'Reset to default');
        expect(saveButton.tooltip, 'Save');

        // Tap 'title' chip BEFORE focusing TextField (selection.end == -1).
        await tester.tap(find.widgetWithText(ActionChip, 'title'));
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, '{illust_id}_p{part}{title}');
        expect(
          textField.controller?.selection.baseOffset,
          '{illust_id}_p{part}{title}'.length,
        );
        expect(textField.focusNode?.hasFocus, isTrue);

        // Enter illegal character '/' -> inline errorText shown, text not mutated, no 'illegal text' toast.
        await tester.enterText(find.byType(TextField), '{illust_id}/{part}');
        await tester.pumpAndSettle();

        expect(textField.controller?.text, '{illust_id}/{part}');
        expect(
          find.text('Filename format cannot contain spaces, /, \\, or :'),
          findsOneWidget,
        );
        expect(find.text('illegal text'), findsNothing);

        // Remove {part} -> inline errorText warns about missing {part}.
        await tester.enterText(find.byType(TextField), '{illust_id}');
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Save format must contain {part}'),
          findsOneWidget,
        );
      },
    );
  });

  group('CopyTextPage MD3 editing & tooltips', () {
    testWidgets(
      'inserts both wrapped and normal token chips before focus and exposes AppBar tooltips',
      (WidgetTester tester) async {
        userSetting.copyInfoText = 'hello';
        await tester.pumpWidget(_wrapApp(const CopyTextPage()));
        await tester.pumpAndSettle();

        final refreshButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.refresh),
        );
        final saveButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.save),
        );
        expect(refreshButton.tooltip, 'Reset to default');
        expect(saveButton.tooltip, 'Save');

        // Tap wrapped token chip before focusing TextField.
        await tester.tap(find.widgetWithText(ActionChip, 'tags'));
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, 'hello{tags}');
        expect(textField.controller?.selection.baseOffset, 'hello{tags}'.length);
        expect(textField.focusNode?.hasFocus, isTrue);

        // Unfocus and tap normal token chip.
        textField.focusNode?.unfocus();
        textField.controller?.selection = const TextSelection.collapsed(
          offset: -1,
        );
        await tester.pumpAndSettle();

        const urlToken = 'https://www.pixiv.net/artworks/{illust_id}';
        await tester.tap(find.widgetWithText(ActionChip, urlToken));
        await tester.pumpAndSettle();

        expect(textField.controller?.text, 'hello{tags}$urlToken');
        expect(
          textField.controller?.selection.baseOffset,
          'hello{tags}$urlToken'.length,
        );
      },
    );
  });

  group('SaveEvalPage MD3 error handling, tooltips, and disable action', () {
    testWidgets(
      'has AppBar tooltip, renders inline error on testEvalName exception and empty result, and separates leaving from disabling script mode',
      (WidgetTester tester) async {
        final evalChannel = BasicMessageChannel<Object?>(
          _jsEvalChannelName,
          JsEvalApi.pigeonChannelCodec,
        );
        var returnEmpty = false;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(evalChannel, (
          message,
        ) async {
          if (returnEmpty) {
            return <Object?>[''];
          }
          return <Object?>['JS_ERROR', 'SyntaxError: unexpected token', null];
        });

        await tester.pumpWidget(
          _wrapApp(
            Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SaveEvalPage(),
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open SaveEvalPage.
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        // AppBar has tooltip on check button and no ambiguous cancel icon.
        final applyButton = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.check),
        );
        expect(applyButton.tooltip, 'Save and enable script');
        expect(find.byIcon(Icons.cancel), findsNothing);

        // Run failing script -> inline error displayed.
        await tester.ensureVisible(find.text('Run and test'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Run and test'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Script evaluation failed:'),
          findsOneWidget,
        );

        // Run script returning empty result -> inline error displayed.
        returnEmpty = true;
        await tester.ensureVisible(find.text('Run and test'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Run and test'));
        await tester.pumpAndSettle();

        expect(
          find.text('Script returned an empty or invalid filename.'),
          findsOneWidget,
        );

        // Leaving via back button keeps script mode enabled (fileNameEval == 1).
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(userSetting.fileNameEval, 1);

        // Re-open and tap explicit 'Disable script mode' button -> sets fileNameEval == 0.
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Disable script mode'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Disable script mode'));
        await tester.pumpAndSettle();

        expect(userSetting.fileNameEval, 0);
        expect(find.byType(SaveEvalPage), findsNothing);
      },
    );
  });
}
