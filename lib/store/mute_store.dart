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

class _BanTagRegexEntry {
  final String name;
  final RegExp regex;

  const _BanTagRegexEntry(this.name, this.regex);
}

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
  Map<String, BanUserIdPersist> _banUserIdMap = <String, BanUserIdPersist>{};
  Set<int> _banIllustIdSet = <int>{};
  Map<int, BanIllustIdPersist> _banIllustIdMap = <int, BanIllustIdPersist>{};
  Set<String> _banCommentIdSet = <String>{};
  Set<String> _banExactTagSet = <String>{};
  List<RegExp> _banTagRegexes = const <RegExp>[];
  List<_BanTagRegexEntry> _banTagRegexEntries = const <_BanTagRegexEntry>[];
  bool _hasHashOrEmptyExactTag = false;

  bool _banAILoaded = false;
  bool _banUserIdsLoaded = false;
  bool _banTagsLoaded = false;
  bool _banIllustsLoaded = false;
  bool _banCommentsLoaded = false;

  Future<void>? _banAIFetching;
  Future<void>? _banUserIdsFetching;
  Future<void>? _banTagsFetching;
  Future<void>? _banIllustsFetching;
  Future<void>? _banCommentsFetching;

  Set<String> get banUserIdSet => _banUserIdSet;
  Set<int> get banIllustIdSet => _banIllustIdSet;
  Set<String> get banCommentIdSet => _banCommentIdSet;
  Set<String> get banExactTagSet => _banExactTagSet;
  List<RegExp> get banTagRegexes => _banTagRegexes;

  bool get isBanAILoaded => _banAILoaded;
  bool get isBanUserIdsLoaded => _banUserIdsLoaded;
  bool get isBanTagsLoaded => _banTagsLoaded;
  bool get isBanIllustsLoaded => _banIllustsLoaded;
  bool get isBanCommentsLoaded => _banCommentsLoaded;

  _MuteStoreBase() {}

  bool isUserMuted(int userId) => _banUserIdSet.contains(userId.toString());

  bool isIllustMuted(int illustId) => _banIllustIdSet.contains(illustId);

  bool isCommentMuted(int? commentId) =>
      commentId != null && _banCommentIdSet.contains(commentId.toString());

  bool isCommentMutedByUser(Comment comment) {
    if (isCommentMuted(comment.id)) {
      return true;
    }
    final userId = comment.user?.id;
    if (userId != null && isUserMuted(userId)) {
      return true;
    }
    return false;
  }

  BanUserIdPersist? findBannedUser(int userId) =>
      _banUserIdMap[userId.toString()];

  BanIllustIdPersist? findBannedIllust(int illustId) =>
      _banIllustIdMap[illustId];

  String? findBannedTag(
    Iterable<String> tagNames, {
    bool includeRegex = true,
  }) {
    if (!includeRegex) {
      if (_banExactTagSet.isEmpty) {
        return null;
      }
      for (final name in tagNames) {
        if (_banExactTagSet.contains(name)) {
          return name;
        }
      }
      return null;
    }
    if (_banExactTagSet.isEmpty && _banTagRegexEntries.isEmpty) {
      return null;
    }
    if (_banExactTagSet.isNotEmpty) {
      for (final name in tagNames) {
        if (_banExactTagSet.contains(name)) {
          return name;
        }
      }
    }
    if (!_hasHashOrEmptyExactTag && _banTagRegexEntries.isEmpty) {
      return null;
    }
    if (_banTagRegexEntries.isNotEmpty) {
      for (final entry in _banTagRegexEntries) {
        for (final name in tagNames) {
          if (entry.regex.hasMatch(name)) {
            return entry.name;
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
      return allText;
    }
    for (final entry in _banTagRegexEntries) {
      if (entry.regex.hasMatch(allText)) {
        return entry.name;
      }
    }
    return null;
  }

  bool matchesBannedTags(Iterable<String> tagNames) =>
      findBannedTag(tagNames, includeRegex: true) != null;

  void _rebuildBanUserIdIndex() {
    final nextSet = <String>{};
    final nextMap = <String, BanUserIdPersist>{};
    for (final item in banUserIds) {
      final userId = item.userId;
      if (userId != null) {
        nextSet.add(userId);
        nextMap.putIfAbsent(userId, () => item);
      }
    }
    _banUserIdSet = nextSet;
    _banUserIdMap = nextMap;
  }

  void _rebuildBanCommentIndex() {
    final next = <String>{};
    for (final item in banComments) {
      next.add(item.commentId);
    }
    _banCommentIdSet = next;
  }

  void _rebuildBanTagIndex() {
    final nextExact = <String>{};
    final nextRegexes = <RegExp>[];
    final nextRegexEntries = <_BanTagRegexEntry>[];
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
          nextRegexEntries.add(_BanTagRegexEntry(name, regex));
        }
      }
    }

    BanTagRegexCache.retainPatterns(activePatterns);
    _banExactTagSet = nextExact;
    _banTagRegexes = List<RegExp>.unmodifiable(nextRegexes);
    _banTagRegexEntries =
        List<_BanTagRegexEntry>.unmodifiable(nextRegexEntries);
    _hasHashOrEmptyExactTag = hasHashOrEmpty;
  }

  void _rebuildBanIllustIndex() {
    final nextSet = <int>{};
    final nextMap = <int, BanIllustIdPersist>{};
    for (final item in banillusts) {
      final parsed = int.tryParse(item.illustId);
      if (parsed != null) {
        nextSet.add(parsed);
        nextMap.putIfAbsent(parsed, () => item);
      }
    }
    _banIllustIdSet = nextSet;
    _banIllustIdMap = nextMap;
  }

  bool _setEquals<T>(Set<T> a, Set<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final value in a) {
      if (!b.contains(value)) return false;
    }
    return true;
  }

  bool _stringListEquals(List<String> a, List<String> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _banUserIdRowsEqual(
    List<BanUserIdPersist> a,
    List<BanUserIdPersist> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].userId != b[i].userId ||
          a[i].name != b[i].name) {
        return false;
      }
    }
    return true;
  }

  bool _banTagRowsEqual(List<BanTagPersist> a, List<BanTagPersist> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].name != b[i].name ||
          a[i].translateName != b[i].translateName) {
        return false;
      }
    }
    return true;
  }

  bool _banIllustRowsEqual(
    List<BanIllustIdPersist> a,
    List<BanIllustIdPersist> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].illustId != b[i].illustId ||
          a[i].name != b[i].name) {
        return false;
      }
    }
    return true;
  }

  bool _banCommentRowsEqual(
    List<BanCommentPersist> a,
    List<BanCommentPersist> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].commentId != b[i].commentId ||
          a[i].name != b[i].name) {
        return false;
      }
    }
    return true;
  }

  @action
  void updateBanUserIds(List<BanUserIdPersist> userids) {
    if (_banUserIdRowsEqual(banUserIds, userids)) {
      return;
    }
    final prevSet = _banUserIdSet;
    banUserIds.clear();
    banUserIds.addAll(userids);
    _rebuildBanUserIdIndex();
    if (!_setEquals(prevSet, _banUserIdSet)) {
      revision++;
    }
  }

  @action
  void updateBanTags(List<BanTagPersist> results) {
    if (_banTagRowsEqual(banTags, results)) {
      return;
    }
    final prevExact = _banExactTagSet;
    final prevRegexPatterns =
        _banTagRegexes.map((r) => r.pattern).toList(growable: false);
    banTags.clear();
    banTags.addAll(results);
    _rebuildBanTagIndex();
    final nextRegexPatterns =
        _banTagRegexes.map((r) => r.pattern).toList(growable: false);
    if (!_setEquals(prevExact, _banExactTagSet) ||
        !_stringListEquals(prevRegexPatterns, nextRegexPatterns)) {
      revision++;
    }
  }

  @action
  void updateBanIllusts(List<BanIllustIdPersist> results) {
    if (_banIllustRowsEqual(banillusts, results)) {
      return;
    }
    final prevSet = _banIllustIdSet;
    banillusts.clear();
    banillusts.addAll(results);
    _rebuildBanIllustIndex();
    if (!_setEquals(prevSet, _banIllustIdSet)) {
      revision++;
    }
  }

  @action
  void updateBanComments(List<BanCommentPersist> results) {
    if (_banCommentRowsEqual(banComments, results)) {
      return;
    }
    final prevSet = _banCommentIdSet;
    banComments.clear();
    banComments.addAll(results);
    _rebuildBanCommentIndex();
    if (!_setEquals(prevSet, _banCommentIdSet)) {
      revision++;
    }
  }

  @action
  Future<void> init() async {
    await Prefer.init();
    fetchBanAI();
    fetchBanUserIds(force: true);
    fetchBanIllusts(force: true);
    fetchBanTags(force: true);
  }

  @action
  Future<void> ensureBanAILoaded() async {
    if (_banAILoaded) {
      return;
    }
    if (_banAIFetching != null) {
      await _banAIFetching;
      return;
    }
    final fetchFuture = fetchBanAI();
    _banAIFetching = fetchFuture;
    try {
      await fetchFuture;
    } finally {
      if (identical(_banAIFetching, fetchFuture)) {
        _banAIFetching = null;
      }
    }
  }

  @action
  Future<void> ensureBanUserIdsLoaded() => fetchBanUserIds(force: false);

  @action
  Future<void> ensureBanIllustsLoaded() => fetchBanIllusts(force: false);

  @action
  Future<void> ensureBanTagsLoaded() => fetchBanTags(force: false);

  @action
  Future<void> ensureBanCommentsLoaded() => fetchBanComments(force: false);

  @action
  Future<void> changeBanAI(bool value) async {
    await Prefer.setBool("ban_ai_illust", value);
    _banAILoaded = true;
    if (banAIIllust != value) {
      banAIIllust = value;
      revision++;
    }
  }

  @action
  Future<void> fetchBanAI() async {
    final result = Prefer.getBool("ban_ai_illust") ?? false;
    _banAILoaded = true;
    if (banAIIllust != result) {
      banAIIllust = result;
      revision++;
    }
  }

  @action
  Future<void> fetchBanUserIds({bool force = false}) async {
    if (!force && _banUserIdsLoaded) {
      return;
    }
    if (!force && _banUserIdsFetching != null) {
      await _banUserIdsFetching;
      return;
    }
    final fetchFuture = _fetchBanUserIdsInternal();
    _banUserIdsFetching = fetchFuture;
    try {
      await fetchFuture;
    } finally {
      if (identical(_banUserIdsFetching, fetchFuture)) {
        _banUserIdsFetching = null;
      }
    }
  }

  Future<void> _fetchBanUserIdsInternal() async {
    await banUserIdProvider.open();
    List<BanUserIdPersist> userids = await banUserIdProvider.getAllAccount();
    updateBanUserIds(userids);
    _banUserIdsLoaded = true;
  }

  @action
  Future<void> fetchBanComments({bool force = false}) async {
    if (!force && _banCommentsLoaded) {
      return;
    }
    if (!force && _banCommentsFetching != null) {
      await _banCommentsFetching;
      return;
    }
    final fetchFuture = _fetchBanCommentsInternal();
    _banCommentsFetching = fetchFuture;
    try {
      await fetchFuture;
    } finally {
      if (identical(_banCommentsFetching, fetchFuture)) {
        _banCommentsFetching = null;
      }
    }
  }

  Future<void> _fetchBanCommentsInternal() async {
    await banCommentPersistProvider.open();
    List<BanCommentPersist> userids =
        await banCommentPersistProvider.getAllAccount();
    updateBanComments(userids);
    _banCommentsLoaded = true;
  }

  @action
  Future<void> insertBanUserId(String id, String name) async {
    await banUserIdProvider.open();
    final inserted = await banUserIdProvider.insert(BanUserIdPersist()
      ..userId = id
      ..name = name);
    if (_banUserIdsLoaded) {
      final existingIndex = inserted.id == null
          ? -1
          : banUserIds.indexWhere((element) => element.id == inserted.id);
      if (existingIndex >= 0) {
        banUserIds[existingIndex] = inserted;
        _rebuildBanUserIdIndex();
      } else {
        banUserIds.add(inserted);
        final userId = inserted.userId;
        if (userId != null) {
          _banUserIdSet.add(userId);
          _banUserIdMap.putIfAbsent(userId, () => inserted);
        }
      }
      revision++;
    } else {
      await fetchBanUserIds(force: true);
    }
  }

  @action
  Future<void> deleteBanUserId(int id) async {
    await banUserIdProvider.open();
    await banUserIdProvider.delete(id);
    if (_banUserIdsLoaded) {
      banUserIds.removeWhere((element) => element.id == id);
      _rebuildBanUserIdIndex();
      revision++;
    } else {
      await fetchBanUserIds(force: true);
    }
  }

  @action
  Future<void> fetchBanTags({bool force = false}) async {
    if (!force && _banTagsLoaded) {
      return;
    }
    if (!force && _banTagsFetching != null) {
      await _banTagsFetching;
      return;
    }
    final fetchFuture = _fetchBanTagsInternal();
    _banTagsFetching = fetchFuture;
    try {
      await fetchFuture;
    } finally {
      if (identical(_banTagsFetching, fetchFuture)) {
        _banTagsFetching = null;
      }
    }
  }

  Future<void> _fetchBanTagsInternal() async {
    await banTagProvider.open();
    var results = await banTagProvider.getAllAccount();
    updateBanTags(results);
    _banTagsLoaded = true;
  }

  @action
  insertBanTag(BanTagPersist banTagsPersist) async {
    await banTagProvider.open();
    final inserted = await banTagProvider.insert(banTagsPersist);
    if (_banTagsLoaded) {
      final existingIndex = inserted.id == null
          ? -1
          : banTags.indexWhere((element) => element.id == inserted.id);
      if (existingIndex >= 0) {
        banTags[existingIndex] = inserted;
      } else {
        banTags.add(inserted);
      }
      _rebuildBanTagIndex();
      revision++;
    } else {
      await fetchBanTags(force: true);
    }
  }

  @action
  insertComment(Comment comment) async {
    await banCommentPersistProvider.open();
    final inserted = await banCommentPersistProvider.insert(BanCommentPersist(
        commentId: comment.id?.toString() ?? "",
        name: comment.user?.name ?? ""));
    if (_banCommentsLoaded) {
      final existingIndex = inserted.id == null
          ? -1
          : banComments.indexWhere((element) => element.id == inserted.id);
      if (existingIndex >= 0) {
        banComments[existingIndex] = inserted;
        _rebuildBanCommentIndex();
      } else {
        banComments.add(inserted);
        _banCommentIdSet.add(inserted.commentId);
      }
      revision++;
    } else {
      await fetchBanComments(force: true);
    }
  }

  @action
  deleteBanTag(int id) async {
    await banTagProvider.open();
    await banTagProvider.delete(id);
    if (_banTagsLoaded) {
      banTags.removeWhere((element) => element.id == id);
      _rebuildBanTagIndex();
      revision++;
    } else {
      await fetchBanTags(force: true);
    }
  }

  @action
  Future<void> fetchBanIllusts({bool force = false}) async {
    if (!force && _banIllustsLoaded) {
      return;
    }
    if (!force && _banIllustsFetching != null) {
      await _banIllustsFetching;
      return;
    }
    final fetchFuture = _fetchBanIllustsInternal();
    _banIllustsFetching = fetchFuture;
    try {
      await fetchFuture;
    } finally {
      if (identical(_banIllustsFetching, fetchFuture)) {
        _banIllustsFetching = null;
      }
    }
  }

  Future<void> _fetchBanIllustsInternal() async {
    await banIllustIdProvider.open();
    var results = await banIllustIdProvider.getAllAccount();
    updateBanIllusts(results);
    _banIllustsLoaded = true;
  }

  @action
  insertBanIllusts(BanIllustIdPersist banIllustIdPersist) async {
    await banIllustIdProvider.open();
    final inserted = await banIllustIdProvider.insert(banIllustIdPersist);
    if (_banIllustsLoaded) {
      final existingIndex = inserted.id == null
          ? -1
          : banillusts.indexWhere((element) => element.id == inserted.id);
      if (existingIndex >= 0) {
        banillusts[existingIndex] = inserted;
        _rebuildBanIllustIndex();
      } else {
        banillusts.add(inserted);
        final parsed = int.tryParse(inserted.illustId);
        if (parsed != null) {
          _banIllustIdSet.add(parsed);
          _banIllustIdMap.putIfAbsent(parsed, () => inserted);
        }
      }
      revision++;
    } else {
      await fetchBanIllusts(force: true);
    }
  }

  @action
  deleteBanIllusts(int id) async {
    await banIllustIdProvider.open();
    await banIllustIdProvider.delete(id);
    if (_banIllustsLoaded) {
      banillusts.removeWhere((element) => element.id == id);
      _rebuildBanIllustIndex();
      revision++;
    } else {
      await fetchBanIllusts(force: true);
    }
  }

  export(BuildContext context) async {
    await Future.wait([
      banUserIdProvider.open(),
      banIllustIdProvider.open(),
      banTagProvider.open(),
    ]);
    final results = await Future.wait([
      banIllustIdProvider.getAllAccount(),
      banUserIdProvider.getAllAccount(),
      banTagProvider.getAllAccount(),
    ]);
    final banIllust = results[0] as List<BanIllustIdPersist>;
    final banUser = results[1] as List<BanUserIdPersist>;
    final banTag = results[2] as List<BanTagPersist>;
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
      await Future.wait([
        banIllustIdProvider.open(),
        banUserIdProvider.open(),
        banTagProvider.open(),
      ]);
      final insertFutures = <Future<dynamic>>[];
      if (banIllust is List) {
        insertFutures.add(banIllustIdProvider.insertAll(
            banIllust.map((e) => BanIllustIdPersist.fromJson(e)).toList()));
      }
      if (banUser is List) {
        insertFutures.add(banUserIdProvider.insertAll(
            banUser.map((e) => BanUserIdPersist.fromJson(e)).toList()));
      }
      if (banTag is List) {
        insertFutures.add(banTagProvider
            .insertAll(banTag.map((e) => BanTagPersist.fromJson(e)).toList()));
      }
      if (insertFutures.isNotEmpty) {
        await Future.wait(insertFutures);
      }
      await Future.wait([
        fetchBanIllusts(force: true),
        fetchBanUserIds(force: true),
        fetchBanTags(force: true),
      ]);
    }
  }
}
