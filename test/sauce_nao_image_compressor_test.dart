import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:pixez/page/saucenao/sauce_nao_image_compressor.dart';

Uint8List _createPngBytes(int width, int height) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y += 16) {
    for (var x = 0; x < width; x += 16) {
      image.setPixelRgba(x, y, (x * 7) % 256, (y * 11) % 256, 180, 255);
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

Uint8List _createJpegBytes(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(64, 128, 192));
  for (var y = 0; y < height; y += 32) {
    for (var x = 0; x < width; x += 32) {
      image.setPixelRgba(x, y, (x * 3) % 256, (y * 5) % 256, 200, 255);
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}

bool _isJpeg(Uint8List bytes) {
  return bytes.length >= 4 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[bytes.length - 2] == 0xFF &&
      bytes[bytes.length - 1] == 0xD9;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('saucenao_compressor_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('compressSauceNaoImageBytes', () {
    test('preserves dimensions when width or height is under 720 px', () async {
      final smallBytes = _createPngBytes(640, 480);
      final compressed = await compressSauceNaoImageBytes(smallBytes);
      expect(_isJpeg(compressed), isTrue);

      final decoded = img.decodeImage(compressed);
      expect(decoded, isNotNull);
      expect(decoded!.width, 640);
      expect(decoded.height, 480);

      final narrowTallBytes = _createPngBytes(500, 1200);
      final compressedTall = await compressSauceNaoImageBytes(narrowTallBytes);
      final decodedTall = img.decodeImage(compressedTall);
      expect(decodedTall, isNotNull);
      expect(decodedTall!.width, 500);
      expect(decodedTall.height, 1200);
    });

    test('scales landscape image shortest side (height) to 720 px', () async {
      final landscapeBytes = _createPngBytes(1920, 1080);
      final compressed = await compressSauceNaoImageBytes(landscapeBytes);
      expect(_isJpeg(compressed), isTrue);

      final decoded = img.decodeImage(compressed);
      expect(decoded, isNotNull);
      expect(decoded!.height, 720);
      expect(decoded.width, 1920 * 720 ~/ 1080);
    });

    test('scales portrait image shortest side (width) to 720 px', () async {
      final portraitBytes = _createPngBytes(1080, 1920);
      final compressed = await compressSauceNaoImageBytes(portraitBytes);
      expect(_isJpeg(compressed), isTrue);

      final decoded = img.decodeImage(compressed);
      expect(decoded, isNotNull);
      expect(decoded!.width, 720);
      expect(decoded.height, 1920 * 720 ~/ 1080);
    });

    test('scales square image >= 720 px to 720x720', () async {
      final squareBytes = _createPngBytes(1000, 1000);
      final compressed = await compressSauceNaoImageBytes(squareBytes);
      expect(_isJpeg(compressed), isTrue);

      final decoded = img.decodeImage(compressed);
      expect(decoded, isNotNull);
      expect(decoded!.width, 720);
      expect(decoded.height, 720);
    });

    test('throws FormatException on corrupt or unsupported bytes', () async {
      final corruptBytes = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      await expectLater(
        compressSauceNaoImageBytes(corruptBytes),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        compressSauceNaoImageBytes(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('compressSauceNaoImageToFile', () {
    test(
      'reads inputPath and writes resized JPEG to outputPath in isolate',
      () async {
        final inputPath = p.join(tempDir.path, 'input_landscape.png');
        final outputPath = p.join(tempDir.path, 'output.jpg');
        final inputBytes = _createPngBytes(1440, 1080);
        await File(inputPath).writeAsBytes(inputBytes);

        final result = await compressSauceNaoImageToFile(
          inputPath: inputPath,
          outputPath: outputPath,
        );

        expect(result.path, outputPath);
        expect(result.originalSize, inputBytes.length);
        expect(result.compressedSize, greaterThan(0));

        final outputBytes = await File(outputPath).readAsBytes();
        expect(outputBytes.length, result.compressedSize);
        expect(_isJpeg(outputBytes), isTrue);

        final decoded = img.decodeImage(outputBytes);
        expect(decoded, isNotNull);
        expect(decoded!.height, 720);
        expect(decoded.width, 1440 * 720 ~/ 1080);
      },
    );

    test(
      'throws ArgumentError when neither inputPath nor inputBytes is given',
      () {
        final outputPath = p.join(tempDir.path, 'output.jpg');
        expect(
          () => compressSauceNaoImageToFile(outputPath: outputPath),
          throwsArgumentError,
        );
      },
    );

    test(
      'throws FormatException when inputPath contains corrupt bytes',
      () async {
        final inputPath = p.join(tempDir.path, 'corrupt.jpg');
        final outputPath = p.join(tempDir.path, 'output.jpg');
        await File(inputPath).writeAsBytes([0x00, 0x11, 0x22, 0x33]);

        await expectLater(
          compressSauceNaoImageToFile(
            inputPath: inputPath,
            outputPath: outputPath,
          ),
          throwsA(isA<FormatException>()),
        );
        expect(File(outputPath).existsSync(), isFalse);
      },
    );

    test('keeps main-isolate event loop blocking under 16 ms for 4K and 12 MP images', () async {
      for (final spec in [
        (name: '4K', width: 3840, height: 2160),
        (name: '12MP', width: 4000, height: 3000),
      ]) {
        final inputPath = p.join(tempDir.path, '${spec.name}.jpg');
        final outputPath = p.join(tempDir.path, '${spec.name}_out.jpg');
        final sourceBytes = _createJpegBytes(spec.width, spec.height);
        await File(inputPath).writeAsBytes(sourceBytes);

        // Measure max main-isolate event loop gap while background isolate
        // reads, decodes, resizes, encodes, and writes the JPEG.
        var maxTickDeltaMs = 0.0;
        var tickCount = 0;
        final sw = Stopwatch()..start();
        var lastTickUs = sw.elapsedMicroseconds;
        final timer = Timer.periodic(const Duration(milliseconds: 2), (_) {
          final nowUs = sw.elapsedMicroseconds;
          final deltaMs = (nowUs - lastTickUs) / 1000.0;
          if (deltaMs > maxTickDeltaMs) {
            maxTickDeltaMs = deltaMs;
          }
          lastTickUs = nowUs;
          tickCount++;
        });

        final syncInvokeSw = Stopwatch()..start();
        final future = compressSauceNaoImageToFile(
          inputPath: inputPath,
          outputPath: outputPath,
        );
        syncInvokeSw.stop();

        final result = await future;
        timer.cancel();
        sw.stop();

        final decoded = img.decodeImage(await File(outputPath).readAsBytes());
        expect(decoded, isNotNull);
        expect(decoded!.height, 720);
        expect(decoded.width, spec.width * 720 ~/ spec.height);
        expect(result.compressedSize, greaterThan(0));

        // Synchronous call overhead on main isolate must stay well below 16 ms.
        expect(
          syncInvokeSw.elapsedMilliseconds,
          lessThan(16),
          reason:
              '${spec.name} sync dispatch took ${syncInvokeSw.elapsedMilliseconds} ms',
        );
        // Main-isolate event loop must keep ticking while the isolate runs.
        expect(
          tickCount,
          greaterThan(0),
          reason:
              '${spec.name} compression should yield to main isolate event loop',
        );
        expect(
          maxTickDeltaMs,
          lessThan(16.0),
          reason:
              '${spec.name} max main-isolate stall was ${maxTickDeltaMs.toStringAsFixed(2)} ms',
        );
      }
    });
  });
}
