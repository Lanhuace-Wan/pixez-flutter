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
part 'ban_tag.g.dart';

@JsonSerializable()
class BanTagPersist {
  int? id;
  String name;
  @JsonKey(name: 'translate_name')
  String translateName;

  BanTagPersist({this.id, required this.name, required this.translateName});

  factory BanTagPersist.fromJson(Map<String, dynamic> json) =>
      _$BanTagPersistFromJson(json);
  Map<String, dynamic> toJson() => _$BanTagPersistToJson(this);
}

class BanTagRegexCache {
  static final Map<String, RegExp?> _cache = <String, RegExp?>{};

  static bool isRegexRule(String name) =>
      name.length >= 3 && name.startsWith("r'") && name.endsWith("'");

  static String? extractPattern(String name) {
    if (!isRegexRule(name)) {
      return null;
    }
    return name.substring(2, name.length - 1);
  }

  static RegExp? compile(String pattern) {
    if (_cache.containsKey(pattern)) {
      return _cache[pattern];
    }
    try {
      final regex = RegExp(pattern);
      _cache[pattern] = regex;
      return regex;
    } catch (_) {
      _cache[pattern] = null;
      return null;
    }
  }

  static void retainPatterns(Set<String> activePatterns) {
    _cache.removeWhere((pattern, _) => !activePatterns.contains(pattern));
  }

  static void clear() {
    _cache.clear();
  }

  static int get length => _cache.length;
}

extension BanTagPersistExtension on BanTagPersist {
  bool isRegexMatch(String tag) {
    if (name == tag) {
      return true;
    }
    final pattern = BanTagRegexCache.extractPattern(name);
    if (pattern == null) {
      return false;
    }
    final regex = BanTagRegexCache.compile(pattern);
    if (regex == null) {
      return false;
    }
    return regex.hasMatch(tag);
  }
}

final String columnId = 'id';
final String columnTranslateName = 'translate_name';
final String columnName = 'name';
final String tableBanTag = 'bantag';
final String idxBanTagName = 'idx_bantag_name';

class BanTagProvider {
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
      dbPath = join(databasesPath, 'bantag.db');
    }
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (Database db, int version) async {
        await db.execute('''
create table $tableBanTag ( 
  $columnId integer primary key autoincrement, 
  $columnTranslateName text not null,
  $columnName text not null
  )
''');
        await db.execute(
          'CREATE INDEX IF NOT EXISTS $idxBanTagName ON $tableBanTag($columnName)',
        );
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'CREATE INDEX IF NOT EXISTS $idxBanTagName ON $tableBanTag($columnName)',
          );
        }
      },
    );
  }

  Future<BanTagPersist> insert(BanTagPersist todo) async {
    todo.id = await db.insert(tableBanTag, todo.toJson(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    return todo;
  }

  Future<BanTagPersist?> getAccount(int id) async {
    List<Map<String, dynamic>> maps = await db.query(tableBanTag,
        columns: [columnId, columnTranslateName],
        where: '$columnId = ?',
        whereArgs: [id]);
    if (maps.length > 0) {
      return BanTagPersist.fromJson(maps.first);
    }
    return null;
  }

  Future<List<BanTagPersist>> getAllAccount() async {
    List<BanTagPersist> result = [];
    List<Map<String, dynamic>> maps = await db.query(tableBanTag,
        columns: [columnId, columnTranslateName, columnName]);

    if (maps.length > 0) {
      maps.forEach((f) {
        result.add(BanTagPersist.fromJson(f));
      });
    }
    return result;
  }

  Future<int> delete(int id) async {
    return await db
        .delete(tableBanTag, where: '$columnId = ?', whereArgs: [id]);
  }

  Future<int> deleteAll() async {
    return await db.delete(tableBanTag);
  }

  Future<int> update(BanTagPersist todo) async {
    return await db.update(tableBanTag, todo.toJson(),
        where: '$columnId = ?', whereArgs: [todo.id]);
  }

  Future<void> close() async {
    final database = _db;
    _db = null;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }

  Future<List<BanTagPersist>> insertAll(List<BanTagPersist> list) async {
    if (list.isEmpty) {
      return list;
    }
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final todo in list) {
        batch.insert(
          tableBanTag,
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
