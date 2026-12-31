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

import 'package:path/path.dart' as p;

final RegExp _illegalSegmentChars = RegExp(r'[/\\:*?>|<"\x00-\x1F\x7F]');
final RegExp _windowsDrivePrefixPattern = RegExp(r'^[a-zA-Z]:');

/// Strips illegal filesystem characters and control characters from a single
/// filename segment. Matches [TimeExts.toLegal].
String sanitizePathSegment(String segment) {
  return segment.replaceAll(_illegalSegmentChars, '');
}

/// Sanitizes a relative save filename (such as output from a custom JS naming
/// script) so it cannot contain path traversal segments (`..`, `.`), leading
/// slashes, backslashes, drive prefixes, or control characters.
///
/// Relative subdirectories (e.g. `artist_123/image.png`) are preserved by
/// splitting on `/` and `\`, dropping unsafe segments, sanitizing each
/// remaining segment with [sanitizePathSegment], and joining with `/`.
///
/// Returns `null` if no safe filename remains.
String? sanitizeSaveFileName(String? rawFileName) {
  if (rawFileName == null || rawFileName.isEmpty) {
    return null;
  }

  final rawSegments = rawFileName.split(RegExp(r'[/\\]'));
  final safeSegments = <String>[];

  for (final rawSegment in rawSegments) {
    if (rawSegment.isEmpty || rawSegment == '.' || rawSegment == '..') {
      continue;
    }
    final cleaned = sanitizePathSegment(rawSegment);
    final trimmed = cleaned.trim();
    if (trimmed.isEmpty || trimmed == '.' || trimmed == '..') {
      continue;
    }
    safeSegments.add(cleaned);
  }

  if (safeSegments.isEmpty) {
    return null;
  }

  return safeSegments.join('/');
}

/// Canonicalizes [targetPath] by normalizing it and resolving symbolic links on
/// the deepest existing ancestor directory.
///
/// Returns `null` if an existing path component is a dangling symbolic link.
String? _canonicalizeWithSymlinks(String targetPath) {
  final normalized = p.normalize(p.absolute(targetPath));
  final pendingSegments = <String>[];
  var current = normalized;

  while (true) {
    final linkType = FileSystemEntity.typeSync(current, followLinks: false);
    if (linkType != FileSystemEntityType.notFound) {
      final resolvedType = FileSystemEntity.typeSync(
        current,
        followLinks: true,
      );
      if (resolvedType == FileSystemEntityType.notFound) {
        // Dangling symlink.
        return null;
      }
      final resolved = File(current).resolveSymbolicLinksSync();
      return pendingSegments.isEmpty
          ? p.normalize(resolved)
          : p.normalize(p.joinAll([resolved, ...pendingSegments.reversed]));
    }

    final parent = p.dirname(current);
    if (parent == current) {
      return normalized;
    }
    pendingSegments.add(p.basename(current));
    current = parent;
  }
}

/// Asynchronously canonicalizes [targetPath] by normalizing it and resolving
/// symbolic links on the deepest existing ancestor directory.
///
/// Returns `null` if an existing path component is a dangling symbolic link.
Future<String?> _canonicalizeWithSymlinksAsync(String targetPath) async {
  final normalized = p.normalize(p.absolute(targetPath));
  final pendingSegments = <String>[];
  var current = normalized;

  while (true) {
    final linkType = await FileSystemEntity.type(current, followLinks: false);
    if (linkType != FileSystemEntityType.notFound) {
      final resolvedType = await FileSystemEntity.type(
        current,
        followLinks: true,
      );
      if (resolvedType == FileSystemEntityType.notFound) {
        // Dangling symlink.
        return null;
      }
      final resolved = await File(current).resolveSymbolicLinks();
      return pendingSegments.isEmpty
          ? p.normalize(resolved)
          : p.normalize(p.joinAll([resolved, ...pendingSegments.reversed]));
    }

    final parent = p.dirname(current);
    if (parent == current) {
      return normalized;
    }
    pendingSegments.add(p.basename(current));
    current = parent;
  }
}

/// Lexically validates [baseDir] and [fileName] and returns the normalized
/// relative POSIX path for [fileName], or `null` if validation fails.
String? _validateRelativePosixPath(String baseDir, String fileName) {
  if (baseDir.isEmpty ||
      fileName.isEmpty ||
      baseDir.contains('\x00') ||
      fileName.contains('\x00')) {
    return null;
  }

  final normalizedSlashes = fileName.replaceAll('\\', '/');
  if (normalizedSlashes.startsWith('/') ||
      _windowsDrivePrefixPattern.hasMatch(normalizedSlashes)) {
    return null;
  }

  final segments = normalizedSlashes.split('/');
  if (segments.any((segment) => segment == '..')) {
    return null;
  }

  final relativePosixPath = p.posix.normalize(normalizedSlashes);
  if (relativePosixPath.isEmpty ||
      relativePosixPath == '.' ||
      relativePosixPath == '..' ||
      relativePosixPath.startsWith('../') ||
      relativePosixPath.startsWith('/')) {
    return null;
  }

  return relativePosixPath;
}

/// Asynchronously canonicalizes [baseDir] by resolving symbolic links on its
/// deepest existing ancestor.
///
/// Returns `null` if [baseDir] is empty, contains a null byte, or resolves
/// through a dangling symbolic link.
Future<String?> canonicalizeBaseDirAsync(String baseDir) async {
  if (baseDir.isEmpty || baseDir.contains('\x00')) {
    return null;
  }
  return _canonicalizeWithSymlinksAsync(baseDir);
}

/// Resolves [fileName] relative to [baseDir] and verifies that the canonical
/// destination stays strictly inside [baseDir].
///
/// Rejects empty inputs, null bytes, absolute or drive-prefixed paths, parent
/// traversal segments (`..`), dangling symlinks, and symlink escapes.
///
/// Returns the canonical destination path, or `null` if validation fails.
String? resolveSafeDestinationPath(String baseDir, String fileName) {
  final relativePosixPath = _validateRelativePosixPath(baseDir, fileName);
  if (relativePosixPath == null) {
    return null;
  }

  final canonicalBase = _canonicalizeWithSymlinks(baseDir);
  if (canonicalBase == null) {
    return null;
  }

  final relativePath = p.joinAll(p.posix.split(relativePosixPath));
  final candidatePath = p.normalize(p.join(canonicalBase, relativePath));
  final canonicalTarget = _canonicalizeWithSymlinks(candidatePath);
  if (canonicalTarget == null) {
    return null;
  }

  if (canonicalTarget == canonicalBase ||
      !p.isWithin(canonicalBase, canonicalTarget)) {
    return null;
  }

  return canonicalTarget;
}

/// Asynchronously resolves [fileName] relative to [baseDir] and verifies that
/// the canonical destination stays strictly inside [baseDir].
///
/// When [canonicalBaseDir] is provided, skips re-canonicalizing [baseDir].
/// Rejects empty inputs, null bytes, absolute or drive-prefixed paths, parent
/// traversal segments (`..`), dangling symlinks, and symlink escapes.
///
/// Returns the canonical destination path, or `null` if validation fails.
Future<String?> resolveSafeDestinationPathAsync(
  String baseDir,
  String fileName, {
  String? canonicalBaseDir,
}) async {
  final relativePosixPath = _validateRelativePosixPath(baseDir, fileName);
  if (relativePosixPath == null) {
    return null;
  }

  final String? canonicalBase;
  if (canonicalBaseDir != null) {
    if (canonicalBaseDir.isEmpty || canonicalBaseDir.contains('\x00')) {
      return null;
    }
    canonicalBase = p.normalize(p.absolute(canonicalBaseDir));
  } else {
    canonicalBase = await _canonicalizeWithSymlinksAsync(baseDir);
  }
  if (canonicalBase == null) {
    return null;
  }

  final relativePath = p.joinAll(p.posix.split(relativePosixPath));
  final candidatePath = p.normalize(p.join(canonicalBase, relativePath));
  final canonicalTarget = await _canonicalizeWithSymlinksAsync(candidatePath);
  if (canonicalTarget == null) {
    return null;
  }

  if (canonicalTarget == canonicalBase ||
      !p.isWithin(canonicalBase, canonicalTarget)) {
    return null;
  }

  return canonicalTarget;
}
