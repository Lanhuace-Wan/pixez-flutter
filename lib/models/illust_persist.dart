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

import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

part 'illust_persist.g.dart';

@JsonSerializable()
class IllustPersist {
  int? id;
  @JsonKey(name: 'illust_id')
  int illustId;
  @JsonKey(name: 'user_id')
  int userId;
  @JsonKey(name: 'picture_url')
  String pictureUrl;
  @JsonKey(name: 'user_name')
  String? userName;
  @JsonKey(name: "title")
  String? title;
  int time;

  IllustPersist(
      {this.id,
      required this.illustId,
      required this.userId,
      required this.pictureUrl,
      required this.time,
      required this.title,
      required this.userName});

  factory IllustPersist.fromJson(Map<String, dynamic> json) =>
      _$IllustPersistFromJson(json);

  Map<String, dynamic> toJson() => _$IllustPersistToJson(this);
}

final String tableIllustPersist = 'illustpersist';
final String cid = "id";
final String cillust_id = "illust_id";
final String cuser_id = "user_id";
final String cpicture_url = "picture_url";
final String ctitle = "title";
final String cuser_name = "user_name";
final String ctime = "time";

class IllustPersistProvider {
  static const int defaultPageSize = 50;

  Database? _db;
  Future<void>? _opening;

  Database get db => _db!;
  set db(Database value) => _db = value;

  void _createTableV3(Batch batch) {
    batch.execute('''
create table $tableIllustPersist ( 
  $cid integer primary key autoincrement, 
  $cillust_id integer not null,
  $cuser_id integer not null,
  $cpicture_url text not null,
  $ctitle text,
  $cuser_name text,
    $ctime integer not null
  )
''');
    batch.execute('''
CREATE UNIQUE INDEX IF NOT EXISTS idx_illustpersist_illust_id
ON $tableIllustPersist($cillust_id)
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_illustpersist_time
ON $tableIllustPersist($ctime DESC, $cid DESC)
''');
  }

  void _updateTableV1ToV2(Batch batch) {
    batch.execute('''
        ALTER TABLE $tableIllustPersist ADD $ctitle TEXT;
            ''');
    batch.execute('''
        ALTER TABLE $tableIllustPersist ADD $cuser_name TEXT;
    ''');
  }

  void _updateTableV2ToV3(Batch batch) {
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_illustpersist_dedup
ON $tableIllustPersist($cillust_id, $ctime DESC, $cid DESC)
''');
    batch.execute('''
DELETE FROM $tableIllustPersist
WHERE EXISTS (
  SELECT 1 FROM $tableIllustPersist b
  WHERE b.$cillust_id = $tableIllustPersist.$cillust_id
    AND (
      b.$ctime > $tableIllustPersist.$ctime
      OR (b.$ctime = $tableIllustPersist.$ctime AND b.$cid > $tableIllustPersist.$cid)
    )
)
''');
    batch.execute('DROP INDEX IF EXISTS idx_illustpersist_dedup');
    batch.execute('''
CREATE UNIQUE INDEX IF NOT EXISTS idx_illustpersist_illust_id
ON $tableIllustPersist($cillust_id)
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_illustpersist_time
ON $tableIllustPersist($ctime DESC, $cid DESC)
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
      dbPath = join(databasesPath, 'illustpersist.db');
    }
    _db = await openDatabase(
      dbPath,
      version: 3,
      onCreate: (Database db, int version) async {
        var batch = db.batch();
        _createTableV3(batch);
        await batch.commit();
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        var batch = db.batch();
        if (oldVersion < 2) {
          _updateTableV1ToV2(batch);
        }
        if (oldVersion < 3) {
          _updateTableV2ToV3(batch);
        }
        await batch.commit();
      },
    );
  }

  static const String _upsertSql = '''
INSERT INTO illustpersist (illust_id, user_id, picture_url, title, user_name, time)
VALUES (?, ?, ?, ?, ?, ?)
ON CONFLICT(illust_id) DO UPDATE SET
  user_id = excluded.user_id,
  picture_url = excluded.picture_url,
  title = excluded.title,
  user_name = excluded.user_name,
  time = excluded.time
''';

  Future<IllustPersist> insert(IllustPersist todo) async {
    final rowId = await db.rawInsert(
      _upsertSql,
      [
        todo.illustId,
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

  Future<void> insertAll(List<IllustPersist> items) async {
    if (items.isEmpty) return;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final todo in items) {
        batch.rawInsert(
          _upsertSql,
          [
            todo.illustId,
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

  Future<IllustPersist?> getAccount(int illust_id) async {
    List<Map<String, dynamic>> maps = await db.query(
      tableIllustPersist,
      columns: [
        cid,
        cillust_id,
        cuser_id,
        cpicture_url,
        ctime,
        cuser_name,
        ctitle,
      ],
      where: '$cillust_id = ?',
      whereArgs: [illust_id],
    );
    if (maps.isNotEmpty) {
      return IllustPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<IllustPersist>> getPage({
    int limit = defaultPageSize,
    int? beforeTime,
    int? beforeId,
  }) async {
    final bool hasCursor = beforeTime != null && beforeId != null;
    List<Map<String, dynamic>> maps = await db.query(
      tableIllustPersist,
      columns: [
        cid,
        cillust_id,
        cuser_id,
        cpicture_url,
        ctime,
        cuser_name,
        ctitle,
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
    return maps.map(IllustPersist.fromJson).toList();
  }

  Future<List<IllustPersist>> searchPage(
    String word, {
    int limit = defaultPageSize,
    int? beforeTime,
    int? beforeId,
  }) async {
    final bool hasCursor = beforeTime != null && beforeId != null;
    final pattern = '%$word%';
    final where = hasCursor
        ? '$ctime <= ? AND (($ctime < ?) OR ($ctime = ? AND $cid < ?)) AND ($ctitle LIKE ? OR $cuser_name LIKE ?)'
        : '$ctitle LIKE ? OR $cuser_name LIKE ?';
    final whereArgs = hasCursor
        ? [beforeTime, beforeTime, beforeTime, beforeId, pattern, pattern]
        : [pattern, pattern];
    List<Map<String, dynamic>> maps = await db.query(
      tableIllustPersist,
      columns: [
        cid,
        cillust_id,
        cuser_id,
        cpicture_url,
        ctime,
        cuser_name,
        ctitle,
      ],
      where: where,
      whereArgs: whereArgs,
      orderBy: '$ctime DESC, $cid DESC',
      limit: limit,
    );
    return maps.map(IllustPersist.fromJson).toList();
  }

  Future<List<IllustPersist>> getLikeIllusts(String word) async {
    List<IllustPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(tableIllustPersist,
        columns: [
          cid,
          cillust_id,
          cuser_id,
          cpicture_url,
          ctime,
          cuser_name,
          ctitle
        ],
        where: '$ctitle LIKE ? or $cuser_name LIKE ?',
        whereArgs: ["%${word}%", "%${word}%"],
        orderBy: ctime);

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(IllustPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<List<IllustPersist>> getAllAccount() async {
    List<IllustPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(tableIllustPersist,
        columns: [
          cid,
          cillust_id,
          cuser_id,
          cpicture_url,
          ctime,
          cuser_name,
          ctitle
        ],
        orderBy: ctime);

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(IllustPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db
        .delete(tableIllustPersist, where: '$cillust_id = ?', whereArgs: [id]);
  }

  Future<int> update(IllustPersist todo) async {
    return await db.update(tableIllustPersist, todo.toJson(),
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
    return await db.delete(tableIllustPersist);
  }
}
