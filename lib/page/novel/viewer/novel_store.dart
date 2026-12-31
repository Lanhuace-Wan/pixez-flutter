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

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:html/parser.dart';
import 'package:dio/dio.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_viewer_persist.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:flutter/widgets.dart';

part 'novel_store.g.dart';

class NovelStore = _NovelStoreBase with _$NovelStore;

abstract class _NovelStoreBase with Store {
  static final NovelViewerPersistProvider _sharedPersistProvider =
      NovelViewerPersistProvider();

  final int id;
  final ApiClient _apiClient;
  final NovelViewerPersistProvider _novelViewerPersistProvider;
  final Future<void> Function(Novel)? _insertHistory;
  final Future<List<NovelSpansData>> Function(NovelWebResponse)? _computeSpans;

  _NovelStoreBase(
    this.id,
    this.novel, {
    ApiClient? client,
    NovelViewerPersistProvider? persistProvider,
    Future<void> Function(Novel)? insertHistory,
    Future<List<NovelSpansData>> Function(NovelWebResponse)? computeSpans,
  })  : _apiClient = client ?? apiClient,
        _novelViewerPersistProvider =
            persistProvider ?? _sharedPersistProvider,
        _insertHistory = insertHistory,
        _computeSpans = computeSpans;

  @observable
  Novel? novel;
  @observable
  NovelWebResponse? novelTextResponse;
  @observable
  String? errorMessage;
  @observable
  bool positionBooked = false;

  @observable
  double bookedOffset = 0.0;
  @observable
  List<NovelSpansData> spans = [];

  @action
  bookPosition(double offset) async {
    LPrinter.d("bookPosition $offset");
    await _novelViewerPersistProvider.open();
    await _novelViewerPersistProvider.insert(
      NovelViewerPersist(novelId: id, offset: offset),
    );
    positionBooked = true;
  }

  @action
  deleteBookPosition() async {
    LPrinter.d("deleteBookPosition");
    await _novelViewerPersistProvider.open();
    await _novelViewerPersistProvider.delete(id);
    positionBooked = false;
  }

  Future<({NovelWebResponse textResponse, List<NovelSpansData> spans})>
      _fetchTextAndSpans() async {
    final response = await _apiClient.webviewNovel(id);
    if (_computeSpans == null) {
      return compute(parseNovelHtmlAndSpans, response.data as String);
    }
    final json = parseNovelJsonFromHtml(response.data as String);
    if (json == null) {
      throw FormatException('Unable to parse novel data from Pixiv HTML');
    }
    final parsedResponse = NovelWebResponse.fromJson(jsonDecode(json));
    final computedSpans = await _computeSpans(parsedResponse);
    return (textResponse: parsedResponse, spans: computedSpans);
  }

  Future<Novel> _fetchNovelDetail() async {
    final Response response = await _apiClient.getNovelDetail(id);
    return Novel.fromJson(response.data['novel']);
  }

  @action
  Future<void> fetch() async {
    errorMessage = null;
    try {
      bookedOffset = 0.0;
      final textFuture = _fetchTextAndSpans();
      final detailFuture = novel == null ? _fetchNovelDetail() : null;
      unawaited(Future<void>.sync(fetchOffset).catchError((_) {}));

      late final ({
        NovelWebResponse textResponse,
        List<NovelSpansData> spans,
      }) textResult;
      late final Novel resolvedNovel;
      if (detailFuture != null) {
        final results = await Future.wait<Object>(
          [textFuture, detailFuture],
          eagerError: true,
        );
        textResult = results[0]
            as ({NovelWebResponse textResponse, List<NovelSpansData> spans});
        resolvedNovel = results[1] as Novel;
      } else {
        textResult = await textFuture;
        resolvedNovel = novel!;
      }

      novelTextResponse = textResult.textResponse;
      spans = textResult.spans;
      if (novel == null) {
        novel = resolvedNovel;
      }
      (_insertHistory ?? novelHistoryStore.insert)(novel!);
    } catch (e) {
      print(e);
      errorMessage = e.toString();
    }
  }

  @action
  fetchOffset() async {
    try {
      await _novelViewerPersistProvider.open();
      final result = await _novelViewerPersistProvider.getNovelPersistById(id);
      if (result != null) {
        LPrinter.d("fetchOffset ${result.offset}");
        positionBooked = true;
        bookedOffset = result.offset;
      }
    } catch (e) {}
  }
}

class ComputeSpan {
  final BuildContext context;
  final NovelWebResponse webResponse;

  ComputeSpan(this.context, this.webResponse);
}

List<NovelSpansData> buildSpans(NovelWebResponse webResponse) {
  return NovelSpansGenerator().buildSpans(webResponse);
}

({NovelWebResponse textResponse, List<NovelSpansData> spans})
parseNovelHtmlAndSpans(String html) {
  final json = parseNovelJsonFromHtml(html);
  if (json == null) {
    throw FormatException('Unable to parse novel data from Pixiv HTML');
  }
  final parsedResponse = NovelWebResponse.fromJson(jsonDecode(json));
  final computedSpans = buildSpans(parsedResponse);
  return (textResponse: parsedResponse, spans: computedSpans);
}

String? parseNovelJsonFromHtml(String html) {
  final document = parse(html);
  for (final scriptElement in document.querySelectorAll('script')) {
    final scriptContent = scriptElement.innerHtml;
    final novelIndex = scriptContent.indexOf('novel:');
    if (novelIndex == -1) {
      continue;
    }
    final objectStart = scriptContent.indexOf('{', novelIndex);
    if (objectStart == -1) {
      continue;
    }
    return _readBalancedJsonObject(scriptContent, objectStart);
  }
  return null;
}

String? _readBalancedJsonObject(String source, int start) {
  var depth = 0;
  var inString = false;
  var escaped = false;

  for (var i = start; i < source.length; i++) {
    final char = source[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (char == '\\') {
        escaped = true;
      } else if (char == '"') {
        inString = false;
      }
      continue;
    }

    if (char == '"') {
      inString = true;
    } else if (char == '{') {
      depth++;
    } else if (char == '}') {
      depth--;
      if (depth == 0) {
        return source.substring(start, i + 1);
      }
    }
  }
  return null;
}
