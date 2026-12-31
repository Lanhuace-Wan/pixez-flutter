import 'dart:io';

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Map<String, dynamic> _illustJson({
  required int id,
  required int userId,
  required List<String> tags,
  int illustAIType = 1,
  int sanityLevel = 2,
  int xRestrict = 0,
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
    'sanity_level': sanityLevel,
    'x_restrict': xRestrict,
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

bool _legacyIsRegexMatch(String ruleName, String tag) {
  if (ruleName == tag) {
    return true;
  }
  if (!ruleName.startsWith("r'") || !ruleName.endsWith("'")) {
    return false;
  }
  try {
    final str = ruleName.substring(2, ruleName.length - 1);
    final regex = RegExp(str);
    return regex.hasMatch(tag);
  } catch (_) {
    return false;
  }
}

bool _legacyIllustHateByUser(
  Illusts illust, {
  bool ai = false,
  bool includeR18Setting = false,
}) {
  if (includeR18Setting) {
    if (userSetting.hIsNotAllow) {
      for (final tag in illust.tags) {
        if (tag.name.startsWith('R-18')) return true;
      }
    }
  }
  if (muteStore.banAIIllust && illust.illustAIType == 2 && !ai) {
    return true;
  }
  for (final t in muteStore.banTags) {
    for (final f in illust.tags) {
      if (_legacyIsRegexMatch(t.name, f.name)) {
        return true;
      }
    }
    final allText = illust.tags.map((e) => '#${e.name}').join('');
    if (_legacyIsRegexMatch(t.name, allText)) {
      return true;
    }
  }
  for (final j in muteStore.banUserIds) {
    if (j.userId == illust.user.id.toString()) {
      return true;
    }
  }
  for (final i in muteStore.banillusts) {
    final parsed = int.tryParse(i.illustId);
    if (parsed != null && illust.id == parsed) {
      return true;
    }
  }
  if (accountStore.now?.mailAddress.toLowerCase().contains(
        'pxezfeedback@outlook.com',
      ) ==
      true) {
    if (illust.sanityLevel > 4) return true;
  }
  return false;
}

bool _legacyNovelHateByUser(Novel novel) {
  for (final t in muteStore.banTags) {
    for (final f in novel.tags) {
      if (_legacyIsRegexMatch(t.name, f.name)) {
        return true;
      }
    }
    final allText = novel.tags.map((e) => '#${e.name}').join('');
    if (_legacyIsRegexMatch(t.name, allText)) {
      return true;
    }
  }
  for (final j in muteStore.banUserIds) {
    if (j.userId == novel.user.id.toString()) {
      return true;
    }
  }
  for (final i in muteStore.banillusts) {
    final parsed = int.tryParse(i.illustId);
    if (parsed != null && novel.id == parsed) {
      return true;
    }
  }
  return false;
}

void _resetGlobalMuteState() {
  debugOnHateByUserEvaluated = null;
  muteStore.banAIIllust = false;
  muteStore.updateBanTags(const <BanTagPersist>[]);
  muteStore.updateBanUserIds(const <BanUserIdPersist>[]);
  muteStore.updateBanIllusts(const <BanIllustIdPersist>[]);
  BanTagRegexCache.clear();
  userSetting.hIsNotAllow = false;
  accountStore.now = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _resetGlobalMuteState();
  });

  tearDown(() {
    _resetGlobalMuteState();
  });

  group('MuteStore indexing, revision tracking, and regex cache eviction', () {
    test(
      'fetchBanUserIds, fetchBanTags, fetchBanIllusts, fetchBanAI, and changeBanAI update indexes and increment revision',
      () async {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
        final tempDir = await Directory.systemTemp.createTemp(
          'pixez_mute_test_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
        await databaseFactory.setDatabasesPath(tempDir.path);
        SharedPreferences.setMockInitialValues(<String, Object>{
          'ban_ai_illust': false,
        });
        await Prefer.init();

        final initialRev = muteStore.revision;

        // fetchBanAI with unchanged value leaves revision stable
        await muteStore.fetchBanAI();
        expect(muteStore.banAIIllust, isFalse);
        expect(muteStore.revision, initialRev);

        // changeBanAI with actual value change increments revision
        await muteStore.changeBanAI(true);
        expect(muteStore.banAIIllust, isTrue);
        expect(muteStore.revision, initialRev + 1);

        // changeBanAI with unchanged value leaves revision stable
        await muteStore.changeBanAI(true);
        expect(muteStore.banAIIllust, isTrue);
        expect(muteStore.revision, initialRev + 1);

        // fetchBanAI with changed stored value increments revision
        await Prefer.setBool('ban_ai_illust', false);
        await muteStore.fetchBanAI();
        expect(muteStore.banAIIllust, isFalse);
        expect(muteStore.revision, initialRev + 2);

        // fetchBanAI again with unchanged stored value leaves revision stable
        await muteStore.fetchBanAI();
        expect(muteStore.banAIIllust, isFalse);
        expect(muteStore.revision, initialRev + 2);

        // fetchBanUserIds (via insertBanUserId -> fetchBanUserIds)
        await muteStore.insertBanUserId('4242', 'Muted Artist');
        expect(muteStore.banUserIdSet, contains('4242'));
        expect(muteStore.isUserMuted(4242), isTrue);
        expect(muteStore.isUserMuted(9999), isFalse);
        expect(muteStore.revision, initialRev + 3);

        // fetchBanIllusts including malformed illustId row
        await muteStore.banIllustIdProvider.open();
        await muteStore.banIllustIdProvider.insert(
          BanIllustIdPersist(illustId: 'not-an-int', name: 'Bad Row'),
        );
        await muteStore.banIllustIdProvider.insert(
          BanIllustIdPersist(illustId: '77777', name: 'Muted Work'),
        );
        await muteStore.fetchBanIllusts();
        expect(muteStore.banIllustIdSet, equals(<int>{77777}));
        expect(muteStore.isIllustMuted(77777), isTrue);
        expect(muteStore.revision, initialRev + 4);

        // fetchBanTags + regex cache eviction on refresh
        await muteStore.banTagProvider.open();
        final staleTag = await muteStore.banTagProvider.insert(
          BanTagPersist(name: "r'^stale_\\d+\$'", translateName: ''),
        );
        await muteStore.banTagProvider.insert(
          BanTagPersist(name: "r'[unclosed'", translateName: ''),
        );
        await muteStore.banTagProvider.insert(
          BanTagPersist(name: 'exact_tag', translateName: ''),
        );
        await muteStore.fetchBanTags();
        expect(muteStore.banExactTagSet, contains('exact_tag'));
        expect(muteStore.banTagRegexes.length, 1);
        expect(BanTagRegexCache.length, 2);
        expect(muteStore.revision, initialRev + 5);

        // Delete stale regex tag and verify it is evicted from cache
        await muteStore.deleteBanTag(staleTag.id!);
        expect(muteStore.banTagRegexes, isEmpty);
        expect(BanTagRegexCache.length, 1);
        expect(muteStore.revision, initialRev + 6);
      },
    );

    test('BanTagPersistExtension.isRegexMatch caches compiled RegExp', () {
      final tagRule = BanTagPersist(
        name: "r'^(cat|dog)_\\d+\$'",
        translateName: '',
      );
      final invalidRule = BanTagPersist(name: "r'[bad'", translateName: '');
      final shortMalformed = BanTagPersist(name: "r'", translateName: '');

      expect(tagRule.isRegexMatch('cat_12'), isTrue);
      expect(tagRule.isRegexMatch('bird_12'), isFalse);
      expect(tagRule.isRegexMatch("r'^(cat|dog)_\\d+\$'"), isTrue);
      expect(BanTagRegexCache.length, 1);

      expect(invalidRule.isRegexMatch('anything'), isFalse);
      expect(invalidRule.isRegexMatch("r'[bad'"), isTrue);
      expect(shortMalformed.isRegexMatch('anything'), isFalse);
      expect(shortMalformed.isRegexMatch("r'"), isTrue);
      expect(BanTagRegexCache.length, 2);
    });
  });

  group('Equivalence between legacy and indexed hateByUser', () {
    test('IllustExts.hateByUser matches legacy logic across all edge cases', () {
      muteStore.updateBanTags(<BanTagPersist>[
        BanTagPersist(name: 'blocked_exact', translateName: ''),
        BanTagPersist(name: '#comboA#comboB', translateName: ''),
        BanTagPersist(name: "r'^regex_\\d+\$'", translateName: ''),
        BanTagPersist(name: "r'#foo#bar'", translateName: ''),
        BanTagPersist(name: "r'[invalid_regex'", translateName: ''),
        BanTagPersist(name: "r'", translateName: ''),
      ]);
      muteStore.updateBanUserIds(<BanUserIdPersist>[
        BanUserIdPersist(userId: '5001', name: 'Blocked User'),
        BanUserIdPersist(userId: null, name: 'Null User'),
      ]);
      muteStore.updateBanIllusts(<BanIllustIdPersist>[
        BanIllustIdPersist(illustId: '9001', name: 'Blocked Illust'),
        BanIllustIdPersist(illustId: 'bad_id', name: 'Malformed'),
      ]);

      final samples = <Illusts>[
        Illusts.fromJson(_illustJson(id: 1, userId: 10, tags: <String>[])),
        Illusts.fromJson(
          _illustJson(id: 2, userId: 10, tags: <String>['safe', 'landscape']),
        ),
        Illusts.fromJson(
          _illustJson(id: 3, userId: 10, tags: <String>['blocked_exact']),
        ),
        Illusts.fromJson(
          _illustJson(id: 4, userId: 10, tags: <String>['comboA', 'comboB']),
        ),
        Illusts.fromJson(
          _illustJson(id: 5, userId: 10, tags: <String>['regex_42']),
        ),
        Illusts.fromJson(
          _illustJson(id: 6, userId: 10, tags: <String>['foo', 'bar']),
        ),
        Illusts.fromJson(
          _illustJson(id: 7, userId: 10, tags: <String>["r'[invalid_regex'"]),
        ),
        Illusts.fromJson(
          _illustJson(id: 8, userId: 10, tags: <String>["r'"]),
        ),
        Illusts.fromJson(
          _illustJson(id: 9, userId: 5001, tags: <String>['safe']),
        ),
        Illusts.fromJson(
          _illustJson(id: 9001, userId: 10, tags: <String>['safe']),
        ),
        Illusts.fromJson(
          _illustJson(
            id: 10,
            userId: 10,
            tags: <String>['R-18', 'safe'],
            illustAIType: 2,
            sanityLevel: 6,
          ),
        ),
        Illusts.fromJson(
          _illustJson(
            id: 11,
            userId: 10,
            tags: <String>['safe'],
            illustAIType: 2,
            sanityLevel: 2,
          ),
        ),
        Illusts.fromJson(
          _illustJson(
            id: 12,
            userId: 10,
            tags: <String>['safe'],
            illustAIType: 1,
            sanityLevel: 6,
          ),
        ),
      ];

      final feedbackAccount = AccountPersist(
        userId: '1',
        userImage: '',
        accessToken: '',
        refreshToken: '',
        deviceToken: '',
        passWord: '',
        name: 'Feedback',
        account: 'feedback',
        mailAddress: 'PxEzFeedback@outlook.com',
        isPremium: 0,
        xRestrict: 0,
        isMailAuthorized: 1,
      );

      for (final banAI in <bool>[false, true]) {
        muteStore.banAIIllust = banAI;
        for (final hNotAllow in <bool>[false, true]) {
          userSetting.hIsNotAllow = hNotAllow;
          for (final acct in <AccountPersist?>[null, feedbackAccount]) {
            accountStore.now = acct;
            for (final ai in <bool>[false, true]) {
              for (final includeR18 in <bool>[false, true]) {
                for (final illust in samples) {
                  final expected = _legacyIllustHateByUser(
                    illust,
                    ai: ai,
                    includeR18Setting: includeR18,
                  );
                  final actual = illust.hateByUser(
                    ai: ai,
                    includeR18Setting: includeR18,
                  );
                  expect(
                    actual,
                    expected,
                    reason:
                        'Mismatch for illust=${illust.id}, banAI=$banAI, hNotAllow=$hNotAllow, acct=${acct?.mailAddress}, ai=$ai, includeR18=$includeR18',
                  );
                }
              }
            }
          }
        }
      }
    });

    test('NovelExts.hateByUser matches legacy logic across all edge cases', () {
      muteStore.updateBanTags(<BanTagPersist>[
        BanTagPersist(name: 'blocked_novel_tag', translateName: ''),
        BanTagPersist(name: '#n1#n2', translateName: ''),
        BanTagPersist(name: "r'^story_\\d+\$'", translateName: ''),
        BanTagPersist(name: "r'[broken'", translateName: ''),
      ]);
      muteStore.updateBanUserIds(<BanUserIdPersist>[
        BanUserIdPersist(userId: '8800', name: 'Blocked Author'),
      ]);
      muteStore.updateBanIllusts(<BanIllustIdPersist>[
        BanIllustIdPersist(illustId: '3300', name: 'Blocked Work'),
      ]);

      final samples = <Novel>[
        Novel.fromJson(_novelJson(id: 1, userId: 10, tags: <String>[])),
        Novel.fromJson(_novelJson(id: 2, userId: 10, tags: <String>['safe'])),
        Novel.fromJson(
          _novelJson(id: 3, userId: 10, tags: <String>['blocked_novel_tag']),
        ),
        Novel.fromJson(
          _novelJson(id: 4, userId: 10, tags: <String>['n1', 'n2']),
        ),
        Novel.fromJson(
          _novelJson(id: 5, userId: 10, tags: <String>['story_99']),
        ),
        Novel.fromJson(
          _novelJson(id: 6, userId: 10, tags: <String>["r'[broken'"]),
        ),
        Novel.fromJson(_novelJson(id: 7, userId: 8800, tags: <String>['safe'])),
        Novel.fromJson(
          _novelJson(id: 3300, userId: 10, tags: <String>['safe']),
        ),
      ];

      for (final novel in samples) {
        expect(
          novel.hateByUser(),
          _legacyNovelHateByUser(novel),
          reason: 'Mismatch for novel=${novel.id}',
        );
      }
    });
  });

  group('Incremental pagination and scroll-edge rebuild regression tests', () {
    test(
      'LightingStore paginates 20x30 items with linear hateByUser evaluations and 0 evaluations on scroll-edge rebuilds',
      () async {
        const pageCount = 20;
        const pageSize = 30;
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'muted_tag', translateName: ''),
        ]);

        Response<Map<String, dynamic>> buildPage(int page) {
          final start = page * pageSize;
          final items = List<Map<String, dynamic>>.generate(pageSize, (index) {
            final id = start + index + 1;
            return _illustJson(
              id: id,
              userId: 1000 + id,
              tags: id % 10 == 0
                  ? <String>['muted_tag']
                  : <String>['art', 'tag_$id'],
            );
          });
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: '/page/$page'),
            data: <String, dynamic>{
              'illusts': items,
              'next_url': page + 1 < pageCount ? 'next_${page + 1}' : null,
            },
          );
        }

        var evaluations = 0;
        debugOnHateByUserEvaluated = () => evaluations++;

        final store = LightingStore(
          ApiSource(futureGet: () async => buildPage(0)),
          nextPageFetcher: (url) async {
            final page = int.parse(url.split('_').last);
            return buildPage(page);
          },
        );

        await store.fetch();
        store.pruneMutedIfNeeded();
        expect(evaluations, pageSize);
        expect(store.iStores.length, 27);

        for (var page = 1; page < pageCount; page++) {
          await store.fetchNext();
          store.pruneMutedIfNeeded();
        }

        // Linear: 600 evaluations total (not quadratic ~6300)
        expect(evaluations, pageCount * pageSize);
        expect(store.iStores.length, 540);

        // 50 scroll-edge backToTopVisible rebuilds without mute changes -> 0 evaluations
        evaluations = 0;
        for (var i = 0; i < 50; i++) {
          store.pruneMutedIfNeeded();
        }
        expect(evaluations, 0);

        // Adding a mute rule increments revision and prunes exactly once
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'muted_tag', translateName: ''),
          BanTagPersist(name: 'tag_1', translateName: ''),
        ]);
        store.pruneMutedIfNeeded();
        expect(evaluations, 540);
        expect(store.iStores.length, 539);

        // Subsequent rebuilds do zero work again
        evaluations = 0;
        for (var i = 0; i < 10; i++) {
          store.pruneMutedIfNeeded();
        }
        expect(evaluations, 0);
      },
    );

    test(
      'LightingStore preserves optional itemFilter and ai flag on incremental loads and revision prunes',
      () async {
        muteStore.banAIIllust = true;
        muteStore.updateBanTags(const <BanTagPersist>[]);

        Response<Map<String, dynamic>> buildPage(int page) {
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: '/ai/$page'),
            data: <String, dynamic>{
              'illusts': <Map<String, dynamic>>[
                _illustJson(
                  id: page * 10 + 1,
                  userId: 1,
                  tags: <String>['keep'],
                  illustAIType: 2,
                ),
                _illustJson(
                  id: page * 10 + 2,
                  userId: 2,
                  tags: <String>['drop_by_filter'],
                  illustAIType: 2,
                ),
              ],
              'next_url': page == 0 ? 'next_1' : null,
            },
          );
        }

        final store = LightingStore(
          ApiSource(futureGet: () async => buildPage(0)),
          nextPageFetcher: (_) async => buildPage(1),
        )
          ..ai = true
          ..itemFilter = (illust) =>
              !illust.tags.any((t) => t.name == 'drop_by_filter');

        await store.fetch();
        expect(store.iStores.map((e) => e.id).toList(), equals(<int>[1]));

        await store.fetchNext();
        expect(store.iStores.map((e) => e.id).toList(), equals(<int>[1, 11]));

        // Flip ai to false, invalidate filter, and prune: AI illusts are removed
        store.ai = false;
        store.invalidateMuteFilter();
        store.pruneMutedIfNeeded();
        expect(store.iStores, isEmpty);
      },
    );

    test(
      'NovelLightingStore paginates 20x30 items with linear hateByUser evaluations and 0 evaluations on rebuilds',
      () async {
        const pageCount = 20;
        const pageSize = 30;
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'muted_novel', translateName: ''),
        ]);

        Response<Map<String, dynamic>> buildPage(int page) {
          final start = page * pageSize;
          final items = List<Map<String, dynamic>>.generate(pageSize, (index) {
            final id = start + index + 1;
            return _novelJson(
              id: id,
              userId: 2000 + id,
              tags: id % 10 == 0
                  ? <String>['muted_novel']
                  : <String>['fantasy', 'ntag_$id'],
            );
          });
          return Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: '/novels/$page'),
            data: <String, dynamic>{
              'novels': items,
              'next_url': page + 1 < pageCount ? 'next_${page + 1}' : null,
            },
          );
        }

        var evaluations = 0;
        debugOnHateByUserEvaluated = () => evaluations++;

        final controller = EasyRefreshController(
          controlFinishLoad: true,
          controlFinishRefresh: true,
        );
        addTearDown(controller.dispose);

        final store = NovelLightingStore(
          () async => buildPage(0),
          controller,
          nextPageFetcher: (url) async {
            final page = int.parse(url.split('_').last);
            return buildPage(page);
          },
        );

        await store.fetch();
        store.pruneMutedIfNeeded();
        expect(evaluations, pageSize);
        expect(store.novels.length, 27);

        for (var page = 1; page < pageCount; page++) {
          await store.next();
          store.pruneMutedIfNeeded();
        }

        expect(evaluations, pageCount * pageSize);
        expect(store.novels.length, 540);

        evaluations = 0;
        for (var i = 0; i < 50; i++) {
          store.pruneMutedIfNeeded();
        }
        expect(evaluations, 0);

        // Adding a mute rule prunes once on next build
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'muted_novel', translateName: ''),
          BanTagPersist(name: 'ntag_1', translateName: ''),
        ]);
        store.pruneMutedIfNeeded();
        expect(evaluations, 540);
        expect(store.novels.length, 539);
      },
    );
  });

  group('Performance benchmark', () {
    test(
      'Indexed mute rules + incremental filtering reduces total mute-filtering time by >= 90%',
      () async {
        const pageCount = 20;
        const pageSize = 30;
        const scrollEdgeRebuilds = 50;

        // 100 banned tags (80 exact + 20 regex), 100 banned users, 100 banned works
        final banTags = <BanTagPersist>[
          for (var i = 0; i < 80; i++)
            BanTagPersist(name: 'banned_exact_tag_$i', translateName: ''),
          for (var i = 0; i < 20; i++)
            BanTagPersist(
              name: "r'^blocked_regex_${i}_\\d+\$'",
              translateName: '',
            ),
        ];
        final banUsers = <BanUserIdPersist>[
          for (var i = 0; i < 100; i++)
            BanUserIdPersist(userId: '${900000 + i}', name: 'User $i'),
        ];
        final banIllusts = <BanIllustIdPersist>[
          for (var i = 0; i < 100; i++)
            BanIllustIdPersist(illustId: '${800000 + i}', name: 'Work $i'),
        ];

        muteStore.updateBanTags(banTags);
        muteStore.updateBanUserIds(banUsers);
        muteStore.updateBanIllusts(banIllusts);

        // Pre-build 20 pages of 30 Illusts (5 tags each)
        final pageJsons = List<List<Map<String, dynamic>>>.generate(pageCount, (
          page,
        ) {
          final start = page * pageSize;
          return List<Map<String, dynamic>>.generate(pageSize, (index) {
            final id = start + index + 1;
            final isMuted = id % 15 == 0;
            return _illustJson(
              id: id,
              userId: 10000 + id,
              tags: isMuted
                  ? <String>['blocked_regex_5_123', 'common_1', 'common_2']
                  : <String>[
                      'original',
                      'anime',
                      'landscape',
                      'character_$id',
                      'style_${id % 20}',
                    ],
            );
          });
        });
        final pages = pageJsons
            .map((items) => items.map(Illusts.fromJson).toList())
            .toList();

        // Baseline: legacy unindexed hateByUser + full-list removeWhere on every page & scroll rebuild
        final baselineWatch = Stopwatch()..start();
        final baselineLoaded = <Illusts>[];
        for (var page = 0; page < pageCount; page++) {
          baselineLoaded.addAll(pages[page]);
          baselineLoaded.removeWhere(_legacyIllustHateByUser);
        }
        for (var r = 0; r < scrollEdgeRebuilds; r++) {
          baselineLoaded.removeWhere(_legacyIllustHateByUser);
        }
        baselineWatch.stop();

        // Optimized: indexed MuteStore + incremental filtering + revision-gated prune
        final pageResponses = List<Response<Map<String, dynamic>>>.generate(
          pageCount,
          (page) => Response<Map<String, dynamic>>(
            requestOptions: RequestOptions(path: '/bench/$page'),
            data: <String, dynamic>{
              'illusts': pageJsons[page],
              'next_url': page + 1 < pageCount ? 'next_${page + 1}' : null,
            },
          ),
        );

        final store = LightingStore(
          ApiSource(futureGet: () async => pageResponses[0]),
          nextPageFetcher: (url) async {
            final page = int.parse(url.split('_').last);
            return pageResponses[page];
          },
        );

        final optimizedWatch = Stopwatch()..start();
        await store.fetch();
        store.pruneMutedIfNeeded();
        for (var page = 1; page < pageCount; page++) {
          await store.fetchNext();
          store.pruneMutedIfNeeded();
        }
        for (var r = 0; r < scrollEdgeRebuilds; r++) {
          store.pruneMutedIfNeeded();
        }
        optimizedWatch.stop();

        // Verify identical surviving items
        expect(
          store.iStores.map((e) => e.id).toList(),
          equals(baselineLoaded.map((e) => e.id).toList()),
        );

        final baselineUs = baselineWatch.elapsedMicroseconds;
        final optimizedUs = optimizedWatch.elapsedMicroseconds;
        final reductionRatio = 1.0 - (optimizedUs / baselineUs);

        // ignore: avoid_print
        print(
          'Mute benchmark: baseline=${baselineUs}us, optimized=${optimizedUs}us, reduction=${(reductionRatio * 100).toStringAsFixed(2)}%',
        );

        expect(
          reductionRatio,
          greaterThanOrEqualTo(0.90),
          reason:
              'Expected >= 90% reduction, got ${(reductionRatio * 100).toStringAsFixed(2)}% (baseline=${baselineUs}us, optimized=${optimizedUs}us)',
        );
      },
    );
  });
}
