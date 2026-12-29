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
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

part 'account.g.dart';

@JsonSerializable()
class Account {
  final AccountResponse response;

  Account({required this.response});

  factory Account.fromJson(Map<String, dynamic> json) =>
      _$AccountFromJson(json);

  Map<String, dynamic> toJson() => _$AccountToJson(this);
}

final String tableAccount = 'account';
final String columnId = 'id';
final String columnUserId = 'user_id';
final String columnUserImage = 'user_image';
final String columnPassWord = 'password';
final String columnAccessToken = 'access_token';
final String columnDeviceToken = 'device_token';
final String columnRefreshToken = 'refresh_token';
final String columnName = 'name';
final String columnAccount = 'account';
final String columnMailAddress = 'mail_address';
final String columnIsPremium = 'is_premium';
final String columnXRestrict = 'x_restrict';
final String columnIsMailAuthorized = 'is_mail_authorized';

class AccountTokens {
  final String accessToken;
  final String refreshToken;
  final String deviceToken;

  const AccountTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.deviceToken,
  });

  Map<String, dynamic> toJson() => {
        columnAccessToken: accessToken,
        columnRefreshToken: refreshToken,
        columnDeviceToken: deviceToken,
      };

  factory AccountTokens.fromJson(Map<String, dynamic> json) => AccountTokens(
        accessToken: (json[columnAccessToken] as String?) ?? '',
        refreshToken: (json[columnRefreshToken] as String?) ?? '',
        deviceToken: (json[columnDeviceToken] as String?) ?? '',
      );
}

abstract class AccountTokenStorage {
  Future<AccountTokens?> read(int accountId);
  Future<void> write(int accountId, AccountTokens tokens);
  Future<void> delete(int accountId);
}

class FlutterSecureAccountTokenStorage implements AccountTokenStorage {
  static const String _keyPrefix = 'pixez_account_oauth_tokens_';

  final FlutterSecureStorage _storage;

  const FlutterSecureAccountTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  String _keyFor(int accountId) => '$_keyPrefix$accountId';

  @override
  Future<AccountTokens?> read(int accountId) async {
    final raw = await _storage.read(key: _keyFor(accountId));
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    return AccountTokens.fromJson(decoded);
  }

  @override
  Future<void> write(int accountId, AccountTokens tokens) async {
    await _storage.write(
      key: _keyFor(accountId),
      value: jsonEncode(tokens.toJson()),
    );
  }

  @override
  Future<void> delete(int accountId) async {
    await _storage.delete(key: _keyFor(accountId));
  }
}

class AccountProvider {
  static AccountTokenStorage defaultTokenStorage =
      const FlutterSecureAccountTokenStorage();

  final AccountTokenStorage _tokenStorage;
  Database? _db;
  Future<void>? _openFuture;
  bool _migrationCompleted = false;

  Database get db {
    final database = _db;
    if (database == null) {
      throw StateError('AccountProvider database is not open');
    }
    return database;
  }

  AccountProvider({AccountTokenStorage? tokenStorage})
      : _tokenStorage = tokenStorage ?? defaultTokenStorage;

  Future<void> open() {
    final existingDb = _db;
    if (existingDb != null && existingDb.isOpen && _migrationCompleted) {
      return Future<void>.value();
    }
    final inFlight = _openFuture;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _openInternal();
    _openFuture = future;
    return future.whenComplete(() {
      if (identical(_openFuture, future)) {
        _openFuture = null;
      }
    });
  }

  Future<void> _openInternal() async {
    try {
      var database = _db;
      if (database == null || !database.isOpen) {
        final databasesPath = await getDatabasesPath();
        final path = join(databasesPath, 'account.db');
        database = await openDatabase(
          path,
          version: 2,
          onCreate: (Database db, int version) async {
            await db.execute('''
create table $tableAccount ( 
  $columnId integer primary key autoincrement, 
  $columnAccessToken text not null,
  $columnRefreshToken text not null,
  $columnDeviceToken text not null,
  $columnUserId text not null,
  $columnUserImage text not null,
  $columnName text not null,
  $columnPassWord text not null,
  $columnAccount text not null,
  $columnMailAddress text not null,
  $columnIsPremium integer not null,
  $columnXRestrict integer not null,
  $columnIsMailAuthorized integer not null
  )
''');
            await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_account_user_id ON $tableAccount ($columnUserId)',
            );
          },
          onUpgrade: (Database db, int oldVersion, int newVersion) async {
            if (oldVersion < 2) {
              await db.execute(
                'CREATE INDEX IF NOT EXISTS idx_account_user_id ON $tableAccount ($columnUserId)',
              );
            }
          },
        );
        _db = database;
        _migrationCompleted = false;
      }
      if (!_migrationCompleted) {
        _migrationCompleted = await _migratePlaintextTokens(database);
      }
    } catch (_) {
      final database = _db;
      _db = null;
      _migrationCompleted = false;
      if (database != null && database.isOpen) {
        try {
          await database.close();
        } catch (_) {}
      }
      rethrow;
    }
  }

  Map<String, dynamic> _scrubbedRowMap(AccountPersist todo) {
    final map = Map<String, dynamic>.from(todo.toJson());
    map[columnAccessToken] = '';
    map[columnRefreshToken] = '';
    map[columnDeviceToken] = '';
    map[columnPassWord] = '';
    return map;
  }

  Future<AccountPersist> _hydrateAccount(Map<String, dynamic> row) async {
    final account = AccountPersist.fromJson(row);
    final id = account.id;
    if (id == null) {
      return account;
    }
    try {
      final tokens = await _tokenStorage.read(id);
      if (tokens != null) {
        account.accessToken = tokens.accessToken;
        account.refreshToken = tokens.refreshToken;
        account.deviceToken = tokens.deviceToken;
      }
    } catch (_) {
      // Gracefully degrade if platform secure storage (Android Keystore /
      // desktop keyring) is unavailable so app startup does not crash.
    }
    return account;
  }

  Future<bool> _migratePlaintextTokens(Database database) async {
    final rows = await database.query(
      tableAccount,
      columns: [
        columnId,
        columnAccessToken,
        columnRefreshToken,
        columnDeviceToken,
        columnPassWord,
      ],
      where:
          "$columnAccessToken != '' OR $columnRefreshToken != '' OR $columnDeviceToken != '' OR $columnPassWord != ''",
    );
    if (rows.isEmpty) {
      return true;
    }
    bool migratedAny = false;
    bool allSucceeded = true;
    for (final row in rows) {
      final id = row[columnId] as int?;
      if (id == null) continue;
      final accessToken = (row[columnAccessToken] as String?) ?? '';
      final refreshToken = (row[columnRefreshToken] as String?) ?? '';
      final deviceToken = (row[columnDeviceToken] as String?) ?? '';
      final password = (row[columnPassWord] as String?) ?? '';
      final hasTokens = accessToken.isNotEmpty ||
          refreshToken.isNotEmpty ||
          deviceToken.isNotEmpty;
      final hasPassword = password.isNotEmpty;

      final updates = <String, Object?>{};
      if (hasTokens) {
        final tokens = AccountTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
          deviceToken: deviceToken,
        );
        try {
          await _tokenStorage.write(id, tokens);
          updates[columnAccessToken] = '';
          updates[columnRefreshToken] = '';
          updates[columnDeviceToken] = '';
        } catch (_) {
          // Keep startup non-fatal and preserve unmigrated rows if secure
          // storage is temporarily unavailable.
          allSucceeded = false;
        }
      }
      if (hasPassword) {
        updates[columnPassWord] = '';
      }
      if (updates.isNotEmpty) {
        await database.update(
          tableAccount,
          updates,
          where: '$columnId = ?',
          whereArgs: [id],
        );
        migratedAny = true;
      }
    }
    if (migratedAny) {
      try {
        await database.execute('VACUUM');
      } catch (_) {
        // Best-effort compaction to scrub freed SQLite pages.
      }
    }
    return allSucceeded;
  }

  Future<void> _deleteTokensSafely(int id) async {
    try {
      await _tokenStorage.delete(id);
    } catch (_) {
      // Best-effort secure storage cleanup.
    }
  }

  Future<AccountPersist> insert(AccountPersist todo) async {
    final tokens = AccountTokens(
      accessToken: todo.accessToken,
      refreshToken: todo.refreshToken,
      deviceToken: todo.deviceToken,
    );
    final existingId = todo.id;
    if (existingId != null) {
      await _tokenStorage.write(existingId, tokens);
      todo.id = await db.insert(tableAccount, _scrubbedRowMap(todo),
          conflictAlgorithm: ConflictAlgorithm.replace);
      return todo;
    }

    final insertedId = await db.insert(tableAccount, _scrubbedRowMap(todo),
        conflictAlgorithm: ConflictAlgorithm.replace);
    try {
      await _tokenStorage.write(insertedId, tokens);
    } catch (_) {
      await db.delete(tableAccount, where: '$columnId = ?', whereArgs: [insertedId]);
      rethrow;
    }
    todo.id = insertedId;
    return todo;
  }

  Future<AccountPersist?> getAccount(int id) async {
    List<Map<String, dynamic>> maps = await db.query(tableAccount,
        columns: [
          columnId,
          columnUserImage,
          columnAccessToken,
          columnRefreshToken,
          columnDeviceToken,
          columnUserId,
          columnName,
          columnPassWord,
          columnAccount,
          columnMailAddress,
          columnIsPremium,
          columnXRestrict,
          columnIsMailAuthorized
        ],
        where: '$columnId = ?',
        whereArgs: [id]);
    if (maps.isNotEmpty) {
      return await _hydrateAccount(maps.first);
    }
    return null;
  }

  Future<List<AccountPersist>> getAllAccount() async {
    final maps = await db.query(tableAccount, columns: [
      columnId,
      columnUserImage,
      columnAccessToken,
      columnRefreshToken,
      columnDeviceToken,
      columnUserId,
      columnName,
      columnAccount,
      columnMailAddress,
      columnPassWord,
      columnIsPremium,
      columnXRestrict,
      columnIsMailAuthorized
    ]);

    return Future.wait(maps.map(_hydrateAccount));
  }

  Future<int> delete(int id) async {
    await _deleteTokensSafely(id);
    return await db
        .delete(tableAccount, where: '$columnId = ?', whereArgs: [id]);
  }

  Future<int> deleteByUserId(String userId) async {
    final rows = await db.query(
      tableAccount,
      columns: [columnId],
      where: '$columnUserId = ?',
      whereArgs: [userId],
    );
    await Future.wait(
      rows
          .map((row) => row[columnId] as int?)
          .whereType<int>()
          .map(_deleteTokensSafely),
    );
    return await db
        .delete(tableAccount, where: '$columnUserId = ?', whereArgs: [userId]);
  }

  Future<int> deleteAll() async {
    final rows = await db.query(tableAccount, columns: [columnId]);
    await Future.wait(
      rows
          .map((row) => row[columnId] as int?)
          .whereType<int>()
          .map(_deleteTokensSafely),
    );
    return await db.delete(tableAccount);
  }

  Future<int> update(AccountPersist todo) async {
    final id = todo.id;
    if (id != null) {
      await _tokenStorage.write(
        id,
        AccountTokens(
          accessToken: todo.accessToken,
          refreshToken: todo.refreshToken,
          deviceToken: todo.deviceToken,
        ),
      );
    }
    return await db.update(tableAccount, _scrubbedRowMap(todo),
        where: '$columnId = ?', whereArgs: [todo.id]);
  }

  Future<void> close() async {
    final inFlight = _openFuture;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
    }
    final database = _db;
    _db = null;
    _openFuture = null;
    _migrationCompleted = false;
    if (database != null && database.isOpen) {
      await database.close();
    }
  }
}

@JsonSerializable()
class AccountPersist {
  int? id;
  @JsonKey(name: 'user_id')
  String userId;
  @JsonKey(name: 'user_image')
  String userImage;
  @JsonKey(name: 'access_token')
  String accessToken;
  @JsonKey(name: 'refresh_token')
  String refreshToken;
  @JsonKey(name: 'device_token')
  String deviceToken;
  String name;
  String account;
  @JsonKey(name: 'mail_address')
  String mailAddress;
  @JsonKey(name: 'password')
  String passWord;
  @JsonKey(name: 'is_premium')
  int isPremium;
  @JsonKey(name: 'x_restrict')
  int xRestrict;
  @JsonKey(name: 'is_mail_authorized')
  int isMailAuthorized;

  AccountPersist(
      {required this.userId,
      this.id,
      required this.userImage,
      required this.accessToken,
      required this.refreshToken,
      required this.deviceToken,
      required this.passWord,
      required this.name,
      required this.account,
      required this.mailAddress,
      required this.isPremium,
      required this.xRestrict,
      required this.isMailAuthorized});

  factory AccountPersist.fromJson(Map<String, dynamic> json) =>
      _$AccountPersistFromJson(json);

  Map<String, dynamic> toJson() => _$AccountPersistToJson(this);
}

extension AccountPersistEx on AccountPersist {
  String hiddenEmail() {
    final splits = mailAddress.split('@');
    var preText = '';
    for (var i = 0; i < splits[0].length; i++) {
      preText += '*';
    }
    return '${preText}@${splits[1]}';
  }
}

@JsonSerializable()
class AccountResponse {
  @JsonKey(name: "access_token")
  String accessToken;
  @JsonKey(name: "expires_in")
  int expiresIn;
  @JsonKey(name: "token_type")
  String tokenType;
  String scope;
  @JsonKey(name: 'refresh_token')
  String refreshToken;
  User user;

  factory AccountResponse.fromJson(Map<String, dynamic> json) =>
      _$AccountResponseFromJson(json);

  Map<String, dynamic> toJson() => _$AccountResponseToJson(this);

  AccountResponse(
      {required this.accessToken,
      required this.expiresIn,
      required this.tokenType,
      required this.scope,
      required this.refreshToken,
      required this.user});
}

@JsonSerializable()
class User {
  @JsonKey(name: 'profile_image_urls')
  ProfileImageUrls profileImageUrls;
  String id;
  String name;
  String account;
  @JsonKey(name: 'mail_address')
  String mailAddress;
  @JsonKey(name: 'is_premium')
  bool isPremium;
  @JsonKey(name: 'x_restrict')
  int xRestrict;
  @JsonKey(name: 'is_mail_authorized')
  bool isMailAuthorized;
  @JsonKey(name: 'require_policy_agreement')
  bool? requirePolicyAgreement;

  User(
      {required this.profileImageUrls,
      required this.id,
      required this.name,
      required this.account,
      required this.mailAddress,
      required this.isPremium,
      required this.xRestrict,
      required this.isMailAuthorized});

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);

  Map<String, dynamic> toJson() => _$UserToJson(this);
}

@JsonSerializable()
class ProfileImageUrls {
  @JsonKey(name: "px_16x16")
  String px16x16;
  @JsonKey(name: "px_50x50")
  String px50x50;
  @JsonKey(name: "px_170x170")
  String px170x170;

  ProfileImageUrls(
      {required this.px16x16, required this.px50x50, required this.px170x170});

  factory ProfileImageUrls.fromJson(Map<String, dynamic> json) =>
      _$ProfileImageUrlsFromJson(json);

  Map<String, dynamic> toJson() => _$ProfileImageUrlsToJson(this);
}
