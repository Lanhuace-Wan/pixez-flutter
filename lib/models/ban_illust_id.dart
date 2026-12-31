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
part 'ban_illust_id.g.dart';

final String columnId = 'id';
final String columnIllustId = 'illust_id';
final String columnName = 'name';
final String tableBanIllustId = 'banillustid';
final String idxBanIllustId = 'idx_banillustid_illust_id';

@JsonSerializable()
class BanIllustIdPersist {
  @JsonKey(name: 'illust_id')
  String illustId;
  String name;
  int? id;

  BanIllustIdPersist({required this.illustId, required this.name, this.id});

  factory BanIllustIdPersist.fromJson(Map<String, dynamic> json) =>
      _$BanIllustIdPersistFromJson(json);

  Map<String, dynamic> toJson() => _$BanIllustIdPersistToJson(this);
}

class BanIllustIdProvider {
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

  Future<void> _openInternal({String? path}) async {
    final String dbPath;
    if (path != null) {
      dbPath = path;
    } else {
      String databasesPath = (await getDatabasesPath());
      dbPath = join(databasesPath, 'banillustid.db');
    }
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (Database db, int version) async {
        await db.execute('''
create table $tableBanIllustId ( 
  $columnId integer primary key autoincrement, 
  $columnIllustId text not null,
  $columnName text not null
  )
''');
        await db.execute(
          'CREATE INDEX IF NOT EXISTS $idxBanIllustId ON $tableBanIllustId($columnIllustId)',
        );
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'CREATE INDEX IF NOT EXISTS $idxBanIllustId ON $tableBanIllustId($columnIllustId)',
          );
        }
      },
    );
  }

  Future<BanIllustIdPersist> insert(BanIllustIdPersist todo) async {
    todo.id = await db.insert(tableBanIllustId, todo.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    return todo;
  }

  Future<List<BanIllustIdPersist>> insertAll(
      List<BanIllustIdPersist> todos) async {
    if (todos.isEmpty) {
      return todos;
    }
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final todo in todos) {
        batch.insert(
          tableBanIllustId,
          todo.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      final results = await batch.commit(noResult: false);
      for (var i = 0; i < todos.length && i < results.length; i++) {
        final rowId = results[i];
        if (rowId is int) {
          todos[i].id = rowId;
        }
      }
    });
    return todos;
  }

  Future<BanIllustIdPersist?> getAccount(int id) async {
    List<Map<String, dynamic>> maps = await db.query(tableBanIllustId,
        columns: [columnId, columnIllustId],
        where: '$columnId = ?',
        whereArgs: [id]);
    if (maps.length > 0) {
      return BanIllustIdPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<BanIllustIdPersist>> getAllAccount() async {
    List<BanIllustIdPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(tableBanIllustId,
        columns: [columnId, columnIllustId, columnName]);

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(BanIllustIdPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db
        .delete(tableBanIllustId, where: '$columnId = ?', whereArgs: [id]);
  }

  Future<int> deleteAll() async {
    return await db.delete(tableBanIllustId);
  }

  Future<int> update(BanIllustIdPersist todo) async {
    return await db.update(tableBanIllustId, todo.toJson(),
        where: '$columnId = ?', whereArgs: [todo.id]);
  }

  Future<void> close() async {
    final database = _db;
    _db = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }
}
