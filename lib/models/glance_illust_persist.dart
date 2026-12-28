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

import 'dart:async';
import 'dart:io';
import 'package:path/path.dart' as Path;

import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart';
import 'package:pixez/models/illust.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path_provider_foundation/path_provider_foundation.dart';

part 'glance_illust_persist.g.dart';

extension ListGlanceIllustExt on Iterable<Illusts> {
  List<GlanceIllustPersist> toGlancePersist(String type, int time) {
    return map((e) => e.toGlanceIllustPersist(type, time)).toList();
  }
}

extension GlanceIllustExt on Illusts {
  GlanceIllustPersist toGlanceIllustPersist(String type, int time) {
    return GlanceIllustPersist(
      illustId: id,
      userId: user.id,
      pictureUrl: imageUrls.medium,
      originalUrl:
          metaSinglePage?.originalImageUrl ??
          metaPages.firstOrNull?.imageUrls?.original,
      largeUrl: imageUrls.large,
      title: title,
      userName: user.name,
      time: time,
      type: type,
    );
  }
}

@JsonSerializable()
class GlanceIllustPersist {
  int? id;
  @JsonKey(name: 'illust_id')
  int illustId;
  @JsonKey(name: 'user_id')
  int userId;
  @JsonKey(name: 'picture_url')
  String pictureUrl;
  @JsonKey(name: 'original_url')
  String? originalUrl;
  @JsonKey(name: 'large_url')
  String? largeUrl;
  @JsonKey(name: 'user_name')
  String? userName;
  @JsonKey(name: "title")
  String? title;
  @JsonKey(name: "type")
  String type;
  int time;

  GlanceIllustPersist({
    this.id,
    required this.illustId,
    required this.userId,
    required this.pictureUrl,
    required this.originalUrl,
    required this.largeUrl,
    required this.time,
    required this.title,
    required this.userName,
    required this.type,
  });

  factory GlanceIllustPersist.fromJson(Map<String, dynamic> json) =>
      _$GlanceIllustPersistFromJson(json);

  Map<String, dynamic> toJson() => _$GlanceIllustPersistToJson(this);
}

final String tableIllustPersist = 'glanceillustpersist';
final String cid = "id";
final String cillust_id = "illust_id";
final String cuser_id = "user_id";
final String cpicture_url = "picture_url";
final String clarge_url = "large_url";
final String coriginal_url = "original_url";
final String ctitle = "title";
final String cuser_name = "user_name";
final String ctime = "time";
final String ctype = "type";

class GlanceIllustPersistProvider {
  static const int schemaVersion = 3;
  static const int defaultMaxRowsPerType = 100;
  static const String indexIllustType = 'idx_glanceillustpersist_illust_type';
  static const String indexTypeTime = 'idx_glanceillustpersist_type_time';

  static final Map<String, Database> _sharedDbs = <String, Database>{};
  static final Map<String, Future<Database>> _sharedOpenings =
      <String, Future<Database>>{};
  static final Map<String, Future<void>> _sharedWriteQueues =
      <String, Future<void>>{};

  static const String _upsertSql = '''
INSERT INTO glanceillustpersist (
  illust_id, user_id, picture_url, original_url, large_url,
  title, user_name, time, type
)
VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
ON CONFLICT(illust_id, type) DO UPDATE SET
  user_id = excluded.user_id,
  picture_url = excluded.picture_url,
  original_url = excluded.original_url,
  large_url = excluded.large_url,
  title = excluded.title,
  user_name = excluded.user_name,
  time = excluded.time
''';

  static const String _pruneByTypeSql = '''
DELETE FROM glanceillustpersist
WHERE id IN (
  SELECT id FROM glanceillustpersist
  WHERE type = ?
  ORDER BY time DESC, id DESC
  LIMIT -1 OFFSET ?
)
''';

  final int maxRowsPerType;
  Database? _db;
  String? _dbPath;

  GlanceIllustPersistProvider({this.maxRowsPerType = defaultMaxRowsPerType});

  Database get db => _db!;
  set db(Database value) => _db = value;

  String get _writeQueueKey => _dbPath ?? '_instance_${identityHashCode(this)}';

  void _createTableV3(Batch batch) {
    batch.execute('''
create table $tableIllustPersist ( 
  $cid integer primary key autoincrement, 
  $cillust_id integer not null,
  $cuser_id integer not null,
  $cpicture_url text not null,
  $ctype text not null,
  $ctitle text,
  $clarge_url text,
  $coriginal_url text,
  $cuser_name text,
    $ctime integer not null
  )
''');
    _createIndexesV3(batch);
  }

  void _createIndexesV3(Batch batch) {
    batch.execute('''
CREATE UNIQUE INDEX IF NOT EXISTS $indexIllustType
ON $tableIllustPersist($cillust_id, $ctype)
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS $indexTypeTime
ON $tableIllustPersist($ctype, $ctime DESC)
''');
  }

  Future<String> getPath() async {
    if (Platform.isIOS) {
      try {
        final PathProviderFoundation providerFoundation =
            PathProviderFoundation();
        final path = await providerFoundation.getContainerPath(
          appGroupIdentifier: "group.pixez",
        );
        final directory = Directory(Path.join(path!, "DB"));
        if (!(await directory.exists())) {
          await directory.create(recursive: true);
        }
        return directory.path;
      } catch (e) {}
    }
    return await getDatabasesPath();
  }

  Future<void> open({String? path}) async {
    final String dbPath =
        path ?? join(await getPath(), 'glanceillustpersist.db');
    _dbPath = dbPath;

    final existing = _sharedDbs[dbPath];
    if (existing != null && existing.isOpen) {
      _db = existing;
      return;
    }

    final inFlight = _sharedOpenings[dbPath];
    if (inFlight != null) {
      final opened = await inFlight;
      if (opened.isOpen) {
        _db = opened;
        return;
      }
    }

    final openingFuture = _openInternal(dbPath);
    _sharedOpenings[dbPath] = openingFuture;
    try {
      final opened = await openingFuture;
      _sharedDbs[dbPath] = opened;
      _db = opened;
    } finally {
      if (identical(_sharedOpenings[dbPath], openingFuture)) {
        _sharedOpenings.remove(dbPath);
      }
    }
  }

  Future<Database> _openInternal(String dbPath) {
    return openDatabase(
      dbPath,
      version: schemaVersion,
      onCreate: (Database db, int version) async {
        var batch = db.batch();
        _createTableV3(batch);
        await batch.commit(noResult: true);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        var batch = db.batch();
        if (oldVersion < 2) {
          _updateTableV1ToV2(batch);
        }
        if (oldVersion < 3) {
          _updateTableV2ToV3(batch);
        }
        await batch.commit(noResult: true);
        if (oldVersion < 3) {
          await _pruneAllTypes(db);
        }
      },
    );
  }

  Future<Database> _ensureOpen() async {
    final current = _db;
    if (current != null && current.isOpen) {
      return current;
    }
    await open(path: _dbPath);
    return _db!;
  }

  Future<T> _enqueueWrite<T>(Future<T> Function() action) async {
    if (_dbPath == null && (_db == null || !_db!.isOpen)) {
      await open();
    }
    final key = _writeQueueKey;
    final previous = _sharedWriteQueues[key] ?? Future<void>.value();
    final completer = Completer<T>();
    final next = previous.catchError((_) {}).then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    _sharedWriteQueues[key] = next;
    next.whenComplete(() {
      if (identical(_sharedWriteQueues[key], next)) {
        _sharedWriteQueues.remove(key);
      }
    });
    return completer.future;
  }

  void _updateTableV1ToV2(Batch batch) {
    batch.execute('''
        ALTER TABLE $tableIllustPersist ADD $coriginal_url TEXT;
            ''');
    batch.execute('''
        ALTER TABLE $tableIllustPersist ADD $clarge_url TEXT;
    ''');
  }

  void _updateTableV2ToV3(Batch batch) {
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_glanceillustpersist_dedup
ON $tableIllustPersist($cillust_id, $ctype, $ctime DESC, $cid DESC)
''');
    batch.execute('''
DELETE FROM $tableIllustPersist
WHERE EXISTS (
  SELECT 1 FROM $tableIllustPersist b
  WHERE b.$cillust_id = $tableIllustPersist.$cillust_id
    AND b.$ctype = $tableIllustPersist.$ctype
    AND (
      b.$ctime > $tableIllustPersist.$ctime
      OR (b.$ctime = $tableIllustPersist.$ctime AND b.$cid > $tableIllustPersist.$cid)
    )
)
''');
    batch.execute('DROP INDEX IF EXISTS idx_glanceillustpersist_dedup');
    _createIndexesV3(batch);
  }

  Future<void> _pruneAllTypes(DatabaseExecutor executor) async {
    final rows = await executor.rawQuery(
      'SELECT DISTINCT $ctype FROM $tableIllustPersist',
    );
    if (rows.isEmpty) return;
    final batch = executor.batch();
    for (final row in rows) {
      final type = row[ctype] as String?;
      if (type == null) continue;
      batch.rawDelete(_pruneByTypeSql, [type, maxRowsPerType]);
    }
    await batch.commit(noResult: true);
  }

  List<Object?> _upsertArgs(GlanceIllustPersist item) => <Object?>[
    item.illustId,
    item.userId,
    item.pictureUrl,
    item.originalUrl,
    item.largeUrl,
    item.title,
    item.userName,
    item.time,
    item.type,
  ];

  Future<GlanceIllustPersist> insert(GlanceIllustPersist todo) async {
    return _enqueueWrite(() async {
      final database = await _ensureOpen();
      await database.transaction((txn) async {
        await txn.rawInsert(_upsertSql, _upsertArgs(todo));
        await txn.rawDelete(_pruneByTypeSql, [todo.type, maxRowsPerType]);
        final rows = await txn.query(
          tableIllustPersist,
          columns: [cid],
          where: '$cillust_id = ? AND $ctype = ?',
          whereArgs: [todo.illustId, todo.type],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          todo.id = rows.first[cid] as int?;
        }
      });
      return todo;
    });
  }

  Future<int> insertAll(List<GlanceIllustPersist> todo) async {
    if (todo.isEmpty) return 0;
    return _enqueueWrite(() async {
      final database = await _ensureOpen();
      await database.transaction((txn) async {
        final types = <String>{};
        final batch = txn.batch();
        for (final item in todo) {
          types.add(item.type);
          batch.rawInsert(_upsertSql, _upsertArgs(item));
        }
        for (final type in types) {
          batch.rawDelete(_pruneByTypeSql, [type, maxRowsPerType]);
        }
        await batch.commit(noResult: true);
      });
      return 0;
    });
  }

  Future<GlanceIllustPersist?> getAccount(int illust_id) async {
    final database = await _ensureOpen();
    List<Map<String, dynamic>> maps = await database.query(
      tableIllustPersist,
      columns: [
        cid,
        cillust_id,
        cuser_id,
        cpicture_url,
        clarge_url,
        coriginal_url,
        ctime,
        ctype,
        cuser_name,
        ctitle,
      ],
      where: '$cillust_id = ?',
      whereArgs: [illust_id],
    );
    if (maps.isNotEmpty) {
      return GlanceIllustPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<GlanceIllustPersist>> getLikeIllusts(String type) async {
    final database = await _ensureOpen();
    List<GlanceIllustPersist> result = [];
    List<Map<String, dynamic>> maps = await database.query(
      tableIllustPersist,
      columns: [
        cid,
        cillust_id,
        cuser_id,
        cpicture_url,
        clarge_url,
        coriginal_url,
        ctime,
        ctype,
        cuser_name,
        ctitle,
      ],
      where: '$ctype = ?',
      whereArgs: ["${type}"],
      orderBy: '$ctime DESC',
    );

    for (final f in maps) {
      result.add(GlanceIllustPersist.fromJson(f));
    }
    return result;
  }

  Future<List<GlanceIllustPersist>> getAllAccount() async {
    final database = await _ensureOpen();
    List<GlanceIllustPersist> result = [];
    List<Map<String, dynamic>> maps = await database.query(
      tableIllustPersist,
      columns: [
        cid,
        cillust_id,
        cuser_id,
        cpicture_url,
        clarge_url,
        coriginal_url,
        ctime,
        ctype,
        cuser_name,
        ctitle,
      ],
      orderBy: '$ctime DESC',
    );

    for (final f in maps) {
      result.add(GlanceIllustPersist.fromJson(f));
    }
    return result;
  }

  Future<int> delete(int id) async {
    return _enqueueWrite(() async {
      final database = await _ensureOpen();
      return database.delete(
        tableIllustPersist,
        where: '$cillust_id = ?',
        whereArgs: [id],
      );
    });
  }

  Future<int> update(GlanceIllustPersist todo) async {
    return _enqueueWrite(() async {
      final database = await _ensureOpen();
      return database.update(
        tableIllustPersist,
        todo.toJson(),
        where: '$cid = ?',
        whereArgs: [todo.id],
      );
    });
  }

  Future<void> close() async {
    final path = _dbPath;
    if (path == null) {
      final localDb = _db;
      _db = null;
      if (localDb != null && localDb.isOpen) {
        await localDb.close();
      }
      return;
    }
    await _enqueueWrite(() async {
      final shared = _sharedDbs.remove(path);
      final target = shared ?? _db;
      _db = null;
      if (target != null && target.isOpen) {
        await target.close();
      }
    });
  }

  Future<int> deleteAll() async {
    return _enqueueWrite(() async {
      final database = await _ensureOpen();
      return database.delete(tableIllustPersist);
    });
  }
}
