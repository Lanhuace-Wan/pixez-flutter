import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/page/picture/ugoira_archive_extractor.dart';

List<int> _encodeArchive(List<ArchiveFile> files) {
  final archive = Archive();
  for (final file in files) {
    archive.addFile(file);
  }
  return ZipEncoder().encode(archive);
}

/// Encodes a single-entry ZIP archive while preserving raw filename bytes
/// verbatim (since [ZipEncoder] normalizes `\` to `/` when writing headers).
List<int> _encodeArchiveWithRawName(String rawName, List<int> content) {
  final normalizedName = rawName.replaceAll('\\', '/');
  final encoded = _encodeArchive([
    ArchiveFile.noCompress(normalizedName, content.length, content),
  ]).toList();
  if (normalizedName == rawName) {
    return encoded;
  }
  final fromBytes = utf8.encode(normalizedName);
  final toBytes = utf8.encode(rawName);
  for (var i = 0; i <= encoded.length - fromBytes.length; i++) {
    var matched = true;
    for (var j = 0; j < fromBytes.length; j++) {
      if (encoded[i + j] != fromBytes[j]) {
        matched = false;
        break;
      }
    }
    if (matched) {
      for (var j = 0; j < toBytes.length; j++) {
        encoded[i + j] = toBytes[j];
      }
    }
  }
  return encoded;
}

void main() {
  late Directory tempRoot;
  late Directory destDir;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('ugoira_extract_test_');
    destDir = Directory(p.join(tempRoot.path, '12345'));
  });

  tearDown(() async {
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('extracts valid flat ugoira frame archive', () {
    final zipBytes = _encodeArchive([
      ArchiveFile.bytes('000000.jpg', utf8.encode('frame0')),
      ArchiveFile.bytes('000001.jpg', utf8.encode('frame1')),
      ArchiveFile.bytes('frame..02.jpg', utf8.encode('frame2')),
    ]);

    extractUgoiraArchive(zipBytes, destDir);

    expect(
      File(p.join(destDir.path, '000000.jpg')).readAsStringSync(),
      'frame0',
    );
    expect(
      File(p.join(destDir.path, '000001.jpg')).readAsStringSync(),
      'frame1',
    );
    expect(
      File(p.join(destDir.path, 'frame..02.jpg')).readAsStringSync(),
      'frame2',
    );
  });

  test('handles root dot directory and nested subdirectories safely', () {
    final zipBytes = _encodeArchive([
      ArchiveFile.directory('./'),
      ArchiveFile.directory('frames/'),
      ArchiveFile.bytes('frames/000000.jpg', utf8.encode('nested')),
    ]);

    extractUgoiraArchive(zipBytes, destDir);

    expect(Directory(p.join(destDir.path, 'frames')).existsSync(), isTrue);
    expect(
      File(p.join(destDir.path, 'frames', '000000.jpg')).readAsStringSync(),
      'nested',
    );
  });

  test('rejects parent-directory traversal entries', () {
    final escapeFile = File(p.join(tempRoot.path, 'escape.txt'));

    for (final entryName in ['../escape.txt', 'sub/../../escape.txt']) {
      final zipBytes = _encodeArchive([
        ArchiveFile.bytes(entryName, utf8.encode('pwned')),
      ]);

      expect(
        () => extractUgoiraArchive(zipBytes, destDir),
        throwsFormatException,
        reason: 'Expected traversal entry "$entryName" to be rejected',
      );
      expect(escapeFile.existsSync(), isFalse);
      expect(destDir.existsSync(), isFalse);
    }
  });

  test('rejects Windows backslash traversal entries', () {
    final escapeFile = File(p.join(tempRoot.path, 'escape.txt'));

    for (final entryName in [r'..\escape.txt', r'sub\..\..\escape.txt']) {
      final zipBytes = _encodeArchiveWithRawName(
        entryName,
        utf8.encode('pwned'),
      );
      expect(ZipDecoder().decodeBytes(zipBytes).single.name, entryName);

      expect(
        () => extractUgoiraArchive(zipBytes, destDir),
        throwsFormatException,
        reason:
            'Expected backslash traversal entry "$entryName" to be rejected',
      );
      expect(escapeFile.existsSync(), isFalse);
      expect(destDir.existsSync(), isFalse);
    }
  });

  test('rejects absolute and Windows drive-prefixed entry paths', () {
    for (final entryName in [
      '/tmp/escape.txt',
      r'\escape.txt',
      'C:/escape.txt',
      r'C:\escape.txt',
      'C:escape.txt',
    ]) {
      final zipBytes = _encodeArchiveWithRawName(
        entryName,
        utf8.encode('pwned'),
      );
      expect(ZipDecoder().decodeBytes(zipBytes).single.name, entryName);

      expect(
        () => extractUgoiraArchive(zipBytes, destDir),
        throwsFormatException,
        reason: 'Expected absolute/drive entry "$entryName" to be rejected',
      );
      expect(destDir.existsSync(), isFalse);
    }
  });

  test('rejects symbolic link entries', () {
    final zipBytes = _encodeArchive([
      ArchiveFile.symlink('000000.jpg', '../escape.txt'),
    ]);

    expect(
      () => extractUgoiraArchive(zipBytes, destDir),
      throwsFormatException,
    );
    expect(destDir.existsSync(), isFalse);
  });

  test('rejects empty entry names', () {
    final zipBytes = _encodeArchive([
      ArchiveFile.bytes('', utf8.encode('empty-name')),
    ]);

    expect(
      () => extractUgoiraArchive(zipBytes, destDir),
      throwsFormatException,
    );
    expect(destDir.existsSync(), isFalse);
  });

  test('writes nothing when a valid entry precedes a malicious entry', () {
    final escapeFile = File(p.join(tempRoot.path, 'escape.txt'));
    final zipBytes = _encodeArchive([
      ArchiveFile.bytes('000000.jpg', utf8.encode('frame0')),
      ArchiveFile.bytes('../escape.txt', utf8.encode('pwned')),
    ]);

    expect(
      () => extractUgoiraArchive(zipBytes, destDir),
      throwsFormatException,
    );
    expect(escapeFile.existsSync(), isFalse);
    expect(destDir.existsSync(), isFalse);
  });
}
