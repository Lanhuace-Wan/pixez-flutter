import 'dart:convert';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

NovelWebResponse _makeWebResponse(
  String text, {
  Map<String, NovelIllusts?>? illusts,
  Map<String, NovelImage>? images,
}) {
  return NovelWebResponse(
    id: '4242',
    title: 'Test Novel',
    seriesId: null,
    seriesTitle: null,
    seriesIsWatched: null,
    userId: '77',
    coverUrl: 'https://example.com/cover.jpg',
    tags: const ['Fantasy'],
    caption: 'Caption',
    cdate: '2026-01-15T00:00:00+09:00',
    rating: NovelRating(like: 10, bookmark: 20, view: 300),
    text: text,
    marker: null,
    illusts: illusts,
    images: images,
    seriesNavigation: null,
    glossaryItems: null,
    replaceableItemIds: null,
    aiType: 1,
    isOriginal: true,
  );
}

List<NovelSpansData> _buildSpansInIsolate(NovelWebResponse response) {
  return NovelSpansGenerator().buildSpans(response);
}

String _collectBodyPlainText(NovelPaginationResult result) {
  final buffer = StringBuffer();
  for (final page in result.pages) {
    if (page.kind != NovelPageKind.body) continue;
    for (final element in page.elements) {
      if (element is NovelTextParagraphElement) {
        for (final token in element.tokens) {
          buffer.write(token.text);
        }
      }
    }
  }
  return buffer.toString();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const bodyStyle = TextStyle(fontSize: 16.0, height: 1.7);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Prefer.init();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
    userSetting.prefs = prefs;
    userSetting.novelFontsize = 16.0;
    NovelPaginator.clearCache();
  });

  tearDown(() async {
    NovelPaginator.clearCache();
    final prefs = await Prefer.getInstance();
    await prefs.clear();
  });

  group('NovelSpansGenerator', () {
    test(
      'parses [newpage], [chapter:], [[rb:]], [pixivimage:], [uploadedimage:], and [[jumpuri:]] safely',
      () {
        final illustEntry = NovelIllusts(
          illust: NovelIllust(
            images: NovelIllustImages(
              small: 'https://example.com/small.jpg',
              medium: 'https://example.com/medium.jpg',
              original: 'https://example.com/original.jpg',
            ),
          ),
        );
        final uploadedImage = NovelImage(
          novelImageId: 'img99',
          sl: '0',
          urls: NovelUrls(
            the240Mw: null,
            the480Mw: null,
            the1200X1200: 'https://example.com/up_1200.jpg',
            the128X128: 'https://example.com/up_128.jpg',
            original: 'https://example.com/up_orig.jpg',
          ),
        );

        final response = _makeWebResponse(
          '[chapter:Prologue]\n'
          '[[rb:漢字>かんじ]]と[[rb:日本語＞にほんご]]。\n'
          '[newpage]\n'
          '[pixivimage:12345]\n'
          '[pixivimage:12345-1]\n'
          '[pixivimage:99999]\n'
          '[uploadedimage:img99]\n'
          '[uploadedimage:missing]\n'
          '[[jumpuri:Pixiv ＞ https://www.pixiv.net/novels/show.php?id=1]]',
          illusts: <String, NovelIllusts?>{
            '12345-1': illustEntry,
            '99999': null,
          },
          images: <String, NovelImage>{'img99': uploadedImage},
        );

        final spans = NovelSpansGenerator().buildSpans(response);

        final chapters = spans
            .where((s) => s.type == NovelSpansType.chapter)
            .toList();
        expect(chapters, hasLength(1));
        expect(chapters.single.text, equals('Prologue'));

        final rubies = spans.whereType<RubySpanData>().toList();
        expect(rubies, hasLength(2));
        expect(rubies[0].base, equals('漢字'));
        expect(rubies[0].ruby, equals('かんじ'));
        expect(rubies[0].text, equals('漢字(かんじ)'));
        expect(rubies[1].base, equals('日本語'));
        expect(rubies[1].ruby, equals('にほんご'));
        expect(rubies[1].text, equals('日本語(にほんご)'));

        expect(
          spans.where((s) => s.type == NovelSpansType.newPage),
          hasLength(1),
        );

        final pixivImages = spans.whereType<PixivImageSpanData>().toList();
        expect(pixivImages, hasLength(3));
        expect(pixivImages[0].illustId, equals(12345));
        expect(pixivImages[0].targetIndex, equals(0));
        expect(pixivImages[0].illust, isNull);
        expect(pixivImages[1].illustId, equals(12345));
        expect(pixivImages[1].targetIndex, equals(1));
        expect(pixivImages[1].illust, same(illustEntry));
        expect(pixivImages[2].illustId, equals(99999));
        expect(pixivImages[2].targetIndex, equals(0));
        expect(pixivImages[2].illust, isNull);

        final uploaded = spans
            .where((s) => s.type == NovelSpansType.uploadedImage)
            .toList();
        expect(uploaded, hasLength(1));
        expect(uploaded.single.text, equals('https://example.com/up_1200.jpg'));
        expect(
          spans.any(
            (s) => s.type == NovelSpansType.normal && s.text == 'missing',
          ),
          isTrue,
        );

        final jumpUris = spans
            .where((s) => s.type == NovelSpansType.jumpUri)
            .toList();
        expect(jumpUris, hasLength(1));
        expect(
          jumpUris.single.text,
          equals('https://www.pixiv.net/novels/show.php?id=1'),
        );
      },
    );

    test(
      'handles malformed tags without throwing RangeError or null-bang',
      () {
        const malformedInputs = <String>[
          '[chapter:]',
          '[chapter:   ]',
          '[chapter:unclosed',
          '[[rb:]]',
          '[[rb:no_delimiter]]',
          '[[rb:>onlyruby]]',
          '[[rb:onlybase>]]',
          '[[rb:unclosed>ruby',
          '[pixivimage:]',
          '[pixivimage:abc]',
          '[pixivimage:-1]',
          '[uploadedimage:]',
          '[[jumpuri:]]',
          '[[jumpuri:External ＞ https://example.com/not-pixiv]]',
          '[[jumpuri:unclosed',
        ];

        for (final input in malformedInputs) {
          final spans = NovelSpansGenerator().buildSpans(
            _makeWebResponse(input),
          );
          expect(spans, isNotEmpty, reason: 'Input "$input" must emit spans');
          expect(
            spans.every((s) => s.type == NovelSpansType.normal),
            isTrue,
            reason: 'Malformed input "$input" should fall back to normal',
          );
        }
      },
    );

    test('emits sendable span objects across compute() isolate boundary', () async {
      final response = _makeWebResponse(
        '[chapter:Ch1][[rb:星>ほし]][pixivimage:12345-1][newpage]End',
        illusts: <String, NovelIllusts?>{
          '12345-1': NovelIllusts(
            illust: NovelIllust(
              images: NovelIllustImages(
                small: 'https://example.com/s.jpg',
                medium: 'https://example.com/m.jpg',
                original: 'https://example.com/o.jpg',
              ),
            ),
          ),
        },
      );

      final spans = await compute(_buildSpansInIsolate, response);
      expect(spans.length, equals(5));
      expect(spans[0].type, equals(NovelSpansType.chapter));
      expect(spans[1], isA<RubySpanData>());
      expect((spans[1] as RubySpanData).text, equals('星(ほし)'));
      expect(spans[2], isA<PixivImageSpanData>());
      expect(spans[3].type, equals(NovelSpansType.newPage));
      expect(spans[4].text, equals('End'));
    });
  });

  group('NovelPaginator', () {
    test('always emits Cover Page 0, Body pages, and End Page N+1', () {
      final emptyResult = NovelPaginator.paginate(
        novelId: 1,
        spans: const <NovelSpansData>[],
        bodyStyle: bodyStyle,
        pageContentWidth: 320,
        pageContentHeight: 480,
      );
      expect(emptyResult.pages, hasLength(2));
      expect(emptyResult.pages.first.kind, equals(NovelPageKind.cover));
      expect(emptyResult.pages.first.pageIndex, equals(0));
      expect(emptyResult.pages.first.anchor.spanIndex, equals(-1));
      expect(emptyResult.pages.last.kind, equals(NovelPageKind.end));
      expect(emptyResult.pages.last.pageIndex, equals(1));
      expect(emptyResult.pages.last.anchor.fraction, equals(1.0));

      final bodySpans = <NovelSpansData>[
        NovelSpansData(
          NovelSpansType.normal,
          List<String>.filled(80, 'Paragraph sentence for pagination. ').join(),
        ),
      ];
      final result = NovelPaginator.paginate(
        novelId: 2,
        spans: bodySpans,
        bodyStyle: bodyStyle,
        pageContentWidth: 300,
        pageContentHeight: 360,
      );

      expect(result.pages.first.kind, equals(NovelPageKind.cover));
      expect(result.pages.last.kind, equals(NovelPageKind.end));
      expect(result.pages.last.pageIndex, equals(result.pages.length - 1));
      expect(result.pages.last.anchor.spanIndex, equals(bodySpans.length));

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages.length, greaterThan(1));
      for (var i = 0; i < result.pages.length; i++) {
        expect(result.pages[i].pageIndex, equals(i));
      }
      expect(_collectBodyPlainText(result), equals(bodySpans.single.text));
    });

    test('[newpage] forces hard page breaks without emitting blank pages', () {
      const spans = <NovelSpansData>[
        NovelSpansData(NovelSpansType.newPage, ''),
        NovelSpansData(NovelSpansType.normal, 'First section'),
        NovelSpansData(NovelSpansType.newPage, ''),
        NovelSpansData(NovelSpansType.newPage, ''),
        NovelSpansData(NovelSpansType.normal, 'Second section'),
        NovelSpansData(NovelSpansType.newPage, ''),
      ];

      final result = NovelPaginator.paginate(
        novelId: 3,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 320,
        pageContentHeight: 500,
      );

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages, hasLength(2));
      expect(
        bodyPages.every((p) => p.elements.isNotEmpty),
        isTrue,
        reason: 'Consecutive/leading/trailing [newpage] must not emit blank pages',
      );
      expect(
        (bodyPages[0].elements.single as NovelTextParagraphElement)
            .tokens
            .single
            .text,
        equals('First section'),
      );
      expect(
        (bodyPages[1].elements.single as NovelTextParagraphElement)
            .tokens
            .single
            .text,
        equals('Second section'),
      );
    });

    test('[chapter:] registers TOC entries and prevents bottom-of-page orphans', () {
      // Measure a multi-line filler paragraph so we can size pageContentHeight
      // to fit the paragraph plus just under a heading+body line at the bottom.
      final fillerParagraph = List<String>.filled(
        6,
        'Line filler text for testing chapter orphan prevention. ',
      ).join();
      final spans = <NovelSpansData>[
        NovelSpansData(NovelSpansType.normal, '$fillerParagraph\n'),
        const NovelSpansData(NovelSpansType.chapter, 'Chapter Two'),
        const NovelSpansData(NovelSpansType.normal, 'Opening body line.'),
      ];

      final singleLinePainter = TextPainter(
        text: const TextSpan(text: 'あA', style: bodyStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final lineHeight = singleLinePainter.height;
      singleLinePainter.dispose();

      final fillerPainter = TextPainter(
        text: TextSpan(text: fillerParagraph, style: bodyStyle),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 280);
      final probeHeight = fillerPainter.height + lineHeight * 4;
      final tightHeight = fillerPainter.height + lineHeight * 0.8;
      fillerPainter.dispose();

      // Verify filler alone fits on a single body page (Cover + 1 Body + End).
      final probe = NovelPaginator.paginate(
        novelId: 40,
        spans: <NovelSpansData>[
          NovelSpansData(NovelSpansType.normal, fillerParagraph),
        ],
        bodyStyle: bodyStyle,
        pageContentWidth: 280,
        pageContentHeight: probeHeight,
      );
      expect(probe.pages, hasLength(3));

      final result = NovelPaginator.paginate(
        novelId: 41,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 280,
        pageContentHeight: tightHeight,
      );

      expect(result.chapters, hasLength(1));
      final chapter = result.chapters.single;
      expect(chapter.title, equals('Chapter Two'));
      // Filler is on body page 1; orphan guard moves Chapter Two to page 2.
      expect(chapter.pageIndex, equals(2));

      final chapterPage = result.pages[chapter.pageIndex];
      expect(chapterPage.activeChapterTitle, equals('Chapter Two'));
      final heading = chapterPage.elements
          .whereType<NovelTextParagraphElement>()
          .firstWhere((e) => e.isChapterHeading);
      expect(heading.tokens.single.text, equals('Chapter Two'));
      expect(heading.tokens.single.isChapterTitle, isTrue);
    });

    test('handles \\n\\n blank-line spacers mid-page and suppresses page-top spacers', () {
      final lineBlock = List<String>.filled(10, 'Sentence line.\n').join();
      final spans = <NovelSpansData>[
        NovelSpansData(
          NovelSpansType.normal,
          '\n\nFirst paragraph\n\nSecond paragraph\n\n$lineBlock\n\n\nAfter break',
        ),
      ];

      final result = NovelPaginator.paginate(
        novelId: 5,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 280,
        pageContentHeight: 220,
      );

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages.length, greaterThanOrEqualTo(2));

      // No body page should ever start with a blank-line NovelSpacerElement.
      for (final page in bodyPages) {
        expect(page.elements.first, isNot(isA<NovelSpacerElement>()));
      }

      // First page has a mid-page spacer between First and Second paragraph.
      expect(
        bodyPages.first.elements.whereType<NovelSpacerElement>(),
        isNotEmpty,
      );
    });

    test('measureRubyDimensions respects textScaler & locale and ruby tokens stay atomic', () {
      final baseMetrics = measureRubyDimensions(
        base: '日本語',
        ruby: 'にほんご',
        bodyStyle: bodyStyle,
        textScaler: TextScaler.noScaling,
        locale: const Locale('ja'),
      );
      final scaledMetrics = measureRubyDimensions(
        base: '日本語',
        ruby: 'にほんご',
        bodyStyle: bodyStyle,
        textScaler: const TextScaler.linear(1.5),
        locale: const Locale('ja'),
      );

      expect(baseMetrics.width, greaterThan(0));
      expect(
        baseMetrics.height,
        closeTo(baseMetrics.rubyHeight + baseMetrics.baseHeight, 0.001),
      );
      expect(baseMetrics.baselineOffset, greaterThan(baseMetrics.rubyHeight));
      expect(scaledMetrics.width, greaterThan(baseMetrics.width));
      expect(scaledMetrics.height, greaterThan(baseMetrics.height));

      final spans = <NovelSpansData>[
        NovelSpansData(
          NovelSpansType.normal,
          List<String>.filled(20, 'Before ruby text. ').join(),
        ),
        const RubySpanData('超電磁砲', 'レールガン'),
        const NovelSpansData(NovelSpansType.normal, ' after ruby text.'),
      ];

      final result = NovelPaginator.paginate(
        novelId: 6,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 220,
        pageContentHeight: 160,
        textScaler: const TextScaler.linear(1.25),
        locale: const Locale('ja'),
      );

      final rubyTokens = <NovelInlineToken>[];
      for (final page in result.pages) {
        for (final element in page.elements) {
          if (element is NovelTextParagraphElement) {
            rubyTokens.addAll(
              element.tokens.where((t) => t.rubyText != null),
            );
          }
        }
      }
      expect(rubyTokens, hasLength(1));
      expect(rubyTokens.single.text, equals('超電磁砲'));
      expect(rubyTokens.single.rubyText, equals('レールガン'));
    });

    test('wraps inline Pixiv and uploaded images when remaining height is insufficient', () {
      const spans = <NovelSpansData>[
        NovelSpansData(
          NovelSpansType.normal,
          'Intro paragraph line 1.\nIntro paragraph line 2.\nIntro paragraph line 3.\n',
        ),
        PixivImageSpanData(12345, 0, '[pixivimage:12345]', null),
        NovelSpansData(NovelSpansType.uploadedImage, 'https://example.com/a.jpg'),
      ];

      const pageHeight = 300.0;
      final expectedReserved = (pageHeight * 0.58).clamp(140.0, 360.0);

      final result = NovelPaginator.paginate(
        novelId: 7,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 280,
        pageContentHeight: pageHeight,
      );

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages.length, greaterThanOrEqualTo(2));

      final pixivElements = bodyPages
          .expand((p) => p.elements)
          .whereType<NovelPixivImageElement>()
          .toList();
      final uploadedElements = bodyPages
          .expand((p) => p.elements)
          .whereType<NovelUploadedImageElement>()
          .toList();

      expect(pixivElements, hasLength(1));
      expect(pixivElements.single.illustId, equals(12345));
      expect(pixivElements.single.reservedHeight, equals(expectedReserved));

      expect(uploadedElements, hasLength(1));
      expect(
        uploadedElements.single.imageUrl,
        equals('https://example.com/a.jpg'),
      );
      expect(uploadedElements.single.reservedHeight, equals(expectedReserved));

      // Two 174dp images cannot both fit on a 300dp page, so uploaded wraps later.
      final pixivPage = bodyPages.firstWhere(
        (p) => p.elements.any((e) => e is NovelPixivImageElement),
      );
      final uploadedPage = bodyPages.firstWhere(
        (p) => p.elements.any((e) => e is NovelUploadedImageElement),
      );
      expect(uploadedPage.pageIndex, greaterThan(pixivPage.pageIndex));
    });

    test('never splits UTF-16 surrogate pairs across page boundaries', () {
      final surrogateText = List<String>.filled(240, '😀𠀋').join();
      final result = NovelPaginator.paginate(
        novelId: 8,
        spans: <NovelSpansData>[
          NovelSpansData(NovelSpansType.normal, surrogateText),
        ],
        bodyStyle: bodyStyle,
        pageContentWidth: 150,
        pageContentHeight: 160,
      );

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages.length, greaterThan(1));

      for (final page in bodyPages) {
        for (final element in page.elements) {
          if (element is NovelTextParagraphElement) {
            for (final token in element.tokens) {
              for (var i = 0; i < token.text.length; i++) {
                final unit = token.text.codeUnitAt(i);
                if (unit >= 0xD800 && unit <= 0xDBFF) {
                  expect(
                    i + 1 < token.text.length,
                    isTrue,
                    reason: 'Trailing lone high surrogate in "${token.text}"',
                  );
                  final next = token.text.codeUnitAt(i + 1);
                  expect(next >= 0xDC00 && next <= 0xDFFF, isTrue);
                } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
                  expect(
                    i > 0,
                    isTrue,
                    reason: 'Leading lone low surrogate in "${token.text}"',
                  );
                  final prev = token.text.codeUnitAt(i - 1);
                  expect(prev >= 0xD800 && prev <= 0xDBFF, isTrue);
                }
              }
            }
          }
        }
      }

      expect(_collectBodyPlainText(result), equals(surrogateText));
    });

    test('terminates on narrow/tiny viewports advancing at least 1 grapheme or atomic token', () {
      const zwjCluster = '👨‍👩‍👧‍👦';
      final longZwj = List<String>.filled(25, zwjCluster).join();
      final spans = <NovelSpansData>[
        NovelSpansData(NovelSpansType.normal, longZwj),
        const RubySpanData('超長', 'ちょうなが'),
        const NovelSpansData(
          NovelSpansType.jumpUri,
          'https://www.pixiv.net/novels/show.php?id=9',
        ),
      ];

      final result = NovelPaginator.paginate(
        novelId: 9,
        spans: spans,
        bodyStyle: const TextStyle(fontSize: 32.0, height: 1.8),
        pageContentWidth: 40,
        pageContentHeight: 40,
      );

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages.length, greaterThan(3));
      expect(
        _collectBodyPlainText(result),
        equals('${longZwj}超長https://www.pixiv.net/novels/show.php?id=9'),
      );

      // Verify ZWJ grapheme cluster is never sliced mid-sequence.
      for (final page in bodyPages) {
        for (final el in page.elements.whereType<NovelTextParagraphElement>()) {
          for (final token in el.tokens) {
            if (token.rubyText == null && token.jumpUri == null) {
              expect(
                token.text.replaceAll(zwjCluster, ''),
                isEmpty,
                reason: 'Split broke ZWJ grapheme cluster: "${token.text}"',
              );
            }
          }
        }
      }
    });

    test('mid-token splitting of multi-codepoint ZWJ emoji clusters never splits \\u200D across pages', () {
      const zwjCluster = '👨‍👩‍👧‍👦';
      final text = List<String>.filled(12, zwjCluster).join();
      final result = NovelPaginator.paginate(
        novelId: 91,
        spans: <NovelSpansData>[NovelSpansData(NovelSpansType.normal, text)],
        bodyStyle: const TextStyle(fontSize: 20.0, height: 1.6),
        pageContentWidth: 90,
        pageContentHeight: 70,
      );

      final bodyPages = result.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(bodyPages.length, greaterThan(1));

      for (final page in bodyPages) {
        for (final el in page.elements.whereType<NovelTextParagraphElement>()) {
          for (final token in el.tokens) {
            expect(token.text.startsWith('\u200D'), isFalse);
            expect(token.text.endsWith('\u200D'), isFalse);
            expect(token.text.replaceAll(zwjCluster, ''), isEmpty);
          }
        }
      }
      expect(_collectBodyPlainText(result), equals(text));
    });

    test('restores reading position across font-size and viewport-width changes', () {
      final spans = <NovelSpansData>[
        NovelSpansData(
          NovelSpansType.normal,
          List<String>.generate(
            40,
            (i) => 'Segment $i with enough words to span many pages. ',
          ).join(),
        ),
      ];

      final initial = NovelPaginator.paginate(
        novelId: 10,
        spans: spans,
        bodyStyle: const TextStyle(fontSize: 16.0, height: 1.7),
        pageContentWidth: 360,
        pageContentHeight: 320,
      );
      final initialBody = initial.pages
          .where((p) => p.kind == NovelPageKind.body)
          .toList();
      expect(initialBody.length, greaterThanOrEqualTo(3));

      final midAnchor = initialBody[initialBody.length ~/ 2].anchor;
      expect(midAnchor.charOffset, greaterThan(0));

      final largerFont = NovelPaginator.paginate(
        novelId: 10,
        spans: spans,
        bodyStyle: const TextStyle(fontSize: 24.0, height: 1.7),
        pageContentWidth: 240,
        pageContentHeight: 320,
      );

      final restoredIdx = largerFont.pageIndexForAnchor(midAnchor);
      expect(largerFont.pages[restoredIdx].kind, equals(NovelPageKind.body));
      expect(
        largerFont.pages[restoredIdx].anchor.charOffset,
        lessThanOrEqualTo(midAnchor.charOffset),
      );
      if (restoredIdx + 1 < largerFont.pages.length &&
          largerFont.pages[restoredIdx + 1].kind == NovelPageKind.body) {
        expect(
          largerFont.pages[restoredIdx + 1].anchor.charOffset,
          greaterThan(midAnchor.charOffset),
        );
      }

      // Cover & End anchors map to page 0 and end page respectively.
      expect(
        largerFont.pageIndexForAnchor(
          const NovelProgressAnchor(spanIndex: -1, charOffset: 0, fraction: 0.0),
        ),
        equals(0),
      );
      expect(
        largerFont.pageIndexForAnchor(largerFont.pages.last.anchor),
        equals(largerFont.pages.length - 1),
      );
      expect(
        largerFont.pageIndexForCharOffset(midAnchor.charOffset),
        equals(restoredIdx),
      );
    });

    test('memoizes results by NovelPaginationKey', () {
      const spans = <NovelSpansData>[
        NovelSpansData(NovelSpansType.normal, 'Memoized content test.'),
      ];

      final first = NovelPaginator.paginate(
        novelId: 11,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 320,
        pageContentHeight: 480,
        locale: const Locale('ja'),
      );
      final second = NovelPaginator.paginate(
        novelId: 11,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 320,
        pageContentHeight: 480,
        locale: const Locale('ja'),
      );
      final changedScaler = NovelPaginator.paginate(
        novelId: 11,
        spans: spans,
        bodyStyle: bodyStyle,
        pageContentWidth: 320,
        pageContentHeight: 480,
        textScaler: const TextScaler.linear(1.2),
        locale: const Locale('ja'),
      );

      expect(identical(first, second), isTrue);
      expect(identical(first, changedScaler), isFalse);
    });
  });

  group('NovelReaderProgressStore & NovelReaderPrefs', () {
    test('persists, recovers, removes, and LRU-evicts at maxEntries = 200', () async {
      const anchor = NovelProgressAnchor(
        spanIndex: 2,
        charOffset: 120,
        fraction: 0.45,
      );
      await NovelReaderProgressStore.save(500, anchor, updatedAtMillis: 1000);
      expect(NovelReaderProgressStore.get(500), equals(anchor));

      await NovelReaderProgressStore.remove(500);
      expect(NovelReaderProgressStore.get(500), isNull);

      // Corrupt JSON falls back safely to null without throwing.
      await Prefer.setString(NovelReaderProgressStore.prefKey, '{not valid json');
      expect(NovelReaderProgressStore.get(500), isNull);
      await NovelReaderProgressStore.clear();

      // Insert 205 entries with ascending timestamps.
      for (var i = 1; i <= 205; i++) {
        await NovelReaderProgressStore.save(
          i,
          NovelProgressAnchor(
            spanIndex: i,
            charOffset: i * 10,
            fraction: (i / 205).clamp(0.0, 1.0),
          ),
          updatedAtMillis: i * 100,
        );
      }

      final raw = Prefer.getString(NovelReaderProgressStore.prefKey)!;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      expect(decoded.length, equals(NovelReaderProgressStore.maxEntries));

      // Oldest 5 entries (1..5) should be evicted; newest 200 (6..205) retained.
      for (var i = 1; i <= 5; i++) {
        expect(NovelReaderProgressStore.get(i), isNull);
      }
      for (var i = 6; i <= 205; i++) {
        expect(NovelReaderProgressStore.get(i), isNotNull);
      }

      // Refreshing id 6 makes it newest; adding id 206 should evict id 7 instead.
      await NovelReaderProgressStore.save(
        6,
        const NovelProgressAnchor(spanIndex: 6, charOffset: 60, fraction: 0.5),
        updatedAtMillis: 999999,
      );
      await NovelReaderProgressStore.save(
        206,
        const NovelProgressAnchor(spanIndex: 206, charOffset: 2060, fraction: 0.9),
        updatedAtMillis: 999998,
      );
      expect(NovelReaderProgressStore.get(6), isNotNull);
      expect(NovelReaderProgressStore.get(7), isNull);
      expect(NovelReaderProgressStore.get(206), isNotNull);
    });

    test('estimateScrollHeight computes deterministic height across spans', () {
      expect(
        NovelReaderProgressStore.estimateScrollHeight(
          const <NovelSpansData>[],
          bodyStyle,
          300,
        ),
        equals(0.0),
      );

      final spans = <NovelSpansData>[
        const NovelSpansData(NovelSpansType.normal, 'First line of text.'),
        const NovelSpansData(NovelSpansType.newPage, ''),
        const PixivImageSpanData(123, 0, '[pixivimage:123]', null),
        const NovelSpansData(NovelSpansType.uploadedImage, 'https://example.com/x.jpg'),
      ];

      final hNormal = NovelReaderProgressStore.estimateScrollHeight(
        spans,
        bodyStyle,
        300,
      );
      final hLarger = NovelReaderProgressStore.estimateScrollHeight(
        spans,
        bodyStyle.copyWith(fontSize: 24.0),
        300,
        textScaler: const TextScaler.linear(1.2),
      );

      // Includes at least newPage (24.0) + 2 images (480.0).
      expect(hNormal, greaterThan(504.0));
      expect(hLarger, greaterThan(hNormal));
    });

    test('NovelReaderPrefs & NovelReaderSettings round-trip via Prefer & userSetting', () async {
      // Defaults when Prefer is empty.
      final defaults = NovelReaderSettings.load();
      expect(defaults.readingMode, equals(NovelReadingMode.scroll));
      expect(defaults.pageTransition, equals(NovelPageTransitionMode.curl));
      expect(
        defaults.lastAnimatedTransition,
        equals(NovelPageTransitionMode.curl),
      );
      expect(defaults.spreadLayout, equals(NovelSpreadLayoutMode.auto));
      expect(defaults.fontSize, equals(16.0));
      expect(defaults.lineHeight, equals(1.7));
      expect(defaults.surfacePreset, equals(ReaderSurfacePreset.system));
      expect(defaults.fontPreset, equals(ReaderFontPreset.system));

      await NovelReaderPrefs.saveReadingMode(NovelReadingMode.paged);
      await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.slide);
      await NovelReaderPrefs.savePageTransition(NovelPageTransitionMode.eInk);
      await NovelReaderPrefs.saveSpreadLayout(NovelSpreadLayoutMode.spread);
      await NovelReaderPrefs.saveFontSize(22.5);
      await NovelReaderPrefs.saveLineHeight(2.1);
      await NovelReaderPrefs.saveSurfacePreset(ReaderSurfacePreset.sepia);
      await NovelReaderPrefs.saveFontPreset(ReaderFontPreset.serif);

      final loaded = NovelReaderSettings.load();
      expect(loaded.readingMode, equals(NovelReadingMode.paged));
      expect(loaded.pageTransition, equals(NovelPageTransitionMode.eInk));
      expect(loaded.isEInkMode, isTrue);
      // Saving eInk preserves the last animated transition (slide).
      expect(
        loaded.lastAnimatedTransition,
        equals(NovelPageTransitionMode.slide),
      );
      expect(loaded.spreadLayout, equals(NovelSpreadLayoutMode.spread));
      expect(loaded.fontSize, equals(22.5));
      expect(loaded.lineHeight, equals(2.1));
      expect(loaded.surfacePreset, equals(ReaderSurfacePreset.sepia));
      expect(loaded.fontPreset, equals(ReaderFontPreset.serif));
      expect(loaded.resolvedFontFamily, equals('serif'));

      // Verify clamping on out-of-range persisted values.
      await Prefer.setInt(NovelReaderPrefs.modeKey, 999);
      await Prefer.setInt(NovelReaderPrefs.lineHeightX10Key, 5);
      await NovelReaderPrefs.saveFontSize(99.0);
      final clamped = NovelReaderSettings.load();
      expect(clamped.readingMode, equals(NovelReadingMode.paged));
      expect(clamped.lineHeight, equals(1.2));
      expect(clamped.fontSize, equals(32.0));
    });
  });

  group('NovelSpreadLayoutSpec', () {
    const tokens = AppTokens.fallback;

    test('selects single column at compact 360x800 and centered 680px column at medium widths', () {
      final compact = NovelSpreadLayoutSpec.resolve(
        const Size(360, 800),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(compact.isTwoPageSpread, isFalse);
      expect(compact.step, equals(1));
      expect(compact.leftPaneWidth, equals(360.0));
      expect(compact.rightPaneWidth, isNull);
      expect(compact.hingeGapWidth, equals(0.0));
      expect(compact.horizontalPadding, equals(tokens.spacingLg));
      expect(compact.pageContentWidth, equals(360.0 - tokens.spacingLg * 2));

      final medium = NovelSpreadLayoutSpec.resolve(
        const Size(680, 900),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(medium.isTwoPageSpread, isFalse);
      expect(medium.step, equals(1));
      expect(medium.leftPaneWidth, equals(680.0));
      expect(medium.rightPaneWidth, isNull);
      expect(medium.horizontalPadding, equals(tokens.spacingXl));
      expect(medium.pageContentWidth, equals(680.0 - tokens.spacingXl * 2));

      // Medium widths above 680dp (< 840dp) cap single-column width at 680dp.
      final cappedMedium = NovelSpreadLayoutSpec.resolve(
        const Size(760, 900),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(cappedMedium.isTwoPageSpread, isFalse);
      expect(cappedMedium.leftPaneWidth, equals(680.0));
    });

    test('selects two-page spread at unfolded 900x768', () {
      final spread = NovelSpreadLayoutSpec.resolve(
        const Size(900, 768),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );

      expect(spread.isTwoPageSpread, isTrue);
      expect(spread.step, equals(2));
      expect(spread.hingeGapWidth, equals(24.0));
      expect(spread.rightPaneWidth, isNotNull);
      expect(spread.leftPaneWidth, equals(spread.rightPaneWidth));
      expect(
        spread.leftPaneWidth + spread.hingeGapWidth + spread.rightPaneWidth!,
        lessThanOrEqualTo(900.0),
      );
      expect(spread.pageContentWidth, greaterThanOrEqualTo(120.0));
      expect(spread.pageContentWidth, lessThanOrEqualTo(560.0));
    });

    test('respects vertical DisplayFeature hinge and safePadding bounds', () {
      const hinge = DisplayFeature(
        bounds: Rect.fromLTWH(432, 0, 20, 768),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      );
      final hinged = NovelSpreadLayoutSpec.resolve(
        const Size(884, 768),
        const <DisplayFeature>[hinge],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );

      expect(hinged.isTwoPageSpread, isTrue);
      expect(hinged.step, equals(2));
      expect(hinged.leftPaneWidth, equals(432.0));
      expect(hinged.hingeGapWidth, equals(20.0));
      expect(hinged.rightPaneWidth, equals(432.0));
      expect(
        hinged.leftPaneWidth + hinged.hingeGapWidth + hinged.rightPaneWidth!,
        lessThanOrEqualTo(884.0),
      );
      expect(hinged.pageContentWidth, greaterThanOrEqualTo(120.0));

      const safePadding = EdgeInsets.only(left: 24, right: 16, top: 24, bottom: 16);
      const usableWidth = 884.0 - 40.0;
      final withSafePadding = NovelSpreadLayoutSpec.resolve(
        const Size(884, 768),
        const <DisplayFeature>[hinge],
        NovelSpreadLayoutMode.auto,
        safePadding,
        tokens,
      );

      expect(withSafePadding.isTwoPageSpread, isTrue);
      expect(withSafePadding.leftPaneWidth, equals(408.0));
      expect(withSafePadding.hingeGapWidth, equals(20.0));
      expect(withSafePadding.rightPaneWidth, equals(416.0));
      expect(
        withSafePadding.leftPaneWidth +
            withSafePadding.hingeGapWidth +
            withSafePadding.rightPaneWidth!,
        lessThanOrEqualTo(usableWidth),
      );
      expect(withSafePadding.pageContentWidth, greaterThanOrEqualTo(120.0));
    });

    test('honors NovelSpreadLayoutMode.single and NovelSpreadLayoutMode.spread overrides', () {
      const hinge = DisplayFeature(
        bounds: Rect.fromLTWH(432, 0, 20, 768),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureFlat,
      );

      final forcedSingle = NovelSpreadLayoutSpec.resolve(
        const Size(900, 768),
        const <DisplayFeature>[hinge],
        NovelSpreadLayoutMode.single,
        EdgeInsets.zero,
        tokens,
      );
      expect(forcedSingle.isTwoPageSpread, isFalse);
      expect(forcedSingle.step, equals(1));
      expect(forcedSingle.leftPaneWidth, equals(680.0));
      expect(forcedSingle.rightPaneWidth, isNull);

      final forcedSpread = NovelSpreadLayoutSpec.resolve(
        const Size(640, 800),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.spread,
        EdgeInsets.zero,
        tokens,
      );
      expect(forcedSpread.isTwoPageSpread, isTrue);
      expect(forcedSpread.step, equals(2));
      expect(
        forcedSpread.leftPaneWidth +
            forcedSpread.hingeGapWidth +
            forcedSpread.rightPaneWidth!,
        lessThanOrEqualTo(640.0),
      );
      expect(forcedSpread.pageContentWidth, greaterThanOrEqualTo(120.0));

      // Below 600dp without hinge stays single-page even in spread mode.
      final narrowSpread = NovelSpreadLayoutSpec.resolve(
        const Size(540, 800),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.spread,
        EdgeInsets.zero,
        tokens,
      );
      expect(narrowSpread.isTwoPageSpread, isFalse);
      expect(narrowSpread.step, equals(1));
    });

    test('alignedLeftIndex and step align spread indices properly', () {
      final singleSpec = NovelSpreadLayoutSpec.resolve(
        const Size(360, 800),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(singleSpec.step, equals(1));
      expect(singleSpec.alignedLeftIndex(0, 5), equals(0));
      expect(singleSpec.alignedLeftIndex(3, 5), equals(3));
      expect(singleSpec.alignedLeftIndex(99, 5), equals(4));
      expect(singleSpec.alignedLeftIndex(2, 0), equals(0));

      final spreadSpec = NovelSpreadLayoutSpec.resolve(
        const Size(900, 768),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(spreadSpec.step, equals(2));
      expect(spreadSpec.alignedLeftIndex(0, 5), equals(0));
      expect(spreadSpec.alignedLeftIndex(1, 5), equals(0));
      expect(spreadSpec.alignedLeftIndex(2, 5), equals(2));
      expect(spreadSpec.alignedLeftIndex(3, 5), equals(2));
      expect(spreadSpec.alignedLeftIndex(4, 5), equals(4));
      expect(spreadSpec.alignedLeftIndex(99, 5), equals(4));
      expect(spreadSpec.alignedLeftIndex(2, 0), equals(0));
    });

    test('clamps leftPaneWidth to usable width when viewportWidth - safePadding < 240', () {
      final spec = NovelSpreadLayoutSpec.resolve(
        const Size(280, 600),
        const <DisplayFeature>[],
        NovelSpreadLayoutMode.auto,
        const EdgeInsets.symmetric(horizontal: 40),
        tokens,
      );

      expect(spec.isTwoPageSpread, isFalse);
      expect(spec.leftPaneWidth, lessThanOrEqualTo(200.0));
      expect(spec.pageContentWidth, greaterThan(0.0));
      expect(
        spec.pageContentWidth + spec.horizontalPadding * 2,
        lessThanOrEqualTo(spec.leftPaneWidth + 0.01),
      );
    });

    test('adapts SM_F971B 475x751 flat vs Book mode and 751x475 landscape accurately', () {
      const flatFold = DisplayFeature(
        bounds: Rect.fromLTWH(237.5, 0, 0, 751),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureFlat,
      );
      final portraitFlat = NovelSpreadLayoutSpec.resolve(
        const Size(475, 751),
        const <DisplayFeature>[flatFold],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(portraitFlat.isTwoPageSpread, isFalse);
      expect(portraitFlat.step, equals(1));
      expect(portraitFlat.isTabletopMode, isFalse);

      const bookFold = DisplayFeature(
        bounds: Rect.fromLTWH(237.5, 0, 0, 751),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      );
      final portraitBook = NovelSpreadLayoutSpec.resolve(
        const Size(475, 751),
        const <DisplayFeature>[bookFold],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(portraitBook.isTwoPageSpread, isTrue);
      expect(portraitBook.hingeGapWidth, equals(20.0));
      expect(portraitBook.leftPaneWidth, closeTo(227.5, 0.01));
      expect(portraitBook.rightPaneWidth, closeTo(227.5, 0.01));

      const horizontalFlatFold = DisplayFeature(
        bounds: Rect.fromLTWH(0, 237.5, 751, 0),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureFlat,
      );
      final landscapeFlat = NovelSpreadLayoutSpec.resolve(
        const Size(751, 475),
        const <DisplayFeature>[horizontalFlatFold],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(landscapeFlat.isTwoPageSpread, isTrue);
      expect(landscapeFlat.step, equals(2));
      expect(landscapeFlat.isTabletopMode, isFalse);
      expect(
        landscapeFlat.leftPaneWidth +
            landscapeFlat.hingeGapWidth +
            landscapeFlat.rightPaneWidth!,
        lessThanOrEqualTo(751.0),
      );
    });

    test('reserves symmetric 20dp visual crease gutter for 0-width Z Fold 674x841 vertical fold', () {
      const zeroWidthFold = DisplayFeature(
        bounds: Rect.fromLTWH(337, 0, 0, 841),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureFlat,
      );
      final spec = NovelSpreadLayoutSpec.resolve(
        const Size(674, 841),
        const <DisplayFeature>[zeroWidthFold],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );

      expect(spec.isTwoPageSpread, isTrue);
      expect(spec.hingeGapWidth, equals(20.0));
      expect(spec.leftPaneWidth, equals(327.0));
      expect(spec.rightPaneWidth, equals(327.0));
      expect(
        spec.leftPaneWidth + spec.hingeGapWidth + spec.rightPaneWidth!,
        equals(674.0),
      );
    });

    test('resolves Tabletop mode for horizontal postureHalfOpened fold without crossing crease', () {
      const tabletopFold = DisplayFeature(
        bounds: Rect.fromLTWH(0, 420, 674, 0),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      );
      final portraitTabletop = NovelSpreadLayoutSpec.resolve(
        const Size(674, 840),
        const <DisplayFeature>[tabletopFold],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );

      expect(portraitTabletop.isTabletopMode, isTrue);
      expect(portraitTabletop.isTwoPageSpread, isFalse);
      expect(portraitTabletop.tabletopHingeGapHeight, equals(16.0));
      expect(portraitTabletop.tabletopTopPaneHeight, equals(412.0));
      expect(portraitTabletop.tabletopBottomPaneHeight, equals(412.0));
      expect(
        portraitTabletop.pageContentHeight,
        lessThan(portraitTabletop.tabletopTopPaneHeight!),
      );

      const wideTabletopFold = DisplayFeature(
        bounds: Rect.fromLTWH(0, 337, 841, 0),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      );
      final wideTabletop = NovelSpreadLayoutSpec.resolve(
        const Size(841, 674),
        const <DisplayFeature>[wideTabletopFold],
        NovelSpreadLayoutMode.auto,
        EdgeInsets.zero,
        tokens,
      );
      expect(wideTabletop.isTabletopMode, isTrue);
      expect(wideTabletop.isTwoPageSpread, isTrue);
      expect(wideTabletop.tabletopTopPaneHeight, equals(329.0));
      expect(wideTabletop.tabletopBottomPaneHeight, equals(329.0));
    });
  });
}
