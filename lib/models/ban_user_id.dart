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
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class BanUserIdPersist {
  String? userId;
  int? id;
  String? name;

  BanUserIdPersist({this.userId, this.name, this.id});

  factory BanUserIdPersist.fromJson(Map<String, dynamic> json) {
    return BanUserIdPersist(
        userId: json[columnUserId], name: json[columnName], id: json[columnId]);
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['id'] = this.id;
    data[columnUserId] = this.userId;
    data[columnName] = this.name;
    return data;
  }
}

final String columnId = 'id';
final String columnUserId = 'user_id';
final String columnName = 'name';

final String tableBanUserId = 'banuserid';
final String idxBanUserId = 'idx_banuserid_user_id';

class BanUserIdProvider {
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
      dbPath = join(databasesPath, 'banuserid.db');
    }
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (Database db, int version) async {
        await db.execute('''
create table $tableBanUserId ( 
  $columnId integer primary key autoincrement, 
  $columnUserId text not null,
  $columnName text not null
  )
''');
        await db.execute(
          'CREATE INDEX IF NOT EXISTS $idxBanUserId ON $tableBanUserId($columnUserId)',
        );
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'CREATE INDEX IF NOT EXISTS $idxBanUserId ON $tableBanUserId($columnUserId)',
          );
        }
      },
    );
  }

  Future<BanUserIdPersist> insert(BanUserIdPersist todo) async {
    todo.id = await db.insert(tableBanUserId, todo.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    return todo;
  }

  Future<BanUserIdPersist?> getAccount(int id) async {
    List<Map<String, dynamic>> maps = await db.query(tableBanUserId,
        columns: [columnId, columnUserId],
        where: '$columnId = ?',
        whereArgs: [id]);
    if (maps.length > 0) {
      return BanUserIdPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<BanUserIdPersist>> getAllAccount() async {
    List<BanUserIdPersist> result = [];
    List<Map<String, dynamic>> maps = await db
        .query(tableBanUserId, columns: [columnId, columnUserId, columnName]);

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(BanUserIdPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db
        .delete(tableBanUserId, where: '$columnId = ?', whereArgs: [id]);
  }

  Future<int> deleteAll() async {
    return await db.delete(tableBanUserId);
  }

  Future<int> update(BanUserIdPersist todo) async {
    return await db.update(tableBanUserId, todo.toJson(),
        where: '$columnId = ?', whereArgs: [todo.id]);
  }

  Future<void> close() async {
    final database = _db;
    _db = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }

  Future<List<BanUserIdPersist>> insertAll(
      List<BanUserIdPersist> list) async {
    if (list.isEmpty) {
      return list;
    }
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final todo in list) {
        batch.insert(
          tableBanUserId,
          todo.toJson(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      final results = await batch.commit(noResult: false);
      for (var i = 0; i < list.length && i < results.length; i++) {
        final rowId = results[i];
        if (rowId is int) {
          list[i].id = rowId;
        }
      }
    });
    return list;
  }
}
