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

import 'package:pixez/er/lprinter.dart';
import 'package:pixez/models/novel_web_response.dart';

// (newpage)
// [chapter:本章标题]
// [pixlvimage:作品1]
// [jump:链接目标的页面編号]
// [[jumpuri:标题 ＞ 链接目标的URL]]
// [[rb:汉宇＞假名]]
// [uploadedimage:123456]
class NovelSpansParser {
  List<NovelSpansData> buildSpans(NovelWebResponse webResponse) {
    final source = webResponse.text;
    try {
      const openBracket = 0x5B; // '['
      const closeBracket = 0x5D; // ']'
      int spanStart = -1;
      bool isDoubleBracket = false;
      final List<NovelSpansData> result = [];
      for (var i = 0; i < source.length; i++) {
        final codeUnit = source.codeUnitAt(i);
        if (codeUnit == openBracket) {
          if (spanStart == -1) {
            spanStart = i;
            isDoubleBracket = false;
          } else if (i - spanStart == 1 &&
              source.codeUnitAt(spanStart) == openBracket) {
            isDoubleBracket = true;
          } else {
            result.add(
              NovelSpansData(
                NovelSpansType.normal,
                source.substring(spanStart, i),
              ),
            );
            spanStart = i;
            isDoubleBracket = false;
          }
        } else if (codeUnit == closeBracket) {
          if (isDoubleBracket) {
            if (source.codeUnitAt(i - 1) == closeBracket) {
              result.add(
                _parseText(source.substring(spanStart, i + 1), webResponse),
              );
              spanStart = -1;
              isDoubleBracket = false;
            }
          } else {
            final start = spanStart == -1 ? i : spanStart;
            result.add(_parseText(source.substring(start, i + 1), webResponse));
            spanStart = -1;
          }
        } else if (spanStart == -1) {
          spanStart = i;
        }
      }
      if (spanStart != -1) {
        result.add(
          NovelSpansData(NovelSpansType.normal, source.substring(spanStart)),
        );
      }
      return result;
    } catch (e) {
      print(e);
    }
    return [NovelSpansData(NovelSpansType.normal, source)];
  }

  RegExp linkRegex = RegExp(r'https?://\S+');

  NovelSpansData _parseText(String spanStr, NovelWebResponse webResponse) {
    if (spanStr.startsWith('[newpage]')) {
      return NovelSpansData(NovelSpansType.newPage, "");
    } else if (spanStr.startsWith('[chapter:')) {
      final title = spanStr.endsWith(']')
          ? spanStr.substring('[chapter:'.length, spanStr.length - 1).trim()
          : spanStr.replaceFirst('[chapter:', '').trim();
      return NovelSpansData(NovelSpansType.chapter, title);
    } else if (spanStr.startsWith('[pixivimage:')) {
      final String key = spanStr;
      final flag = '[pixivimage:';
      String now = key.substring(flag.length, key.indexOf("]"));
      int trueId = 0;
      int targetIndex = 0;
      if (now.contains('-')) {
        trueId = int.tryParse(now.split('-').first)!;
        targetIndex = int.tryParse(now.split('-').last)!;
      }
      final illust = webResponse.illusts?[now];
      return PixivImageSpanData(trueId, targetIndex, key, illust!);
    } else if (spanStr.startsWith("[uploadedimage:")) {
      final String key = spanStr.toString();
      final flag = '[uploadedimage:';
      LPrinter.d(key);
      String now = key.substring(flag.length, key.indexOf("]"));
      final image = webResponse.images?[now];
      final url =
          image?.urls.the128X128 ??
          image?.urls.the1200X1200 ??
          image?.urls.original;
      if (url != null) {
        return NovelSpansData(NovelSpansType.uploadedImage, url);
      } else {
        return NovelSpansData(NovelSpansType.normal, now);
      }
    } else if (spanStr.startsWith('[[jumpuri:')) {
      final String key = spanStr.toString();
      final flag = '[[jumpuri:';
      LPrinter.d(key);
      String now = key.substring(flag.length, key.indexOf("]"));
      Iterable<RegExpMatch> matches = linkRegex.allMatches(now);
      final matchLink = matches.firstOrNull;
      if (matchLink != null) {
        final link = matchLink.group(0);
        if (link != null) {
          final uri = Uri.tryParse(link);
          if (uri != null && uri.host.contains("pixiv.net")) {
            return NovelSpansData(NovelSpansType.jumpUri, link);
          }
        }
        return NovelSpansData(NovelSpansType.normal, now);
      } else {
        return NovelSpansData(NovelSpansType.normal, now);
      }
    } else if (spanStr.startsWith('[[rb:')) {
      final String key = spanStr.toString();
      final flag = '[[rb:';
      final contentText = key
          .replaceAll(flag, '')
          .replaceAll(']', '')
          .split('>');
      final resultText = '${contentText.first}(${contentText.last})';
      return NovelSpansData(NovelSpansType.normal, resultText);
    } else {
      return NovelSpansData(NovelSpansType.normal, spanStr);
    }
  }
}

enum NovelSpansType {
  normal,
  newPage,
  chapter,
  pixivImage,
  uploadedImage,
  jumpUri,
  rb,
}

class NovelSpansData {
  final NovelSpansType type;
  final String text;

  NovelSpansData(this.type, this.text);
}

class PixivImageSpanData extends NovelSpansData {
  final int illustId;
  final int targetIndex;
  final NovelIllusts illust;

  PixivImageSpanData(this.illustId, this.targetIndex, String text, this.illust)
    : super(NovelSpansType.pixivImage, text);
}
