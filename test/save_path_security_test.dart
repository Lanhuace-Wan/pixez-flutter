import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/store/save_path_utils.dart';

void main() {
  group('sanitizeSaveFileName', () {
    test('preserves normal filenames and safe relative subdirectories', () {
      expect(sanitizeSaveFileName('12345_p0.jpg'), '12345_p0.jpg');
      expect(sanitizeSaveFileName('frame..02.jpg'), 'frame..02.jpg');
      expect(
        sanitizeSaveFileName('artist_123/12345_p0.png'),
        'artist_123/12345_p0.png',
      );
      expect(
        sanitizeSaveFileName('sanity/12345_p0.png'),
        'sanity/12345_p0.png',
      );
      expect(
        sanitizeSaveFileName('my folder/my artwork (1).png'),
        'my folder/my artwork (1).png',
      );
    });

    test('strips traversal segments, leading slashes, backslashes, and control chars', () {
      expect(
        sanitizeSaveFileName('../pixez_traversal_marker.png'),
        'pixez_traversal_marker.png',
      );
      expect(sanitizeSaveFileName('/etc/marker.png'), 'etc/marker.png');
      expect(
        sanitizeSaveFileName('subdir/../../marker.png'),
        'subdir/marker.png',
      );
      expect(
        sanitizeSaveFileName(r'..\databases\account.db'),
        'databases/account.db',
      );
      expect(
        sanitizeSaveFileName('../databases/account.db'),
        'databases/account.db',
      );
      expect(
        sanitizeSaveFileName('artist/.\x00./image\x00.png'),
        'artist/image.png',
      );
      expect(
        sanitizeSaveFileName(r'C:\Users\victim\evil.png'),
        'C/Users/victim/evil.png',
      );

      for (final raw in [
        '../pixez_traversal_marker.png',
        '/etc/marker.png',
        'subdir/../../marker.png',
        r'..\..\evil.png',
        'foo/\x00bar/baz.png',
      ]) {
        final sanitized = sanitizeSaveFileName(raw)!;
        expect(sanitized.startsWith('/'), isFalse);
        expect(sanitized.contains('\\'), isFalse);
        expect(sanitized.contains('\x00'), isFalse);
        expect(sanitized.split('/').contains('..'), isFalse);
        expect(sanitized.split('/').contains('.'), isFalse);
      }
    });

    test('returns null when no safe filename remains', () {
      expect(sanitizeSaveFileName(null), isNull);
      expect(sanitizeSaveFileName(''), isNull);
      expect(sanitizeSaveFileName('.'), isNull);
      expect(sanitizeSaveFileName('..'), isNull);
      expect(sanitizeSaveFileName('../..'), isNull);
      expect(sanitizeSaveFileName('/'), isNull);
      expect(sanitizeSaveFileName(r'\\'), isNull);
      expect(sanitizeSaveFileName('.\x00.'), isNull);
      expect(sanitizeSaveFileName('   /  .. / . '), isNull);
    });
  });

  group('resolveSafeDestinationPath', () {
    late Directory tempRoot;
    late Directory baseDir;
    late Directory outsideDir;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('pixez_save_boundary_');
      baseDir = Directory(p.join(tempRoot.path, 'pixez'))..createSync();
      outsideDir = Directory(p.join(tempRoot.path, 'pixez_evil'))..createSync();
    });

    tearDown(() async {
      if (tempRoot.existsSync()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test(
      'accepts normal filenames and singleFolder / sanity subdirectories',
      () {
        final canonicalBase = baseDir.resolveSymbolicLinksSync();

        final flat = resolveSafeDestinationPath(baseDir.path, '12345_p0.jpg');
        expect(flat, p.join(canonicalBase, '12345_p0.jpg'));

        final singleFolder = resolveSafeDestinationPath(
          baseDir.path,
          'artist_123/12345_p0.png',
        );
        expect(
          singleFolder,
          p.join(canonicalBase, 'artist_123', '12345_p0.png'),
        );

        final sanityFolder = resolveSafeDestinationPath(
          baseDir.path,
          'sanity/12345_p0.png',
        );
        expect(sanityFolder, p.join(canonicalBase, 'sanity', '12345_p0.png'));
      },
    );

    test(
      'rejects traversal, absolute, drive-prefixed, and null-byte paths',
      () {
        final maliciousInputs = [
          '',
          '.',
          '..',
          '../pixez_traversal_marker.png',
          '/etc/marker.png',
          'subdir/../../marker.png',
          r'..\pixez_traversal_marker.png',
          r'subdir\..\..\marker.png',
          '../pixez_evil/marker.png',
          r'C:\Windows\marker.png',
          'valid\x00.png',
        ];

        for (final input in maliciousInputs) {
          expect(
            resolveSafeDestinationPath(baseDir.path, input),
            isNull,
            reason: 'Expected "$input" to be rejected',
          );
        }
      },
    );

    test('rejects symlink escapes and dangling symlinks', () {
      final escapingLink = Link(p.join(baseDir.path, 'escape_dir'));
      escapingLink.createSync(outsideDir.path);

      expect(
        resolveSafeDestinationPath(baseDir.path, 'escape_dir/marker.png'),
        isNull,
      );

      final danglingLink = Link(p.join(baseDir.path, 'dangling.png'));
      danglingLink.createSync(p.join(outsideDir.path, 'nonexistent.png'));

      expect(resolveSafeDestinationPath(baseDir.path, 'dangling.png'), isNull);
    });
  });

  group('resolveSafeDestinationPathAsync', () {
    late Directory tempRoot;
    late Directory baseDir;
    late Directory outsideDir;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp(
        'pixez_save_boundary_async_',
      );
      baseDir = await Directory(p.join(tempRoot.path, 'pixez')).create();
      outsideDir = await Directory(p.join(tempRoot.path, 'pixez_evil'))
          .create();
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test(
      'accepts normal filenames and singleFolder / sanity subdirectories',
      () async {
        final canonicalBase = await baseDir.resolveSymbolicLinks();

        final flat = await resolveSafeDestinationPathAsync(
          baseDir.path,
          '12345_p0.jpg',
        );
        expect(flat, p.join(canonicalBase, '12345_p0.jpg'));

        final singleFolder = await resolveSafeDestinationPathAsync(
          baseDir.path,
          'artist_123/12345_p0.png',
        );
        expect(
          singleFolder,
          p.join(canonicalBase, 'artist_123', '12345_p0.png'),
        );

        final sanityFolder = await resolveSafeDestinationPathAsync(
          baseDir.path,
          'sanity/12345_p0.png',
        );
        expect(sanityFolder, p.join(canonicalBase, 'sanity', '12345_p0.png'));
      },
    );

    test(
      'rejects traversal, absolute, drive-prefixed, and null-byte paths',
      () async {
        final maliciousInputs = [
          '',
          '.',
          '..',
          '../pixez_traversal_marker.png',
          '/etc/marker.png',
          'subdir/../../marker.png',
          r'..\pixez_traversal_marker.png',
          r'subdir\..\..\marker.png',
          '../pixez_evil/marker.png',
          r'C:\Windows\marker.png',
          'valid\x00.png',
        ];

        for (final input in maliciousInputs) {
          expect(
            await resolveSafeDestinationPathAsync(baseDir.path, input),
            isNull,
            reason: 'Expected "$input" to be rejected',
          );
        }
      },
    );

    test('rejects symlink escapes and dangling symlinks', () async {
      final escapingLink = Link(p.join(baseDir.path, 'escape_dir'));
      await escapingLink.create(outsideDir.path);

      expect(
        await resolveSafeDestinationPathAsync(
          baseDir.path,
          'escape_dir/marker.png',
        ),
        isNull,
      );

      final danglingLink = Link(p.join(baseDir.path, 'dangling.png'));
      await danglingLink.create(p.join(outsideDir.path, 'nonexistent.png'));

      expect(
        await resolveSafeDestinationPathAsync(baseDir.path, 'dangling.png'),
        isNull,
      );
    });

    test(
      'reuses cached canonicalBaseDir and enforces same security checks',
      () async {
        final canonicalBase = await canonicalizeBaseDirAsync(baseDir.path);
        expect(canonicalBase, equals(await baseDir.resolveSymbolicLinks()));

        final nested = await resolveSafeDestinationPathAsync(
          baseDir.path,
          'artist_123/nested/12345_p0.png',
          canonicalBaseDir: canonicalBase,
        );
        expect(
          nested,
          p.join(canonicalBase!, 'artist_123', 'nested', '12345_p0.png'),
        );

        expect(
          await resolveSafeDestinationPathAsync(
            baseDir.path,
            '../pixez_evil/marker.png',
            canonicalBaseDir: canonicalBase,
          ),
          isNull,
        );

        final escapingLink = Link(p.join(baseDir.path, 'cached_escape'));
        await escapingLink.create(outsideDir.path);
        expect(
          await resolveSafeDestinationPathAsync(
            baseDir.path,
            'cached_escape/marker.png',
            canonicalBaseDir: canonicalBase,
          ),
          isNull,
        );

        expect(
          await resolveSafeDestinationPathAsync(
            baseDir.path,
            '12345_p0.jpg',
            canonicalBaseDir: '',
          ),
          isNull,
        );
        expect(
          await resolveSafeDestinationPathAsync(
            baseDir.path,
            '12345_p0.jpg',
            canonicalBaseDir: '$canonicalBase\x00',
          ),
          isNull,
        );
      },
    );

    test('canonicalizeBaseDirAsync returns null for empty, null-byte, and dangling roots', () async {
      expect(await canonicalizeBaseDirAsync(''), isNull);
      expect(await canonicalizeBaseDirAsync('${baseDir.path}\x00'), isNull);

      final danglingRoot = Link(p.join(tempRoot.path, 'dangling_root'));
      await danglingRoot.create(p.join(tempRoot.path, 'does_not_exist'));
      expect(await canonicalizeBaseDirAsync(danglingRoot.path), isNull);
    });
  });
}
