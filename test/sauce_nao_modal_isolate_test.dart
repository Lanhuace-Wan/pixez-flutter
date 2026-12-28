import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/fluent/page/saucenao/sauce_nao_modal.dart'
    as fluent_modal;
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/page/saucenao/sauce_nao_image_compressor.dart';
import 'package:pixez/page/saucenao/sauce_nao_modal.dart' as material_modal;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockAdapter implements HttpClientAdapter {
  Future<ResponseBody> Function(RequestOptions options) handler;

  _MockAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

Widget _wrapMaterial(Widget child) {
  return MaterialApp(
    scaffoldMessengerKey: Toaster.messengerKey,
    theme: ThemeData(useMaterial3: true),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Scaffold(body: child),
  );
}

Widget _wrapFluent(Widget child) {
  return fluent.FluentApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('saucenao_modal_isolate_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    await userSetting.init();
    PixivCacheManager.initialize(apiClient.httpClient);
    apiClient.httpClient.interceptors.clear();
    apiClient.httpClient.httpClientAdapter = _MockAdapter(
      (_) async => ResponseBody.fromString(
        jsonEncode({'illust': null}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('zero synchronous decodeImage or encodeJpg calls remain in the five SauceNAO files', () {
    const files = [
      'lib/page/saucenao/sauce_nao_modal.dart',
      'lib/fluent/page/saucenao/sauce_nao_modal.dart',
      'lib/page/saucenao/sauce_store.dart',
      'lib/page/webview/saucenao_webview_page.dart',
      'lib/page/saucenao/sauce_notifier.dart',
    ];
    for (final path in files) {
      final source = File(path).readAsStringSync();
      expect(
        source,
        isNot(contains('decodeImage(')),
        reason: '$path should not call decodeImage directly',
      );
      expect(
        source,
        isNot(contains('encodeJpg(')),
        reason: '$path should not call encodeJpg directly',
      );
      expect(
        source,
        contains('compressSauceNaoImageToFile'),
        reason: '$path should delegate to shared isolate helper',
      );
    }
  });

  group('Material SauceNaoModal isolate compression & cancellation', () {
    testWidgets(
      'enters loading phase immediately before compression completes and respects Cancel',
      (tester) async {
        final pickedFile = File('${tempDir.path}/mat_pick.jpg');
        final compressedFile = File('${tempDir.path}/mat_compressed.jpg');
        await tester.runAsync(() async {
          await pickedFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
          await compressedFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
        });

        final compressionCompleter = Completer<SauceNaoCompressedImage>();
        var uploadCount = 0;
        final dio = Dio(BaseOptions(baseUrl: 'https://saucenao.com'));
        dio.httpClientAdapter = _MockAdapter((_) async {
          uploadCount++;
          return ResponseBody.fromString(
            jsonEncode({'results': []}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        await tester.pumpWidget(
          _wrapMaterial(
            material_modal.SauceNaoModal(
              dio: dio,
              pickImage: () async => XFile(pickedFile.path),
              compressImage: ({inputPath, inputBytes, required outputPath}) {
                return compressionCompleter.future;
              },
            ),
          ),
        );
        await tester.pump();

        // Tap Upload Picture in idle state.
        await tester.tap(find.byIcon(Icons.add_photo_alternate));
        await tester.pump();

        // Loading phase MUST appear before compression completes.
        expect(find.byType(AppLoadingView), findsOneWidget);
        expect(uploadCount, 0);

        // Tap Cancel while compression is still running.
        await tester.tap(find.text('Cancel'));
        await tester.pump();

        // Complete compression after cancellation -> must NOT upload.
        compressionCompleter.complete(
          SauceNaoCompressedImage(
            path: compressedFile.path,
            originalSize: 100,
            compressedSize: 40,
          ),
        );
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(uploadCount, 0);
      },
    );

    testWidgets('surfaces compression FormatException in AppErrorView', (
      tester,
    ) async {
      final corruptFile = File('${tempDir.path}/mat_corrupt.bin');
      await tester.runAsync(() => corruptFile.writeAsBytes([1, 2, 3, 4]));

      final dio = Dio(BaseOptions(baseUrl: 'https://saucenao.com'));
      await tester.pumpWidget(
        _wrapMaterial(
          material_modal.SauceNaoModal(
            dio: dio,
            pickImage: () async => XFile(corruptFile.path),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.add_photo_alternate));
      for (
        var i = 0;
        i < 40 && find.byType(AppErrorView).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }

      expect(find.byType(AppErrorView), findsOneWidget);
    });
  });

  group('Fluent SauceNaoModal isolate compression & cancellation', () {
    testWidgets(
      'enters loading phase immediately before compression completes and respects Cancel',
      (tester) async {
        final pickedFile = File('${tempDir.path}/fluent_pick.jpg');
        final compressedFile = File('${tempDir.path}/fluent_compressed.jpg');
        await tester.runAsync(() async {
          await pickedFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
          await compressedFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
        });

        final compressionCompleter = Completer<SauceNaoCompressedImage>();
        var uploadCount = 0;
        final dio = Dio(BaseOptions(baseUrl: 'https://saucenao.com'));
        dio.httpClientAdapter = _MockAdapter((_) async {
          uploadCount++;
          return ResponseBody.fromString(
            jsonEncode({'results': []}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        });

        await tester.pumpWidget(
          _wrapFluent(
            fluent_modal.SauceNaoModal(
              dio: dio,
              pickImage: () async => XFile(pickedFile.path),
              compressImage: ({inputPath, inputBytes, required outputPath}) {
                return compressionCompleter.future;
              },
            ),
          ),
        );
        await tester.pump();

        // Tap Upload Picture in idle state.
        await tester.tap(find.byIcon(fluent.FluentIcons.photo2_add));
        await tester.pump();

        // Loading phase MUST appear before compression completes.
        expect(find.byType(fluent.ProgressRing), findsOneWidget);
        expect(uploadCount, 0);

        // Tap Cancel button inside loading view while compression is running.
        await tester.tap(find.text('Cancel').first);
        await tester.pump();

        // Complete compression after cancellation -> must NOT upload.
        compressionCompleter.complete(
          SauceNaoCompressedImage(
            path: compressedFile.path,
            originalSize: 100,
            compressedSize: 40,
          ),
        );
        await tester.runAsync(
          () => Future.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 150));

        expect(uploadCount, 0);
      },
    );

    testWidgets(
      'surfaces compression FormatException in error phase with Retry',
      (tester) async {
        final corruptFile = File('${tempDir.path}/fluent_corrupt.bin');
        await tester.runAsync(() => corruptFile.writeAsBytes([1, 2, 3, 4]));

        final dio = Dio(BaseOptions(baseUrl: 'https://saucenao.com'));
        await tester.pumpWidget(
          _wrapFluent(
            fluent_modal.SauceNaoModal(
              dio: dio,
              pickImage: () async => XFile(corruptFile.path),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byIcon(fluent.FluentIcons.photo2_add));
        for (
          var i = 0;
          i < 40 && find.byIcon(fluent.FluentIcons.error).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 150));

        expect(find.byIcon(fluent.FluentIcons.error), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
      },
    );
  });
}
