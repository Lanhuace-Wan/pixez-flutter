import 'dart:convert';
import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/sharer.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/illust_persist.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'history_store.freezed.dart';
part 'history_store.g.dart';

@freezed
abstract class HistoryState with _$HistoryState {
  const factory HistoryState({
    required List<IllustPersist> data,
    required String word,
    @Default(true) bool hasMore,
    @Default(false) bool isLoadingMore,
  }) = _HistoryState;
}

@Riverpod(keepAlive: true)
class History extends Notifier<HistoryState> {
  static final IllustPersistProvider _sharedProvider = IllustPersistProvider();
  IllustPersistProvider get illustPersistProvider => _sharedProvider;

  int? _lastTime;
  int? _lastId;
  int _requestGeneration = 0;

  @override
  HistoryState build() {
    return HistoryState(data: [], word: "");
  }

  void _resetPagination() {
    _lastTime = null;
    _lastId = null;
  }

  Future<void> fetch() async {
    final generation = ++_requestGeneration;
    _resetPagination();
    await illustPersistProvider.open();
    final result = await illustPersistProvider.getPage(
      limit: IllustPersistProvider.defaultPageSize,
    );
    if (generation != _requestGeneration) return;
    if (result.isNotEmpty) {
      _lastTime = result.last.time;
      _lastId = result.last.id;
    }
    state = state.copyWith(
      data: result,
      word: "",
      hasMore: result.length == IllustPersistProvider.defaultPageSize,
      isLoadingMore: false,
    );
  }

  Future<void> search(String word) async {
    final generation = ++_requestGeneration;
    _resetPagination();
    await illustPersistProvider.open();
    final result = await illustPersistProvider.searchPage(
      word,
      limit: IllustPersistProvider.defaultPageSize,
    );
    if (generation != _requestGeneration) return;
    if (result.isNotEmpty) {
      _lastTime = result.last.time;
      _lastId = result.last.id;
    }
    state = state.copyWith(
      data: result,
      word: word,
      hasMore: result.length == IllustPersistProvider.defaultPageSize,
      isLoadingMore: false,
    );
  }

  Future<void> loadMore() async {
    if (!state.hasMore ||
        state.isLoadingMore ||
        _lastTime == null ||
        _lastId == null) {
      return;
    }
    final generation = _requestGeneration;
    final currentWord = state.word;
    state = state.copyWith(isLoadingMore: true);
    try {
      await illustPersistProvider.open();
      final nextPage = currentWord.isEmpty
          ? await illustPersistProvider.getPage(
              limit: IllustPersistProvider.defaultPageSize,
              beforeTime: _lastTime,
              beforeId: _lastId,
            )
          : await illustPersistProvider.searchPage(
              currentWord,
              limit: IllustPersistProvider.defaultPageSize,
              beforeTime: _lastTime,
              beforeId: _lastId,
            );
      if (generation != _requestGeneration) return;
      if (nextPage.isNotEmpty) {
        _lastTime = nextPage.last.time;
        _lastId = nextPage.last.id;
      }
      state = state.copyWith(
        data: [...state.data, ...nextPage],
        hasMore: nextPage.length == IllustPersistProvider.defaultPageSize,
        isLoadingMore: false,
      );
    } catch (_) {
      if (generation == _requestGeneration) {
        state = state.copyWith(isLoadingMore: false);
      }
      rethrow;
    }
  }

  Future<void> insert(Illusts illust) async {
    await illustPersistProvider.open();
    var illustPersist = IllustPersist(
      illustId: illust.id,
      userId: illust.user.id,
      pictureUrl: illust.imageUrls.squareMedium,
      time: DateTime.now().millisecondsSinceEpoch,
      title: illust.title,
      userName: illust.user.name,
    );
    await illustPersistProvider.insert(illustPersist);
    final filtered = state.data
        .where((item) => item.illustId != illustPersist.illustId)
        .toList();
    final word = state.word;
    final matchesFilter =
        word.isEmpty ||
        (illustPersist.title?.toLowerCase().contains(word.toLowerCase()) ??
            false) ||
        (illustPersist.userName?.toLowerCase().contains(word.toLowerCase()) ??
            false);
    if (matchesFilter) {
      filtered.insert(0, illustPersist);
    }
    state = state.copyWith(data: filtered);
  }

  static Future<void> insertIllust(Illusts illust) async {
    await _sharedProvider.open();
    var illustPersist = IllustPersist(
      illustId: illust.id,
      userId: illust.user.id,
      pictureUrl: illust.imageUrls.squareMedium,
      time: DateTime.now().millisecondsSinceEpoch,
      title: illust.title,
      userName: illust.user.name,
    );
    await _sharedProvider.insert(illustPersist);
  }

  Future<void> delete(int id) async {
    await illustPersistProvider.open();
    await illustPersistProvider.delete(id);
    state = state.copyWith(
      data: state.data.where((item) => item.illustId != id).toList(),
    );
  }

  Future<void> deleteAll() async {
    await illustPersistProvider.open();
    await illustPersistProvider.deleteAll();
    _resetPagination();
    state = state.copyWith(data: [], hasMore: false, isLoadingMore: false);
  }

  Future<void> importData() async {
    final result = await SAFPlugin.openFile();
    if (result == null) return;
    final json = utf8.decode(result);
    final decoder = JsonDecoder();
    List<dynamic> maps = decoder.convert(json);
    final items = maps.map((illust) {
      var illustMap = Map.from(illust);
      return IllustPersist(
        illustId: illustMap['illust_id'],
        userId: illustMap['user_id'],
        pictureUrl: illustMap['picture_url'],
        time: illustMap['time'],
        title: illustMap['title'],
        userName: illustMap['user_name'],
      );
    }).toList();
    await illustPersistProvider.open();
    await illustPersistProvider.insertAll(items);
    await fetch();
  }

  Future<void> exportData(BuildContext context) async {
    await illustPersistProvider.open();
    final exportData = await illustPersistProvider.getAllAccount();
    final uint8List = utf8.encode(jsonEncode(exportData));
    if (Platform.isIOS) {
      await Sharer.exportUint8List(context, uint8List, "illustpersist.json");
    } else {
      final uriStr = await SAFPlugin.createFile(
        "illustpersist.json",
        "application/json",
      );
      if (uriStr == null) return;
      await SAFPlugin.writeUri(uriStr, uint8List);
    }
  }
}
