import 'dart:convert';

import 'package:bot_toast/bot_toast.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/page/hello/setting/save_eval_page.dart'
    as fluent_eval;
import 'package:pixez/main.dart';
import 'package:pixez/page/hello/setting/save_eval_clipboard.dart';
import 'package:pixez/page/hello/setting/save_eval_page.dart' as material_eval;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez_js_eval/pixez_js_eval.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _jsEvalChannelName = 'dev.flutter.pigeon.pixez_js_eval.JsEvalApi.eval';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clipboardText;
  final evalCalls = <List<Object?>>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    userSetting.nameEval = null;
    clipboardText = null;
    evalCalls.clear();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': clipboardText};
      }
      return null;
    });

    final evalChannel = BasicMessageChannel<Object?>(
      _jsEvalChannelName,
      JsEvalApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(evalChannel, (message) async {
      final args = message as List<Object?>;
      evalCalls.add(args);
      return <Object?>['100000_p1.png'];
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    final evalChannel = BasicMessageChannel<Object?>(
      _jsEvalChannelName,
      JsEvalApi.pigeonChannelCodec,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(evalChannel, null);
  });

  group('decodeClipboardScript', () {
    test('decodes valid base64 UTF-8 pixez:// script links', () {
      const script =
          'function eval(illust, index, mime) { return illust.id + "_作品." + mime; }';
      final encoded = base64Encode(utf8.encode(script));
      final uri = Uri(
        scheme: 'pixez',
        host: 'script',
        queryParameters: {'code': encoded},
      ).toString();

      final result = decodeClipboardScript(uri);
      expect(result.status, ClipboardScriptStatus.loaded);
      expect(result.script, script);
      expect(result.errorMessage, isNull);
    });

    test('returns invalid for malformed base64 without throwing', () {
      final result = decodeClipboardScript('pixez://script?code=%%%not-base64');
      expect(result.status, ClipboardScriptStatus.invalid);
      expect(result.script, isNull);
      expect(result.errorMessage, isNotNull);
    });

    test('returns invalid for non-UTF-8 byte payloads without throwing', () {
      final nonUtf8Base64 = base64Encode(Uint8List.fromList([0xFF, 0xFE, 0xFD]));
      final uri = Uri(
        scheme: 'pixez',
        host: 'script',
        queryParameters: {'code': nonUtf8Base64},
      ).toString();

      final result = decodeClipboardScript(uri);
      expect(result.status, ClipboardScriptStatus.invalid);
      expect(result.script, isNull);
      expect(result.errorMessage, isNotNull);
    });

    test('ignores non-pixez clipboard text or missing code parameter', () {
      expect(
        decodeClipboardScript('https://example.com/?code=YWJj').status,
        ClipboardScriptStatus.ignored,
      );
      expect(
        decodeClipboardScript('pixez://script').status,
        ClipboardScriptStatus.ignored,
      );
      expect(
        decodeClipboardScript(null).status,
        ClipboardScriptStatus.ignored,
      );
    });
  });

  group('Material SaveEvalPage', () {
    Widget buildMaterialApp(Widget home) {
      return MaterialApp(
        locale: const Locale('en', 'US'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: BotToastInit(),
        navigatorObservers: [BotToastNavigatorObserver()],
        home: home,
      );
    }

    testWidgets(
      'Read script from scheme loads script into editor without calling testEvalName',
      (WidgetTester tester) async {
        const script =
            'function eval(illust, index, mime) { return "safe_" + illust.id + "." + mime; }';
        clipboardText = Uri(
          scheme: 'pixez',
          host: 'script',
          queryParameters: {'code': base64Encode(utf8.encode(script))},
        ).toString();

        await tester.pumpWidget(
          buildMaterialApp(const material_eval.SaveEvalPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Read script from scheme'));
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, script);
        expect(evalCalls, isEmpty);
        expect(find.textContaining('Please review it before tapping'), findsOneWidget);

        // Explicit user tap on "Run and test" executes the reviewed script.
        await tester.tap(find.text('Run and test'));
        await tester.pumpAndSettle();

        expect(evalCalls, hasLength(1));
        expect(evalCalls.single[1], script);
        expect(find.text('100000_p1.png'), findsOneWidget);
      },
    );

    testWidgets(
      'Read script from scheme handles malformed base64 cleanly without executing',
      (WidgetTester tester) async {
        clipboardText = 'pixez://script?code=not!valid!base64';

        await tester.pumpWidget(
          buildMaterialApp(const material_eval.SaveEvalPage(eval: 'initial')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Read script from scheme'));
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.controller?.text, 'initial');
        expect(evalCalls, isEmpty);
        expect(find.textContaining('Invalid script link'), findsOneWidget);
      },
    );
  });

  group('Fluent SaveEvalPage', () {
    Widget buildFluentApp(Widget home) {
      return fluent.FluentApp(
        locale: const Locale('en', 'US'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      );
    }

    testWidgets(
      'Read link from scheme loads script into editor and gates execution behind Run',
      (WidgetTester tester) async {
        const script =
            'function eval(illust, index, mime) { return "fluent_" + illust.id + "." + mime; }';
        clipboardText = Uri(
          scheme: 'pixez',
          host: 'eval',
          queryParameters: {'code': base64Encode(utf8.encode(script))},
        ).toString();

        await tester.pumpWidget(
          buildFluentApp(const fluent_eval.SaveEvalPage()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Read link from scheme'));
        await tester.pumpAndSettle();

        final textBox =
            tester.widget<fluent.TextBox>(find.byType(fluent.TextBox));
        expect(textBox.controller?.text, script);
        expect(evalCalls, isEmpty);
        expect(find.textContaining('Please review it before tapping'), findsOneWidget);

        await tester.tap(find.text('Run'));
        await tester.pumpAndSettle();

        expect(evalCalls, hasLength(1));
        expect(evalCalls.single[1], script);
        expect(find.text('100000_p1.png'), findsOneWidget);
      },
    );
  });
}
