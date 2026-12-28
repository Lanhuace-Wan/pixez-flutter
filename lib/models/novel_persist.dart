/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:json_annotation/json_annotation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

part 'novel_persist.g.dart';

@JsonSerializable()
class NovelPersist {
  int? id;
  @JsonKey(name: 'novel_id')
  int novelId;
  @JsonKey(name: 'user_id')
  int userId;
  @JsonKey(name: 'picture_url')
  String pictureUrl;
  int time;
  String title;
  @JsonKey(name: 'user_name')
  String userName;

  NovelPersist(
      {this.id,
      required this.novelId,
      required this.userId,
      required this.pictureUrl,
      required this.time,
      required this.title,
      required this.userName});

  factory NovelPersist.fromJson(Map<String, dynamic> json) =>
      _$NovelPersistFromJson(json);

  Map<String, dynamic> toJson() => _$NovelPersistToJson(this);
}

final String tableNovelPersist = 'Novelpersist';
final String cid = "id";
final String cNovel_id = "novel_id";
final String cuser_id = "user_id";
final String cpicture_url = "picture_url";
final String ctime = "time";
final String ctitle = "title";
final String cuserName = "user_name";

class NovelPersistProvider {
  static const int defaultPageSize = 50;

  Database? _db;
  Future<void>? _opening;

  Database get db => _db!;
  set db(Database value) => _db = value;

  void _createTableV2(Batch batch) {
    batch.execute('''
create table $tableNovelPersist ( 
  $cid integer primary key autoincrement, 
  $cNovel_id integer not null,
  $cuser_id integer not null,
  $cpicture_url text not null,
  $ctitle text not null,
  $cuserName text not null,
  $ctime integer not null
  )
''');
    batch.execute('''
CREATE UNIQUE INDEX IF NOT EXISTS idx_novelpersist_novel_id
ON $tableNovelPersist($cNovel_id)
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_novelpersist_time
ON $tableNovelPersist($ctime DESC, $cid DESC)
''');
  }

  void _updateTableV1ToV2(Batch batch) {
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_novelpersist_dedup
ON $tableNovelPersist($cNovel_id, $ctime DESC, $cid DESC)
''');
    batch.execute('''
DELETE FROM $tableNovelPersist
WHERE EXISTS (
  SELECT 1 FROM $tableNovelPersist b
  WHERE b.$cNovel_id = $tableNovelPersist.$cNovel_id
    AND (
      b.$ctime > $tableNovelPersist.$ctime
      OR (b.$ctime = $tableNovelPersist.$ctime AND b.$cid > $tableNovelPersist.$cid)
    )
)
''');
    batch.execute('DROP INDEX IF EXISTS idx_novelpersist_dedup');
    batch.execute('''
CREATE UNIQUE INDEX IF NOT EXISTS idx_novelpersist_novel_id
ON $tableNovelPersist($cNovel_id)
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_novelpersist_time
ON $tableNovelPersist($ctime DESC, $cid DESC)
''');
  }

  Future<void> open({String? path}) async {
    if (_db != null && _db!.isOpen) return;
    if (_opening != null) {
      await _opening;
      if (_db != null && _db!.isOpen) return;
    }
    final openingFuture = _openInternal(path: path);
    _opening = openingFuture;
    try {
      await openingFuture;
    } finally {
      if (identical(_opening, openingFuture)) {
        _opening = null;
      }
    }
  }

  Future<void> _openInternal({String? path}) async {
    final String dbPath;
    if (path != null) {
      dbPath = path;
    } else {
      String databasesPath = (await getDatabasesPath());
      dbPath = join(databasesPath, 'Novelpersist.db');
    }
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (Database db, int version) async {
        var batch = db.batch();
        _createTableV2(batch);
        await batch.commit();
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        var batch = db.batch();
        if (oldVersion < 2) {
          _updateTableV1ToV2(batch);
        }
        await batch.commit();
      },
    );
  }

  static const String _upsertSql = '''
INSERT INTO Novelpersist (novel_id, user_id, picture_url, title, user_name, time)
VALUES (?, ?, ?, ?, ?, ?)
ON CONFLICT(novel_id) DO UPDATE SET
  user_id = excluded.user_id,
  picture_url = excluded.picture_url,
  title = excluded.title,
  user_name = excluded.user_name,
  time = excluded.time
''';

  Future<NovelPersist> insert(NovelPersist todo) async {
    final rowId = await db.rawInsert(
      _upsertSql,
      [
        todo.novelId,
        todo.userId,
        todo.pictureUrl,
        todo.title,
        todo.userName,
        todo.time,
      ],
    );
    if (todo.id == null && rowId > 0) {
      todo.id = rowId;
    }
    return todo;
  }

  Future<void> insertAll(List<NovelPersist> items) async {
    if (items.isEmpty) return;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final todo in items) {
        batch.rawInsert(
          _upsertSql,
          [
            todo.novelId,
            todo.userId,
            todo.pictureUrl,
            todo.title,
            todo.userName,
            todo.time,
          ],
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<NovelPersist?> getAccount(int Novel_id) async {
    List<Map<String, dynamic>> maps = await db.query(tableNovelPersist,
        columns: [
          cid,
          cNovel_id,
          cuser_id,
          cpicture_url,
          ctime,
          ctitle,
          cuserName
        ],
        where: '$cNovel_id = ?',
        whereArgs: [Novel_id]);
    if (maps.isNotEmpty) {
      return NovelPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<NovelPersist>> getPage({
    int limit = defaultPageSize,
    int? beforeTime,
    int? beforeId,
  }) async {
    final bool hasCursor = beforeTime != null && beforeId != null;
    List<Map<String, dynamic>> maps = await db.query(
      tableNovelPersist,
      columns: [
        cid,
        cNovel_id,
        cuser_id,
        cpicture_url,
        ctime,
        ctitle,
        cuserName,
      ],
      where: hasCursor
          ? '$ctime <= ? AND (($ctime < ?) OR ($ctime = ? AND $cid < ?))'
          : null,
      whereArgs: hasCursor
          ? [beforeTime, beforeTime, beforeTime, beforeId]
          : null,
      orderBy: '$ctime DESC, $cid DESC',
      limit: limit,
    );
    return maps.map(NovelPersist.fromJson).toList();
  }

  Future<List<NovelPersist>> searchPage(
    String word, {
    int limit = defaultPageSize,
    int? beforeTime,
    int? beforeId,
  }) async {
    final bool hasCursor = beforeTime != null && beforeId != null;
    final pattern = '%$word%';
    final where = hasCursor
        ? '$ctime <= ? AND (($ctime < ?) OR ($ctime = ? AND $cid < ?)) AND ($ctitle LIKE ? OR $cuserName LIKE ?)'
        : '$ctitle LIKE ? OR $cuserName LIKE ?';
    final whereArgs = hasCursor
        ? [beforeTime, beforeTime, beforeTime, beforeId, pattern, pattern]
        : [pattern, pattern];
    List<Map<String, dynamic>> maps = await db.query(
      tableNovelPersist,
      columns: [
        cid,
        cNovel_id,
        cuser_id,
        cpicture_url,
        ctime,
        ctitle,
        cuserName,
      ],
      where: where,
      whereArgs: whereArgs,
      orderBy: '$ctime DESC, $cid DESC',
      limit: limit,
    );
    return maps.map(NovelPersist.fromJson).toList();
  }

  Future<List<NovelPersist>> getAllAccount() async {
    List<NovelPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(tableNovelPersist,
        columns: [
          cid,
          cNovel_id,
          cuser_id,
          cpicture_url,
          ctime,
          ctitle,
          cuserName
        ],
        orderBy: "$ctime DESC");

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(NovelPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db
        .delete(tableNovelPersist, where: '$cNovel_id = ?', whereArgs: [id]);
  }

  Future<int> update(NovelPersist todo) async {
    return await db.update(tableNovelPersist, todo.toJson(),
        where: '$cid = ?', whereArgs: [todo.id]);
  }

  Future close() async {
    final database = _db;
    _db = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }

  Future deleteAll() async {
    return await db.delete(tableNovelPersist);
  }
}
