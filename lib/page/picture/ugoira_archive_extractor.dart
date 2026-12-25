/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

final RegExp _windowsDrivePrefixPattern = RegExp(r'^[a-zA-Z]:');

/// Decodes a ugoira ZIP archive from [bytes] and extracts its regular file and
/// directory entries into [destDir].
///
/// Throws a [FormatException] before writing any files if any entry is a
/// symbolic/hard link, uses an empty/absolute/drive-prefixed path, contains
/// parent-directory (`..`) segments, or resolves outside [destDir].
void extractUgoiraArchive(List<int> bytes, Directory destDir) {
  final archive = ZipDecoder().decodeBytes(bytes);
  if (archive.isEmpty) {
    throw const FormatException('Empty or invalid ugoira ZIP archive');
  }
  final canonicalDestDir = p.canonicalize(destDir.path);
  final validatedEntries = <({ArchiveFile entry, String targetPath})>[];

  for (final file in archive) {
    if (file.isSymbolicLink ||
        file.symbolicLink != null ||
        file.isHardLink ||
        (file.mode & 0xf000) == 0xa000) {
      throw FormatException(
        'Refusing to extract symbolic or hard link entry: "${file.name}"',
      );
    }

    final rawName = file.name;
    if (rawName.isEmpty || rawName.contains('\x00')) {
      throw FormatException('Invalid archive entry name: "$rawName"');
    }

    final normalizedSlashes = rawName.replaceAll('\\', '/');
    if (normalizedSlashes.startsWith('/') ||
        _windowsDrivePrefixPattern.hasMatch(normalizedSlashes)) {
      throw FormatException(
        'Refusing to extract absolute or drive-prefixed entry: "$rawName"',
      );
    }

    final segments = normalizedSlashes.split('/');
    if (segments.any((segment) => segment == '..')) {
      throw FormatException(
        'Refusing to extract path traversal entry: "$rawName"',
      );
    }

    final relativePosixPath = p.posix.normalize(normalizedSlashes);
    final relativePath = p.joinAll(p.posix.split(relativePosixPath));
    final targetPath = p.normalize(p.join(canonicalDestDir, relativePath));

    if (targetPath == canonicalDestDir) {
      if (!file.isFile) {
        continue;
      }
      throw FormatException(
        'Refusing to extract file entry resolving to destination root: "$rawName"',
      );
    }

    if (!p.isWithin(canonicalDestDir, targetPath)) {
      throw FormatException(
        'Refusing to extract entry outside destination directory: "$rawName"',
      );
    }

    validatedEntries.add((entry: file, targetPath: targetPath));
  }

  destDir.createSync(recursive: true);

  for (final item in validatedEntries) {
    if (item.entry.isFile) {
      final data = item.entry.content;
      File(item.targetPath)
        ..createSync(recursive: true)
        ..writeAsBytesSync(data);
    } else {
      Directory(item.targetPath).createSync(recursive: true);
    }
  }
}
