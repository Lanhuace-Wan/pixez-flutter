import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/models/account.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryAccountTokenStorage implements AccountTokenStorage {
  final Map<int, AccountTokens> store = {};
  bool failReads = false;
  bool failWrites = false;

  @override
  Future<AccountTokens?> read(int accountId) async {
    if (failReads) {
      throw Exception('Simulated Keystore/keyring read failure');
    }
    return store[accountId];
  }

  @override
  Future<void> write(int accountId, AccountTokens tokens) async {
    if (failWrites) {
      throw Exception('Simulated Keystore/keyring write failure');
    }
    store[accountId] = tokens;
  }

  @override
  Future<void> delete(int accountId) async {
    store.remove(accountId);
  }
}

AccountPersist _sampleAccount({
  int? id,
  String userId = '10001',
  String accessToken = 'INERT_ACCESS_TOKEN_MARKER_12345',
  String refreshToken = 'INERT_REFRESH_TOKEN_MARKER_67890',
  String deviceToken = 'INERT_DEVICE_TOKEN_MARKER_ABCDE',
}) {
  return AccountPersist(
    id: id,
    userId: userId,
    userImage: 'https://example.invalid/avatar.png',
    accessToken: accessToken,
    refreshToken: refreshToken,
    deviceToken: deviceToken,
    passWord: 'no more',
    name: 'Test User',
    account: 'test_user',
    mailAddress: 'user@example.invalid',
    isPremium: 0,
    xRestrict: 0,
    isMailAuthorized: 1,
  );
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late _InMemoryAccountTokenStorage tokenStorage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('pixez_account_hardening_');
    await databaseFactory.setDatabasesPath(tempDir.path);
    tokenStorage = _InMemoryAccountTokenStorage();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  String readRawAccountDbBytesAsLatin1() {
    final dbFile = File(p.join(tempDir.path, 'account.db'));
    expect(dbFile.existsSync(), isTrue);
    return latin1.decode(dbFile.readAsBytesSync());
  }

  test('insert and update do not leave plaintext OAuth tokens in account.db',
      () async {
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    final inserted = await provider.insert(_sampleAccount());
    expect(inserted.id, isNotNull);

    final loaded = await provider.getAccount(inserted.id!);
    expect(loaded, isNotNull);
    expect(loaded!.accessToken, 'INERT_ACCESS_TOKEN_MARKER_12345');
    expect(loaded.refreshToken, 'INERT_REFRESH_TOKEN_MARKER_67890');
    expect(loaded.deviceToken, 'INERT_DEVICE_TOKEN_MARKER_ABCDE');

    final all = await provider.getAllAccount();
    expect(all.length, 1);
    expect(all.first.accessToken, 'INERT_ACCESS_TOKEN_MARKER_12345');
    expect(all.first.refreshToken, 'INERT_REFRESH_TOKEN_MARKER_67890');
    expect(all.first.deviceToken, 'INERT_DEVICE_TOKEN_MARKER_ABCDE');

    // Update tokens and verify they remain out of account.db.
    loaded.accessToken = 'INERT_ACCESS_TOKEN_UPDATED_99999';
    loaded.refreshToken = 'INERT_REFRESH_TOKEN_UPDATED_88888';
    loaded.deviceToken = 'INERT_DEVICE_TOKEN_UPDATED_77777';
    await provider.update(loaded);

    final reloaded = await provider.getAccount(inserted.id!);
    expect(reloaded!.accessToken, 'INERT_ACCESS_TOKEN_UPDATED_99999');
    expect(reloaded.refreshToken, 'INERT_REFRESH_TOKEN_UPDATED_88888');
    expect(reloaded.deviceToken, 'INERT_DEVICE_TOKEN_UPDATED_77777');

    await provider.close();

    final rawDb = readRawAccountDbBytesAsLatin1();
    expect(rawDb, isNot(contains('INERT_ACCESS_TOKEN_MARKER_12345')));
    expect(rawDb, isNot(contains('INERT_REFRESH_TOKEN_MARKER_67890')));
    expect(rawDb, isNot(contains('INERT_DEVICE_TOKEN_MARKER_ABCDE')));
    expect(rawDb, isNot(contains('INERT_ACCESS_TOKEN_UPDATED_99999')));
    expect(rawDb, isNot(contains('INERT_REFRESH_TOKEN_UPDATED_88888')));
    expect(rawDb, isNot(contains('INERT_DEVICE_TOKEN_UPDATED_77777')));
  });

  test('open migrates legacy plaintext rows and scrubs account.db', () async {
    // Seed a legacy plaintext account.db directly via SQLite.
    final dbPath = p.join(tempDir.path, 'account.db');
    final legacyDb = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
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
      },
    );
    final legacyId = await legacyDb.insert(
      tableAccount,
      _sampleAccount().toJson(),
    );
    await legacyDb.close();

    // Confirm legacy file starts with plaintext tokens.
    expect(
      readRawAccountDbBytesAsLatin1(),
      contains('INERT_ACCESS_TOKEN_MARKER_12345'),
    );

    // Opening with AccountProvider should migrate and scrub.
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    final accounts = await provider.getAllAccount();
    expect(accounts.length, 1);
    expect(accounts.first.id, legacyId);
    expect(accounts.first.accessToken, 'INERT_ACCESS_TOKEN_MARKER_12345');
    expect(accounts.first.refreshToken, 'INERT_REFRESH_TOKEN_MARKER_67890');
    expect(accounts.first.deviceToken, 'INERT_DEVICE_TOKEN_MARKER_ABCDE');
    expect(tokenStorage.store[legacyId]?.accessToken,
        'INERT_ACCESS_TOKEN_MARKER_12345');

    await provider.close();

    final rawDbAfterMigration = readRawAccountDbBytesAsLatin1();
    expect(rawDbAfterMigration,
        isNot(contains('INERT_ACCESS_TOKEN_MARKER_12345')));
    expect(rawDbAfterMigration,
        isNot(contains('INERT_REFRESH_TOKEN_MARKER_67890')));
    expect(rawDbAfterMigration,
        isNot(contains('INERT_DEVICE_TOKEN_MARKER_ABCDE')));
  });

  test('delete, deleteByUserId, and deleteAll remove secure storage tokens',
      () async {
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    final a1 = await provider.insert(_sampleAccount(userId: 'u1'));
    final a2 = await provider.insert(_sampleAccount(userId: 'u2'));
    final a3 = await provider.insert(_sampleAccount(userId: 'u3'));
    expect(tokenStorage.store.length, 3);

    await provider.delete(a1.id!);
    expect(tokenStorage.store.containsKey(a1.id!), isFalse);
    expect(tokenStorage.store.length, 2);

    await provider.deleteByUserId('u2');
    expect(tokenStorage.store.containsKey(a2.id!), isFalse);
    expect(tokenStorage.store.length, 1);

    await provider.deleteAll();
    expect(tokenStorage.store.containsKey(a3.id!), isFalse);
    expect(tokenStorage.store, isEmpty);

    await provider.close();
  });

  test('handles secure storage read unavailability gracefully without crashing',
      () async {
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();
    final inserted = await provider.insert(_sampleAccount());

    tokenStorage.failReads = true;
    final loaded = await provider.getAccount(inserted.id!);
    expect(loaded, isNotNull);
    expect(loaded!.accessToken, isEmpty);
    expect(loaded.refreshToken, isEmpty);

    final all = await provider.getAllAccount();
    expect(all.length, 1);
    expect(all.first.accessToken, isEmpty);

    await provider.close();
  });

  test('Android manifest and XML backup rules are hardened', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    expect(
      manifest,
      contains('android:fullBackupContent="@xml/backup_rules"'),
    );
    expect(manifest, isNot(contains('flutter_inappwebview.fileprovider')));
    expect(manifest, isNot(contains('file_provider_paths')));

    final legacyPaths =
        File('android/app/src/main/res/xml/file_provider_paths.xml');
    expect(legacyPaths.existsSync(), isFalse);

    final dataExtractionRules =
        File('android/app/src/main/res/xml/data_extraction_rules.xml')
            .readAsStringSync();
    expect(dataExtractionRules, contains('account.db'));
    expect(dataExtractionRules, contains('FlutterSecureStorage'));

    final backupRules =
        File('android/app/src/main/res/xml/backup_rules.xml').readAsStringSync();
    expect(backupRules, contains('account.db'));
    expect(backupRules, contains('FlutterSecureStorage'));
  });
}
