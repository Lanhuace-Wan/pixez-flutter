import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Tags;
import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez_document/pixez_document.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MetadataHttpClientAdapter implements HttpClientAdapter {
  _MetadataHttpClientAdapter(this.zipUrlBuilder);

  final String Function(int illustId) zipUrlBuilder;
  int metadataRequestCount = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    metadataRequestCount++;
    final illustId =
        int.tryParse('${options.queryParameters['illust_id'] ?? ''}') ?? 0;
    final body = {
      'ugoira_metadata': {
        'zip_urls': {'medium': zipUrlBuilder(illustId)},
        'frames': [
          {'file': '000000.jpg', 'delay': 50},
          {'file': '000001.jpg', 'delay': 50},
          {'file': '000002.jpg', 'delay': 50},
        ],
      },
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

Illusts _sampleIllust(int id) {
  return Illusts(
    id: id,
    title: 'Sample Ugoira',
    type: 'ugoira',
    imageUrls: ImageUrls(
      squareMedium: 'https://example.com/sq.jpg',
      medium: 'https://example.com/med.jpg',
      large: 'https://example.com/large.jpg',
    ),
    caption: '',
    restrict: 0,
    user: User(
      id: 42,
      name: 'Artist',
      account: 'artist',
      profileImageUrls: ProfileImageUrls(
        medium: 'https://example.com/user.jpg',
      ),
      isFollowed: false,
    ),
    tags: [],
    tools: [],
    createDate: '2026-01-01T12:00:00+09:00',
    pageCount: 1,
    width: 400,
    height: 400,
    sanityLevel: 2,
    xRestrict: 0,
    series: null,
    metaSinglePage: MetaSinglePage(
      originalImageUrl: 'https://example.com/orig.jpg',
    ),
    metaPages: [],
    totalView: 100,
    totalBookmarks: 10,
    isBookmarked: false,
    visible: true,
    isMuted: false,
    illustAIType: 1,
    totalComments: 0,
  );
}

Uint8List _encodeZip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final entry in files.entries) {
    archive.addFile(ArchiveFile(entry.key, entry.value.length, entry.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

Uint8List _buildSyntheticUgoiraZip({
  int frameCount = 100,
  int frameBytes = 50 * 1024,
}) {
  final archive = Archive();
  final rng = Random(42);
  for (var i = 0; i < frameCount; i++) {
    final name = '${i.toString().padLeft(6, '0')}.jpg';
    final data = Uint8List(frameBytes);
    for (var j = 0; j < frameBytes; j++) {
      data[j] = (j % 4 == 0) ? rng.nextInt(256) : ((i + j) & 0xFF);
    }
    archive.addFile(ArchiveFile(name, data.length, data));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late Dio originalHttpClient;
  HttpOverrides? originalHttpOverrides;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
    userSetting.networkMode = NetworkMode.standard;
    originalHttpClient = apiClient.httpClient;
    originalHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
  });

  tearDownAll(() {
    HttpOverrides.global = originalHttpOverrides;
  });

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('pixez_ugoira_store_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDown(() {
    apiClient.httpClient = originalHttpClient;
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('UgoiraStore.unZip', () {
    test('extracts multi-frame ZIP in background isolate and sorts drawPool', () async {
      const id = 10001;
      final frames = <String, List<int>>{
        '000003.jpg': [3, 3, 3, 3],
        '000001.jpg': [1, 1, 1],
        '000000.jpg': [0, 0],
        '000004.jpg': [4, 4, 4, 4, 4],
        '000002.jpg': [2, 2, 2, 2],
      };
      final zipFile = File('${tempDir.path}/$id.zip')
        ..writeAsBytesSync(_encodeZip(frames));

      final store = UgoiraStore(id);
      await store.unZip();

      expect(store.status, UgoiraStatus.play);
      expect(store.drawPool, hasLength(5));
      expect(store.drawPool.every((e) => e is File), isTrue);

      final names = store.drawPool
          .map((e) => e.uri.pathSegments.last)
          .toList(growable: false);
      expect(names, [
        '000000.jpg',
        '000001.jpg',
        '000002.jpg',
        '000003.jpg',
        '000004.jpg',
      ]);

      for (final entity in store.drawPool) {
        final name = entity.uri.pathSegments.last;
        expect(await (entity as File).readAsBytes(), frames[name]);
      }
      expect(await zipFile.exists(), isTrue);
    });

    test('cleans up corrupt ZIP and extracted folder on decode error', () async {
      const id = 10002;
      final zipFile = File('${tempDir.path}/$id.zip')
        ..writeAsBytesSync(utf8.encode('not-a-valid-zip-archive'));
      final staleDir = Directory('${tempDir.path}/$id')
        ..createSync(recursive: true);
      File('${staleDir.path}/stale.jpg').writeAsBytesSync([1, 2, 3]);

      final store = UgoiraStore(id);
      await store.unZip();

      expect(store.status, UgoiraStatus.pre);
      expect(await zipFile.exists(), isFalse);
      expect(await staleDir.exists(), isFalse);
    });

    test(
      'rejects path traversal ZIP entry in isolate and cleans up asynchronously',
      () async {
        const id = 10004;
        final escapeFile = File('${tempDir.path}/escape.txt');
        final zipFile = File('${tempDir.path}/$id.zip')
          ..writeAsBytesSync(
            _encodeZip({
              '000000.jpg': [1, 2, 3],
              '../escape.txt': utf8.encode('pwned'),
            }),
          );

        final store = UgoiraStore(id);
        await store.unZip();

        expect(store.status, UgoiraStatus.pre);
        expect(await escapeFile.exists(), isFalse);
        expect(await zipFile.exists(), isFalse);
        expect(await Directory('${tempDir.path}/$id').exists(), isFalse);
      },
    );

    test(
      'keeps UI isolate event loop responsive during 100-frame ZIP extraction',
      () async {
        const id = 10003;
        final zipBytes = _buildSyntheticUgoiraZip(
          frameCount: 100,
          frameBytes: 50 * 1024,
        );
        File('${tempDir.path}/$id.zip').writeAsBytesSync(zipBytes);

        var ticks = 0;
        final timer = Timer.periodic(
          const Duration(milliseconds: 5),
          (_) => ticks++,
        );

        final store = UgoiraStore(id);
        try {
          await store.unZip();
        } finally {
          timer.cancel();
        }

        expect(store.status, UgoiraStatus.play);
        expect(store.drawPool, hasLength(100));
        expect(ticks, greaterThan(0));
      },
    );
  });

  group('UgoiraStore.downloadAndUnzip', () {
    test('cleans up partial files and resets status on download error', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((request) {
        request.response.statusCode = HttpStatus.internalServerError;
        request.response.write('server failure');
        request.response.close();
      });

      apiClient.httpClient = Dio()
        ..httpClientAdapter = _MetadataHttpClientAdapter(
          (id) => 'http://127.0.0.1:${server.port}/$id.zip',
        );

      const id = 20001;
      final staleDir = Directory('${tempDir.path}/$id')
        ..createSync(recursive: true);
      File('${staleDir.path}/partial.jpg').writeAsBytesSync([9, 9]);

      final store = UgoiraStore(id);
      await store.downloadAndUnzip();

      expect(store.status, UgoiraStatus.pre);
      expect(await File('${tempDir.path}/$id.zip').exists(), isFalse);
      expect(await staleDir.exists(), isFalse);
    });

    test(
      'handles unknown Content-Length without invalid progress and extracts after download completes',
      () async {
        final zipBytes = _encodeZip({
          '000000.jpg': List<int>.filled(4096, 10),
          '000001.jpg': List<int>.filled(4096, 20),
          '000002.jpg': List<int>.filled(4096, 30),
        });

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        server.listen((request) async {
          request.response.statusCode = HttpStatus.ok;
          // Omit Content-Length and force chunked transfer encoding so Dio
          // passes total == -1 to onReceiveProgress.
          request.response.contentLength = -1;
          request.response.headers.chunkedTransferEncoding = true;

          const chunkSize = 1024;
          for (var offset = 0; offset < zipBytes.length; offset += chunkSize) {
            final end = min(offset + chunkSize, zipBytes.length);
            request.response.add(zipBytes.sublist(offset, end));
            await request.response.flush();
            await Future<void>.delayed(const Duration(milliseconds: 5));
          }
          await request.response.close();
        });

        apiClient.httpClient = Dio()
          ..httpClientAdapter = _MetadataHttpClientAdapter(
            (id) => 'http://127.0.0.1:${server.port}/$id.zip',
          );

        const id = 20002;
        final store = UgoiraStore(id);
        final observedRatios = <double>[];
        final disposeReaction = autorun((_) {
          final ratio = store.count / store.total;
          observedRatios.add(ratio);
          expect(store.total, greaterThan(0));
          expect(ratio.isFinite, isTrue);
          expect(ratio, inInclusiveRange(0.0, 1.0));
        });
        addTearDown(disposeReaction);

        await store.downloadAndUnzip();

        expect(store.status, UgoiraStatus.play);
        expect(store.drawPool, hasLength(3));
        expect(observedRatios, isNotEmpty);
      },
    );

    test('ignores duplicate downloadAndUnzip calls while in progress', () async {
      final zipBytes = _encodeZip({
        '000000.jpg': [1, 2, 3],
        '000001.jpg': [4, 5, 6],
      });

      var downloadRequestCount = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      server.listen((request) async {
        downloadRequestCount++;
        await Future<void>.delayed(const Duration(milliseconds: 50));
        request.response.statusCode = HttpStatus.ok;
        request.response.contentLength = zipBytes.length;
        request.response.add(zipBytes);
        await request.response.close();
      });

      final adapter = _MetadataHttpClientAdapter(
        (id) => 'http://127.0.0.1:${server.port}/$id.zip',
      );
      apiClient.httpClient = Dio()..httpClientAdapter = adapter;

      const id = 20003;
      final store = UgoiraStore(id);
      final first = store.downloadAndUnzip();
      final second = store.downloadAndUnzip();
      await Future.wait([first, second]);

      expect(adapter.metadataRequestCount, 1);
      expect(downloadRequestCount, 1);
      expect(store.status, UgoiraStatus.play);
      expect(store.drawPool, hasLength(2));
    });
  });

  group('UgoiraStore.export', () {
    const saveChannel = 'dev.flutter.pigeon.pixez_document.DocumentApi.save';

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(saveChannel, null);
    });

    testWidgets('reads ZIP asynchronously and saves exact bytes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: Toaster.messengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      Uint8List? savedBytes;
      String? savedName;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(saveChannel, (ByteData? message) async {
            final decoded =
                DocumentApi.pigeonChannelCodec.decodeMessage(message)
                    as List<Object?>;
            savedBytes = decoded[0] as Uint8List;
            savedName = decoded[1] as String;
            return DocumentApi.pigeonChannelCodec.encodeMessage(<Object?>[
              true,
            ]);
          });

      const id = 30001;
      final expectedBytes = _encodeZip({
        '000000.jpg': [7, 8, 9, 10],
        '000001.jpg': [11, 12, 13, 14],
      });
      File('${tempDir.path}/$id.zip').writeAsBytesSync(expectedBytes);

      final store = UgoiraStore(id);
      await tester.runAsync(() async {
        await store.export(_sampleIllust(id));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(savedBytes, equals(expectedBytes));
      expect(savedName, isNotNull);
      expect(savedName, endsWith('.zip'));
      expect(find.text('export success'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('shows missing-file toast when ZIP has not been downloaded', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: Toaster.messengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      var saveCalled = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler(saveChannel, (ByteData? message) async {
            saveCalled = true;
            return DocumentApi.pigeonChannelCodec.encodeMessage(<Object?>[
              true,
            ]);
          });

      const id = 30002;
      final store = UgoiraStore(id);
      await tester.runAsync(() async {
        await store.export(_sampleIllust(id));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(saveCalled, isFalse);
      expect(
        find.text('zip file not found, please download first'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 3));
    });
  });
}
