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

part 'novel_viewer_persist.g.dart';

@JsonSerializable()
class NovelViewerPersist {
  int? id;
  @JsonKey(name: 'novel_id')
  int novelId;
  double offset;

  NovelViewerPersist({this.id, required this.novelId, required this.offset});

  factory NovelViewerPersist.fromJson(Map<String, dynamic> json) =>
      _$NovelViewerPersistFromJson(json);

  Map<String, dynamic> toJson() => _$NovelViewerPersistToJson(this);
}

final String tableNovelViewerPersist = 'NovelViewerPersist';
final String cid = "id";
final String cNovel_id = "novel_id";
final String cOffset = "offset";
final String cBook = "book";

class NovelViewerPersistProvider {
  static const String novelIdIndexName = 'idx_novel_viewer_persist_novel_id';

  Database? _db;
  Future<void>? _opening;

  Database get db => _db!;
  set db(Database value) => _db = value;

  void _createTableV2(Batch batch) {
    batch.execute('''
create table $tableNovelViewerPersist ( 
  $cid integer primary key autoincrement, 
  $cNovel_id integer not null,
  $cOffset REAL NOT NULL
  )
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS $novelIdIndexName
ON $tableNovelViewerPersist($cNovel_id)
''');
  }

  void _updateTableV1ToV2(Batch batch) {
    batch.execute('''
CREATE INDEX IF NOT EXISTS $novelIdIndexName
ON $tableNovelViewerPersist($cNovel_id)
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
      dbPath = join(databasesPath, 'NovelViewerPersist.db');
    }
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (Database db, int version) async {
        final batch = db.batch();
        _createTableV2(batch);
        await batch.commit();
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        final batch = db.batch();
        if (oldVersion < 2) {
          _updateTableV1ToV2(batch);
        }
        await batch.commit();
      },
    );
  }

  Future<NovelViewerPersist> insert(NovelViewerPersist todo) async {
    final result = await getNovelPersistById(todo.novelId);
    if (result != null) {
      todo.id = result.id;
    }
    todo.id = await db.insert(tableNovelViewerPersist, todo.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    return todo;
  }

  Future<NovelViewerPersist?> getNovelPersistById(int Novel_id) async {
    List<Map<String, dynamic>> maps = await db.query(tableNovelViewerPersist,
        columns: [
          cid,
          cNovel_id,
          cOffset,
        ],
        where: '$cNovel_id = ?',
        whereArgs: [Novel_id]);
    if (maps.length > 0) {
      return NovelViewerPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<NovelViewerPersist>> getAll() async {
    List<NovelViewerPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(
      tableNovelViewerPersist,
      columns: [cid, cNovel_id, cOffset],
    );

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(NovelViewerPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db.delete(tableNovelViewerPersist,
        where: '$cNovel_id = ?', whereArgs: [id]);
  }

  Future<int> update(NovelViewerPersist todo) async {
    return await db.update(tableNovelViewerPersist, todo.toJson(),
        where: '$cid = ?', whereArgs: [todo.id]);
  }

  Future<void> close() async {
    final database = _db;
    _db = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }

  Future deleteAll() async {
    return await db.delete(tableNovelViewerPersist);
  }
}
