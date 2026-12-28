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
import 'package:flutter/foundation.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/network/api_client.dart';

part 'trend_tags_store.g.dart';

@visibleForTesting
void Function()? debugOnVisibleTrendTagsComputed;

class TrendTagsStore = _TrendTagsStoreBase with _$TrendTagsStore;

abstract class _TrendTagsStoreBase with Store {
  @observable
  ObservableList<TrendTags> trendTags = ObservableList();

  @observable
  bool isLoading = false;

  @observable
  Object? error;

  bool get hasError => error != null;

  _TrendTagsStoreBase();

  /// Trend tags without the ones muted by the user.
  @computed
  List<TrendTags> get visibleTrendTags {
    debugOnVisibleTrendTagsComputed?.call();
    final banTags = muteStore.banTags;
    if (trendTags.isEmpty) {
      return const <TrendTags>[];
    }
    if (banTags.isEmpty) {
      return List<TrendTags>.unmodifiable(trendTags);
    }
    final exactBanTags = <String>{};
    final regexBans = <RegExp>[];
    for (final ban in banTags) {
      exactBanTags.add(ban.name);
      final pattern = BanTagRegexCache.extractPattern(ban.name);
      if (pattern != null) {
        final regex = BanTagRegexCache.compile(pattern);
        if (regex != null) {
          regexBans.add(regex);
        }
      }
    }
    final visible = <TrendTags>[];
    for (final tag in trendTags) {
      final name = tag.tag;
      if (exactBanTags.contains(name)) {
        continue;
      }
      var muted = false;
      for (final regex in regexBans) {
        if (regex.hasMatch(name)) {
          muted = true;
          break;
        }
      }
      if (!muted) {
        visible.add(tag);
      }
    }
    return List<TrendTags>.unmodifiable(visible);
  }

  @action
  Future<void> fetch() async {
    isLoading = true;
    error = null;
    try {
      Response response = await apiClient.getIllustTrendTags();
      TrendingTag trendingTag = TrendingTag.fromJson(response.data);
      trendTags.clear();
      trendTags.addAll(trendingTag.trend_tags);
    } catch (e) {
      error = e;
      print(e);
    } finally {
      isLoading = false;
    }
  }
}
