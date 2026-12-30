import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

void main() {
  const targetHandlerFiles = <String>[
    'lib/page/novel/viewer/image_text.dart',
    'lib/page/novel/viewer/novel_viewer.dart',
    'lib/page/user/users_page.dart',
    'lib/fluent/page/user/users_page.dart',
    'lib/page/novel/user/novel_users_page.dart',
    'lib/fluent/page/hello/setting/setting_page.dart',
  ];

  final forbiddenSyncCallPattern = RegExp(
    r'\b(existsSync|createSync|writeAsStringSync|readAsBytesSync|readAsStringSync)\s*\(',
  );

  String stripComments(String source) {
    final withoutBlockComments = source.replaceAll(
      RegExp(r'/\*[\s\S]*?\*/'),
      '',
    );
    return withoutBlockComments
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'//.*$'), ''))
        .join('\n');
  }

  group('Async save handler file I/O regression checks', () {
    test(
      'none of the six UI handler files invoke synchronous dart:io calls',
      () {
        for (final relativePath in targetHandlerFiles) {
          final file = File(relativePath);
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Expected handler file $relativePath to exist',
          );
          final activeCode = stripComments(file.readAsStringSync());
          final matches = forbiddenSyncCallPattern
              .allMatches(activeCode)
              .toList();
          expect(
            matches,
            isEmpty,
            reason:
                '$relativePath must not call synchronous dart:io methods: '
                '${matches.map((m) => m.group(0)).join(', ')}',
          );
        }
      },
    );

    test(
      'mounted guards exist after async file I/O in save and log handlers',
      () {
        final userHandlerFiles = <String>[
          'lib/page/user/users_page.dart',
          'lib/fluent/page/user/users_page.dart',
          'lib/page/novel/user/novel_users_page.dart',
        ];
        for (final relativePath in userHandlerFiles) {
          final source = File(relativePath).readAsStringSync();
          expect(source, contains('await file.exists()'));
          expect(source, contains('await file.readAsBytes()'));
          expect(source, contains('if (mounted)'));
        }

        final settingSource = File(
          'lib/fluent/page/hello/setting/setting_page.dart',
        ).readAsStringSync();
        expect(settingSource, contains('await savedLogFile.readAsString()'));
        expect(settingSource, contains('if (!context.mounted) return;'));

        final imageTextSource = File('lib/page/novel/viewer/image_text.dart')
            .readAsStringSync();
        expect(imageTextSource, contains('await fileInfo?.file.readAsBytes()'));

        final novelViewerSource = File(
          'lib/page/novel/viewer/novel_viewer.dart',
        ).readAsStringSync();
        expect(novelViewerSource, contains('!await dir.exists()'));
        expect(
          novelViewerSource,
          contains('await dir.create(recursive: true)'),
        );
        expect(novelViewerSource, contains('!await allDir.exists()'));
        expect(
          novelViewerSource,
          contains('await allDir.create(recursive: true)'),
        );
        expect(novelViewerSource, contains('!await novelDir.exists()'));
        expect(
          novelViewerSource,
          contains('await novelDir.create(recursive: true)'),
        );
        expect(
          novelViewerSource,
          contains('await resultFile.writeAsString(data)'),
        );
        expect(
          novelViewerSource,
          contains('await File(fileInAllPath).writeAsString(data)'),
        );
      },
    );

    test(
      'async directory creation and text writes preserve novel export text',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pixez_async_export_test_',
        );
        addTearDown(() async {
          if (await tempRoot.exists()) {
            await tempRoot.delete(recursive: true);
          }
        });

        final dirPath = path.join(tempRoot.path, 'novel_export');
        final allPath = path.join(dirPath, 'All');
        final novelDirPath = path.join(dirPath, 'Sample_Novel');

        for (final p in <String>[dirPath, allPath, novelDirPath]) {
          final dir = Directory(p);
          if (!await dir.exists()) {
            await dir.create(recursive: true);
          }
        }

        const novelText = '第一章\n「こんにちは、世界！」\nLine 3 with UTF-8 🚀\n';
        final resultFile = File(path.join(novelDirPath, '12345.txt'));
        final fileInAll = File(path.join(allPath, 'Sample_Novel.txt'));

        await resultFile.writeAsString(novelText);
        await fileInAll.writeAsString(novelText);

        expect(await resultFile.exists(), isTrue);
        expect(await fileInAll.exists(), isTrue);
        expect(await resultFile.readAsString(), equals(novelText));
        expect(await fileInAll.readAsString(), equals(novelText));
      },
    );

    test(
      'async readAsBytes and readAsString preserve binary and log payloads',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp(
          'pixez_async_read_test_',
        );
        addTearDown(() async {
          if (await tempRoot.exists()) {
            await tempRoot.delete(recursive: true);
          }
        });

        final imageFile = File(path.join(tempRoot.path, 'avatar.png'));
        final expectedBytes = Uint8List.fromList(
          List<int>.generate(4096, (i) => i % 256),
        );
        await imageFile.writeAsBytes(expectedBytes);

        expect(await imageFile.exists(), isTrue);
        final actualBytes = await imageFile.readAsBytes();
        expect(actualBytes, equals(expectedBytes));

        final logFile = File(path.join(tempRoot.path, 'saved.log'));
        const expectedLog = '[INFO] Request ok\n[WARN] Retrying...\n日本語ログ\n';
        await logFile.writeAsString(expectedLog);

        expect(await logFile.readAsString(), equals(expectedLog));
      },
    );
  });
}
