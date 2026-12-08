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

import 'package:pixez/models/novel_recom_response.dart';

/// Parses the 1-based Pixiv novel marker page (`しおり` / reading bookmark)
/// from either a `{ "page": 3 }` map (returned by `/v2/novel/markers` and
/// `/webview/v2/novel`) or a raw integer/numeric string. Returns `null` when
/// absent or invalid (`< 1`).
int? parseNovelMarkerPage(dynamic raw) {
  if (raw == null) return null;
  dynamic pageValue = raw;
  if (raw is Map) {
    pageValue = raw['page'];
  }
  if (pageValue is int) {
    return pageValue >= 1 ? pageValue : null;
  }
  if (pageValue is num) {
    final parsed = pageValue.toInt();
    return parsed >= 1 ? parsed : null;
  }
  if (pageValue is String) {
    final parsed = int.tryParse(pageValue.trim());
    return (parsed != null && parsed >= 1) ? parsed : null;
  }
  return null;
}

/// Computes the 1-based Pixiv `[newpage]` page index corresponding to
/// [charOffset] inside a Pixiv novel's raw [text].
int pixivMarkerPageForCharOffset(String text, int charOffset) {
  if (text.isEmpty || charOffset <= 0) return 1;
  final clamped = charOffset.clamp(0, text.length);
  const tag = '[newpage]';
  var page = 1;
  var searchFrom = 0;
  while (true) {
    final idx = text.indexOf(tag, searchFrom);
    if (idx < 0 || idx >= clamped) break;
    page++;
    searchFrom = idx + tag.length;
  }
  return page;
}

/// Computes the character offset immediately after the `(markerPage - 1)`-th
/// `[newpage]` tag in [text]. Returns `0` for page 1 (or when fewer breaks exist
/// than requested, returns the offset of the last available `[newpage]` break).
int charOffsetForPixivMarkerPage(String text, int markerPage) {
  if (text.isEmpty || markerPage <= 1) return 0;
  const tag = '[newpage]';
  var currentPage = 1;
  var searchFrom = 0;
  var lastBreakOffset = 0;
  while (currentPage < markerPage) {
    final idx = text.indexOf(tag, searchFrom);
    if (idx < 0) break;
    lastBreakOffset = min(text.length, idx + tag.length);
    // Skip immediate leading line breaks after `[newpage]` so the anchor
    // points cleanly onto the first content character of the target page.
    while (lastBreakOffset < text.length &&
        (text.codeUnitAt(lastBreakOffset) == 0x0A ||
            text.codeUnitAt(lastBreakOffset) == 0x0D)) {
      lastBreakOffset++;
    }
    currentPage++;
    searchFrom = idx + tag.length;
  }
  return lastBreakOffset;
}

class NovelMarker {
  final int page;

  const NovelMarker({required this.page});

  factory NovelMarker.fromJson(Map<String, dynamic> json) {
    final page = parseNovelMarkerPage(json) ?? 1;
    return NovelMarker(page: page);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'page': page};
}

class MarkedNovel {
  final Novel novel;
  final NovelMarker novelMarker;

  const MarkedNovel({required this.novel, required this.novelMarker});

  factory MarkedNovel.fromJson(Map<String, dynamic> json) {
    final novelMap = json['novel'];
    if (novelMap is! Map<String, dynamic>) {
      throw const FormatException('MarkedNovel missing valid novel object');
    }
    final markerRaw = json['novel_marker'] ?? json['marker'];
    final markerPage = parseNovelMarkerPage(markerRaw);
    if (markerPage == null) {
      throw const FormatException('MarkedNovel missing valid novel_marker.page');
    }
    return MarkedNovel(
      novel: Novel.fromJson(novelMap),
      novelMarker: NovelMarker(page: markerPage),
    );
  }
}

/// Response payload for Pixiv App API `GET /v2/novel/markers`.
class NovelMarkersResponse {
  final List<MarkedNovel> markedNovels;
  final String? nextUrl;

  const NovelMarkersResponse({
    required this.markedNovels,
    this.nextUrl,
  });

  factory NovelMarkersResponse.fromJson(Map<String, dynamic> json) {
    final rawList = json['marked_novels'];
    final items = <MarkedNovel>[];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is! Map<String, dynamic>) continue;
        try {
          items.add(MarkedNovel.fromJson(entry));
        } catch (_) {
          // Gracefully skip malformed or deleted novel entries.
        }
      }
    }
    final rawNext = json['next_url'];
    final nextUrl = (rawNext is String && rawNext.isNotEmpty) ? rawNext : null;
    return NovelMarkersResponse(markedNovels: items, nextUrl: nextUrl);
  }
}
