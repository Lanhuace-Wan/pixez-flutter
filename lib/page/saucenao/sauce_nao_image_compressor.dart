import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const int sauceNaoMaxShortestSide = 720;
const int sauceNaoJpegQuality = 75;

class SauceNaoCompressedImage {
  final String path;
  final int originalSize;
  final int compressedSize;

  const SauceNaoCompressedImage({
    required this.path,
    required this.originalSize,
    required this.compressedSize,
  });
}

typedef SauceNaoImageCompressor = Future<SauceNaoCompressedImage> Function({
  String? inputPath,
  Uint8List? inputBytes,
  required String outputPath,
});

/// Compresses [originImageBytes] on a background isolate to a quality-75 JPEG
/// with the shortest side bounded to 720 px while preserving aspect ratio.
///
/// Throws [FormatException] if [originImageBytes] cannot be decoded as an image.
Future<Uint8List> compressSauceNaoImageBytes(Uint8List originImageBytes) {
  return Isolate.run(() => _compressImageBytesSync(originImageBytes));
}

/// Reads an image from [inputPath] (or uses [inputBytes]), compresses it to a
/// quality-75 JPEG with the shortest side bounded to 720 px, and writes the
/// result to [outputPath], all inside a background isolate.
///
/// Throws [ArgumentError] if neither [inputPath] nor [inputBytes] is provided.
/// Throws [FormatException] if the image bytes cannot be decoded.
Future<SauceNaoCompressedImage> compressSauceNaoImageToFile({
  String? inputPath,
  Uint8List? inputBytes,
  required String outputPath,
}) {
  if (inputBytes == null && (inputPath == null || inputPath.isEmpty)) {
    throw ArgumentError('Either inputPath or inputBytes must be provided.');
  }
  return Isolate.run(
    () => _compressImageToFileSync(
      inputPath: inputPath,
      inputBytes: inputBytes,
      outputPath: outputPath,
    ),
  );
}

SauceNaoCompressedImage _compressImageToFileSync({
  String? inputPath,
  Uint8List? inputBytes,
  required String outputPath,
}) {
  final originBytes = inputBytes ?? File(inputPath!).readAsBytesSync();
  final compressedBytes = _compressImageBytesSync(originBytes);
  File(outputPath).writeAsBytesSync(compressedBytes, flush: true);
  return SauceNaoCompressedImage(
    path: outputPath,
    originalSize: originBytes.length,
    compressedSize: compressedBytes.length,
  );
}

Uint8List _compressImageBytesSync(Uint8List originImageBytes) {
  final originImage = img.decodeImage(originImageBytes);
  if (originImage == null ||
      originImage.width <= 0 ||
      originImage.height <= 0) {
    throw const FormatException(
      'Failed to decode image for SauceNAO reverse image search.',
    );
  }
  final originWidth = originImage.width;
  final originHeight = originImage.height;
  final int newWidth;
  final int newHeight;
  if (originWidth < sauceNaoMaxShortestSide ||
      originHeight < sauceNaoMaxShortestSide) {
    newWidth = originWidth;
    newHeight = originHeight;
  } else if (originWidth > originHeight) {
    newHeight = sauceNaoMaxShortestSide;
    newWidth = originWidth * newHeight ~/ originHeight;
  } else {
    newWidth = sauceNaoMaxShortestSide;
    newHeight = originHeight * newWidth ~/ originWidth;
  }
  final resizedImage = (newWidth == originWidth && newHeight == originHeight)
      ? originImage
      : img.copyResize(originImage, width: newWidth, height: newHeight);
  return img.encodeJpg(resizedImage, quality: sauceNaoJpegQuality);
}
