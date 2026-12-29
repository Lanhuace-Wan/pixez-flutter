/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:async';
import 'dart:io';

import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:dio_compatibility_layer/dio_compatibility_layer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path/path.dart' as p;
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/store/save_path_utils.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:quiver/collection.dart';
import 'package:rhttp/rhttp.dart' as r;

enum IsoTaskState { INIT, APPEND, PROGRESS, ERROR, COMPLETE, RELOAD }

enum FetcherChangeType { progress, structural }

class IsoContactBean {
  final IsoTaskState state;
  final dynamic data;

  IsoContactBean({required this.state, required this.data});
}

class IsoProgressBean {
  final int min, total;
  final String url;

  IsoProgressBean({required this.min, required this.total, required this.url});
}

class TaskBean {
  String? url;
  Illusts? illusts;
  String? fileName;
  String? savePath;
  String? validatedSavePath;
  String? source;
  String? host;
  NetworkMode? networkMode;
  String? proxyUrl;

  TaskBean({
    required this.url,
    required this.illusts,
    required this.fileName,
    required this.savePath,
    this.validatedSavePath,
    this.networkMode,
    this.proxyUrl,
    this.host,
    this.source,
  });
}

class NetworkReloadMessage {
  final NetworkMode networkMode;
  final String? source;
  final String? proxyUrl;

  NetworkReloadMessage({
    required this.networkMode,
    required this.source,
    required this.proxyUrl,
  });
}

class Fetcher with ChangeNotifier {
  static const Duration progressThrottleDuration = Duration(milliseconds: 200);

  BuildContext? context;
  List<TaskBean> queue = [];
  ReceivePort receivePort = ReceivePort();
  SendPort? sendPortToChild;
  Isolate? isolate;
  TaskPersistProvider taskPersistProvider = TaskPersistProvider();
  LruMap<String, JobEntity> jobMaps = LruMap();
  final Map<String, String> _canonicalBaseCache = {};

  FetcherChangeType _lastChangeType = FetcherChangeType.structural;
  Timer? _progressThrottleTimer;
  bool _hasPendingProgressNotification = false;

  FetcherChangeType get lastChangeType => _lastChangeType;

  @visibleForTesting
  bool get hasPendingProgressTimer => _progressThrottleTimer != null;

  Fetcher() {}

  void _cancelProgressThrottleTimer() {
    _progressThrottleTimer?.cancel();
    _progressThrottleTimer = null;
    _hasPendingProgressNotification = false;
  }

  void _notifyStructural() {
    _cancelProgressThrottleTimer();
    _lastChangeType = FetcherChangeType.structural;
    notifyListeners();
  }

  void _notifyProgress() {
    if (_progressThrottleTimer == null) {
      _lastChangeType = FetcherChangeType.progress;
      notifyListeners();
      _progressThrottleTimer = Timer(
        progressThrottleDuration,
        _onProgressThrottleElapsed,
      );
    } else {
      _hasPendingProgressNotification = true;
    }
  }

  void _onProgressThrottleElapsed() {
    _progressThrottleTimer = null;
    if (_hasPendingProgressNotification) {
      _hasPendingProgressNotification = false;
      _lastChangeType = FetcherChangeType.progress;
      notifyListeners();
      _progressThrottleTimer = Timer(
        progressThrottleDuration,
        _onProgressThrottleElapsed,
      );
    }
  }

  void notifyStateChanged() {
    _notifyStructural();
  }

  void removeJob(String url) {
    urlPool.remove(url);
    jobMaps.remove(url);
    queue.removeWhere((element) => element.url == url);
    _notifyStructural();
  }

  void removeJobs(Iterable<String> urls) {
    final urlSet = urls is Set<String> ? urls : urls.toSet();
    if (urlSet.isEmpty) return;
    urlPool.removeAll(urlSet);
    for (final url in urlSet) {
      jobMaps.remove(url);
    }
    queue.removeWhere((element) => urlSet.contains(element.url));
    _notifyStructural();
  }

  void _handleIsolateMessage(IsoContactBean isoContactBean) {
    switch (isoContactBean.state) {
      case IsoTaskState.INIT:
        sendPortToChild = isoContactBean.data;
        break;
      case IsoTaskState.PROGRESS:
        IsoProgressBean isoProgressBean = isoContactBean.data;
        var job = jobMaps[isoProgressBean.url];
        if (job != null) {
          job
            ..min = isoProgressBean.min
            ..status = 1
            ..max = isoProgressBean.total;
        } else {
          jobMaps[isoProgressBean.url] = JobEntity()
            ..status = 1
            ..min = isoProgressBean.min
            ..max = isoProgressBean.total;
        }
        _notifyProgress();
        break;
      case IsoTaskState.COMPLETE:
        TaskBean taskBean = isoContactBean.data;
        urlPool.remove(taskBean.url);
        if (queue.isNotEmpty) {
          queue.removeWhere((element) => element.url == taskBean.url);
          LPrinter.d("c ${queue.length}");
        }
        jobMaps.remove(taskBean.url);
        _dispatchNextJob();
        _notifyStructural();
        _complete(
          taskBean.url!,
          taskBean.savePath!,
          taskBean.fileName!,
          taskBean.illusts!,
          validatedSavePath: taskBean.validatedSavePath,
        );
        break;
      case IsoTaskState.ERROR:
        TaskBean taskBean = isoContactBean.data;
        urlPool.remove(taskBean.url);
        if (queue.isNotEmpty) {
          queue.removeWhere((element) => element.url == taskBean.url);
          LPrinter.d("c ${queue.length}");
        }
        jobMaps.remove(taskBean.url);
        _dispatchNextJob();
        _notifyStructural();
        _errorD(taskBean.url!);
        break;
      default:
        break;
    }
  }

  start(String pictureSource) async {
    if (receivePort.isBroadcast) return;
    await taskPersistProvider.open();
    LPrinter.d("Fetcher start");
    receivePort.listen((message) {
      try {
        IsoContactBean isoContactBean = message;
        _handleIsolateMessage(isoContactBean);
      } catch (e) {}
    });
    isolate = await Isolate.spawn(
      entryPoint,
      SendMessage(
        receivePort.sendPort,
        pictureSource,
        userSetting.networkMode,
        userSetting.proxyUrl,
        RootIsolateToken.instance!,
      ),
      debugName: 'childIsolate',
    );
  }

  save(String url, Illusts illusts, String fileName) async {
    LPrinter.d(sendPortToChild.toString() + url);
    var taskBean = TaskBean(
      url: url,
      illusts: illusts,
      fileName: fileName,
      networkMode: userSetting.networkMode,
      proxyUrl: userSetting.proxyUrl,
      source: userSetting.pictureSource,
      host: splashStore.host,
      savePath: (await getTemporaryDirectory()).path,
    );
    queue.add(taskBean);
    _dispatchNextJob();
    _notifyStructural();
  }

  Set<String> urlPool = <String>{};

  bool _dispatchNextJob() {
    if (queue.isNotEmpty && urlPool.length < userSetting.maxRunningTask) {
      TaskBean? first = null;
      for (var i in queue) {
        if (!urlPool.contains(i.url)) {
          first = i;
          break;
        }
      }
      if (first == null) return false;
      first.networkMode = userSetting.networkMode;
      first.proxyUrl = userSetting.proxyUrl;
      first.source = userSetting.pictureSource;
      first.host = splashStore.host;
      IsoContactBean isoContactBean = IsoContactBean(
        state: IsoTaskState.APPEND,
        data: first,
      );
      sendPortToChild?.send(isoContactBean);
      if (first.url != null) urlPool.add(first.url!);
      return true;
    }
    return false;
  }

  nextJob() {
    if (_dispatchNextJob()) {
      _notifyStructural();
    }
  }

  void stop() {
    _cancelProgressThrottleTimer();
    isolate?.kill(priority: Isolate.immediate);
  }

  @override
  void dispose() {
    _cancelProgressThrottleTimer();
    super.dispose();
  }

  void reloadNetwork() {
    sendPortToChild?.send(
      IsoContactBean(
        state: IsoTaskState.RELOAD,
        data: NetworkReloadMessage(
          networkMode: userSetting.networkMode,
          source: userSetting.pictureSource,
          proxyUrl: userSetting.proxyUrl,
        ),
      ),
    );
  }

  Future<String?> _getCanonicalBaseDir(String baseDir) async {
    if (baseDir.isEmpty || baseDir.contains('\x00')) {
      return null;
    }
    final cached = _canonicalBaseCache[baseDir];
    if (cached != null) {
      return cached;
    }
    final canonical = await canonicalizeBaseDirAsync(baseDir);
    if (canonical != null) {
      _canonicalBaseCache[baseDir] = canonical;
    }
    return canonical;
  }

  Future<void> _complete(
    String url,
    String savePath,
    String fileName,
    Illusts illusts, {
    String? validatedSavePath,
  }) async {
    final canonicalBase = await _getCanonicalBaseDir(savePath);
    String? safeFilePath;
    if (validatedSavePath != null) {
      if (canonicalBase != null &&
          validatedSavePath.isNotEmpty &&
          !validatedSavePath.contains('\x00') &&
          p.isAbsolute(validatedSavePath)) {
        final normalizedValidated = p.normalize(validatedSavePath);
        if (normalizedValidated != canonicalBase &&
            p.isWithin(canonicalBase, normalizedValidated)) {
          safeFilePath = normalizedValidated;
        }
      }
    } else if (canonicalBase != null) {
      safeFilePath = await resolveSafeDestinationPathAsync(
        savePath,
        fileName,
        canonicalBaseDir: canonicalBase,
      );
    }
    if (safeFilePath == null) {
      await _errorD(url);
      return;
    }
    final updated = await taskPersistProvider.updateStatusByUrl(url, 2);
    if (updated == 0) return;
    File file = File(safeFilePath);
    final uint8list = await file.readAsBytes();
    await saveStore.saveToGallery(uint8list, illusts, fileName);
    Toaster.downloadOk("${illusts.title} ${I18n.of(context!).saved}");
    var job = jobMaps[url];
    if (job != null) {
      job.status = 2;
    } else {
      jobMaps[url] = JobEntity()
        ..status = 2
        ..min = 1
        ..max = 1;
    }
    _notifyStructural();
  }

  Future<void> _errorD(String url) async {
    final updated = await taskPersistProvider.updateStatusByUrl(url, 3);
    if (updated == 0) return;
    HapticUtil.error();
    var job = jobMaps[url];
    if (job != null) {
      job.status = 3;
    } else {
      jobMaps[url] = JobEntity()
        ..status = 3
        ..min = 1
        ..max = 1;
    }
    _notifyStructural();
  }

  @visibleForTesting
  void handleMessageForTesting(IsoContactBean isoContactBean) =>
      _handleIsolateMessage(isoContactBean);

  @visibleForTesting
  Future<void> completeForTesting(
    String url,
    String savePath,
    String fileName,
    Illusts illusts, {
    String? validatedSavePath,
  }) => _complete(
    url,
    savePath,
    fileName,
    illusts,
    validatedSavePath: validatedSavePath,
  );

  @visibleForTesting
  Future<void> errorForTesting(String url) => _errorD(url);
}

class SendMessage {
  final SendPort sendPort;
  final String pictureSource;
  final NetworkMode networkMode;
  final String? proxyUrl;
  final RootIsolateToken rootIsolateToken;

  SendMessage(
    this.sendPort,
    this.pictureSource,
    this.networkMode,
    this.proxyUrl,
    this.rootIsolateToken,
  );
}

entryPoint(SendMessage message) async {
  String pictureSource = message.pictureSource;
  var currentPictureSource = pictureSource;
  var currentNetworkMode = message.networkMode;
  var currentProxyUrl = message.proxyUrl;
  RootIsolateToken rootIsolateToken = message.rootIsolateToken;
  SendPort sendPort = message.sendPort;
  LPrinter.d("entryPoint ====== $pictureSource");
  BackgroundIsolateBinaryMessenger.ensureInitialized(rootIsolateToken);
  await r.Rhttp.init();
  await Hoster.initMap();
  Hoster.dnsQueryFetcher();
  final dio = Dio();
  final client = await r.RhttpCompatibleClient.createSync(
    settings: PixezNetworkSettings.forImages(
      currentPictureSource,
      currentNetworkMode,
      proxyUrl: currentProxyUrl,
    ),
  );
  dio.interceptors.add(
    PixivImageSourceInterceptor(
      networkMode: () => currentNetworkMode,
      pictureSource: () => currentPictureSource,
    ),
  );
  dio.httpClientAdapter = ConversionLayerAdapter(client);
  PixivCacheManager.initialize(dio);
  ReceivePort receivePort = ReceivePort();
  final canonicalBaseCache = <String, String>{};

  Future<String?> getCanonicalBaseDir(String baseDir) async {
    if (baseDir.isEmpty || baseDir.contains('\x00')) {
      return null;
    }
    final cached = canonicalBaseCache[baseDir];
    if (cached != null) {
      return cached;
    }
    final canonical = await canonicalizeBaseDirAsync(baseDir);
    if (canonical != null) {
      canonicalBaseCache[baseDir] = canonical;
    }
    return canonical;
  }

  sendPort.send(
    IsoContactBean(state: IsoTaskState.INIT, data: receivePort.sendPort),
  );

  receivePort.listen((message) async {
    try {
      IsoContactBean isoContactBean = message;
      if (isoContactBean.state == IsoTaskState.RELOAD) {
        final reload = isoContactBean.data as NetworkReloadMessage;
        currentNetworkMode = reload.networkMode;
        currentPictureSource = reload.source ?? PixezNetworkSettings.imageHost;
        currentProxyUrl = reload.proxyUrl;
        final newClient = await r.RhttpCompatibleClient.createSync(
          settings: PixezNetworkSettings.forImages(
            currentPictureSource,
            currentNetworkMode,
            proxyUrl: currentProxyUrl,
          ),
        );
        dio.httpClientAdapter = ConversionLayerAdapter(newClient);
        return;
      }
      TaskBean taskBean = isoContactBean.data;
      switch (isoContactBean.state) {
        case IsoTaskState.ERROR:
          break;
        case IsoTaskState.APPEND:
          try {
            currentPictureSource = taskBean.source ?? pictureSource;
            currentNetworkMode = taskBean.networkMode ?? message.networkMode;
            currentProxyUrl = taskBean.proxyUrl;
            print("========taskBean.savePath: ${taskBean.savePath}");
            final baseDir = taskBean.savePath ?? '';
            final fileName = taskBean.fileName ?? '';
            final canonicalBase = await getCanonicalBaseDir(baseDir);
            final validatedSavePath = canonicalBase == null
                ? null
                : await resolveSafeDestinationPathAsync(
                    baseDir,
                    fileName,
                    canonicalBaseDir: canonicalBase,
                  );
            if (validatedSavePath == null) {
              throw FormatException(
                'Refusing to save outside cache directory: "$fileName"',
              );
            }
            await for (final response in pixivCacheManager!.getFileStream(
              taskBean.url!,
              headers: {
                "referer": "https://app-api.pixiv.net/",
                "User-Agent": "PixivIOSApp/5.8.0",
              },
              withProgress: true,
            )) {
              if (response is DownloadProgress) {
                sendPort.send(
                  IsoContactBean(
                    state: IsoTaskState.PROGRESS,
                    data: IsoProgressBean(
                      min: response.downloaded,
                      total: response.totalSize ?? 1,
                      url: taskBean.url!,
                    ),
                  ),
                );
              } else if (response is FileInfo) {
                File file = File(validatedSavePath);
                await file.parent.create(recursive: true);
                await response.file.copy(file.path);
                taskBean.validatedSavePath = validatedSavePath;
                sendPort.send(
                  IsoContactBean(state: IsoTaskState.COMPLETE, data: taskBean),
                );
              }
            }
          } catch (e) {
            LPrinter.d("fetcher=======");
            LPrinter.d(e);
            sendPort.send(
              IsoContactBean(state: IsoTaskState.ERROR, data: taskBean),
            );
          }
          break;
        default:
          break;
      }
    } catch (e) {
      LPrinter.d(e);
    }
  });
}
