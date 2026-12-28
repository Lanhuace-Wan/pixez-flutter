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

import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';

part 'novel_lighting_store.g.dart';

class NovelLightingStore = _NovelLightingStoreBase with _$NovelLightingStore;

abstract class _NovelLightingStoreBase with Store {
  FutureGet source;
  final ApiClient _client = apiClient;
  final EasyRefreshController controller;
  final Future<Response> Function(String url)? _nextPageFetcher;
  int _lastMuteRevision = -1;

  _NovelLightingStoreBase(
    this.source,
    this.controller, {
    Future<Response> Function(String url)? nextPageFetcher,
  }) : _nextPageFetcher = nextPageFetcher;

  String? nextUrl;
  ObservableList<NovelStore> novels = ObservableList();
  @observable
  String? errorMessage;
  @observable
  bool isLoading = false;
  @observable
  bool hasLoaded = false;

  bool _shouldKeepNovel(Novel? novel) {
    return novel?.hateByUser() != true;
  }

  void pruneMutedIfNeeded() {
    final currentRevision = muteStore.revision;
    if (_lastMuteRevision == currentRevision) {
      return;
    }
    novels.removeWhere((element) => !_shouldKeepNovel(element.novel));
    _lastMuteRevision = currentRevision;
  }

  @action
  Future<void> fetch() async {
    nextUrl = null;
    errorMessage = null;
    isLoading = true;
    try {
      Response response = await source();
      NovelRecomResponse novelRecomResponse =
          NovelRecomResponse.fromJson(response.data);
      nextUrl = novelRecomResponse.nextUrl;
      final currentRevision = muteStore.revision;
      final novel = novelRecomResponse.novels;
      this.novels.clear();
      this.novels.addAll(
            novel
                .where(_shouldKeepNovel)
                .map((element) => NovelStore(element.id, element)),
          );
      _lastMuteRevision = currentRevision;
      controller.finishRefresh(IndicatorResult.success);
    } catch (e) {
      print(e);
      errorMessage = e.toString();
      controller.finishRefresh(IndicatorResult.fail);
    } finally {
      isLoading = false;
      hasLoaded = true;
    }
  }

  @action
  Future<void> next() async {
    if (nextUrl != null && nextUrl!.isNotEmpty) {
      try {
        Response response = await (_nextPageFetcher != null
            ? _nextPageFetcher(nextUrl!)
            : _client.getNext(nextUrl!));
        NovelRecomResponse novelRecomResponse =
            NovelRecomResponse.fromJson(response.data);
        nextUrl = novelRecomResponse.nextUrl;
        final currentRevision = muteStore.revision;
        if (_lastMuteRevision != currentRevision) {
          novels.removeWhere((element) => !_shouldKeepNovel(element.novel));
          _lastMuteRevision = currentRevision;
        }
        final novel = novelRecomResponse.novels;
        novels.addAll(
          novel
              .where(_shouldKeepNovel)
              .map((element) => NovelStore(element.id, element)),
        );
        controller.finishLoad(IndicatorResult.success);
      } catch (e) {
        controller.finishLoad(IndicatorResult.fail);
      }
    } else {
      await Future<void>.microtask(() {});
      controller.finishLoad(IndicatorResult.noMore);
    }
  }
}
