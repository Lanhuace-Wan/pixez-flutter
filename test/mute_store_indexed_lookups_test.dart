import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/models/ban_comment_persist.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/comment_response.dart';
import 'package:pixez/store/mute_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _IsolatedBanCommentProvider extends BanCommenProvider {
  final String dbPath;
  _IsolatedBanCommentProvider(this.dbPath);

  @override
  Future<void> open({String? path}) => super.open(path: path ?? dbPath);
}

class _IsolatedBanUserIdProvider extends BanUserIdProvider {
  final String dbPath;
  _IsolatedBanUserIdProvider(this.dbPath);

  @override
  Future<void> open({String? path}) => super.open(path: path ?? dbPath);
}

class _IsolatedBanIllustIdProvider extends BanIllustIdProvider {
  final String dbPath;
  _IsolatedBanIllustIdProvider(this.dbPath);

  @override
  Future<void> open({String? path}) => super.open(path: path ?? dbPath);
}

class _IsolatedBanTagProvider extends BanTagProvider {
  final String dbPath;
  _IsolatedBanTagProvider(this.dbPath);

  @override
  Future<void> open({String? path}) => super.open(path: path ?? dbPath);
}

Comment _buildComment({int? id, int? userId, String userName = 'User'}) {
  final comment = Comment()
    ..id = id
    ..comment = 'hello';
  if (userId != null) {
    comment.user = User(
      name: userName,
      account: 'acc_$userId',
      profileImageUrls: ProfileImageUrls(medium: ''),
    )..id = userId;
  }
  return comment;
}

bool _legacyCommentHateByUser(MuteStore store, Comment comment) {
  for (final i in store.banComments) {
    if (i.commentId == comment.id.toString()) {
      return true;
    }
  }
  for (final i in store.banUserIds) {
    if (i.userId != null && i.userId == comment.user?.id?.toString()) {
      return true;
    }
  }
  return false;
}

String? _legacyFindBannedIllustName(MuteStore store, int illustId) {
  for (final i in store.banillusts) {
    if (i.illustId == illustId.toString()) {
      return i.name;
    }
  }
  return null;
}

String? _legacyFindBannedUserName(MuteStore store, int userId) {
  for (final j in store.banUserIds) {
    if (j.userId == userId.toString()) {
      return j.name;
    }
  }
  return null;
}

String? _legacyFindBannedTag(
  MuteStore store,
  List<String> tags, {
  required bool includeRegex,
}) {
  if (!includeRegex) {
    for (final t in store.banTags) {
      for (final t1 in tags) {
        if (t.name == t1) {
          return t.name;
        }
      }
    }
    return null;
  }
  for (final t in store.banTags) {
    for (final t1 in tags) {
      if (t.isRegexMatch(t1)) {
        return t.name;
      }
    }
    final allText = tags.map((e) => '#$e').join('');
    if (t.isRegexMatch(allText)) {
      return t.name;
    }
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  MuteStore createIsolatedStore(String prefix) {
    final store = MuteStore();
    store.banCommentPersistProvider = _IsolatedBanCommentProvider(
      p.join(tempDir.path, '${prefix}_comment.db'),
    );
    store.banUserIdProvider = _IsolatedBanUserIdProvider(
      p.join(tempDir.path, '${prefix}_user.db'),
    );
    store.banIllustIdProvider = _IsolatedBanIllustIdProvider(
      p.join(tempDir.path, '${prefix}_illust.db'),
    );
    store.banTagProvider = _IsolatedBanTagProvider(
      p.join(tempDir.path, '${prefix}_tag.db'),
    );
    return store;
  }

  Future<void> closeStore(MuteStore store) async {
    await store.banCommentPersistProvider.close();
    await store.banUserIdProvider.close();
    await store.banIllustIdProvider.close();
    await store.banTagProvider.close();
  }

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    BanTagRegexCache.clear();
    tempDir = await Directory.systemTemp.createTemp('pixez_mute_lookup_test_');
  });

  tearDown(() async {
    BanTagRegexCache.clear();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('MuteStore index synchronization', () {
    test(
      'banComments Set index, user/illust lookup maps, and regex pairs stay in sync across fetch, update, insert, and delete',
      () async {
        final store = createIsolatedStore('sync');
        addTearDown(() => closeStore(store));

        final rev0 = store.revision;

        // fetchBanComments increments revision and populates _banCommentIdSet
        await store.banCommentPersistProvider.open();
        await store.banCommentPersistProvider.insert(
          BanCommentPersist(commentId: '101', name: 'Spammer A'),
        );
        await store.fetchBanComments();
        expect(store.revision, rev0 + 1);
        expect(store.banCommentIdSet, equals(<String>{'101'}));
        expect(store.isCommentMuted(101), isTrue);
        expect(store.isCommentMuted(999), isFalse);
        expect(store.isCommentMuted(null), isFalse);

        // insertComment updates _banCommentIdSet and increments revision
        await store.insertComment(_buildComment(id: 202, userId: 55));
        expect(store.revision, rev0 + 2);
        expect(store.banCommentIdSet, equals(<String>{'101', '202'}));
        expect(store.isCommentMuted(202), isTrue);

        // updateBanComments replaces list, rebuilds index, and increments revision
        store.updateBanComments(<BanCommentPersist>[
          BanCommentPersist(commentId: '303', name: 'Spammer C'),
        ]);
        expect(store.revision, rev0 + 3);
        expect(store.isCommentMuted(101), isFalse);
        expect(store.isCommentMuted(202), isFalse);
        expect(store.isCommentMuted(303), isTrue);

        // Users: insert, duplicate first-match, delete
        await store.fetchBanUserIds();
        await store.insertBanUserId('7001', 'First Name');
        await store.insertBanUserId('7001', 'Second Name');
        expect(store.findBannedUser(7001)?.name, equals('First Name'));
        final firstUserRowId = store.banUserIds.first.id!;
        await store.deleteBanUserId(firstUserRowId);
        expect(store.findBannedUser(7001)?.name, equals('Second Name'));
        final secondUserRowId = store.banUserIds.first.id!;
        await store.deleteBanUserId(secondUserRowId);
        expect(store.findBannedUser(7001), isNull);

        // Illusts: insert, duplicate first-match, malformed ID, delete
        await store.fetchBanIllusts();
        await store.insertBanIllusts(
          BanIllustIdPersist(illustId: 'not-a-number', name: 'Bad'),
        );
        await store.insertBanIllusts(
          BanIllustIdPersist(illustId: '8001', name: 'First Illust'),
        );
        await store.insertBanIllusts(
          BanIllustIdPersist(illustId: '8001', name: 'Second Illust'),
        );
        expect(store.findBannedIllust(8001)?.name, equals('First Illust'));
        final firstIllustRowId = store.banillusts
            .firstWhere((e) => e.illustId == '8001')
            .id!;
        await store.deleteBanIllusts(firstIllustRowId);
        expect(store.findBannedIllust(8001)?.name, equals('Second Illust'));

        // Tags: insert and delete keep regex-to-name pairs in sync
        await store.fetchBanTags();
        await store.insertBanTag(
          BanTagPersist(name: "r'^ai_\\d+\$'", translateName: ''),
        );
        expect(
          store.findBannedTag(const <String>['ai_42'], includeRegex: true),
          equals("r'^ai_\\d+\$'"),
        );
        expect(
          store.findBannedTag(const <String>['ai_42'], includeRegex: false),
          isNull,
        );
        final tagRowId = store.banTags.first.id!;
        await store.deleteBanTag(tagRowId);
        expect(
          store.findBannedTag(const <String>['ai_42'], includeRegex: true),
          isNull,
        );
      },
    );
  });

  group('Parity with legacy comment, user, and artwork mute predicates', () {
    test('comment mute helpers match legacy logic across null and edge cases', () {
      final store = MuteStore();
      store.updateBanComments(<BanCommentPersist>[
        BanCommentPersist(commentId: '10', name: 'Comment 10'),
        BanCommentPersist(commentId: '', name: 'Empty ID'),
      ]);
      store.updateBanUserIds(<BanUserIdPersist>[
        BanUserIdPersist(userId: '500', name: 'Blocked User'),
        BanUserIdPersist(userId: null, name: 'Null User Row'),
      ]);

      final userWithNullId = User(
        name: 'No ID',
        account: 'no_id',
        profileImageUrls: ProfileImageUrls(medium: ''),
      )..id = null;

      final comments = <Comment>[
        _buildComment(id: 10, userId: 1),
        _buildComment(id: 11, userId: 500),
        _buildComment(id: 12, userId: 1),
        _buildComment(id: null, userId: null),
        _buildComment(id: null, userId: 500),
        _buildComment(id: 10, userId: null),
        Comment()
          ..id = 13
          ..user = userWithNullId,
        Comment()
          ..id = null
          ..user = userWithNullId,
      ];

      for (final comment in comments) {
        expect(
          store.isCommentMutedByUser(comment),
          equals(_legacyCommentHateByUser(store, comment)),
          reason:
              'Mismatch for comment id=${comment.id}, userId=${comment.user?.id}',
        );
      }
    });

    test('user profile and artwork lookup helpers match legacy logic across edge cases', () {
      final store = MuteStore();
      store.updateBanIllusts(<BanIllustIdPersist>[
        BanIllustIdPersist(illustId: '1001', name: 'Banned Work'),
        BanIllustIdPersist(illustId: 'malformed', name: 'Bad Row'),
      ]);
      store.updateBanUserIds(<BanUserIdPersist>[
        BanUserIdPersist(userId: '2001', name: 'Banned Painter'),
        BanUserIdPersist(userId: '2002', name: null),
        BanUserIdPersist(userId: null, name: 'Null User'),
      ]);
      store.updateBanTags(<BanTagPersist>[
        BanTagPersist(name: 'exact_tag', translateName: ''),
        BanTagPersist(name: '#comboA#comboB', translateName: ''),
        BanTagPersist(name: "r'^rx_\\d+\$'", translateName: ''),
        BanTagPersist(name: "r'#foo#bar'", translateName: ''),
        BanTagPersist(name: "r'[invalid'", translateName: ''),
        BanTagPersist(name: "r'", translateName: ''),
      ]);

      // User profile check
      expect(store.isUserMuted(2001), isTrue);
      expect(store.isUserMuted(2002), isTrue);
      expect(store.isUserMuted(9999), isFalse);

      // Artwork & user display-name lookup parity
      for (final illustId in <int>[1001, 1002]) {
        expect(
          store.findBannedIllust(illustId)?.name,
          equals(_legacyFindBannedIllustName(store, illustId)),
        );
      }
      for (final userId in <int>[2001, 2002, 2003]) {
        final found = store.findBannedUser(userId);
        expect(found != null, equals(userId == 2001 || userId == 2002));
        expect(found?.name, equals(_legacyFindBannedUserName(store, userId)));
      }

      // Tag lookup parity for both includeRegex: true (IllustLightingPage) and false (IllustRowPage / IllustItemsPage)
      final tagSets = <List<String>>[
        <String>[],
        <String>['safe', 'landscape'],
        <String>['exact_tag', 'other'],
        <String>['comboA', 'comboB'],
        <String>['rx_123'],
        <String>['foo', 'bar'],
        <String>["r'[invalid'"],
        <String>["r'"],
        <String>['comboB', 'comboA'],
      ];

      for (final includeRegex in <bool>[true, false]) {
        for (final tags in tagSets) {
          expect(
            store.findBannedTag(tags, includeRegex: includeRegex),
            equals(_legacyFindBannedTag(store, tags, includeRegex: includeRegex)),
            reason: 'Mismatch for tags=$tags, includeRegex=$includeRegex',
          );
        }
      }
    });
  });

  group('MobX Observer reactivity', () {
    testWidgets(
      'Observer tracking muteStore.revision rebuilds after fetchBanComments, insertComment, updateBanUserIds, updateBanIllusts, and updateBanTags',
      (WidgetTester tester) async {
        final store = createIsolatedStore('reactivity');
        addTearDown(() async {
          await tester.runAsync(() => closeStore(store));
        });

        await tester.runAsync(() async {
          await store.banCommentPersistProvider.open();
          await store.banCommentPersistProvider.insert(
            BanCommentPersist(commentId: '10', name: 'Initial Comment'),
          );
        });

        final comment10 = _buildComment(id: 10, userId: 1);
        final comment20 = _buildComment(id: 20, userId: 2);
        var buildCount = 0;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Observer(
              builder: (_) {
                store.revision;
                buildCount++;
                final c10 = store.isCommentMutedByUser(comment10);
                final c20 = store.isCommentMutedByUser(comment20);
                final u = store.isUserMuted(300);
                final i = store.findBannedIllust(400)?.name ?? 'none';
                final t =
                    store.findBannedTag(const <String>['blocked'], includeRegex: true) ??
                    'none';
                return Text('c10=$c10,c20=$c20,u=$u,i=$i,t=$t');
              },
            ),
          ),
        );

        expect(buildCount, 1);
        expect(find.text('c10=false,c20=false,u=false,i=none,t=none'), findsOneWidget);

        // 1. fetchBanComments
        await tester.runAsync(() => store.fetchBanComments());
        await tester.pump();
        expect(buildCount, 2);
        expect(find.text('c10=true,c20=false,u=false,i=none,t=none'), findsOneWidget);

        // 2. insertComment
        await tester.runAsync(() => store.insertComment(comment20));
        await tester.pump();
        expect(buildCount, 3);
        expect(find.text('c10=true,c20=true,u=false,i=none,t=none'), findsOneWidget);

        // 3. updateBanUserIds
        store.updateBanUserIds(<BanUserIdPersist>[
          BanUserIdPersist(userId: '300', name: 'Blocked User'),
        ]);
        await tester.pump();
        expect(buildCount, 4);
        expect(find.text('c10=true,c20=true,u=true,i=none,t=none'), findsOneWidget);

        // 4. updateBanIllusts
        store.updateBanIllusts(<BanIllustIdPersist>[
          BanIllustIdPersist(illustId: '400', name: 'Blocked Art'),
        ]);
        await tester.pump();
        expect(buildCount, 5);
        expect(
          find.text('c10=true,c20=true,u=true,i=Blocked Art,t=none'),
          findsOneWidget,
        );

        // 5. updateBanTags
        store.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'blocked', translateName: ''),
        ]);
        await tester.pump();
        expect(buildCount, 6);
        expect(
          find.text('c10=true,c20=true,u=true,i=Blocked Art,t=blocked'),
          findsOneWidget,
        );
      },
    );
  });

  group('Before-and-after benchmarks (500 muted entries)', () {
    test(
      'indexed comment filtering and artwork mute lookup are significantly faster than legacy scans',
      () {
        const muteCount = 500;
        const commentCount = 100;
        const rebuildIterations = 50;

        final store = MuteStore();
        store.updateBanComments(<BanCommentPersist>[
          for (var i = 0; i < muteCount; i++)
            BanCommentPersist(commentId: '${900000 + i}', name: 'Comment $i'),
        ]);
        store.updateBanUserIds(<BanUserIdPersist>[
          for (var i = 0; i < muteCount; i++)
            BanUserIdPersist(userId: '${800000 + i}', name: 'User $i'),
        ]);
        store.updateBanIllusts(<BanIllustIdPersist>[
          for (var i = 0; i < muteCount; i++)
            BanIllustIdPersist(illustId: '${700000 + i}', name: 'Illust $i'),
        ]);
        store.updateBanTags(<BanTagPersist>[
          for (var i = 0; i < 480; i++)
            BanTagPersist(name: 'banned_tag_$i', translateName: ''),
          for (var i = 0; i < 20; i++)
            BanTagPersist(
              name: "r'^banned_regex_${i}_\\d+\$'",
              translateName: '',
            ),
        ]);

        // 1. Comment filtering benchmark (100 comments x 50 rebuilds against 500 muted comments + 500 muted users)
        final comments = List<Comment>.generate(commentCount, (index) {
          if (index == 50) {
            return _buildComment(id: 900499, userId: 1000 + index);
          }
          if (index == 75) {
            return _buildComment(id: 1000 + index, userId: 800499);
          }
          return _buildComment(id: 1000 + index, userId: 1000 + index);
        });

        var legacyCommentKept = 0;
        final legacyCommentWatch = Stopwatch()..start();
        for (var r = 0; r < rebuildIterations; r++) {
          legacyCommentKept = comments
              .where((c) => !_legacyCommentHateByUser(store, c))
              .length;
        }
        legacyCommentWatch.stop();

        var indexedCommentKept = 0;
        final indexedCommentWatch = Stopwatch()..start();
        for (var r = 0; r < rebuildIterations; r++) {
          indexedCommentKept = comments
              .where((c) => !store.isCommentMutedByUser(c))
              .length;
        }
        indexedCommentWatch.stop();

        expect(indexedCommentKept, equals(legacyCommentKept));
        expect(indexedCommentKept, equals(commentCount - 2));

        // 2. Artwork mute lookup benchmark (200 lookups against 500 illusts + 500 users + 500 tags)
        const artworkIterations = 200;
        final sampleTags = <String>[
          'original',
          'anime',
          'landscape',
          'sky',
          'clouds',
          'character',
          'detailed',
          'digital_art',
        ];

        String? legacyArtResult;
        final legacyArtWatch = Stopwatch()..start();
        for (var r = 0; r < artworkIterations; r++) {
          legacyArtResult =
              _legacyFindBannedIllustName(store, 123456) ??
              _legacyFindBannedUserName(store, 654321) ??
              _legacyFindBannedTag(store, sampleTags, includeRegex: true);
        }
        legacyArtWatch.stop();

        String? indexedArtResult;
        final indexedArtWatch = Stopwatch()..start();
        for (var r = 0; r < artworkIterations; r++) {
          indexedArtResult =
              store.findBannedIllust(123456)?.name ??
              store.findBannedUser(654321)?.name ??
              store.findBannedTag(sampleTags, includeRegex: true);
        }
        indexedArtWatch.stop();

        expect(indexedArtResult, equals(legacyArtResult));
        expect(indexedArtResult, isNull);

        // ignore: avoid_print
        print(
          'Comment filter benchmark (500 muted): legacy=${legacyCommentWatch.elapsedMicroseconds}us, indexed=${indexedCommentWatch.elapsedMicroseconds}us',
        );
        // ignore: avoid_print
        print(
          'Artwork lookup benchmark (500 muted): legacy=${legacyArtWatch.elapsedMicroseconds}us, indexed=${indexedArtWatch.elapsedMicroseconds}us',
        );

        expect(
          indexedCommentWatch.elapsedMicroseconds,
          lessThan(legacyCommentWatch.elapsedMicroseconds),
        );
        expect(
          indexedArtWatch.elapsedMicroseconds,
          lessThan(legacyArtWatch.elapsedMicroseconds),
        );
      },
    );
  });
}
