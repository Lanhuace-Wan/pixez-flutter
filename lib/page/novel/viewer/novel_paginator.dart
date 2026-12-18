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
 */

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';

enum NovelPageKind { cover, body, end }

@immutable
class NovelInlineToken {
  const NovelInlineToken({
    required this.text,
    required this.spanIndex,
    required this.globalCharStart,
    this.rubyText,
    this.jumpUri,
    this.isChapterTitle = false,
  });

  /// Base text (or chapter title, or link display text).
  final String text;
  final int spanIndex;
  final int globalCharStart;

  /// Non-null for `[[rb:base>ruby]]`.
  final String? rubyText;

  /// Non-null for `[[jumpuri:...]]`.
  final String? jumpUri;

  /// True for `[chapter:...]`.
  final bool isChapterTitle;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovelInlineToken &&
        other.text == text &&
        other.spanIndex == spanIndex &&
        other.globalCharStart == globalCharStart &&
        other.rubyText == rubyText &&
        other.jumpUri == jumpUri &&
        other.isChapterTitle == isChapterTitle;
  }

  @override
  int get hashCode => Object.hash(
    text,
    spanIndex,
    globalCharStart,
    rubyText,
    jumpUri,
    isChapterTitle,
  );
}

sealed class NovelPageElement {
  const NovelPageElement();
}

@immutable
class NovelTextParagraphElement extends NovelPageElement {
  const NovelTextParagraphElement({
    required this.tokens,
    required this.isChapterHeading,
  });

  final List<NovelInlineToken> tokens;
  final bool isChapterHeading;
}

@immutable
class NovelSpacerElement extends NovelPageElement {
  const NovelSpacerElement({required this.height});

  final double height;
}

@immutable
class NovelPixivImageElement extends NovelPageElement {
  const NovelPixivImageElement({
    required this.illustId,
    required this.targetIndex,
    required this.actualText,
    required this.illust,
    required this.spanIndex,
    required this.globalCharStart,
    required this.reservedHeight,
  });

  final int illustId;
  final int targetIndex;
  final String actualText;
  final NovelIllusts? illust;
  final int spanIndex;
  final int globalCharStart;
  final double reservedHeight;
}

@immutable
class NovelUploadedImageElement extends NovelPageElement {
  const NovelUploadedImageElement({
    required this.imageUrl,
    required this.spanIndex,
    required this.globalCharStart,
    required this.reservedHeight,
  });

  final String imageUrl;
  final int spanIndex;
  final int globalCharStart;
  final double reservedHeight;
}

@immutable
class NovelChapterEntry {
  const NovelChapterEntry({
    required this.title,
    required this.pageIndex,
    required this.spanIndex,
    required this.globalCharStart,
  });

  final String title;
  final int pageIndex;
  final int spanIndex;
  final int globalCharStart;
}

@immutable
class NovelPageData {
  const NovelPageData({
    required this.pageIndex,
    required this.kind,
    required this.elements,
    required this.anchor,
    this.activeChapterTitle,
    this.pixivPage = 1,
  });

  final int pageIndex;
  final NovelPageKind kind;
  final List<NovelPageElement> elements;
  final NovelProgressAnchor anchor;
  final String? activeChapterTitle;

  /// 1-based Pixiv `[newpage]` page index for syncing with `/v1/novel/marker/*`
  /// and `/v2/novel/markers`.
  final int pixivPage;
}

@immutable
class NovelPaginationKey {
  const NovelPaginationKey({
    required this.novelId,
    required this.textHash,
    required this.fontSize,
    required this.lineHeight,
    required this.fontFamily,
    required this.pageContentWidth,
    required this.pageContentHeight,
    required this.textScaler,
    required this.localeLanguageTag,
    this.anchorCharOffset,
  });

  final int novelId;
  final int textHash;
  final double fontSize;
  final double lineHeight;
  final String? fontFamily;
  final double pageContentWidth;
  final double pageContentHeight;
  final TextScaler textScaler;
  final String? localeLanguageTag;
  final int? anchorCharOffset;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovelPaginationKey &&
        other.novelId == novelId &&
        other.textHash == textHash &&
        other.fontSize == fontSize &&
        other.lineHeight == lineHeight &&
        other.fontFamily == fontFamily &&
        other.pageContentWidth == pageContentWidth &&
        other.pageContentHeight == pageContentHeight &&
        other.textScaler == textScaler &&
        other.localeLanguageTag == localeLanguageTag &&
        other.anchorCharOffset == anchorCharOffset;
  }

  @override
  int get hashCode => Object.hash(
    novelId,
    textHash,
    fontSize,
    lineHeight,
    fontFamily,
    pageContentWidth,
    pageContentHeight,
    textScaler,
    localeLanguageTag,
    anchorCharOffset,
  );
}

@immutable
class NovelPaginationResult {
  const NovelPaginationResult({
    required this.pages,
    required this.chapters,
    required this.totalBodyChars,
  });

  final List<NovelPageData> pages;
  final List<NovelChapterEntry> chapters;
  final int totalBodyChars;

  int pageIndexForAnchor(NovelProgressAnchor anchor) {
    if (pages.isEmpty) return 0;
    if (anchor.spanIndex < 0) return 0;

    final lastPage = pages.last;
    if (lastPage.kind == NovelPageKind.end &&
        anchor.spanIndex >= lastPage.anchor.spanIndex &&
        (lastPage.anchor.spanIndex > 0 || anchor.fraction >= 1.0)) {
      return lastPage.pageIndex;
    }

    final bodyPages = pages
        .where((p) => p.kind == NovelPageKind.body)
        .toList(growable: false);
    if (bodyPages.isEmpty) {
      return anchor.fraction >= 1.0 ? pages.length - 1 : 0;
    }

    if (anchor.charOffset > 0) {
      var best = bodyPages.first;
      for (final page in bodyPages) {
        if (page.anchor.charOffset <= anchor.charOffset) {
          best = page;
        } else {
          break;
        }
      }
      return best.pageIndex;
    }

    if (anchor.spanIndex > 0) {
      var best = bodyPages.first;
      for (final page in bodyPages) {
        if (page.anchor.spanIndex <= anchor.spanIndex) {
          best = page;
        } else {
          break;
        }
      }
      return best.pageIndex;
    }

    if (anchor.fraction > 0.0) {
      return pageIndexForCharOffset(
        (anchor.fraction.clamp(0.0, 1.0) * totalBodyChars).round(),
      );
    }

    return bodyPages.first.pageIndex;
  }

  int pageIndexForCharOffset(int charOffset) {
    if (pages.isEmpty) return 0;
    if (charOffset <= 0) return 0;

    final bodyPages = pages
        .where((p) => p.kind == NovelPageKind.body)
        .toList(growable: false);
    if (bodyPages.isEmpty) {
      return charOffset >= totalBodyChars ? pages.length - 1 : 0;
    }

    if (totalBodyChars > 0 &&
        charOffset >= totalBodyChars &&
        pages.last.kind == NovelPageKind.end) {
      return pages.last.pageIndex;
    }

    var best = bodyPages.first;
    for (final page in bodyPages) {
      if (page.anchor.charOffset <= charOffset) {
        best = page;
      } else {
        break;
      }
    }
    return best.pageIndex;
  }

  /// Resolves the first body page belonging to Pixiv's 1-based `[newpage]`
  /// section [pixivPage]. Falls back to the last body page if [pixivPage]
  /// exceeds the novel's `[newpage]` count, or `0` if there are no body pages.
  int pageIndexForPixivPage(int pixivPage) {
    if (pages.isEmpty) return 0;
    final target = pixivPage < 1 ? 1 : pixivPage;
    final bodyPages = pages
        .where((p) => p.kind == NovelPageKind.body)
        .toList(growable: false);
    if (bodyPages.isEmpty) return 0;
    for (final page in bodyPages) {
      if (page.pixivPage >= target) {
        return page.pageIndex;
      }
    }
    return bodyPages.last.pageIndex;
  }
}

@immutable
class RubyMetrics {
  const RubyMetrics({
    required this.width,
    required this.height,
    required this.baselineOffset,
    required this.baseHeight,
    required this.rubyHeight,
  });

  final double width;
  final double height;
  final double baselineOffset;
  final double baseHeight;
  final double rubyHeight;
}

const int _maxRubyMetricsCacheEntries = 512;

final Map<
  ({
    String base,
    String ruby,
    double fontSize,
    double? height,
    String? fontFamily,
    FontWeight? fontWeight,
    double? letterSpacing,
    TextScaler textScaler,
    String? localeTag,
    double maxWidth,
  }),
  RubyMetrics
>
_rubyMetricsCache = {};

/// Shared ruby measurement helper used by both [NovelPaginator] and
/// `NovelPagedView` to ensure 1:1 geometry across any [TextScaler] and [Locale].
RubyMetrics measureRubyDimensions({
  required String base,
  required String ruby,
  required TextStyle bodyStyle,
  required TextScaler textScaler,
  Locale? locale,
  double maxWidth = double.infinity,
}) {
  final cacheKey = (
    base: base,
    ruby: ruby,
    fontSize: bodyStyle.fontSize ?? 16.0,
    height: bodyStyle.height,
    fontFamily: bodyStyle.fontFamily,
    fontWeight: bodyStyle.fontWeight,
    letterSpacing: bodyStyle.letterSpacing,
    textScaler: textScaler,
    localeTag: locale?.toLanguageTag(),
    maxWidth: maxWidth,
  );
  final cached = _rubyMetricsCache.remove(cacheKey);
  if (cached != null) {
    _rubyMetricsCache[cacheKey] = cached;
    return cached;
  }

  final basePainter = TextPainter(
    text: TextSpan(text: base, style: bodyStyle),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    locale: locale,
  )..layout(maxWidth: maxWidth);

  final rubyStyle = bodyStyle.copyWith(
    fontSize: (bodyStyle.fontSize ?? 16.0) * 0.52,
    height: 1.1,
  );
  final rubyPainter = TextPainter(
    text: TextSpan(text: ruby, style: rubyStyle),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    locale: locale,
  )..layout(maxWidth: maxWidth);

  final baseWidth = basePainter.width;
  final baseHeight = basePainter.height;
  final baseBaseline = basePainter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  final rubyWidth = rubyPainter.width;
  final rubyHeight = rubyPainter.height;

  basePainter.dispose();
  rubyPainter.dispose();

  final metrics = RubyMetrics(
    width: max(baseWidth, rubyWidth),
    height: rubyHeight + baseHeight,
    baselineOffset: rubyHeight + baseBaseline,
    baseHeight: baseHeight,
    rubyHeight: rubyHeight,
  );
  if (_rubyMetricsCache.length >= _maxRubyMetricsCacheEntries) {
    _rubyMetricsCache.remove(_rubyMetricsCache.keys.first);
  }
  _rubyMetricsCache[cacheKey] = metrics;
  return metrics;
}

sealed class _LayoutItem {
  const _LayoutItem();
}

class _ParagraphItem extends _LayoutItem {
  const _ParagraphItem(this.tokens);

  final List<NovelInlineToken> tokens;
}

class _BlankLineItem extends _LayoutItem {
  const _BlankLineItem();
}

class _NewPageItem extends _LayoutItem {
  const _NewPageItem();
}

class _ChapterItem extends _LayoutItem {
  const _ChapterItem({
    required this.title,
    required this.spanIndex,
    required this.charStart,
  });

  final String title;
  final int spanIndex;
  final int charStart;
}

class _PixivImageItem extends _LayoutItem {
  const _PixivImageItem({
    required this.data,
    required this.spanIndex,
    required this.charStart,
  });

  final PixivImageSpanData data;
  final int spanIndex;
  final int charStart;
}

class _UploadedImageItem extends _LayoutItem {
  const _UploadedImageItem({
    required this.imageUrl,
    required this.spanIndex,
    required this.charStart,
  });

  final String imageUrl;
  final int spanIndex;
  final int charStart;
}

class _Utf16Range {
  const _Utf16Range(this.start, this.end);

  final int start;
  final int end;
}

class NovelPaginator {
  NovelPaginator._();

  static const int _maxCacheEntries = 8;
  static const int _maxTextHashCacheEntries = 8;
  static final Map<NovelPaginationKey, NovelPaginationResult> _cache = {};
  static final Map<List<NovelSpansData>, ({int length, int hash})>
      _textHashCache =
          Map<List<NovelSpansData>, ({int length, int hash})>.identity();

  static void clearCache() {
    _cache.clear();
    _textHashCache.clear();
    _rubyMetricsCache.clear();
  }

  static int computeTextHash(List<NovelSpansData> spans) {
    final cached = _textHashCache[spans];
    if (cached != null && cached.length == spans.length) {
      _textHashCache.remove(spans);
      _textHashCache[spans] = cached;
      return cached.hash;
    }
    final computed = Object.hash(
      spans.length,
      Object.hashAll(
        spans.map((s) {
          return switch (s) {
            RubySpanData() => Object.hash(s.type, s.base, s.ruby),
            JumpUriSpanData() => Object.hash(s.type, s.title, s.url),
            PixivImageSpanData() => Object.hash(
              s.type,
              s.illustId,
              s.targetIndex,
              s.text,
            ),
            _ => Object.hash(s.type, s.text),
          };
        }),
      ),
    );
    if (_textHashCache.length >= _maxTextHashCacheEntries) {
      _textHashCache.remove(_textHashCache.keys.first);
    }
    _textHashCache[spans] = (length: spans.length, hash: computed);
    return computed;
  }

  static NovelPaginationResult paginate({
    required int novelId,
    required List<NovelSpansData> spans,
    required TextStyle bodyStyle,
    required double pageContentWidth,
    required double pageContentHeight,
    TextScaler textScaler = TextScaler.noScaling,
    Locale? locale,
    int? anchorCharOffset,
  }) {
    final effectiveWidth = max(40.0, pageContentWidth);
    final effectiveHeight = max(40.0, pageContentHeight);
    final normalizedAnchor =
        (anchorCharOffset != null && anchorCharOffset > 0)
            ? anchorCharOffset
            : null;
    final textHash = computeTextHash(spans);
    final key = NovelPaginationKey(
      novelId: novelId,
      textHash: textHash,
      fontSize: bodyStyle.fontSize ?? 16.0,
      lineHeight: bodyStyle.height ?? 1.7,
      fontFamily: bodyStyle.fontFamily,
      pageContentWidth: effectiveWidth,
      pageContentHeight: effectiveHeight,
      textScaler: textScaler,
      localeLanguageTag: locale?.toLanguageTag(),
      anchorCharOffset: normalizedAnchor,
    );

    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }

    final result = _paginateUncached(
      spans: spans,
      bodyStyle: bodyStyle,
      effectiveWidth: effectiveWidth,
      effectiveHeight: effectiveHeight,
      textScaler: textScaler,
      locale: locale,
      anchorCharOffset: normalizedAnchor,
    );

    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = result;
    return result;
  }

  static NovelPaginationResult _paginateUncached({
    required List<NovelSpansData> spans,
    required TextStyle bodyStyle,
    required double effectiveWidth,
    required double effectiveHeight,
    required TextScaler textScaler,
    required Locale? locale,
    int? anchorCharOffset,
  }) {
    final items = <_LayoutItem>[];
    final currentLine = <NovelInlineToken>[];
    var charCursor = 0;

    void flushLine({bool emitBlankIfEmpty = false}) {
      if (currentLine.isNotEmpty) {
        items.add(_ParagraphItem(List<NovelInlineToken>.from(currentLine)));
        currentLine.clear();
      } else if (emitBlankIfEmpty) {
        items.add(const _BlankLineItem());
      }
    }

    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      if (span is RubySpanData) {
        currentLine.add(
          NovelInlineToken(
            text: span.base,
            rubyText: span.ruby,
            spanIndex: i,
            globalCharStart: charCursor,
          ),
        );
        charCursor += span.text.length;
        continue;
      }
      if (span is PixivImageSpanData) {
        flushLine(emitBlankIfEmpty: false);
        items.add(
          _PixivImageItem(data: span, spanIndex: i, charStart: charCursor),
        );
        charCursor += span.text.length;
        continue;
      }

      switch (span.type) {
        case NovelSpansType.newPage:
          flushLine(emitBlankIfEmpty: false);
          items.add(const _NewPageItem());
        case NovelSpansType.chapter:
          flushLine(emitBlankIfEmpty: false);
          items.add(
            _ChapterItem(
              title: span.text,
              spanIndex: i,
              charStart: charCursor,
            ),
          );
          charCursor += span.text.length;
        case NovelSpansType.uploadedImage:
          flushLine(emitBlankIfEmpty: false);
          items.add(
            _UploadedImageItem(
              imageUrl: span.text,
              spanIndex: i,
              charStart: charCursor,
            ),
          );
          charCursor += span.text.length;
        case NovelSpansType.jumpUri:
          final displayText = span is JumpUriSpanData
              ? span.displayText
              : span.text;
          final targetUrl = span is JumpUriSpanData ? span.url : span.text;
          currentLine.add(
            NovelInlineToken(
              text: displayText,
              jumpUri: targetUrl,
              spanIndex: i,
              globalCharStart: charCursor,
            ),
          );
          charCursor += displayText.length;
        case NovelSpansType.rb:
          // Fallback in case a raw NovelSpansData(NovelSpansType.rb, ...) is injected.
          currentLine.add(
            NovelInlineToken(
              text: span.text,
              spanIndex: i,
              globalCharStart: charCursor,
            ),
          );
          charCursor += span.text.length;
        case NovelSpansType.pixivImage:
          flushLine(emitBlankIfEmpty: false);
        case NovelSpansType.normal:
          final parts = span.text.split('\n');
          for (var p = 0; p < parts.length; p++) {
            final segment = parts[p];
            if (segment.isNotEmpty) {
              currentLine.add(
                NovelInlineToken(
                  text: segment,
                  spanIndex: i,
                  globalCharStart: charCursor,
                ),
              );
              charCursor += segment.length;
            }
            if (p < parts.length - 1) {
              flushLine(emitBlankIfEmpty: true);
              charCursor += 1;
            }
          }
      }
    }
    flushLine(emitBlankIfEmpty: false);

    final totalBodyChars = charCursor;
    final singleLineHeight = _measureSingleLineHeight(
      bodyStyle: bodyStyle,
      textScaler: textScaler,
      locale: locale,
    );
    final chapterStyle = bodyStyle.copyWith(
      fontSize: (bodyStyle.fontSize ?? 16.0) * 1.25,
      fontWeight: FontWeight.w700,
      height: 1.35,
    );

    final pages = <NovelPageData>[
      const NovelPageData(
        pageIndex: 0,
        kind: NovelPageKind.cover,
        elements: <NovelPageElement>[],
        anchor: NovelProgressAnchor(
          spanIndex: -1,
          charOffset: 0,
          fraction: 0.0,
        ),
      ),
    ];

    final chapters = <NovelChapterEntry>[];
    var currentElements = <NovelPageElement>[];
    var remainingHeight = effectiveHeight;
    var currentPixivPage = 1;
    String? activeChapterTitle;
    String? pageStartChapterTitle;

    void flushPage() {
      if (currentElements.isEmpty) return;
      final pageIndex = pages.length;
      final anchor = _anchorForElements(
        currentElements,
        totalBodyChars: totalBodyChars,
      );
      pages.add(
        NovelPageData(
          pageIndex: pageIndex,
          kind: NovelPageKind.body,
          elements: List<NovelPageElement>.unmodifiable(currentElements),
          anchor: anchor,
          activeChapterTitle: pageStartChapterTitle ?? activeChapterTitle,
          pixivPage: currentPixivPage,
        ),
      );
      currentElements = <NovelPageElement>[];
      remainingHeight = effectiveHeight;
      pageStartChapterTitle = activeChapterTitle;
    }

    void paginateItemSlice(List<_LayoutItem> slice) {
      for (final item in slice) {
        switch (item) {
        case _NewPageItem():
          flushPage();
          currentPixivPage++;

        case _BlankLineItem():
          final spacerHeight = singleLineHeight * 0.75;
          if (currentElements.isEmpty) {
            // Suppress leading blank lines at top of a page.
            continue;
          }
          if (remainingHeight >= spacerHeight) {
            currentElements.add(NovelSpacerElement(height: spacerHeight));
            remainingHeight = max(0.0, remainingHeight - spacerHeight);
          } else {
            flushPage();
          }

        case _ChapterItem():
          final headingPainter = TextPainter(
            text: TextSpan(text: item.title, style: chapterStyle),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
            locale: locale,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToLastDescent: true,
            ),
          )..layout(maxWidth: effectiveWidth);
          final headingHeight = headingPainter.height;
          headingPainter.dispose();

          final topSpacing = currentElements.isEmpty
              ? 0.0
              : min(12.0, singleLineHeight * 0.6);
          final bottomSpacing = min(8.0, singleLineHeight * 0.4);
          final requiredHeight =
              topSpacing + headingHeight + bottomSpacing + singleLineHeight;

          if (currentElements.isNotEmpty && remainingHeight < requiredHeight) {
            flushPage();
          }

          final actualTopSpacing = currentElements.isEmpty
              ? 0.0
              : min(12.0, singleLineHeight * 0.6);
          if (actualTopSpacing > 0) {
            currentElements.add(NovelSpacerElement(height: actualTopSpacing));
            remainingHeight = max(0.0, remainingHeight - actualTopSpacing);
          }

          if (currentElements.isEmpty) {
            pageStartChapterTitle = item.title;
          }
          activeChapterTitle = item.title;

          final targetPageIndex = pages.length;
          chapters.add(
            NovelChapterEntry(
              title: item.title,
              pageIndex: targetPageIndex,
              spanIndex: item.spanIndex,
              globalCharStart: item.charStart,
            ),
          );

          currentElements.add(
            NovelTextParagraphElement(
              tokens: <NovelInlineToken>[
                NovelInlineToken(
                  text: item.title,
                  spanIndex: item.spanIndex,
                  globalCharStart: item.charStart,
                  isChapterTitle: true,
                ),
              ],
              isChapterHeading: true,
            ),
          );
          remainingHeight = max(0.0, remainingHeight - headingHeight);

          if (bottomSpacing > 0 && remainingHeight >= bottomSpacing) {
            currentElements.add(NovelSpacerElement(height: bottomSpacing));
            remainingHeight = max(0.0, remainingHeight - bottomSpacing);
          }

        case _PixivImageItem():
          final reserved = _computeImageReservedHeight(effectiveHeight);
          if (currentElements.isNotEmpty && reserved > remainingHeight) {
            flushPage();
          }
          if (currentElements.isEmpty) {
            pageStartChapterTitle ??= activeChapterTitle;
          }
          currentElements.add(
            NovelPixivImageElement(
              illustId: item.data.illustId,
              targetIndex: item.data.targetIndex,
              actualText: item.data.text,
              illust: item.data.illust,
              spanIndex: item.spanIndex,
              globalCharStart: item.charStart,
              reservedHeight: reserved,
            ),
          );
          remainingHeight = max(0.0, remainingHeight - reserved);

        case _UploadedImageItem():
          final reserved = _computeImageReservedHeight(effectiveHeight);
          if (currentElements.isNotEmpty && reserved > remainingHeight) {
            flushPage();
          }
          if (currentElements.isEmpty) {
            pageStartChapterTitle ??= activeChapterTitle;
          }
          currentElements.add(
            NovelUploadedImageElement(
              imageUrl: item.imageUrl,
              spanIndex: item.spanIndex,
              globalCharStart: item.charStart,
              reservedHeight: reserved,
            ),
          );
          remainingHeight = max(0.0, remainingHeight - reserved);

        case _ParagraphItem():
          var tokens = item.tokens;
          while (tokens.isNotEmpty) {
            final built = _buildParagraphPainter(
              tokens: tokens,
              bodyStyle: bodyStyle,
              effectiveWidth: effectiveWidth,
              textScaler: textScaler,
              locale: locale,
            );
            final painter = built.painter;
            final ranges = built.ranges;
            final totalUtf16 = built.totalUtf16;

            if (painter.height <= remainingHeight + 0.01) {
              if (currentElements.isEmpty) {
                pageStartChapterTitle ??= activeChapterTitle;
              }
              currentElements.add(
                NovelTextParagraphElement(
                  tokens: List<NovelInlineToken>.unmodifiable(tokens),
                  isChapterHeading: false,
                ),
              );
              remainingHeight = max(0.0, remainingHeight - painter.height);
              painter.dispose();
              break;
            }

            final lines = painter.computeLineMetrics();
            var lastFit = -1;
            for (var i = 0; i < lines.length; i++) {
              final lineBottom = lines[i].baseline + lines[i].descent;
              if (lineBottom <= remainingHeight + 0.01) {
                lastFit = i;
              } else {
                break;
              }
            }

            if (lastFit < 0) {
              if (currentElements.isNotEmpty) {
                painter.dispose();
                flushPage();
                continue;
              }
              // Fresh page cannot even fit line 0 vertically: take line 0 (or 1 unit).
              final line0End = lines.isNotEmpty
                  ? painter
                        .getPositionForOffset(
                          Offset(effectiveWidth, lines.first.baseline),
                        )
                        .offset
                  : 0;
              painter.dispose();

              final split = _splitTokensAtUtf16(
                tokens: tokens,
                ranges: ranges,
                splitUtf16: max(1, line0End),
                forceAtLeastOne: true,
              );
              if (currentElements.isEmpty) {
                pageStartChapterTitle ??= activeChapterTitle;
              }
              currentElements.add(
                NovelTextParagraphElement(
                  tokens: List<NovelInlineToken>.unmodifiable(split.prefix),
                  isChapterHeading: false,
                ),
              );
              flushPage();
              tokens = split.suffix;
              continue;
            }

            if (lines.isNotEmpty && lastFit == lines.length - 1) {
              // All lines fit within remainingHeight + tolerance.
              if (currentElements.isEmpty) {
                pageStartChapterTitle ??= activeChapterTitle;
              }
              currentElements.add(
                NovelTextParagraphElement(
                  tokens: List<NovelInlineToken>.unmodifiable(tokens),
                  isChapterHeading: false,
                ),
              );
              remainingHeight = max(0.0, remainingHeight - painter.height);
              painter.dispose();
              break;
            }

            final targetLine = lines[lastFit];
            final pos = painter.getPositionForOffset(
              Offset(effectiveWidth, targetLine.baseline),
            );
            final splitUtf16 = pos.offset;
            painter.dispose();

            if (splitUtf16 <= 0) {
              if (currentElements.isNotEmpty) {
                flushPage();
                continue;
              }
              final split = _splitTokensAtUtf16(
                tokens: tokens,
                ranges: ranges,
                splitUtf16: 1,
                forceAtLeastOne: true,
              );
              pageStartChapterTitle ??= activeChapterTitle;
              currentElements.add(
                NovelTextParagraphElement(
                  tokens: List<NovelInlineToken>.unmodifiable(split.prefix),
                  isChapterHeading: false,
                ),
              );
              flushPage();
              tokens = split.suffix;
              continue;
            }

            if (splitUtf16 >= totalUtf16) {
              if (currentElements.isEmpty) {
                pageStartChapterTitle ??= activeChapterTitle;
              }
              currentElements.add(
                NovelTextParagraphElement(
                  tokens: List<NovelInlineToken>.unmodifiable(tokens),
                  isChapterHeading: false,
                ),
              );
              flushPage();
              break;
            }

            final split = _splitTokensAtUtf16(
              tokens: tokens,
              ranges: ranges,
              splitUtf16: splitUtf16,
              forceAtLeastOne: currentElements.isEmpty,
            );

            if (split.prefix.isEmpty) {
              // First token didn't fit cleanly before split; push to next page.
              flushPage();
              continue;
            }

            if (currentElements.isEmpty) {
              pageStartChapterTitle ??= activeChapterTitle;
            }
            currentElements.add(
              NovelTextParagraphElement(
                tokens: List<NovelInlineToken>.unmodifiable(split.prefix),
                isChapterHeading: false,
              ),
            );
            flushPage();
            tokens = split.suffix;
          }
      }
      }
    }

    if (anchorCharOffset != null &&
        anchorCharOffset > 0 &&
        anchorCharOffset < totalBodyChars) {
      // Deterministic anchor-pinned repagination: force an exact page boundary
      // at `anchorCharOffset` so the paragraph/character the user was reading
      // remains pinned at the top of the current page across rotations and
      // viewport/typography changes.
      final split = _splitLayoutItemsAtCharOffset(items, anchorCharOffset);
      paginateItemSlice(split.before);
      flushPage();
      paginateItemSlice(split.after);
      flushPage();
    } else {
      paginateItemSlice(items);
      flushPage();
    }

    pages.add(
      NovelPageData(
        pageIndex: pages.length,
        kind: NovelPageKind.end,
        elements: const <NovelPageElement>[],
        anchor: NovelProgressAnchor(
          spanIndex: spans.length,
          charOffset: totalBodyChars,
          fraction: 1.0,
        ),
        activeChapterTitle: activeChapterTitle,
      ),
    );

    return NovelPaginationResult(
      pages: List<NovelPageData>.unmodifiable(pages),
      chapters: List<NovelChapterEntry>.unmodifiable(chapters),
      totalBodyChars: totalBodyChars,
    );
  }

  static ({List<_LayoutItem> before, List<_LayoutItem> after})
  _splitLayoutItemsAtCharOffset(List<_LayoutItem> items, int anchorCharOffset) {
    final before = <_LayoutItem>[];
    final after = <_LayoutItem>[];
    var reachedAnchor = false;

    for (final item in items) {
      if (reachedAnchor) {
        after.add(item);
        continue;
      }

      switch (item) {
        case _NewPageItem():
        case _BlankLineItem():
          before.add(item);
        case _ChapterItem():
          if (item.charStart < anchorCharOffset) {
            before.add(item);
          } else {
            reachedAnchor = true;
            after.add(item);
          }
        case _PixivImageItem():
          if (item.charStart < anchorCharOffset) {
            before.add(item);
          } else {
            reachedAnchor = true;
            after.add(item);
          }
        case _UploadedImageItem():
          if (item.charStart < anchorCharOffset) {
            before.add(item);
          } else {
            reachedAnchor = true;
            after.add(item);
          }
        case _ParagraphItem():
          final beforeTokens = <NovelInlineToken>[];
          final afterTokens = <NovelInlineToken>[];
          for (final token in item.tokens) {
            if (reachedAnchor || token.globalCharStart >= anchorCharOffset) {
              reachedAnchor = true;
              afterTokens.add(token);
              continue;
            }
            if (token.rubyText != null || token.jumpUri != null) {
              beforeTokens.add(token);
              continue;
            }
            final tokenEnd = token.globalCharStart + token.text.length;
            if (tokenEnd <= anchorCharOffset) {
              beforeTokens.add(token);
              continue;
            }
            final rawOffset = anchorCharOffset - token.globalCharStart;
            var snapped = 0;
            for (final grapheme in Characters(token.text)) {
              final next = snapped + grapheme.length;
              if (next <= rawOffset) {
                snapped = next;
              } else {
                break;
              }
            }
            reachedAnchor = true;
            if (snapped <= 0) {
              afterTokens.add(token);
            } else if (snapped >= token.text.length) {
              beforeTokens.add(token);
            } else {
              beforeTokens.add(
                NovelInlineToken(
                  text: token.text.substring(0, snapped),
                  spanIndex: token.spanIndex,
                  globalCharStart: token.globalCharStart,
                ),
              );
              afterTokens.add(
                NovelInlineToken(
                  text: token.text.substring(snapped),
                  spanIndex: token.spanIndex,
                  globalCharStart: token.globalCharStart + snapped,
                ),
              );
            }
          }
          if (beforeTokens.isNotEmpty) {
            before.add(_ParagraphItem(beforeTokens));
          }
          if (afterTokens.isNotEmpty) {
            after.add(_ParagraphItem(afterTokens));
          }
      }
    }

    return (before: before, after: after);
  }

  static double _measureSingleLineHeight({
    required TextStyle bodyStyle,
    required TextScaler textScaler,
    required Locale? locale,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: 'あA', style: bodyStyle),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      locale: locale,
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToLastDescent: true,
      ),
    )..layout();
    final height = max(12.0, painter.height);
    painter.dispose();
    return height;
  }

  static double _computeImageReservedHeight(double availableHeight) {
    final raw = availableHeight < 200.0
        ? availableHeight * 0.75
        : (availableHeight * 0.58).clamp(140.0, 360.0);
    return min(availableHeight, raw);
  }

  static ({TextPainter painter, List<_Utf16Range> ranges, int totalUtf16})
  _buildParagraphPainter({
    required List<NovelInlineToken> tokens,
    required TextStyle bodyStyle,
    required double effectiveWidth,
    required TextScaler textScaler,
    required Locale? locale,
  }) {
    final children = <InlineSpan>[];
    final placeholders = <PlaceholderDimensions>[];
    final ranges = <_Utf16Range>[];
    var utf16Cursor = 0;

    for (final token in tokens) {
      if (token.rubyText != null) {
        final metrics = measureRubyDimensions(
          base: token.text,
          ruby: token.rubyText!,
          bodyStyle: bodyStyle,
          textScaler: textScaler,
          locale: locale,
        );
        children.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: SizedBox(width: metrics.width, height: metrics.height),
          ),
        );
        placeholders.add(
          PlaceholderDimensions(
            size: Size(metrics.width, metrics.height),
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            baselineOffset: metrics.baselineOffset,
          ),
        );
        ranges.add(_Utf16Range(utf16Cursor, utf16Cursor + 1));
        utf16Cursor += 1;
      } else {
        children.add(
          TextSpan(
            text: token.text,
            style: token.jumpUri != null
                ? const TextStyle(decoration: TextDecoration.underline)
                : null,
          ),
        );
        ranges.add(_Utf16Range(utf16Cursor, utf16Cursor + token.text.length));
        utf16Cursor += token.text.length;
      }
    }

    final painter = TextPainter(
      text: TextSpan(style: bodyStyle, children: children),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      locale: locale,
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToLastDescent: true,
      ),
    );
    if (placeholders.isNotEmpty) {
      painter.setPlaceholderDimensions(placeholders);
    }
    painter.layout(maxWidth: effectiveWidth);

    return (painter: painter, ranges: ranges, totalUtf16: utf16Cursor);
  }

  static ({List<NovelInlineToken> prefix, List<NovelInlineToken> suffix})
  _splitTokensAtUtf16({
    required List<NovelInlineToken> tokens,
    required List<_Utf16Range> ranges,
    required int splitUtf16,
    required bool forceAtLeastOne,
  }) {
    final prefix = <NovelInlineToken>[];
    final suffix = <NovelInlineToken>[];

    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final range = ranges[i];

      if (range.end <= splitUtf16) {
        prefix.add(token);
      } else if (range.start >= splitUtf16) {
        suffix.add(token);
      } else {
        // Split falls inside [range.start, range.end).
        if (token.rubyText != null || token.jumpUri != null) {
          if (prefix.isEmpty && forceAtLeastOne) {
            prefix.add(token);
          } else {
            suffix.add(token);
          }
          continue;
        }

        var localOffset = splitUtf16 - range.start;
        if (localOffset > 0 && localOffset < token.text.length) {
          var snappedOffset = 0;
          for (final grapheme in Characters(token.text)) {
            final nextOffset = snappedOffset + grapheme.length;
            if (nextOffset <= localOffset) {
              snappedOffset = nextOffset;
            } else {
              break;
            }
          }
          localOffset = snappedOffset;
        }

        if (localOffset <= 0) {
          if (prefix.isEmpty && forceAtLeastOne) {
            final firstGraphemeLen = Characters(
              token.text,
            ).take(1).string.length;
            final forcedOffset = firstGraphemeLen > 0
                ? firstGraphemeLen
                : min(1, token.text.length);
            if (forcedOffset >= token.text.length) {
              prefix.add(token);
            } else {
              prefix.add(
                NovelInlineToken(
                  text: token.text.substring(0, forcedOffset),
                  spanIndex: token.spanIndex,
                  globalCharStart: token.globalCharStart,
                ),
              );
              suffix.add(
                NovelInlineToken(
                  text: token.text.substring(forcedOffset),
                  spanIndex: token.spanIndex,
                  globalCharStart: token.globalCharStart + forcedOffset,
                ),
              );
            }
          } else {
            suffix.add(token);
          }
        } else {
          prefix.add(
            NovelInlineToken(
              text: token.text.substring(0, localOffset),
              spanIndex: token.spanIndex,
              globalCharStart: token.globalCharStart,
            ),
          );
          suffix.add(
            NovelInlineToken(
              text: token.text.substring(localOffset),
              spanIndex: token.spanIndex,
              globalCharStart: token.globalCharStart + localOffset,
            ),
          );
        }
      }
    }

    return (prefix: prefix, suffix: suffix);
  }

  static NovelProgressAnchor _anchorForElements(
    List<NovelPageElement> elements, {
    required int totalBodyChars,
  }) {
    for (final element in elements) {
      switch (element) {
        case NovelTextParagraphElement():
          if (element.tokens.isNotEmpty) {
            final first = element.tokens.first;
            final fraction = totalBodyChars > 0
                ? (first.globalCharStart / totalBodyChars).clamp(0.0, 1.0)
                : 0.0;
            return NovelProgressAnchor(
              spanIndex: first.spanIndex,
              charOffset: first.globalCharStart,
              fraction: fraction,
            );
          }
        case NovelPixivImageElement():
          final fraction = totalBodyChars > 0
              ? (element.globalCharStart / totalBodyChars).clamp(0.0, 1.0)
              : 0.0;
          return NovelProgressAnchor(
            spanIndex: element.spanIndex,
            charOffset: element.globalCharStart,
            fraction: fraction,
          );
        case NovelUploadedImageElement():
          final fraction = totalBodyChars > 0
              ? (element.globalCharStart / totalBodyChars).clamp(0.0, 1.0)
              : 0.0;
          return NovelProgressAnchor(
            spanIndex: element.spanIndex,
            charOffset: element.globalCharStart,
            fraction: fraction,
          );
        case NovelSpacerElement():
          continue;
      }
    }
    return const NovelProgressAnchor(
      spanIndex: 0,
      charOffset: 0,
      fraction: 0.0,
    );
  }
}
