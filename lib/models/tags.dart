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

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

part 'tags.g.dart';

@JsonSerializable()
class AutoWords {
  List<Tags> tags;

  AutoWords({
    required this.tags,
  });

  factory AutoWords.fromJson(Map<String, dynamic> json) =>
      _$AutoWordsFromJson(json);

  Map<String, dynamic> toJson() => _$AutoWordsToJson(this);
}

@JsonSerializable()
class Tags {
  String name;
  String? translated_name;

  Tags({
    required this.name,
    this.translated_name,
  });

  factory Tags.fromJson(Map<String, dynamic> json) => _$TagsFromJson(json);

  Map<String, dynamic> toJson() => _$TagsToJson(this);
}

@JsonSerializable()
class TagsPersist {
  @JsonKey(name: '_id')
  int? id;
  String name;
  @JsonKey(name: 'translated_name')
  String translatedName;
  int? type = 0;

  TagsPersist({this.id, required this.name, required this.translatedName});

  factory TagsPersist.fromJson(Map<String, dynamic> json) =>
      _$TagsPersistFromJson(json);

  Map<String, dynamic> toJson() => _$TagsPersistToJson(this);
}

final String tableTag = 'tag';
final String columnId = '_id';
final String columnName = 'name';
final String columnTranslatedName = 'translated_name';
final String columnType = 'type';

class TagsPersistProvider {
  Database? _db;
  Future<void>? _opening;

  Database get db => _db!;
  set db(Database value) => _db = value;

  bool get isOpen => _db != null && _db!.isOpen;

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

  @visibleForTesting
  Future<Database> openDatabaseFile(
    String dbPath, {
    required int version,
    required OnDatabaseCreateFn onCreate,
    required OnDatabaseVersionChangeFn onUpgrade,
  }) {
    return openDatabase(
      dbPath,
      version: version,
      onCreate: onCreate,
      onUpgrade: onUpgrade,
    );
  }

  Future<void> _openInternal({String? path}) async {
    final String dbPath;
    if (path != null) {
      dbPath = path;
    } else {
      String databasesPath = (await getDatabasesPath());
      dbPath = join(databasesPath, '${tableTag}.db');
    }
    _db = await openDatabaseFile(
      dbPath,
      version: 3,
      onCreate: (Database db, int version) async {
        var batch = db.batch();
        batch.execute('''
create table $tableTag ( 
  $columnId integer primary key autoincrement, 
  $columnName text not null,
  $columnTranslatedName text not null,
  $columnType integer)
''');
        _createIndexesV3(batch);
        await batch.commit();
      },
      onUpgrade: (db, oldVer, newVer) async {
        var batch = db.batch();
        if (oldVer < 2) {
          _updateTableCompanyV1toV2(batch);
        }
        if (oldVer < 3) {
          _createIndexesV3(batch);
        }
        await batch.commit();
      },
    );
  }

  void _updateTableCompanyV1toV2(Batch batch) {
    batch.execute('ALTER TABLE $tableTag ADD $columnType integer');
  }

  void _createIndexesV3(Batch batch) {
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_tag_name_type
ON $tableTag($columnName, $columnType)
''');
    batch.execute('''
CREATE INDEX IF NOT EXISTS idx_tag_type_id
ON $tableTag($columnType, $columnId DESC)
''');
  }

  Future<TagsPersist> insert(TagsPersist tag) async {
    tag.id = await db.insert(tableTag, tag.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    return tag;
  }

  Future<TagsPersist> replaceTag(TagsPersist tag) async {
    await db.transaction((txn) async {
      await txn.delete(
        tableTag,
        where: '$columnName = ? AND $columnType = ?',
        whereArgs: [tag.name, tag.type],
      );
      final map = tag.toJson();
      map.remove(columnId);
      tag.id = await txn.insert(
        tableTag,
        map,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    return tag;
  }

  Future<void> insertAll(List<TagsPersist> tags) async {
    if (tags.isEmpty) return;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var tag in tags) {
        final map = tag.toJson();
        map.remove(columnId);
        batch.insert(tableTag, map,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<TagsPersist?> getTodo(int id) async {
    List<Map<String, dynamic>> maps = await db.query(tableTag,
        columns: [columnId, columnName, columnTranslatedName, columnType],
        where: '$columnId = ?',
        whereArgs: [id]);
    if (maps.length > 0) {
      return TagsPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<TagsPersist>> getAllAccount() async {
    List<TagsPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(tableTag,
        columns: [columnId, columnName, columnTranslatedName, columnType],
        orderBy: "$columnId DESC");

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(TagsPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db.delete(tableTag, where: '$columnId = ?', whereArgs: [id]);
  }

  Future<int> deleteAll({int type = 0}) async {
    return await db
        .delete(tableTag, where: '$columnType = ?', whereArgs: [type]);
  }

  Future<int> update(TagsPersist todo) async {
    return await db.update(tableTag, todo.toJson(),
        where: '$columnId = ?', whereArgs: [todo.id]);
  }

  Future close() async {
    final database = _db;
    _db = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }
}
