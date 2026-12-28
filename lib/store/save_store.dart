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
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/js_eval_plugin.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/store/save_path_utils.dart';

export 'package:pixez/store/save_path_utils.dart' show sanitizeSaveFileName;

part 'save_store.g.dart';

enum SaveState { JOIN, SUCCESS, ALREADY, INQUEUE }

class QueueRetryEntity {
  String url;
  Illusts illusts;
  String fileName;
  TaskPersist taskPersist;
  QueueRetryEntity(this.url, this.illusts, this.fileName, this.taskPersist);
}

class SaveData {
  Illusts illusts;
  String fileName;

  SaveData({required this.illusts, required this.fileName});
}

class _SaveCandidate {
  final String url;
  final Illusts illusts;
  final String fileName;
  final int index;

  _SaveCandidate({
    required this.url,
    required this.illusts,
    required this.fileName,
    required this.index,
  });
}

class SaveStream {
  SaveState state;
  Illusts data;
  int? index;
  Object? entity;

  SaveStream(this.state, this.data, {this.index, this.entity});
}

class JobEntity {
  int? max;
  int? min;
  int? status;

  // JobEntity({required this.max, required this.min, required this.status});
}

/// 根据用户设置的格式模板或 JS 脚本生成文件名。
/// [memType] 须包含前导点，如 ".jpg"、".png"、".gif"、".zip"。
/// [withExtension] 默认为 true，返回带扩展名的文件名；设为 false 则不带扩展名。
Future<String> buildSaveFileName(
  Illusts illust,
  int index,
  String memType, {
  bool withExtension = true,
}) async {
  if (userSetting.fileNameEval == 1) {
    if (userSetting.nameEval != null) {
      final result = await JSEvalPlugin.eval(
        illust,
        userSetting.nameEval!,
        index,
        memType,
      );
      final sanitized = sanitizeSaveFileName(result);
      if (sanitized != null && sanitized.isNotEmpty) return sanitized;
    } else {
      await userSetting.setFileNameEval(0);
    }
  }
  final result = userSetting.format!
      .replaceAll("{illust_id}", illust.id.toString())
      .replaceAll("{user_id}", illust.user.id.toString())
      .replaceAll("{part}", index.toString())
      .replaceAll("{user_name}", illust.user.name.toString())
      .replaceAll("{title}", illust.title);
  final formatted = withExtension ? "$result$memType".toLegal() : result.toLegal();
  final trimmed = formatted.trim();
  if (trimmed.isEmpty || trimmed == '.' || trimmed == '..') {
    final fallback = "${illust.id}_p$index${withExtension ? memType : ''}";
    return fallback.toLegal();
  }
  return formatted;
}

/// 如果用户启用了 [singleFolder]，将 [baseName] 包装到作者子目录中。
String applySingleFolder(Illusts illust, String baseName) {
  if (userSetting.singleFolder) {
    return "${illust.user.name.toLegal()}_${illust.user.id}/$baseName";
  }
  return baseName;
}

class SaveStore = _SaveStoreBase with _$SaveStore;

abstract class _SaveStoreBase with Store {
  _SaveStoreBase() {
    streamController = StreamController();
    saveStream = ObservableStream(streamController.stream.asBroadcastStream());
  }

  void dispose() async {
    await streamController.close();
  }

  void listenBehavior(SaveStream stream) {
    final context = ctx;
    if (context == null) return;
    switch (stream.state) {
      case SaveState.SUCCESS:
        Toaster.downloadOk(
          "${stream.data.title} (p${stream.index ?? 0}) ${I18n.of(context).saved}",
        );
        break;
      case SaveState.JOIN:
        Toaster.showAction(
          I18n.of(context).append_to_query,
          actionLabel: I18n.of(context).job,
          onAction: () {
            final currentContext = ctx;
            if (currentContext == null) return;
            Navigator.of(currentContext, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (context) {
                  return JobPage();
                },
              ),
            );
          },
        );
        break;
      case SaveState.INQUEUE:
        final retryEntity = stream.entity is QueueRetryEntity
            ? stream.entity as QueueRetryEntity
            : null;
        Toaster.showAction(
          I18n.of(context).already_in_query,
          actionLabel: retryEntity != null
              ? I18n.of(context).retry
              : I18n.of(context).job,
          onTap: () {
            final currentContext = ctx;
            if (currentContext == null) return;
            Navigator.of(currentContext, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (context) {
                  return JobPage();
                },
              ),
            );
          },
          onAction: () async {
            if (retryEntity != null) {
              final id = retryEntity.taskPersist.id;
              if (id != null) {
                await fetcher.taskPersistProvider.remove(id);
                _joinQueue(
                  retryEntity.url,
                  retryEntity.illusts,
                  retryEntity.fileName,
                );
              }
            } else {
              final currentContext = ctx;
              if (currentContext == null) return;
              Navigator.of(currentContext, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (context) {
                    return JobPage();
                  },
                ),
              );
            }
          },
        );
        break;
      case SaveState.ALREADY:
        Toaster.showAction(
          "${stream.data.title} (p${stream.index ?? 0}) ${I18n.of(context).already_saved}",
          actionLabel: I18n.of(context).retry,
          onAction: () {
            saveStore.redo(stream.data, stream.index ?? 0);
          },
        );
        break;
    }
  }

  BuildContext? ctx;

  late StreamController<SaveStream> streamController;
  late ObservableStream<SaveStream> saveStream;

  Future<String> findLocalPath() async {
    final directory = Platform.isAndroid
        ? (await getTemporaryDirectory()).path
        : (await getApplicationDocumentsDirectory()).path + '/pixez';
    return directory;
  }

  _joinQueue(String url, Illusts illusts, String fileName) async {
    final result = await fetcher.taskPersistProvider.getAccount(url);
    if (result != null) {
      streamController.add(
        SaveStream(
          SaveState.INQUEUE,
          illusts,
          entity: QueueRetryEntity(url, illusts, fileName, result),
        ),
      );
      return;
    }
    var taskPersist = TaskPersist(
      userId: illusts.user.id,
      userName: illusts.user.name,
      illustId: illusts.id,
      title: illusts.title,
      sanityLevel: illusts.sanityLevel,
      fileName: fileName,
      status: 0,
      medium: illusts.imageUrls.medium,
      url: url,
    );
    try {
      await fetcher.taskPersistProvider.insert(taskPersist);
      fetcher.save(url, illusts, fileName);
    } catch (e) {}
  }

  Future<void> _saveBatch(
    List<_SaveCandidate> candidates, {
    bool redo = false,
  }) async {
    if (candidates.isEmpty) return;
    final toQueue = <_SaveCandidate>[];
    for (final candidate in candidates) {
      if (Platform.isAndroid || Platform.isWindows || Platform.isLinux) {
        try {
          String targetFileName =
              applySingleFolder(candidate.illusts, candidate.fileName);
          final isExist = await DocumentPlugin.exist(targetFileName);
          if (isExist == true && !redo) {
            streamController.add(
              SaveStream(
                SaveState.ALREADY,
                candidate.illusts,
                index: candidate.index,
              ),
            );
            continue;
          }
        } catch (e) {}
      }
      streamController.add(
        SaveStream(SaveState.JOIN, candidate.illusts, index: candidate.index),
      );
      toQueue.add(candidate);
    }
    if (toQueue.isEmpty) return;

    final existingByUrl = await fetcher.taskPersistProvider.getAccountsByUrls(
      toQueue.map((c) => c.url).toList(),
    );
    final newTasks = <TaskPersist>[];
    final newCandidates = <_SaveCandidate>[];
    final seenUrls = <String>{};

    for (final candidate in toQueue) {
      final existing = existingByUrl[candidate.url];
      if (existing != null) {
        streamController.add(
          SaveStream(
            SaveState.INQUEUE,
            candidate.illusts,
            entity: QueueRetryEntity(
              candidate.url,
              candidate.illusts,
              candidate.fileName,
              existing,
            ),
          ),
        );
        continue;
      }
      if (!seenUrls.add(candidate.url)) {
        continue;
      }
      newTasks.add(
        TaskPersist(
          userId: candidate.illusts.user.id,
          userName: candidate.illusts.user.name,
          illustId: candidate.illusts.id,
          title: candidate.illusts.title,
          sanityLevel: candidate.illusts.sanityLevel,
          fileName: candidate.fileName,
          status: 0,
          medium: candidate.illusts.imageUrls.medium,
          url: candidate.url,
        ),
      );
      newCandidates.add(candidate);
    }

    if (newTasks.isEmpty) return;
    try {
      await fetcher.taskPersistProvider.insertBatch(newTasks);
      for (final candidate in newCandidates) {
        fetcher.save(candidate.url, candidate.illusts, candidate.fileName);
      }
    } catch (e) {}
  }

  Future<void> _ensureIosPermission() async {
    if (Platform.isIOS) {
      //IOS APP STORE REVIEW
      final status = await DocumentPlugin.permissionStatus() ?? false;
      if (!status) {
        await DocumentPlugin.requestPermission();
      }
    }
  }

  Future<void> saveToGalleryWithUser(
    Uint8List uint8list,
    String userName,
    int userId,
    int sanityLevel,
    String fileName,
  ) async {
    if (Platform.isAndroid ||
        Platform.isIOS ||
        Platform.isWindows ||
        Platform.isLinux) {
      try {
        String overFileName = fileName;
        if (userSetting.singleFolder) {
          String name = userName.toLegal();
          String id = userId.toString();
          fileName = "${name}_$id/$overFileName";
        }
        if (userSetting.overSanityLevelFolder && sanityLevel > 2) {
          fileName = "sanity/$overFileName";
        }

        if (userSetting.isClearOldFormatFile)
          DocumentPlugin.save(
            uint8list,
            fileName,
            clearOld: userSetting.isClearOldFormatFile,
          );
        else
          DocumentPlugin.save(uint8list, fileName);
      } catch (e) {
        print(e);
      }
      return;
    } else {
      DocumentPlugin.save(uint8list, fileName);
    }
  }

  void uint8ListProcess(Uint8List uint8list) {
    var random = Random(DateTime.now().millisecondsSinceEpoch);
    var randomList = List<int>.generate(
      8,
      (x) => random.nextInt(9223372036854775807),
    );
    uint8list.addAll(randomList);
  }

  Future<void> saveToGallery(
    Uint8List uint8list,
    Illusts illusts,
    String fileName,
  ) async {
    saveToGalleryWithUser(
      uint8list,
      illusts.user.name,
      illusts.user.id,
      illusts.sanityLevel,
      fileName,
    );
  }

  @action
  Future<void> saveChoiceImage(Illusts illusts, List<bool> indexs) async {
    if (illusts.pageCount == 1) {
      await saveImage(illusts);
      return;
    }
    final selectedIndices = <int>[];
    for (var i = 0; i < indexs.length && i < illusts.metaPages.length; i++) {
      if (indexs[i]) {
        selectedIndices.add(i);
      }
    }
    if (selectedIndices.isEmpty) return;
    await _ensureIosPermission();
    final candidates = <_SaveCandidate>[];
    for (final i in selectedIndices) {
      final url = illusts.metaPages[i].imageUrls!.original;
      final memType = url.contains('.png') ? '.png' : '.jpg';
      final fileName = await _handleFileName(illusts, i, memType);
      candidates.add(
        _SaveCandidate(
          url: url,
          illusts: illusts,
          fileName: fileName,
          index: i,
        ),
      );
    }
    await _saveBatch(candidates);
  }

  redo(Illusts illusts, int index) async {
    saveImage(illusts, index: index, redo: true);
  }

  String main(
    int index,
    String memType,
    int id,
    String title,
    String type,
    String caption,
    String createDate,
    int pageCount,
    int width,
    int height,
    int totalView,
    int totalBookmarks,
    String userName,
    int userId,
    String tags,
  ) {
    return "${id}_p${index}_${tags.isEmpty}.$memType";
  }

  Future<String> testEvalName(
    String func,
    Illusts illust,
    int index,
    String memType,
  ) async {
    final result = await JSEvalPlugin.eval(illust, func, index, memType);
    return sanitizeSaveFileName(result) ?? "";
  }


  Future<String> _handleFileName(
    Illusts illust,
    int index,
    String memType,
  ) async {
    return buildSaveFileName(illust, index, memType);
  }

  @action
  Future<void> saveImage(
    Illusts illusts, {
    int? index,
    bool redo = false,
  }) async {
    await _ensureIosPermission();
    final candidates = <_SaveCandidate>[];
    if (illusts.pageCount == 1) {
      String url = illusts.metaSinglePage!.originalImageUrl!;
      String memType = url.contains('.png') ? '.png' : '.jpg';
      String fileName = await _handleFileName(illusts, 0, memType);
      candidates.add(
        _SaveCandidate(
          url: url,
          illusts: illusts,
          fileName: fileName,
          index: 0,
        ),
      );
    } else {
      if (index != null) {
        var url = illusts.metaPages[index].imageUrls!.original;
        String memType = url.contains('.png') ? '.png' : '.jpg';
        String fileName = await _handleFileName(illusts, index, memType);
        candidates.add(
          _SaveCandidate(
            url: url,
            illusts: illusts,
            fileName: fileName,
            index: index,
          ),
        );
      } else {
        int pageIndex = 0;
        for (var f in illusts.metaPages) {
          String url = f.imageUrls!.original;
          String memType = url.contains('.png') ? '.png' : '.jpg';
          String fileName = await _handleFileName(illusts, pageIndex, memType);
          candidates.add(
            _SaveCandidate(
              url: url,
              illusts: illusts,
              fileName: fileName,
              index: pageIndex,
            ),
          );
          pageIndex++;
        }
      }
    }
    await _saveBatch(candidates, redo: redo);
  }
}
