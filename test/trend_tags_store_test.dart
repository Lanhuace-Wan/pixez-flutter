import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart' hide Tags;
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/page/search/trend_tags_store.dart';

TrendTags _makeTrendTag(String tag, {int id = 1, String? translatedName}) {
  return TrendTags(
    tag: tag,
    translatedName: translatedName,
    illust: TrendTagsIllust(
      id: id,
      imageUrls: ImageUrls(
        squareMedium: 'https://example.com/$id/sq.jpg',
        medium: 'https://example.com/$id/m.jpg',
        large: 'https://example.com/$id/l.jpg',
      ),
    ),
  );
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

List<TrendTags> _legacyVisibleTrendTags(
  List<TrendTags> trendTags,
  List<BanTagPersist> banTags,
) {
  return trendTags
      .where(
        (tag) => !banTags.any((ban) => _legacyIsRegexMatch(ban.name, tag.tag)),
      )
      .toList();
}

void _resetState() {
  debugOnVisibleTrendTagsComputed = null;
  muteStore.updateBanTags(const <BanTagPersist>[]);
  BanTagRegexCache.clear();
}

void main() {
  setUp(_resetState);
  tearDown(_resetState);

  group('BanTagPersistExtension.isRegexMatch and BanTagRegexCache', () {
    test('handles exact, regex, malformed, and invalid regex rules', () {
      final exact = BanTagPersist(name: 'R-18', translateName: 'R-18');
      expect(exact.isRegexMatch('R-18'), isTrue);
      expect(exact.isRegexMatch('R-18G'), isFalse);
      expect(BanTagRegexCache.length, 0);

      final regexRule = BanTagPersist(
        name: r"r'^(cat|dog)_\d+$'",
        translateName: '',
      );
      expect(regexRule.isRegexMatch('cat_42'), isTrue);
      expect(regexRule.isRegexMatch('dog_7'), isTrue);
      expect(regexRule.isRegexMatch('bird_7'), isFalse);
      expect(regexRule.isRegexMatch(r"r'^(cat|dog)_\d+$'"), isTrue);
      expect(BanTagRegexCache.length, 1);

      // Invalid regex caches failed compilation (null) and returns false without throwing.
      final invalidRule = BanTagPersist(
        name: "r'[unclosed'",
        translateName: '',
      );
      expect(invalidRule.isRegexMatch('anything'), isFalse);
      expect(invalidRule.isRegexMatch('still_false'), isFalse);
      expect(invalidRule.isRegexMatch("r'[unclosed'"), isTrue);
      expect(BanTagRegexCache.length, 2);

      // Short malformed regex string (length < 3) returns false without throwing.
      final shortMalformed = BanTagPersist(name: "r'", translateName: '');
      expect(shortMalformed.isRegexMatch('anything'), isFalse);
      expect(shortMalformed.isRegexMatch("r'"), isTrue);
      expect(BanTagRegexCache.length, 2);
    });

    test('invalidates matching behavior when BanTagPersist.name changes', () {
      final rule = BanTagPersist(name: 'exact_only', translateName: '');
      expect(rule.isRegexMatch('exact_only'), isTrue);
      expect(rule.isRegexMatch('alpha_1'), isFalse);

      rule.name = r"r'^alpha_\d+$'";
      expect(rule.isRegexMatch('exact_only'), isFalse);
      expect(rule.isRegexMatch('alpha_1'), isTrue);

      rule.name = r"r'^beta_\d+$'";
      expect(rule.isRegexMatch('alpha_1'), isFalse);
      expect(rule.isRegexMatch('beta_9'), isTrue);

      rule.name = "r'[broken'";
      expect(rule.isRegexMatch('beta_9'), isFalse);
      expect(rule.isRegexMatch("r'[broken'"), isTrue);
    });

    test('toJson excludes cache fields and keeps SQLite columns unchanged', () {
      final rule = BanTagPersist(
        id: 7,
        name: r"r'^spoiler_.*$'",
        translateName: 'spoiler',
      );
      expect(rule.isRegexMatch('spoiler_ending'), isTrue);

      final json = rule.toJson();
      expect(json, <String, dynamic>{
        'id': 7,
        'name': r"r'^spoiler_.*$'",
        'translate_name': 'spoiler',
      });
    });
  });

  group('TrendTagsStore.visibleTrendTags', () {
    test(
      'filters exact, regex, and invalid regex rules identically to legacy',
      () {
        final store = TrendTagsStore();
        store.trendTags.addAll(<TrendTags>[
          _makeTrendTag('landscape', id: 1),
          _makeTrendTag('R-18', id: 2),
          _makeTrendTag('mecha_2026', id: 3),
          _makeTrendTag('portrait', id: 4),
          _makeTrendTag('spoiler_ch1', id: 5),
          _makeTrendTag("r'", id: 6),
          _makeTrendTag("r'[invalid'", id: 7),
        ]);

        final bans = <BanTagPersist>[
          BanTagPersist(name: 'R-18', translateName: ''),
          BanTagPersist(name: r"r'^(mecha|spoiler)_.*$'", translateName: ''),
          BanTagPersist(name: "r'[unclosed'", translateName: ''),
          BanTagPersist(name: "r'", translateName: ''),
        ];
        muteStore.updateBanTags(bans);

        final expected = _legacyVisibleTrendTags(
          store.trendTags,
          bans,
        ).map((t) => t.tag).toList();
        final actual = store.visibleTrendTags.map((t) => t.tag).toList();

        expect(actual, expected);
        expect(actual, <String>['landscape', 'portrait', "r'[invalid'"]);
      },
    );

    test(
      'memoizes repeat reads inside MobX reaction and invalidates on mutations',
      () {
        final store = TrendTagsStore();
        store.trendTags.addAll(<TrendTags>[
          _makeTrendTag('tag_a', id: 1),
          _makeTrendTag('tag_b', id: 2),
          _makeTrendTag('tag_c', id: 3),
        ]);
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'tag_b', translateName: ''),
        ]);

        var computeCount = 0;
        debugOnVisibleTrendTagsComputed = () => computeCount++;

        List<TrendTags>? observed;
        final dispose = autorun((_) {
          observed = store.visibleTrendTags;
        });
        addTearDown(dispose);

        expect(computeCount, 1);
        expect(observed!.map((t) => t.tag).toList(), <String>[
          'tag_a',
          'tag_c',
        ]);

        // Repeated reads while observed must hit the @computed cache without recomputing.
        final secondRead = store.visibleTrendTags;
        final thirdRead = store.visibleTrendTags;
        expect(identical(observed, secondRead), isTrue);
        expect(identical(observed, thirdRead), isTrue);
        expect(computeCount, 1);

        // Mutating trendTags invalidates the cache.
        store.trendTags.add(_makeTrendTag('tag_d', id: 4));
        expect(computeCount, 2);
        expect(observed!.map((t) => t.tag).toList(), <String>[
          'tag_a',
          'tag_c',
          'tag_d',
        ]);
        expect(identical(observed, store.visibleTrendTags), isTrue);
        expect(computeCount, 2);

        // Mutating muteStore.banTags via updateBanTags invalidates the cache.
        muteStore.updateBanTags(<BanTagPersist>[
          BanTagPersist(name: 'tag_b', translateName: ''),
          BanTagPersist(name: r"r'^tag_[cd]$'", translateName: ''),
        ]);
        expect(computeCount, 3);
        expect(observed!.map((t) => t.tag).toList(), <String>['tag_a']);

        // Direct ObservableList mutation on muteStore.banTags also invalidates the cache.
        muteStore.banTags.clear();
        expect(computeCount, 4);
        expect(observed!.map((t) => t.tag).toList(), <String>[
          'tag_a',
          'tag_b',
          'tag_c',
          'tag_d',
        ]);
      },
    );

    test('benchmark: 50 trend tags x 50 ban tags (20 regex) over 52-read grid build pass', () {
      final store = TrendTagsStore();
      final trendTags = List<TrendTags>.generate(
        50,
        (i) =>
            _makeTrendTag(i % 5 == 0 ? 'rx_tag_$i' : 'trend_tag_$i', id: i + 1),
      );
      store.trendTags.addAll(trendTags);

      final banTags = <BanTagPersist>[
        for (var i = 0; i < 30; i++)
          BanTagPersist(name: 'exact_ban_$i', translateName: ''),
        for (var i = 0; i < 18; i++)
          BanTagPersist(name: "r'^nomatch_${i}_[0-9]+\$'", translateName: ''),
        BanTagPersist(name: r"r'^rx_tag_(0|5|10)$'", translateName: ''),
        BanTagPersist(name: "r'[invalid_regex'", translateName: ''),
      ];
      muteStore.updateBanTags(banTags);

      final expectedTags = _legacyVisibleTrendTags(
        trendTags,
        banTags,
      ).map((t) => t.tag).toList();

      const iterations = 100;
      const readsPerGridPass = 52;

      // Before: unmemoized getter + uncached RegExp per check across 52 reads per pass.
      final beforeSw = Stopwatch()..start();
      var beforeChecksum = 0;
      for (var iter = 0; iter < iterations; iter++) {
        for (var read = 0; read < readsPerGridPass; read++) {
          final visible = _legacyVisibleTrendTags(trendTags, banTags);
          beforeChecksum += visible.length;
        }
      }
      beforeSw.stop();

      // After (recomputed once per pass, hoisted across 52 reads):
      final recomputeSw = Stopwatch()..start();
      var recomputeChecksum = 0;
      for (var iter = 0; iter < iterations; iter++) {
        final visible = store.visibleTrendTags;
        for (var read = 0; read < readsPerGridPass; read++) {
          recomputeChecksum += visible.length;
        }
      }
      recomputeSw.stop();

      // After (@computed memoization inside active MobX Observer/autorun):
      var afterComputeCount = 0;
      debugOnVisibleTrendTagsComputed = () => afterComputeCount++;
      final dispose = autorun((_) {
        store.visibleTrendTags;
      });
      addTearDown(dispose);

      final afterSw = Stopwatch()..start();
      var afterChecksum = 0;
      for (var iter = 0; iter < iterations; iter++) {
        final visible = store.visibleTrendTags;
        for (var read = 0; read < readsPerGridPass; read++) {
          afterChecksum += visible.length;
        }
      }
      afterSw.stop();

      expect(recomputeChecksum, beforeChecksum);
      expect(afterChecksum, beforeChecksum);
      expect(store.visibleTrendTags.map((t) => t.tag).toList(), expectedTags);
      expect(afterComputeCount, 1);

      final beforePerPassUs = beforeSw.elapsedMicroseconds / iterations;
      final recomputePerPassUs = recomputeSw.elapsedMicroseconds / iterations;
      final afterPerPassUs = afterSw.elapsedMicroseconds / iterations;
      expect(recomputePerPassUs, lessThan(beforePerPassUs));
      // ignore: avoid_print
      print(
        'TrendTags 52-read grid build benchmark (50 trend x 50 ban incl. 20 regex): '
        'before=${beforePerPassUs.toStringAsFixed(1)}us/pass, '
        'recompute+hoist=${recomputePerPassUs.toStringAsFixed(1)}us/pass '
        '(${(beforePerPassUs / (recomputePerPassUs == 0 ? 0.1 : recomputePerPassUs)).toStringAsFixed(1)}x faster), '
        'memoized=${afterPerPassUs.toStringAsFixed(1)}us/pass',
      );
    });
  });
}
