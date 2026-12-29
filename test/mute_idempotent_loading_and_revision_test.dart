import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart' as mobx;
import 'package:path/path.dart' as p;
import 'package:pixez/er/prefer.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/fluent/page/shield/shield_page.dart' as fluent_shield;
import 'package:pixez/fluent/page/user/users_page.dart' as fluent_users;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_comment_persist.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/shield/shield_page.dart' as material_shield;
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart' as material_users;
import 'package:pixez/store/mute_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _CountingBanUserIdProvider extends BanUserIdProvider {
  _CountingBanUserIdProvider(this.dbPath, {this.readCompleter});

  final String dbPath;
  Completer<void>? readCompleter;
  int openCalls = 0;
  int getAllAccountCalls = 0;

  void resetCounts() {
    openCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) {
    openCalls++;
    return super.open(path: path ?? dbPath);
  }

  @override
  Future<List<BanUserIdPersist>> getAllAccount() async {
    getAllAccountCalls++;
    if (readCompleter != null) {
      await readCompleter!.future;
    }
    return super.getAllAccount();
  }
}

class _CountingBanIllustIdProvider extends BanIllustIdProvider {
  _CountingBanIllustIdProvider(this.dbPath, {this.readCompleter});

  final String dbPath;
  Completer<void>? readCompleter;
  int openCalls = 0;
  int getAllAccountCalls = 0;

  void resetCounts() {
    openCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) {
    openCalls++;
    return super.open(path: path ?? dbPath);
  }

  @override
  Future<List<BanIllustIdPersist>> getAllAccount() async {
    getAllAccountCalls++;
    if (readCompleter != null) {
      await readCompleter!.future;
    }
    return super.getAllAccount();
  }
}

class _CountingBanTagProvider extends BanTagProvider {
  _CountingBanTagProvider(this.dbPath, {this.readCompleter});

  final String dbPath;
  Completer<void>? readCompleter;
  int openCalls = 0;
  int getAllAccountCalls = 0;

  void resetCounts() {
    openCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) {
    openCalls++;
    return super.open(path: path ?? dbPath);
  }

  @override
  Future<List<BanTagPersist>> getAllAccount() async {
    getAllAccountCalls++;
    if (readCompleter != null) {
      await readCompleter!.future;
    }
    return super.getAllAccount();
  }
}

class _CountingBanCommentProvider extends BanCommenProvider {
  _CountingBanCommentProvider(this.dbPath, {this.readCompleter});

  final String dbPath;
  Completer<void>? readCompleter;
  int openCalls = 0;
  int getAllAccountCalls = 0;

  void resetCounts() {
    openCalls = 0;
    getAllAccountCalls = 0;
  }

  @override
  Future<void> open({String? path}) {
    openCalls++;
    return super.open(path: path ?? dbPath);
  }

  @override
  Future<List<BanCommentPersist>> getAllAccount() async {
    getAllAccountCalls++;
    if (readCompleter != null) {
      await readCompleter!.future;
    }
    return super.getAllAccount();
  }
}

class _StubUserStore extends UserStore {
  _StubUserStore(super.id, super.userDetail, super.user);

  @override
  Future<void> firstFetch() async {
    // Avoid network calls in widget tests.
  }
}

Map<String, dynamic> _illustJson({
  required int id,
  required int userId,
  required List<String> tags,
  int illustAIType = 1,
}) {
  return <String, dynamic>{
    'id': id,
    'title': 'Illust $id',
    'type': 'illust',
    'image_urls': <String, dynamic>{
      'square_medium': 'https://example.com/$id/sq.jpg',
      'medium': 'https://example.com/$id/m.jpg',
      'large': 'https://example.com/$id/l.jpg',
    },
    'caption': '',
    'restrict': 0,
    'user': <String, dynamic>{
      'id': userId,
      'name': 'User $userId',
      'account': 'user_$userId',
      'profile_image_urls': <String, dynamic>{
        'medium': 'https://example.com/u/$userId.jpg',
      },
      'is_followed': false,
    },
    'tags': tags
        .map((name) => <String, dynamic>{'name': name, 'translated_name': name})
        .toList(),
    'tools': <String>[],
    'create_date': '2026-01-01T00:00:00+09:00',
    'page_count': 1,
    'width': 800,
    'height': 1200,
    'sanity_level': 2,
    'x_restrict': 0,
    'meta_single_page': <String, dynamic>{
      'original_image_url': 'https://example.com/$id/o.jpg',
    },
    'meta_pages': <dynamic>[],
    'total_view': 100,
    'total_bookmarks': 10,
    'is_bookmarked': false,
    'visible': true,
    'is_muted': false,
    'illust_ai_type': illustAIType,
    'total_comments': 0,
  };
}

Map<String, dynamic> _novelJson({
  required int id,
  required int userId,
  required List<String> tags,
}) {
  return <String, dynamic>{
    'id': id,
    'title': 'Novel $id',
    'caption': '',
    'restrict': 0,
    'x_restrict': 0,
    'is_original': true,
    'image_urls': <String, dynamic>{
      'square_medium': 'https://example.com/n/$id/sq.jpg',
      'medium': 'https://example.com/n/$id/m.jpg',
      'large': 'https://example.com/n/$id/l.jpg',
    },
    'create_date': '2026-01-01T00:00:00+09:00',
    'tags': tags
        .map(
          (name) => <String, dynamic>{
            'name': name,
            'added_by_uploaded_user': true,
            'translated_name': name,
          },
        )
        .toList(),
    'page_count': 1,
    'text_length': 1000,
    'user': <String, dynamic>{
      'id': userId,
      'name': 'Author $userId',
      'account': 'author_$userId',
      'profile_image_urls': <String, dynamic>{
        'medium': 'https://example.com/u/$userId.jpg',
      },
      'is_followed': false,
    },
    'series': <String, dynamic>{'id': null, 'title': null},
    'is_bookmarked': false,
    'total_bookmarks': 10,
    'total_view': 100,
    'visible': true,
    'total_comments': 0,
    'is_muted': false,
    'is_mypixiv_only': false,
    'is_x_restricted': false,
    'novel_ai_type': 1,
  };
}

Widget _buildMaterialHost(Widget child) {
  return MaterialApp(
    key: const ValueKey<String>('material_host'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en', 'US'),
    home: child,
  );
}

Widget _buildFluentHost(Widget child) {
  return fluent.FluentApp(
    key: const ValueKey<String>('fluent_host'),
    localizationsDelegates: <LocalizationsDelegate<dynamic>>[
      ...AppLocalizations.localizationsDelegates,
      fluent.FluentLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en', 'US'),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp(
      'pixez_mute_idempotent_test_',
    );
    await databaseFactory.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  MuteStore createIsolatedStore(
    String prefix, {
    Completer<void>? userReadCompleter,
    Completer<void>? illustReadCompleter,
    Completer<void>? tagReadCompleter,
    Completer<void>? commentReadCompleter,
  }) {
    final store = MuteStore();
    store.banUserIdProvider = _CountingBanUserIdProvider(
      p.join(tempDir.path, '${prefix}_users.db'),
      readCompleter: userReadCompleter,
    );
    store.banIllustIdProvider = _CountingBanIllustIdProvider(
      p.join(tempDir.path, '${prefix}_illusts.db'),
      readCompleter: illustReadCompleter,
    );
    store.banTagProvider = _CountingBanTagProvider(
      p.join(tempDir.path, '${prefix}_tags.db'),
      readCompleter: tagReadCompleter,
    );
    store.banCommentPersistProvider = _CountingBanCommentProvider(
      p.join(tempDir.path, '${prefix}_comments.db'),
      readCompleter: commentReadCompleter,
    );
    return store;
  }

  Future<void> closeStore(MuteStore store) async {
    await store.banUserIdProvider.close();
    await store.banIllustIdProvider.close();
    await store.banTagProvider.close();
    await store.banCommentPersistProvider.close();
  }

  group('Idempotent ensureBan*Loaded and in-flight deduplication', () {
    test(
      'ensureBan*Loaded deduplicates in-flight loads and skips repeat reads once loaded',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'ban_ai_illust': true,
        });
        await Prefer.init();

        final userGate = Completer<void>();
        final illustGate = Completer<void>();
        final tagGate = Completer<void>();
        final commentGate = Completer<void>();

        final store = createIsolatedStore(
          'dedup',
          userReadCompleter: userGate,
          illustReadCompleter: illustGate,
          tagReadCompleter: tagGate,
          commentReadCompleter: commentGate,
        );
        addTearDown(() => closeStore(store));

        final userProv = store.banUserIdProvider as _CountingBanUserIdProvider;
        final illustProv =
            store.banIllustIdProvider as _CountingBanIllustIdProvider;
        final tagProv = store.banTagProvider as _CountingBanTagProvider;
        final commentProv =
            store.banCommentPersistProvider as _CountingBanCommentProvider;

        // Seed storage before starting concurrent loads.
        await Future.wait([
          userProv.open(),
          illustProv.open(),
          tagProv.open(),
          commentProv.open(),
        ]);
        await userProv.insert(BanUserIdPersist(userId: '100', name: 'U100'));
        await illustProv.insert(
          BanIllustIdPersist(illustId: '200', name: 'I200'),
        );
        await tagProv.insert(BanTagPersist(name: 'blocked', translateName: ''));
        await commentProv.insert(
          BanCommentPersist(commentId: '300', name: 'C300'),
        );
        userProv.resetCounts();
        illustProv.resetCounts();
        tagProv.resetCounts();
        commentProv.resetCounts();

        // Start startup force-fetches and concurrent ensureBan*Loaded() calls
        // before the first loads finish.
        final pending = <Future<void>>[
          store.fetchBanUserIds(force: true),
          store.ensureBanUserIdsLoaded(),
          store.ensureBanUserIdsLoaded(),
          store.fetchBanIllusts(force: true),
          store.ensureBanIllustsLoaded(),
          store.fetchBanTags(force: true),
          store.ensureBanTagsLoaded(),
          store.ensureBanCommentsLoaded(),
          store.ensureBanCommentsLoaded(),
          store.ensureBanAILoaded(),
          store.ensureBanAILoaded(),
        ];

        userGate.complete();
        illustGate.complete();
        tagGate.complete();
        commentGate.complete();
        await Future.wait(pending);

        expect(userProv.getAllAccountCalls, equals(1));
        expect(illustProv.getAllAccountCalls, equals(1));
        expect(tagProv.getAllAccountCalls, equals(1));
        expect(commentProv.getAllAccountCalls, equals(1));
        expect(store.isBanAILoaded, isTrue);
        expect(store.isBanUserIdsLoaded, isTrue);
        expect(store.isBanIllustsLoaded, isTrue);
        expect(store.isBanTagsLoaded, isTrue);
        expect(store.isBanCommentsLoaded, isTrue);
        expect(store.banAIIllust, isTrue);

        // Repeat ensureBan*Loaded() calls perform 0 SQLite reads and 0 revision bumps.
        final revAfterLoad = store.revision;
        userProv.resetCounts();
        illustProv.resetCounts();
        tagProv.resetCounts();
        commentProv.resetCounts();

        await Future.wait([
          store.ensureBanAILoaded(),
          store.ensureBanUserIdsLoaded(),
          store.ensureBanIllustsLoaded(),
          store.ensureBanTagsLoaded(),
          store.ensureBanCommentsLoaded(),
        ]);

        expect(userProv.getAllAccountCalls, equals(0));
        expect(illustProv.getAllAccountCalls, equals(0));
        expect(tagProv.getAllAccountCalls, equals(0));
        expect(commentProv.getAllAccountCalls, equals(0));
        expect(store.revision, equals(revAfterLoad));
      },
    );
  });

  group('Change-checked updates and revision stability', () {
    test(
      'direct force-fetches with unchanged storage data keep revision and ObservableLists stable',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'ban_ai_illust': true,
        });
        await Prefer.init();

        final store = createIsolatedStore('unchanged_fetch');
        addTearDown(() => closeStore(store));

        await Future.wait([
          store.banUserIdProvider.open(),
          store.banIllustIdProvider.open(),
          store.banTagProvider.open(),
          store.banCommentPersistProvider.open(),
        ]);
        await store.banUserIdProvider.insert(
          BanUserIdPersist(userId: '101', name: 'Artist 101'),
        );
        await store.banIllustIdProvider.insert(
          BanIllustIdPersist(illustId: '202', name: 'Illust 202'),
        );
        await store.banTagProvider.insert(
          BanTagPersist(name: 'spoiler', translateName: 'Spoiler'),
        );
        await store.banCommentPersistProvider.insert(
          BanCommentPersist(commentId: '303', name: 'Comment 303'),
        );

        await Future.wait([
          store.fetchBanAI(),
          store.fetchBanUserIds(force: true),
          store.fetchBanIllusts(force: true),
          store.fetchBanTags(force: true),
          store.fetchBanComments(force: true),
        ]);

        final revAfterInitial = store.revision;

        var listNotifications = 0;
        final disposer = mobx.autorun((_) {
          store.banUserIds.length;
          store.banillusts.length;
          store.banTags.length;
          store.banComments.length;
          listNotifications++;
        });
        addTearDown(disposer);
        expect(listNotifications, equals(1));

        // Direct fetches with unchanged storage data must not touch revision or ObservableLists.
        await store.fetchBanAI();
        await store.fetchBanUserIds(force: true);
        await store.fetchBanIllusts(force: true);
        await store.fetchBanTags(force: true);
        await store.fetchBanComments(force: true);

        expect(store.revision, equals(revAfterInitial));
        expect(listNotifications, equals(1));
      },
    );

    test(
      'metadata-only row changes update ObservableList and lookup maps without incrementing revision',
      () {
        final store = MuteStore();

        store.updateBanUserIds(<BanUserIdPersist>[
          BanUserIdPersist(id: 1, userId: '500', name: 'Old Artist'),
        ]);
        store.updateBanIllusts(<BanIllustIdPersist>[
          BanIllustIdPersist(id: 1, illustId: '600', name: 'Old Illust'),
        ]);
        store.updateBanTags(<BanTagPersist>[
          BanTagPersist(id: 1, name: 'tag_a', translateName: 'Old Trans'),
        ]);
        store.updateBanComments(<BanCommentPersist>[
          BanCommentPersist(id: 1, commentId: '700', name: 'Old Comment'),
        ]);

        final revBeforeMetaUpdates = store.revision;

        // Change display name / row ID / translateName without changing effective rule sets.
        store.updateBanUserIds(<BanUserIdPersist>[
          BanUserIdPersist(id: 99, userId: '500', name: 'Renamed Artist'),
        ]);
        store.updateBanIllusts(<BanIllustIdPersist>[
          BanIllustIdPersist(id: 88, illustId: '600', name: 'Renamed Illust'),
        ]);
        store.updateBanTags(<BanTagPersist>[
          BanTagPersist(id: 77, name: 'tag_a', translateName: 'New Trans'),
        ]);
        store.updateBanComments(<BanCommentPersist>[
          BanCommentPersist(id: 66, commentId: '700', name: 'Renamed Comment'),
        ]);

        expect(store.revision, equals(revBeforeMetaUpdates));
        expect(store.banUserIds.single.name, equals('Renamed Artist'));
        expect(store.findBannedUser(500)?.name, equals('Renamed Artist'));
        expect(store.banillusts.single.name, equals('Renamed Illust'));
        expect(store.findBannedIllust(600)?.name, equals('Renamed Illust'));
        expect(store.banTags.single.translateName, equals('New Trans'));
        expect(store.banComments.single.name, equals('Renamed Comment'));
      },
    );
  });

  group('UsersPage and ShieldPage navigation over mounted feeds', () {
    testWidgets(
      'opening Material & Fluent UsersPage and ShieldPage after init performs 0 redundant reads, 0 revision increments, and 0 hateByUser evaluations',
      (WidgetTester tester) async {
        final origUserProv = muteStore.banUserIdProvider;
        final origIllustProv = muteStore.banIllustIdProvider;
        final origTagProv = muteStore.banTagProvider;
        final origCommentProv = muteStore.banCommentPersistProvider;
        final origHateCallback = debugOnHateByUserEvaluated;

        final userProv = _CountingBanUserIdProvider(
          p.join(tempDir.path, 'nav_users.db'),
        );
        final illustProv = _CountingBanIllustIdProvider(
          p.join(tempDir.path, 'nav_illusts.db'),
        );
        final tagProv = _CountingBanTagProvider(
          p.join(tempDir.path, 'nav_tags.db'),
        );
        final commentProv = _CountingBanCommentProvider(
          p.join(tempDir.path, 'nav_comments.db'),
        );

        muteStore.banUserIdProvider = userProv;
        muteStore.banIllustIdProvider = illustProv;
        muteStore.banTagProvider = tagProv;
        muteStore.banCommentPersistProvider = commentProv;

        addTearDown(() async {
          debugOnHateByUserEvaluated = origHateCallback;
          await tester.runAsync(() async {
            await userProv.close();
            await illustProv.close();
            await tagProv.close();
            await commentProv.close();
          });
          muteStore.banUserIdProvider = origUserProv;
          muteStore.banIllustIdProvider = origIllustProv;
          muteStore.banTagProvider = origTagProv;
          muteStore.banCommentPersistProvider = origCommentProv;
        });

        await tester.runAsync(() async {
          SharedPreferences.setMockInitialValues(<String, Object>{
            'ban_ai_illust': false,
          });
          await Prefer.init();

          await Future.wait([
            userProv.open(),
            illustProv.open(),
            tagProv.open(),
            commentProv.open(),
          ]);
          await userProv.deleteAll();
          await illustProv.deleteAll();
          await tagProv.deleteAll();
          await commentProv.deleteAll();

          await userProv.insert(
            BanUserIdPersist(userId: '9999', name: 'Blocked Artist'),
          );
          await illustProv.insert(
            BanIllustIdPersist(illustId: '8888', name: 'Blocked Illust'),
          );
          await tagProv.insert(
            BanTagPersist(name: 'blocked_tag', translateName: ''),
          );

          // Startup initialization (mirrors main.dart muteStore.init()).
          await muteStore.fetchBanAI();
          await Future.wait([
            muteStore.fetchBanUserIds(force: true),
            muteStore.fetchBanIllusts(force: true),
            muteStore.fetchBanTags(force: true),
          ]);
        });

        // Build mounted illustration and novel feed stores.
        final lightingStore = LightingStore(
          ApiSource(
            futureGet: () async => Response<Map<String, dynamic>>(
              requestOptions: RequestOptions(path: '/illusts'),
              data: <String, dynamic>{
                'illusts': List<Map<String, dynamic>>.generate(
                  20,
                  (i) => _illustJson(
                    id: i + 1,
                    userId: 100 + i,
                    tags: <String>['safe', 'tag_$i'],
                  ),
                ),
                'next_url': null,
              },
            ),
          ),
        );

        final novelController = EasyRefreshController(
          controlFinishLoad: true,
          controlFinishRefresh: true,
        );
        addTearDown(novelController.dispose);

        final novelStore = NovelLightingStore(
          () async => Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: '/novels'),
            data: <String, dynamic>{
              'novels': List<Map<String, dynamic>>.generate(
                20,
                (i) => _novelJson(
                  id: i + 1,
                  userId: 100 + i,
                  tags: <String>['safe', 'ntag_$i'],
                ),
              ),
              'next_url': null,
            },
          ),
          novelController,
        );

        await tester.runAsync(() async {
          await lightingStore.fetch();
          await novelStore.fetch();
        });
        expect(lightingStore.iStores.length, equals(20));
        expect(novelStore.novels.length, equals(20));

        // Mount background MobX Observers that call pruneMutedIfNeeded() just like
        // LightingPage and NovelLightingList.
        var hateEvaluations = 0;
        debugOnHateByUserEvaluated = () => hateEvaluations++;

        final feedHost = Column(
          children: <Widget>[
            Observer(
              builder: (_) {
                lightingStore.pruneMutedIfNeeded();
                return Text('illusts:${lightingStore.iStores.length}');
              },
            ),
            Observer(
              builder: (_) {
                novelStore.pruneMutedIfNeeded();
                return Text('novels:${novelStore.novels.length}');
              },
            ),
          ],
        );

        userProv.resetCounts();
        illustProv.resetCounts();
        tagProv.resetCounts();
        commentProv.resetCounts();
        final revBeforeNavigation = muteStore.revision;

        // 1. Open Material UsersPage (muted user 9999 avoids sub-store network calls).
        await tester.pumpWidget(
          _buildMaterialHost(
            Stack(
              children: <Widget>[
                feedHost,
                material_users.UsersPage(
                  id: 9999,
                  userStore: _StubUserStore(9999, null, null),
                ),
              ],
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();

        expect(userProv.getAllAccountCalls, equals(0));
        expect(muteStore.revision, equals(revBeforeNavigation));
        expect(hateEvaluations, equals(0));

        // 2. Open Fluent UsersPage.
        await tester.pumpWidget(
          _buildFluentHost(
            Stack(
              children: <Widget>[
                feedHost,
                fluent_users.UsersPage(
                  id: 9999,
                  userStore: _StubUserStore(9999, null, null),
                ),
              ],
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();

        expect(userProv.getAllAccountCalls, equals(0));
        expect(muteStore.revision, equals(revBeforeNavigation));
        expect(hateEvaluations, equals(0));

        // 3. Open Material ShieldPage twice.
        for (var openIndex = 0; openIndex < 2; openIndex++) {
          await tester.pumpWidget(
            _buildMaterialHost(
              Stack(
                children: <Widget>[
                  feedHost,
                  KeyedSubtree(
                    key: ValueKey<String>('material_shield_$openIndex'),
                    child: material_shield.ShieldPage(),
                  ),
                ],
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }

        // 4. Open Fluent ShieldPage twice.
        for (var openIndex = 0; openIndex < 2; openIndex++) {
          await tester.pumpWidget(
            _buildFluentHost(
              Stack(
                children: <Widget>[
                  feedHost,
                  KeyedSubtree(
                    key: ValueKey<String>('fluent_shield_$openIndex'),
                    child: fluent_shield.ShieldPage(),
                  ),
                ],
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }

        // Across all 4 ShieldPage opens: at most 1 initial load for banComments,
        // 0 redundant reads for already loaded lists, 0 revision increments,
        // and 0 background hateByUser() evaluations.
        expect(commentProv.getAllAccountCalls, lessThanOrEqualTo(1));
        expect(userProv.getAllAccountCalls, equals(0));
        expect(illustProv.getAllAccountCalls, equals(0));
        expect(tagProv.getAllAccountCalls, equals(0));
        expect(muteStore.revision, equals(revBeforeNavigation));
        expect(hateEvaluations, equals(0));

        // 5. Mutating a real mute rule increments revision once and prunes mounted feeds.
        await tester.runAsync(() => muteStore.insertBanUserId('100', 'User 100'));
        await tester.pump();

        expect(muteStore.revision, equals(revBeforeNavigation + 1));
        expect(hateEvaluations, equals(40)); // 20 illusts + 20 novels scanned once
        expect(lightingStore.iStores.length, equals(19));
        expect(novelStore.novels.length, equals(19));
      },
    );
  });
}
