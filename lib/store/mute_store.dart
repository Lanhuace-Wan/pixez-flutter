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

import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/sharer.dart';
import 'package:pixez/models/ban_comment_persist.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/comment_response.dart';
import 'package:pixez_saf/pixez_saf.dart';

part 'mute_store.g.dart';

class MuteStore = _MuteStoreBase with _$MuteStore;

abstract class _MuteStoreBase with Store {
  BanIllustIdProvider banIllustIdProvider = BanIllustIdProvider();
  BanUserIdProvider banUserIdProvider = BanUserIdProvider();
  BanCommenProvider banCommentPersistProvider = BanCommenProvider();
  BanTagProvider banTagProvider = BanTagProvider();
  ObservableList<BanUserIdPersist> banUserIds = ObservableList();
  ObservableList<BanTagPersist> banTags = ObservableList();
  ObservableList<BanIllustIdPersist> banillusts = ObservableList();
  ObservableList<BanCommentPersist> banComments = ObservableList();

  @observable
  bool banAIIllust = false;

  @observable
  int revision = 0;

  Set<String> _banUserIdSet = <String>{};
  Set<int> _banIllustIdSet = <int>{};
  Set<String> _banExactTagSet = <String>{};
  List<RegExp> _banTagRegexes = const <RegExp>[];
  bool _hasHashOrEmptyExactTag = false;

  Set<String> get banUserIdSet => _banUserIdSet;
  Set<int> get banIllustIdSet => _banIllustIdSet;
  Set<String> get banExactTagSet => _banExactTagSet;
  List<RegExp> get banTagRegexes => _banTagRegexes;

  _MuteStoreBase() {}

  bool isUserMuted(int userId) => _banUserIdSet.contains(userId.toString());

  bool isIllustMuted(int illustId) => _banIllustIdSet.contains(illustId);

  bool matchesBannedTags(Iterable<String> tagNames) {
    if (_banExactTagSet.isEmpty && _banTagRegexes.isEmpty) {
      return false;
    }
    if (_banExactTagSet.isNotEmpty) {
      for (final name in tagNames) {
        if (_banExactTagSet.contains(name)) {
          return true;
        }
      }
    }
    if (!_hasHashOrEmptyExactTag && _banTagRegexes.isEmpty) {
      return false;
    }
    if (_banTagRegexes.isNotEmpty) {
      for (final regex in _banTagRegexes) {
        for (final name in tagNames) {
          if (regex.hasMatch(name)) {
            return true;
          }
        }
      }
    }
    final buffer = StringBuffer();
    for (final name in tagNames) {
      buffer.write('#');
      buffer.write(name);
    }
    final allText = buffer.toString();
    if (_hasHashOrEmptyExactTag && _banExactTagSet.contains(allText)) {
      return true;
    }
    for (final regex in _banTagRegexes) {
      if (regex.hasMatch(allText)) {
        return true;
      }
    }
    return false;
  }

  void _rebuildBanUserIdIndex() {
    final next = <String>{};
    for (final item in banUserIds) {
      final userId = item.userId;
      if (userId != null) {
        next.add(userId);
      }
    }
    _banUserIdSet = next;
  }

  void _rebuildBanTagIndex() {
    final nextExact = <String>{};
    final nextRegexes = <RegExp>[];
    final activePatterns = <String>{};
    var hasHashOrEmpty = false;

    for (final item in banTags) {
      final name = item.name;
      nextExact.add(name);
      if (name.isEmpty || name.startsWith('#')) {
        hasHashOrEmpty = true;
      }
      final pattern = BanTagRegexCache.extractPattern(name);
      if (pattern != null) {
        activePatterns.add(pattern);
        final regex = BanTagRegexCache.compile(pattern);
        if (regex != null) {
          nextRegexes.add(regex);
        }
      }
    }

    BanTagRegexCache.retainPatterns(activePatterns);
    _banExactTagSet = nextExact;
    _banTagRegexes = List<RegExp>.unmodifiable(nextRegexes);
    _hasHashOrEmptyExactTag = hasHashOrEmpty;
  }

  void _rebuildBanIllustIndex() {
    final next = <int>{};
    for (final item in banillusts) {
      final parsed = int.tryParse(item.illustId);
      if (parsed != null) {
        next.add(parsed);
      }
    }
    _banIllustIdSet = next;
  }

  @action
  void updateBanUserIds(List<BanUserIdPersist> userids) {
    banUserIds.clear();
    banUserIds.addAll(userids);
    _rebuildBanUserIdIndex();
    revision++;
  }

  @action
  void updateBanTags(List<BanTagPersist> results) {
    banTags.clear();
    banTags.addAll(results);
    _rebuildBanTagIndex();
    revision++;
  }

  @action
  void updateBanIllusts(List<BanIllustIdPersist> results) {
    banillusts.clear();
    banillusts.addAll(results);
    _rebuildBanIllustIndex();
    revision++;
  }

  @action
  Future<void> init() async {
    await Prefer.init();
    fetchBanAI();
    fetchBanUserIds();
    fetchBanIllusts();
    fetchBanTags();
  }

  @action
  Future<void> changeBanAI(bool value) async {
    await Prefer.setBool("ban_ai_illust", value);
    banAIIllust = value;
    revision++;
  }

  @action
  Future<void> fetchBanAI() async {
    final result = Prefer.getBool("ban_ai_illust") ?? false;
    banAIIllust = result;
    revision++;
  }

  @action
  Future<void> fetchBanUserIds() async {
    await banUserIdProvider.open();
    List<BanUserIdPersist> userids = await banUserIdProvider.getAllAccount();
    updateBanUserIds(userids);
  }

  @action
  Future<void> fetchBanComments() async {
    await banCommentPersistProvider.open();
    List<BanCommentPersist> userids =
        await banCommentPersistProvider.getAllAccount();
    banComments.clear();
    banComments.addAll(userids);
  }

  @action
  Future<void> insertBanUserId(String id, String name) async {
    await banUserIdProvider.open();
    await banUserIdProvider.insert(BanUserIdPersist()
      ..userId = id
      ..name = name);
    await fetchBanUserIds();
  }

  @action
  Future<void> deleteBanUserId(int id) async {
    await banUserIdProvider.open();
    await banUserIdProvider.delete(id);
    await fetchBanUserIds();
  }

  @action
  fetchBanTags() async {
    await banTagProvider.open();
    var results = await banTagProvider.getAllAccount();
    updateBanTags(results);
  }

  @action
  insertBanTag(BanTagPersist banTagsPersist) async {
    await banTagProvider.open();
    await banTagProvider.insert(banTagsPersist);
    await fetchBanTags();
  }

  @action
  insertComment(Comment comment) async {
    await banCommentPersistProvider.open();
    await banCommentPersistProvider.insert(BanCommentPersist(
        commentId: comment.id?.toString() ?? "",
        name: comment.user?.name ?? ""));
    await fetchBanComments();
  }

  @action
  deleteBanTag(int id) async {
    await banTagProvider.open();
    await banTagProvider.delete(id);
    await fetchBanTags();
  }

  @action
  fetchBanIllusts() async {
    await banIllustIdProvider.open();
    var results = await banIllustIdProvider.getAllAccount();
    updateBanIllusts(results);
  }

  @action
  insertBanIllusts(BanIllustIdPersist banIllustIdPersist) async {
    await banIllustIdProvider.open();
    await banIllustIdProvider.insert(banIllustIdPersist);
    await fetchBanIllusts();
  }

  @action
  deleteBanIllusts(int id) async {
    await banIllustIdProvider.open();
    await banIllustIdProvider.delete(id);
    await fetchBanIllusts();
  }

  export(BuildContext context) async {
    await banUserIdProvider.open();
    await banIllustIdProvider.open();
    await banTagProvider.open();
    final banIllust = await banIllustIdProvider.getAllAccount();
    final banUser = await banUserIdProvider.getAllAccount();
    final banTag = await banTagProvider.getAllAccount();
    var entity = {
      "banillustid": banIllust,
      "banuserid": banUser,
      "bantag": banTag
    };
    final exportJson = jsonEncode(entity);
    final uint8List = utf8.encode(exportJson);
    if (Platform.isIOS) {
      await Sharer.exportUint8List(context, uint8List,
          "pixez_mute_${DateTime.now().toIso8601String()}.json");
    } else {
      final uri = await SAFPlugin.createFile(
          "pixez_mute_${DateTime.now().toIso8601String()}.json",
          "application/json");
      LPrinter.d("exportJson:$exportJson");
      if (uri != null) {
        await SAFPlugin.writeUri(uri, uint8List);
      }
    }
  }

  importFile() async {
    final uri = await SAFPlugin.openFile();
    if (uri != null) {
      final data = utf8.decode(uri);
      final entity = jsonDecode(data);
      final banIllust = entity["banillustid"];
      final banUser = entity["banuserid"];
      final banTag = entity["bantag"];
      await banIllustIdProvider.open();
      await banUserIdProvider.open();
      await banTagProvider.open();
      if (banIllust is List) {
        await banIllustIdProvider.insertAll(
            banIllust.map((e) => BanIllustIdPersist.fromJson(e)).toList());
      }
      if (banUser is List) {
        await banUserIdProvider.insertAll(
            banUser.map((e) => BanUserIdPersist.fromJson(e)).toList());
      }
      if (banTag is List) {
        await banTagProvider
            .insertAll(banTag.map((e) => BanTagPersist.fromJson(e)).toList());
      }
      await fetchBanIllusts();
      await fetchBanUserIds();
      await fetchBanTags();
    }
  }
}
