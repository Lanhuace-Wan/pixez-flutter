import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/novel/viewer/novel_spans_parser.dart';

NovelWebResponse _makeResponse(
  String text, {
  Map<String, NovelIllusts?>? illusts,
  Map<String, NovelImage>? images,
}) {
  return NovelWebResponse(
    id: '1',
    title: 'Test Novel',
    seriesId: null,
    seriesTitle: null,
    seriesIsWatched: null,
    userId: '100',
    coverUrl: '',
    tags: const [],
    caption: '',
    cdate: '2026-01-01',
    rating: NovelRating(like: 0, bookmark: 0, view: 0),
    text: text,
    marker: null,
    illusts: illusts,
    images: images,
    seriesNavigation: null,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: null,
    isOriginal: null,
  );
}

List<NovelSpansData> _computeBuildSpans(NovelWebResponse webResponse) {
  return NovelSpansParser().buildSpans(webResponse);
}

/// Reference copy of the legacy O(L^2) `nowStr += posStr` loop for parity
/// and before/after timing comparison.
List<NovelSpansData> _legacyQuadraticTokenize(
  NovelWebResponse webResponse,
  NovelSpansParser parser,
) {
  final source = webResponse.text;
  try {
    String nowStr = '';
    bool spanCollectStart = false;
    List<NovelSpansData> result = [];
    for (var i = 0; i < source.length; i++) {
      final posStr = source[i];
      if (posStr == '[') {
        if (nowStr.isEmpty) {
          nowStr = posStr;
          spanCollectStart = true;
        } else {
          if (nowStr == '[') {
            spanCollectStart = true;
            nowStr += posStr;
          } else {
            result.add(NovelSpansData(NovelSpansType.normal, nowStr));
            nowStr = posStr;
            spanCollectStart = true;
          }
        }
      } else if (posStr == ']') {
        if (nowStr.startsWith('[[')) {
          if (nowStr.endsWith(']')) {
            spanCollectStart = false;
            nowStr += posStr;
            result.addAll(
              parser.buildSpans(
                _makeResponse(
                  nowStr,
                  illusts: webResponse.illusts,
                  images: webResponse.images,
                ),
              ),
            );
            nowStr = '';
          } else {
            nowStr += posStr;
          }
        } else {
          spanCollectStart = false;
          nowStr += posStr;
          result.addAll(
            parser.buildSpans(
              _makeResponse(
                nowStr,
                illusts: webResponse.illusts,
                images: webResponse.images,
              ),
            ),
          );
          nowStr = '';
        }
      } else if (spanCollectStart) {
        nowStr += posStr;
      } else {
        nowStr += posStr;
      }
    }
    if (nowStr.isNotEmpty) {
      result.add(NovelSpansData(NovelSpansType.normal, nowStr));
    }
    return result;
  } catch (_) {
    return [NovelSpansData(NovelSpansType.normal, source)];
  }
}

void _expectSpansEqual(
  List<NovelSpansData> actual,
  List<NovelSpansData> expected,
) {
  expect(actual.length, expected.length);
  for (var i = 0; i < actual.length; i++) {
    expect(actual[i].type, expected[i].type, reason: 'Mismatch type at $i');
    expect(actual[i].text, expected[i].text, reason: 'Mismatch text at $i');
  }
}

void _expectChunkedSpansEquivalent(
  List<NovelSpansData> actual,
  List<NovelSpansData> legacy,
) {
  final actualBuffer = StringBuffer();
  final legacyBuffer = StringBuffer();
  final actualNonNormal = <NovelSpansData>[];
  final legacyNonNormal = <NovelSpansData>[];

  for (final span in actual) {
    if (span.type == NovelSpansType.normal) {
      expect(
        span.text.length,
        lessThanOrEqualTo(NovelSpansParser.maxParagraphChunkLength),
        reason: 'Normal span exceeded maxParagraphChunkLength',
      );
      actualBuffer.write(span.text.replaceAll('\r', '').replaceAll('\n', ''));
    } else {
      actualNonNormal.add(span);
    }
  }

  for (final span in legacy) {
    if (span.type == NovelSpansType.normal) {
      legacyBuffer.write(span.text.replaceAll('\r', '').replaceAll('\n', ''));
    } else {
      legacyNonNormal.add(span);
    }
  }

  _expectSpansEqual(actualNonNormal, legacyNonNormal);
  expect(actualBuffer.toString(), legacyBuffer.toString());
}

String _generateNovelText(int targetLength) {
  const paragraph =
      '吾輩は猫である。名前はまだ無い。どこで生れたかとんと見当がつかぬ。'
      '[[rb:漢字>かんじ]]と[chapter:章タイトル]を含んだ本文が続く。\n';
  final buffer = StringBuffer();
  var chunkIndex = 0;
  while (buffer.length < targetLength) {
    if (chunkIndex > 0 && chunkIndex % 25 == 0) {
      buffer.write('[newpage]');
    }
    buffer.write(paragraph);
    chunkIndex++;
  }
  return buffer.toString().substring(0, targetLength);
}

void main() {
  final parser = NovelSpansParser();

  group('NovelSpansParser.buildSpans', () {
    test('handles empty text and splits multi-line plain text by paragraph', () {
      expect(parser.buildSpans(_makeResponse('')), isEmpty);

      final plain = parser.buildSpans(_makeResponse('こんにちは、世界！\n二行目。'));
      expect(plain.length, 2);
      expect(plain[0].type, NovelSpansType.normal);
      expect(plain[0].text, 'こんにちは、世界！');
      expect(plain[1].type, NovelSpansType.normal);
      expect(plain[1].text, '二行目。');
    });

    test(
      'splits paragraphs on LF and CRLF while preserving intentional blank lines',
      () {
        final lfSpans = parser.buildSpans(_makeResponse('一段落目\n\n二段落目'));
        expect(lfSpans.map((s) => s.type).toList(), [
          NovelSpansType.normal,
          NovelSpansType.normal,
          NovelSpansType.normal,
        ]);
        expect(lfSpans.map((s) => s.text).toList(), ['一段落目', '', '二段落目']);
        expect(lfSpans.map((s) => s.text).join('\n'), '一段落目\n\n二段落目');

        final crlfSpans = parser.buildSpans(
          _makeResponse('第一行\r\n第二行\r\n\r\n第三行'),
        );
        expect(crlfSpans.map((s) => s.text).toList(), [
          '第一行',
          '第二行',
          '',
          '第三行',
        ]);
        expect(crlfSpans.any((s) => s.text.contains('\r')), isFalse);
      },
    );

    test(
      'sub-chunks long newline-free lines at punctuation or whitespace with round-trip equivalence',
      () {
        final jpSentence = '吾輩は猫である、名前はまだ無い。どこで生れたかとんと見当がつかぬ。';
        final longJp = jpSentence * 90; // > 2700 chars, no newlines
        final jpSpans = parser.buildSpans(_makeResponse(longJp));

        expect(jpSpans.length, greaterThanOrEqualTo(3));
        for (var i = 0; i < jpSpans.length; i++) {
          expect(jpSpans[i].type, NovelSpansType.normal);
          expect(
            jpSpans[i].text.length,
            lessThanOrEqualTo(NovelSpansParser.maxParagraphChunkLength),
          );
          if (i < jpSpans.length - 1) {
            expect(
              jpSpans[i].text.endsWith('。') || jpSpans[i].text.endsWith('、'),
              isTrue,
              reason: 'Chunk $i should prefer breaking at Japanese punctuation',
            );
          }
        }
        expect(jpSpans.map((s) => s.text).join(''), longJp);

        final longEn = 'chapter prose word ' * 150; // 2850 chars, no newlines
        final enSpans = parser.buildSpans(_makeResponse(longEn));
        expect(enSpans.length, greaterThanOrEqualTo(3));
        for (var i = 0; i < enSpans.length - 1; i++) {
          expect(
            enSpans[i].text.length,
            lessThanOrEqualTo(NovelSpansParser.maxParagraphChunkLength),
          );
          expect(enSpans[i].text.endsWith(' '), isTrue);
        }
        expect(enSpans.map((s) => s.text).join(''), longEn);

        // Unbroken text without whitespace/punctuation still splits within bound
        // and does not split UTF-16 surrogate pairs.
        final emojiBoundary = '${'あ' * 999}😀${'い' * 500}';
        final emojiSpans = parser.buildSpans(_makeResponse(emojiBoundary));
        expect(emojiSpans.length, 2);
        expect(emojiSpans[0].text.length, 999);
        expect(emojiSpans[1].text.startsWith('😀'), isTrue);
        expect(emojiSpans.map((s) => s.text).join(''), emojiBoundary);
      },
    );

    test('parses [newpage] and [chapter:...]', () {
      final spans = parser.buildSpans(
        _makeResponse('前文[newpage][chapter:第一章 始まり]本文'),
      );
      expect(spans.length, 4);
      expect(spans[0].type, NovelSpansType.normal);
      expect(spans[0].text, '前文');
      expect(spans[1].type, NovelSpansType.newPage);
      expect(spans[1].text, '');
      expect(spans[2].type, NovelSpansType.chapter);
      expect(spans[2].text, '第一章 始まり');
      expect(spans[3].type, NovelSpansType.normal);
      expect(spans[3].text, '本文');
    });

    test('parses [pixivimage:...] with id and targetIndex', () {
      final illust = NovelIllusts(
        illust: NovelIllust(
          images: NovelIllustImages(
            small: 'https://i.pximg.net/small.jpg',
            medium: 'https://i.pximg.net/medium.jpg',
            original: 'https://i.pximg.net/orig.jpg',
          ),
        ),
      );
      final spans = parser.buildSpans(
        _makeResponse(
          '挿絵[pixivimage:12551-2]後文',
          illusts: {'12551-2': illust},
        ),
      );
      expect(spans.length, 3);
      expect(spans[0].text, '挿絵');
      expect(spans[1], isA<PixivImageSpanData>());
      final imgSpan = spans[1] as PixivImageSpanData;
      expect(imgSpan.type, NovelSpansType.pixivImage);
      expect(imgSpan.illustId, 12551);
      expect(imgSpan.targetIndex, 2);
      expect(imgSpan.text, '[pixivimage:12551-2]');
      expect(imgSpan.illust, same(illust));
      expect(spans[2].text, '後文');
    });

    test('parses [uploadedimage:...] with image map and missing fallback', () {
      final image = NovelImage(
        novelImageId: '123456',
        sl: '2',
        urls: NovelUrls(
          the240Mw: null,
          the480Mw: null,
          the1200X1200: 'https://i.pximg.net/1200.jpg',
          the128X128: 'https://i.pximg.net/128.jpg',
          original: 'https://i.pximg.net/orig.jpg',
        ),
      );
      final spans = parser.buildSpans(
        _makeResponse(
          '[uploadedimage:123456][uploadedimage:999999]',
          images: {'123456': image},
        ),
      );
      expect(spans.length, 2);
      expect(spans[0].type, NovelSpansType.uploadedImage);
      expect(spans[0].text, 'https://i.pximg.net/128.jpg');
      expect(spans[1].type, NovelSpansType.normal);
      expect(spans[1].text, '999999');
    });

    test('parses [[jumpuri:...]] for pixiv and non-pixiv hosts', () {
      final spans = parser.buildSpans(
        _makeResponse(
          '[[jumpuri:Pixiv > https://www.pixiv.net/novel/show.php?id=1]]'
          '[[jumpuri:Other > https://example.com/test]]'
          '[[jumpuri:NoLink]]',
        ),
      );
      expect(spans.length, 3);
      expect(spans[0].type, NovelSpansType.jumpUri);
      expect(spans[0].text, 'https://www.pixiv.net/novel/show.php?id=1');
      expect(spans[1].type, NovelSpansType.normal);
      expect(spans[1].text, 'Other > https://example.com/test');
      expect(spans[2].type, NovelSpansType.normal);
      expect(spans[2].text, 'NoLink');
    });

    test('parses [[rb:...]] ruby annotations', () {
      final spans = parser.buildSpans(
        _makeResponse('彼は[[rb:漢字>かんじ]]を読んだ。'),
      );
      expect(spans.length, 3);
      expect(spans[0].text, '彼は');
      expect(spans[1].type, NovelSpansType.normal);
      expect(spans[1].text, '漢字(かんじ)');
      expect(spans[2].text, 'を読んだ。');
    });

    test('preserves edge cases: unclosed brackets, unmatched ], nested [', () {
      final cases = <String>[
        'abc[def',
        '[[rb:漢字>かんじ]',
        '[[rb:漢字>かんじ]tail',
        'hello]world',
        ']',
        ']]',
        'a[b[c]d',
        '[[[a]]',
        '[[]]',
        '[[rb:a[b]]',
        '[unknown:tag]normal[',
      ];

      for (final text in cases) {
        final response = _makeResponse(text);
        final actual = parser.buildSpans(response);
        final expected = _legacyQuadraticTokenize(response, parser);
        _expectSpansEqual(actual, expected);
      }

      // Spot-check specific edge-case outputs explicitly.
      final unmatched = parser.buildSpans(_makeResponse('hello]world'));
      expect(unmatched.map((e) => e.text).toList(), ['hello]', 'world']);

      final loneClose = parser.buildSpans(_makeResponse(']'));
      expect(loneClose.map((e) => e.text).toList(), [']']);

      final nestedOpen = parser.buildSpans(_makeResponse('a[b[c]d'));
      expect(nestedOpen.map((e) => e.text).toList(), ['a', '[b', '[c]', 'd']);

      final tripleOpen = parser.buildSpans(_makeResponse('[[[a]]'));
      expect(tripleOpen.map((e) => e.text).toList(), ['[[', '[a]', ']']);
    });

    test('falls back to full source text when _parseText throws', () {
      const source = '前文[pixivimage:999-1]後文';
      final spans = parser.buildSpans(_makeResponse(source));
      expect(spans.length, 1);
      expect(spans[0].type, NovelSpansType.normal);
      expect(spans[0].text, source);

      const multiLineSource = '一段落目\n[pixivimage:999-1]\n二段落目';
      final fallbackChunked = parser.buildSpans(_makeResponse(multiLineSource));
      expect(fallbackChunked.map((s) => s.text).toList(), [
        '一段落目',
        '[pixivimage:999-1]',
        '二段落目',
      ]);
    });

    test('works in background isolate via compute without delay', () async {
      final response = _makeResponse('テスト[newpage][[rb:東京>とうきょう]]');
      final computeSpans = await compute(_computeBuildSpans, response);
      expect(computeSpans.length, 3);
      expect(computeSpans[0].text, 'テスト');
      expect(computeSpans[1].type, NovelSpansType.newPage);
      expect(computeSpans[2].text, '東京(とうきょう)');
    });
  });

  group('novel_store.dart buildSpans contract', () {
    test('removes fixed Future.delayed while keeping compute isolate call', () {
      final storeSource =
          File('lib/page/novel/viewer/novel_store.dart').readAsStringSync();
      expect(
        storeSource,
        contains('compute(parseNovelHtmlAndSpans, response.data as String)'),
      );
      expect(storeSource, isNot(contains('Future.delayed')));

      final parserSource = File(
        'lib/page/novel/viewer/novel_spans_parser.dart',
      ).readAsStringSync();
      expect(parserSource, isNot(contains('print(result)')));
    });
  });

  group('NovelSpansParser performance benchmark', () {
    test(
      'scales linearly and outperforms quadratic += at 10k, 50k, 100k chars',
      () {
        // Warm up JIT
        final warmup = _makeResponse(_generateNovelText(2000));
        parser.buildSpans(warmup);
        _legacyQuadraticTokenize(warmup, parser);

        final lengths = [10000, 50000, 100000];
        final linearUs = <int, int>{};
        final legacyUs = <int, int>{};

        for (final length in lengths) {
          final response = _makeResponse(_generateNovelText(length));

          final linearWatch = Stopwatch()..start();
          final actual = parser.buildSpans(response);
          linearWatch.stop();
          linearUs[length] = linearWatch.elapsedMicroseconds;

          final legacyWatch = Stopwatch()..start();
          final expected = _legacyQuadraticTokenize(response, parser);
          legacyWatch.stop();
          legacyUs[length] = legacyWatch.elapsedMicroseconds;

          _expectChunkedSpansEquivalent(actual, expected);

          // ignore: avoid_print
          print(
            'Length $length: '
            'linear=${(linearUs[length]! / 1000).toStringAsFixed(2)}ms, '
            'legacy_+==${(legacyUs[length]! / 1000).toStringAsFixed(2)}ms',
          );
        }

        // Also verify plain-text worst case (single long span, no tags),
        // where quadratic += copies all prior characters on every iteration.
        for (final length in lengths) {
          final plainText = 'あ' * length;
          final response = _makeResponse(plainText);

          final linearWatch = Stopwatch()..start();
          final actual = parser.buildSpans(response);
          linearWatch.stop();

          final legacyWatch = Stopwatch()..start();
          final expected = _legacyQuadraticTokenize(response, parser);
          legacyWatch.stop();

          _expectChunkedSpansEquivalent(actual, expected);
          expect(
            actual.length,
            (length / NovelSpansParser.maxParagraphChunkLength).ceil(),
          );
          expect(actual.map((s) => s.text).join(''), plainText);

          // ignore: avoid_print
          print(
            'Plain $length: '
            'linear=${(linearWatch.elapsedMicroseconds / 1000).toStringAsFixed(2)}ms, '
            'legacy_+==${(legacyWatch.elapsedMicroseconds / 1000).toStringAsFixed(2)}ms',
          );

          if (length == 100000) {
            expect(linearWatch.elapsedMilliseconds, lessThan(100));
            expect(
              linearWatch.elapsedMicroseconds,
              lessThan(legacyWatch.elapsedMicroseconds),
            );
          }
        }

        // Tagged novel text at 100k chars should also be fast and faster than legacy.
        expect(linearUs[100000]!, lessThan(150000));
        expect(linearUs[100000]!, lessThan(legacyUs[100000]!));
      },
    );
  });
}
