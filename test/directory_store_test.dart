import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/page/directory/directory_store.dart';

class _DelayedDirectory implements Directory {
  final Directory _inner;
  final Completer<void> gate;

  _DelayedDirectory(this._inner, this.gate);

  @override
  String get path => _inner.path;

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) async* {
    await gate.future;
    yield* _inner.list(recursive: recursive, followLinks: followLinks);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory rootTemp;

  setUp(() async {
    rootTemp = await Directory.systemTemp.createTemp('pixez_dir_store_test_');
  });

  tearDown(() async {
    if (await rootTemp.exists()) {
      await rootTemp.delete(recursive: true);
    }
  });

  group('DirectoryStore async operations', () {
    test('init creates missing directory and lists existing entries', () async {
      final store = DirectoryStore();
      final missingDir = Directory('${rootTemp.path}/newly_created');
      expect(await missingDir.exists(), isFalse);

      await store.init(missingDir.path);
      expect(await missingDir.exists(), isTrue);
      expect(store.path, missingDir.path);
      expect(store.list, isEmpty);

      final fileA = File('${missingDir.path}/a.png');
      final fileB = File('${missingDir.path}/b.jpg');
      await fileA.writeAsString('a');
      await fileB.writeAsString('b');

      await store.init(missingDir.path);
      final paths = store.list.map((e) => e.path).toSet();
      expect(paths, containsAll(<String>[fileA.path, fileB.path]));
    });

    test('enterFolder updates path and list asynchronously', () async {
      final store = DirectoryStore();
      final subDir = await Directory('${rootTemp.path}/sub').create();
      final f1 = await File('${subDir.path}/one.txt').writeAsString('1');
      final f2 = await File('${subDir.path}/two.txt').writeAsString('2');

      await store.enterFolder(subDir);

      expect(store.path, subDir.path);
      expect(
        store.list.map((e) => e.path).toSet(),
        equals(<String>{f1.path, f2.path}),
      );
    });

    test('backFolder navigates to parent within /storage/emulated/0 and stops at boundary', () async {
      final store = DirectoryStore();
      final emulatedRoot = await Directory(
        '${rootTemp.path}/storage/emulated/0',
      ).create(recursive: true);
      final picturesDir = await Directory(
        '${emulatedRoot.path}/Pictures',
      ).create();
      final childDir = await Directory(
        '${picturesDir.path}/PixEz',
      ).create();
      final picFile = await File('${picturesDir.path}/sample.png').writeAsString('x');

      await store.enterFolder(childDir);
      expect(store.path, childDir.path);

      await store.backFolder();
      expect(store.path, picturesDir.path);
      expect(
        store.list.map((e) => e.path).toSet(),
        containsAll(<String>[childDir.path, picFile.path]),
      );

      await store.backFolder();
      expect(store.path, emulatedRoot.path);

      // Parent of emulatedRoot does not contain '/storage/emulated/0', so backFolder is a no-op.
      await store.backFolder();
      expect(store.path, emulatedRoot.path);
    });

    test('undo navigates to defaultPicturesPath and lists entries', () async {
      final store = DirectoryStore();
      final picturesDir = await Directory('${rootTemp.path}/Pictures').create();
      final img = await File('${picturesDir.path}/art.png').writeAsString('img');
      final otherDir = await Directory('${rootTemp.path}/Other').create();

      store.defaultPicturesPath = picturesDir.path;
      await store.enterFolder(otherDir);
      expect(store.path, otherDir.path);

      await store.undo();
      expect(store.path, picturesDir.path);
      expect(store.list.map((e) => e.path).toList(), equals(<String>[img.path]));
    });

    test('stale enterFolder completion does not overwrite newer navigation', () async {
      final store = DirectoryStore();
      final dirA = await Directory('${rootTemp.path}/dirA').create();
      await File('${dirA.path}/stale.txt').writeAsString('stale');
      final dirB = await Directory('${rootTemp.path}/dirB').create();
      final freshFile = await File('${dirB.path}/fresh.txt').writeAsString('fresh');

      final gate = Completer<void>();
      final slowDirA = _DelayedDirectory(dirA, gate);

      final firstRequest = store.enterFolder(slowDirA);
      final secondRequest = store.enterFolder(dirB);

      await secondRequest;
      expect(store.path, dirB.path);
      expect(store.list.map((e) => e.path).toList(), equals(<String>[freshFile.path]));

      // Now let the slower first request complete.
      gate.complete();
      await firstRequest;

      // Newer navigation results must remain intact.
      expect(store.path, dirB.path);
      expect(store.list.map((e) => e.path).toList(), equals(<String>[freshFile.path]));
    });
  });

  group('Async I/O event-loop responsiveness', () {
    test('periodic timer ticks while listing and deleting a large directory', () async {
      final largeDir = await Directory('${rootTemp.path}/large').create();
      const fileCount = 1500;
      const batchSize = 50;
      for (int start = 0; start < fileCount; start += batchSize) {
        final end = (start + batchSize > fileCount)
            ? fileCount
            : start + batchSize;
        await Future.wait([
          for (int i = start; i < end; i++)
            File('${largeDir.path}/item_$i.dat').writeAsBytes(const [1, 2, 3, 4]),
        ]);
      }

      final store = DirectoryStore();
      int listTicks = 0;
      final listTimer = Timer.periodic(
        const Duration(milliseconds: 1),
        (_) => listTicks++,
      );
      try {
        await store.enterFolder(largeDir);
      } finally {
        listTimer.cancel();
      }
      expect(store.list.length, fileCount);
      expect(listTicks, greaterThan(0));

      int deleteTicks = 0;
      final deleteTimer = Timer.periodic(
        const Duration(milliseconds: 1),
        (_) => deleteTicks++,
      );
      try {
        await largeDir.delete(recursive: true);
      } finally {
        deleteTimer.cancel();
      }
      expect(await largeDir.exists(), isFalse);
      expect(deleteTicks, greaterThan(0));
    });
  });
}
