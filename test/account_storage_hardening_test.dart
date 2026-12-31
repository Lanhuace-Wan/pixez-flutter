import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/fluent/page/account/edit/account_edit_page.dart'
    as fluent_edit;
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/network/account_client.dart';
import 'package:pixez/page/account/edit/account_edit_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/store/account_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryAccountTokenStorage implements AccountTokenStorage {
  final Map<int, AccountTokens> store = {};
  bool failReads = false;
  bool failWrites = false;
  Duration readDelay = Duration.zero;
  Duration deleteDelay = Duration.zero;
  int readCount = 0;
  int writeCount = 0;
  int deleteCount = 0;
  int _activeReads = 0;
  int _activeDeletes = 0;
  int maxConcurrentReads = 0;
  int maxConcurrentDeletes = 0;

  void resetMetrics() {
    readCount = 0;
    writeCount = 0;
    deleteCount = 0;
    maxConcurrentReads = 0;
    maxConcurrentDeletes = 0;
  }

  @override
  Future<AccountTokens?> read(int accountId) async {
    readCount++;
    _activeReads++;
    maxConcurrentReads = math.max(maxConcurrentReads, _activeReads);
    try {
      if (readDelay > Duration.zero) {
        await Future<void>.delayed(readDelay);
      }
      if (failReads) {
        throw Exception('Simulated Keystore/keyring read failure');
      }
      return store[accountId];
    } finally {
      _activeReads--;
    }
  }

  @override
  Future<void> write(int accountId, AccountTokens tokens) async {
    writeCount++;
    if (failWrites) {
      throw Exception('Simulated Keystore/keyring write failure');
    }
    store[accountId] = tokens;
  }

  @override
  Future<void> delete(int accountId) async {
    deleteCount++;
    _activeDeletes++;
    maxConcurrentDeletes = math.max(maxConcurrentDeletes, _activeDeletes);
    try {
      if (deleteDelay > Duration.zero) {
        await Future<void>.delayed(deleteDelay);
      }
      store.remove(accountId);
    } finally {
      _activeDeletes--;
    }
  }
}

class _FakeAccountEditStore extends AccountEditStore {
  int fetchCount = 0;
  String? lastEmail;
  String? lastNewPassword;
  String? lastOldPassword;
  bool nextResult = true;

  @override
  Future<bool> fetch(
    String newMailAddress,
    newPassword,
    oldPassword,
    newUserAccount,
  ) async {
    fetchCount++;
    lastEmail = newMailAddress;
    lastNewPassword = newPassword as String?;
    lastOldPassword = oldPassword as String?;
    return nextResult;
  }
}

class _CapturingHttpAdapter implements HttpClientAdapter {
  int requestCount = 0;
  RequestOptions? lastRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestCount++;
    lastRequest = options;
    return ResponseBody.fromString(
      '{"error":false}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

AccountPersist _sampleAccount({
  int? id,
  String userId = '10001',
  String accessToken = 'INERT_ACCESS_TOKEN_MARKER_12345',
  String refreshToken = 'INERT_REFRESH_TOKEN_MARKER_67890',
  String deviceToken = 'INERT_DEVICE_TOKEN_MARKER_ABCDE',
  String passWord = 'no more',
}) {
  return AccountPersist(
    id: id,
    userId: userId,
    userImage: 'https://example.invalid/avatar.png',
    accessToken: accessToken,
    refreshToken: refreshToken,
    deviceToken: deviceToken,
    passWord: passWord,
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

  test('insert and update do not leave plaintext passwords in account.db',
      () async {
    const insertMarker = 'INERT_INSERT_PASSWORD_MARKER_12345';
    const updateMarker = 'INERT_UPDATE_PASSWORD_MARKER_67890';

    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    final inserted =
        await provider.insert(_sampleAccount(passWord: insertMarker));
    expect(inserted.id, isNotNull);

    final rowsAfterInsert = await provider.db.query(
      tableAccount,
      columns: [columnPassWord, columnAccessToken],
      where: '$columnId = ?',
      whereArgs: [inserted.id],
    );
    expect(rowsAfterInsert.first[columnPassWord], '');
    expect(rowsAfterInsert.first[columnAccessToken], '');

    inserted.passWord = updateMarker;
    await provider.update(inserted);

    final rowsAfterUpdate = await provider.db.query(
      tableAccount,
      columns: [columnPassWord, columnAccessToken],
      where: '$columnId = ?',
      whereArgs: [inserted.id],
    );
    expect(rowsAfterUpdate.first[columnPassWord], '');
    expect(rowsAfterUpdate.first[columnAccessToken], '');

    await provider.close();

    final rawDb = readRawAccountDbBytesAsLatin1();
    expect(rawDb, isNot(contains(insertMarker)));
    expect(rawDb, isNot(contains(updateMarker)));
  });

  test(
      'open migrates and scrubs legacy plaintext passwords without clobbering migrated tokens',
      () async {
    const legacyMarker = 'INERT_LEGACY_PASSWORD_MARKER_54321';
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
    final legacyId1 = await legacyDb.insert(
      tableAccount,
      _sampleAccount(userId: 'u1', passWord: legacyMarker).toJson(),
    );
    final legacyId2 = await legacyDb.insert(
      tableAccount,
      _sampleAccount(
        userId: 'u2',
        accessToken: '',
        refreshToken: '',
        deviceToken: '',
        passWord: 'no more',
      ).toJson(),
    );
    await legacyDb.close();

    // Pre-seed already-migrated OAuth tokens for account 2.
    tokenStorage.store[legacyId2] = const AccountTokens(
      accessToken: 'EXISTING_SECURE_ACCESS_TOKEN',
      refreshToken: 'EXISTING_SECURE_REFRESH_TOKEN',
      deviceToken: 'EXISTING_SECURE_DEVICE_TOKEN',
    );

    final rawBefore = readRawAccountDbBytesAsLatin1();
    expect(rawBefore, contains(legacyMarker));
    expect(rawBefore, contains('no more'));

    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    final rows = await provider.db.query(
      tableAccount,
      columns: [columnId, columnPassWord, columnAccessToken],
      orderBy: '$columnId ASC',
    );
    expect(rows.length, 2);
    expect(rows[0][columnPassWord], '');
    expect(rows[0][columnAccessToken], '');
    expect(rows[1][columnPassWord], '');

    // Verify account 1 tokens migrated and account 2 tokens preserved.
    expect(tokenStorage.store[legacyId1]?.accessToken,
        'INERT_ACCESS_TOKEN_MARKER_12345');
    expect(tokenStorage.store[legacyId2]?.accessToken,
        'EXISTING_SECURE_ACCESS_TOKEN');

    await provider.close();

    final rawAfter = readRawAccountDbBytesAsLatin1();
    expect(rawAfter, isNot(contains(legacyMarker)));
    expect(rawAfter, isNot(contains('no more')));
  });

  test('open scrubs legacy password even when secure storage writes fail',
      () async {
    const legacyMarker = 'INERT_FAIL_WRITE_PASSWORD_MARKER_99999';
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
      _sampleAccount(passWord: legacyMarker).toJson(),
    );
    await legacyDb.close();

    tokenStorage.failWrites = true;
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    final rows = await provider.db.query(
      tableAccount,
      columns: [columnPassWord, columnAccessToken],
      where: '$columnId = ?',
      whereArgs: [legacyId],
    );
    expect(rows.first[columnPassWord], '');
    expect(rows.first[columnAccessToken], 'INERT_ACCESS_TOKEN_MARKER_12345');

    await provider.close();

    final rawAfter = readRawAccountDbBytesAsLatin1();
    expect(rawAfter, isNot(contains(legacyMarker)));
  });

  test(
      'AccountClient.accountEdit rejects empty or placeholder fallback password without sending request',
      () async {
    final adapter = _CapturingHttpAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://accounts.pixiv.net'));
    dio.httpClientAdapter = adapter;
    final client = AccountClient(httpClient: dio);

    for (final storedPassword in ['', 'no more']) {
      accountStore.now = _sampleAccount(passWord: storedPassword);
      await expectLater(
        () => client.accountEdit(newMailAddress: 'new@example.invalid'),
        throwsArgumentError,
      );
      expect(adapter.requestCount, 0);
    }
  });

  testWidgets(
      'Fluent AccountEditPage prompts for current password on email save and does not persist new password',
      (WidgetTester tester) async {
    const secureStorageChannel =
        MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final secureValues = <String, String>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async {
      final args = (call.arguments as Map?) ?? const {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'write':
          if (key != null) {
            secureValues[key] = (args['value'] as String?) ?? '';
          }
          return null;
        case 'read':
          return key == null ? null : secureValues[key];
        case 'delete':
          if (key != null) {
            secureValues.remove(key);
          }
          return null;
        default:
          return null;
      }
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(secureStorageChannel, null);
    });

    await tester.runAsync(() async {
      final provider = AccountProvider(tokenStorage: tokenStorage);
      await provider.open();
      accountStore.now = await provider.insert(_sampleAccount(passWord: ''));
      await provider.close();
    });
    final store = _FakeAccountEditStore();

    await tester.pumpWidget(
      fluent.FluentApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const fluent.Locale('en'),
        home: fluent_edit.AccountEditPage(accountEditStore: store),
      ),
    );
    await tester.pumpAndSettle();

    // Saving email without stored password prompts for current password.
    await tester.tap(find.byIcon(fluent.FluentIcons.save));
    await tester.pumpAndSettle();
    expect(find.byType(fluent.ContentDialog), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(fluent.ContentDialog),
        matching: find.byType(fluent.PasswordBox),
      ),
      'typed_current_pw',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(fluent.ContentDialog),
        matching: find.byType(fluent.FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));

    expect(store.fetchCount, 1);
    expect(store.lastOldPassword, 'typed_current_pw');
    expect(accountStore.now!.passWord, '');

    // Changing password does not persist the new password to accountStore.now.
    await tester.tap(find.byIcon(fluent.FluentIcons.lock));
    await tester.pumpAndSettle();

    final passwordBoxes = find.descendant(
      of: find.byType(fluent.ContentDialog),
      matching: find.byType(fluent.PasswordBox),
    );
    await tester.enterText(passwordBoxes.at(1), 'new_secret_pw');
    await tester.tap(
      find.descendant(
        of: find.byType(fluent.ContentDialog),
        matching: find.byType(fluent.FilledButton),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 150));

    expect(store.fetchCount, 2);
    expect(store.lastNewPassword, 'new_secret_pw');
    expect(accountStore.now!.passWord, '');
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

  test(
      'repeated and concurrent open() calls cache db handle, run migration once, retry on failure, and reset on close()',
      () async {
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
    await legacyDb.insert(tableAccount, _sampleAccount().toJson());
    await legacyDb.close();

    // First: fail secure-storage writes so migration stays incomplete and retries.
    tokenStorage.failWrites = true;
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await Future.wait([provider.open(), provider.open(), provider.open()]);
    expect(tokenStorage.writeCount, 1);

    // Re-enable writes: next open() reuses the open DB handle and completes migration.
    final handleBeforeRetry = provider.db;
    tokenStorage.failWrites = false;
    await provider.open();
    expect(identical(provider.db, handleBeforeRetry), isTrue);
    expect(tokenStorage.writeCount, 2);

    // Subsequent repeated and concurrent open() calls reuse handle and do not re-migrate.
    await Future.wait([provider.open(), provider.open()]);
    expect(identical(provider.db, handleBeforeRetry), isTrue);
    expect(tokenStorage.writeCount, 2);

    // close() clears cached handle and allows clean reopen.
    await provider.close();
    expect(() => provider.db, throwsStateError);

    await provider.open();
    expect(provider.db.isOpen, isTrue);
    expect(identical(provider.db, handleBeforeRetry), isFalse);
    await provider.close();
  });

  test('idx_account_user_id exists on fresh v2 database and after v1 upgrade',
      () async {
    Future<bool> hasUserIdIndex(Database database) async {
      final indexes = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = ?",
        [tableAccount],
      );
      return indexes.any((row) => row['name'] == 'idx_account_user_id');
    }

    Future<int> getUserVersion(Database database) async {
      final result = await database.rawQuery('PRAGMA user_version');
      return (result.first.values.first as int?) ?? 0;
    }

    // 1. Fresh v2 creation.
    final freshProvider = AccountProvider(tokenStorage: tokenStorage);
    await freshProvider.open();
    expect(await getUserVersion(freshProvider.db), 2);
    expect(await hasUserIdIndex(freshProvider.db), isTrue);
    await freshProvider.close();

    // 2. Legacy v1 upgrade.
    final dbFile = File(p.join(tempDir.path, 'account.db'));
    await dbFile.delete();
    final legacyDb = await openDatabase(
      dbFile.path,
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
    expect(await hasUserIdIndex(legacyDb), isFalse);
    await legacyDb.close();

    final upgradedProvider = AccountProvider(tokenStorage: tokenStorage);
    await upgradedProvider.open();
    expect(await getUserVersion(upgradedProvider.db), 2);
    expect(await hasUserIdIndex(upgradedProvider.db), isTrue);
    await upgradedProvider.close();
  });

  test(
      'getAllAccount(), deleteByUserId(), and deleteAll() issue concurrent token calls and preserve row order',
      () async {
    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();

    for (var i = 1; i <= 5; i++) {
      await provider.insert(
        _sampleAccount(
          userId: i <= 3 ? 'dup_user' : 'user_$i',
          accessToken: 'ACCESS_$i',
          refreshToken: 'REFRESH_$i',
          deviceToken: 'DEVICE_$i',
        ),
      );
    }

    tokenStorage.resetMetrics();
    tokenStorage.readDelay = const Duration(milliseconds: 30);
    final all = await provider.getAllAccount();
    expect(all.length, 5);
    expect(all.map((a) => a.accessToken).toList(), [
      'ACCESS_1',
      'ACCESS_2',
      'ACCESS_3',
      'ACCESS_4',
      'ACCESS_5',
    ]);
    expect(tokenStorage.readCount, 5);
    expect(tokenStorage.maxConcurrentReads, greaterThan(1));

    tokenStorage.resetMetrics();
    tokenStorage.deleteDelay = const Duration(milliseconds: 30);
    final deletedDup = await provider.deleteByUserId('dup_user');
    expect(deletedDup, 3);
    expect(tokenStorage.deleteCount, 3);
    expect(tokenStorage.maxConcurrentDeletes, greaterThan(1));

    tokenStorage.resetMetrics();
    final deletedRest = await provider.deleteAll();
    expect(deletedRest, 2);
    expect(tokenStorage.deleteCount, 2);
    expect(tokenStorage.maxConcurrentDeletes, greaterThan(1));

    await provider.close();
  });

  test(
      'AccountStore coalesces concurrent fetch() calls and updates/deletes in memory without full re-hydration',
      () async {
    SharedPreferences.setMockInitialValues({'account_select_num': 0});

    final store = AccountStore();
    store.accountProvider = AccountProvider(tokenStorage: tokenStorage);
    await store.accountProvider.open();

    final a1 = await store.accountProvider.insert(
      _sampleAccount(userId: 'u1', accessToken: 'TOKEN_1'),
    );
    final a2 = await store.accountProvider.insert(
      _sampleAccount(userId: 'u2', accessToken: 'TOKEN_2'),
    );
    final a3 = await store.accountProvider.insert(
      _sampleAccount(userId: 'u3', accessToken: 'TOKEN_3'),
    );

    // Concurrent fetch() calls coalesce into a single getAllAccount() load.
    tokenStorage.resetMetrics();
    tokenStorage.readDelay = const Duration(milliseconds: 25);
    await Future.wait([store.fetch(), store.fetch(), store.fetch()]);
    expect(tokenStorage.readCount, 3);
    expect(store.accounts.length, 3);
    expect(store.index, 0);
    expect(store.now?.id, a1.id);
    expect(store.feching, isFalse);

    // updateSingle() for active account updates in memory without re-hydrating.
    tokenStorage.resetMetrics();
    final updatedA1 = _sampleAccount(
      id: a1.id,
      userId: 'u1',
      accessToken: 'TOKEN_1_REFRESHED',
    );
    await store.updateSingle(updatedA1);
    expect(tokenStorage.writeCount, 1);
    expect(tokenStorage.readCount, 0);
    expect(store.now?.accessToken, 'TOKEN_1_REFRESHED');
    expect(store.accounts[0].accessToken, 'TOKEN_1_REFRESHED');

    // updateSingle() for non-active account updates accounts list without changing now.
    tokenStorage.resetMetrics();
    final updatedA2 = _sampleAccount(
      id: a2.id,
      userId: 'u2',
      accessToken: 'TOKEN_2_REFRESHED',
    );
    await store.updateSingle(updatedA2);
    expect(tokenStorage.writeCount, 1);
    expect(tokenStorage.readCount, 0);
    expect(store.accounts[1].accessToken, 'TOKEN_2_REFRESHED');
    expect(store.now?.id, a1.id);

    // deleteSingle() removes from memory and adjusts active index without re-hydrating.
    store.index = 1;
    store.now = store.accounts[1];
    tokenStorage.resetMetrics();
    await store.deleteSingle(a1.id!);
    expect(tokenStorage.deleteCount, 1);
    expect(tokenStorage.readCount, 0);
    expect(store.accounts.length, 2);
    expect(store.index, 0);
    expect(store.now?.id, a2.id);

    // Fallback to fetch() when account is missing from memory.
    final coldStore = AccountStore();
    coldStore.accountProvider = AccountProvider(tokenStorage: tokenStorage);
    tokenStorage.resetMetrics();
    tokenStorage.readDelay = Duration.zero;
    await coldStore.updateSingle(
      _sampleAccount(
        id: a3.id,
        userId: 'u3',
        accessToken: 'TOKEN_3_UPDATED',
      ),
    );
    expect(tokenStorage.readCount, 2);
    expect(coldStore.accounts.length, 2);
    expect(
      coldStore.accounts.firstWhere((a) => a.id == a3.id).accessToken,
      'TOKEN_3_UPDATED',
    );

    await coldStore.accountProvider.close();
    await store.accountProvider.close();
  });

  test(
      'benchmark: parallel getAllAccount() significantly outperforms serial keystore reads',
      () async {
    const accountCount = 6;
    const keystoreDelay = Duration(milliseconds: 25);

    final provider = AccountProvider(tokenStorage: tokenStorage);
    await provider.open();
    final insertedIds = <int>[];
    for (var i = 0; i < accountCount; i++) {
      final inserted = await provider.insert(
        _sampleAccount(
          userId: 'bench_$i',
          accessToken: 'BENCH_TOKEN_$i',
        ),
      );
      insertedIds.add(inserted.id!);
    }

    tokenStorage.readDelay = keystoreDelay;

    // Baseline: serial hydration loop (pre-optimization).
    tokenStorage.resetMetrics();
    final serialSw = Stopwatch()..start();
    for (final id in insertedIds) {
      await tokenStorage.read(id);
    }
    serialSw.stop();
    final serialReads = tokenStorage.readCount;

    // Post-fix: parallel Future.wait hydration in getAllAccount().
    tokenStorage.resetMetrics();
    final parallelSw = Stopwatch()..start();
    final accounts = await provider.getAllAccount();
    parallelSw.stop();
    final parallelReads = tokenStorage.readCount;

    final serialMs = serialSw.elapsedMilliseconds;
    final parallelMs = parallelSw.elapsedMilliseconds;
    final speedup = serialMs / (parallelMs == 0 ? 1 : parallelMs);
    // ignore: avoid_print
    print(
      'Benchmark (getAllAccount with $accountCount accounts @ 25ms keystore read): '
      'serial=${serialMs}ms (reads=$serialReads), '
      'parallel=${parallelMs}ms (reads=$parallelReads, maxConcurrency=${tokenStorage.maxConcurrentReads}), '
      'speedup=${speedup.toStringAsFixed(2)}x',
    );

    expect(accounts.length, accountCount);
    expect(parallelReads, accountCount);
    expect(tokenStorage.maxConcurrentReads, accountCount);
    expect(serialMs, greaterThanOrEqualTo(125));
    expect(parallelMs, lessThan(100));
    expect(speedup, greaterThanOrEqualTo(2.0));

    await provider.close();
  });
}
