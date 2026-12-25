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

import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:mobx/mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ugoira_metadata_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez_gif/pixez_gif.dart';
import 'package:pixez/store/save_store.dart';

part 'ugoira_store.g.dart';

enum UgoiraStatus { pre, progress, play, paused }

List<String> _extractUgoiraZip(String zipPath, String outputDirPath) {
  final bytes = File(zipPath).readAsBytesSync();
  final archive = ZipDecoder().decodeBytes(bytes);
  if (archive.isEmpty) {
    throw const FormatException('Empty or invalid ugoira ZIP archive');
  }

  final outputDir = Directory(outputDirPath);
  if (!outputDir.existsSync()) {
    outputDir.createSync(recursive: true);
  }

  for (final file in archive) {
    final filename = file.name;
    if (file.isFile) {
      final data = file.content as List<int>;
      File('$outputDirPath/$filename')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data);
    } else {
      Directory('$outputDirPath/$filename').createSync(recursive: true);
    }
  }

  final entries = outputDir.listSync()
    ..sort((l, r) => l.path.compareTo(r.path));
  return entries.map((e) => e.path).toList(growable: false);
}

class UgoiraStore = _UgoiraStoreBase with _$UgoiraStore;

abstract class _UgoiraStoreBase with Store {
  final int id;

  _UgoiraStoreBase(this.id);

  @observable
  UgoiraStatus? status;
  @observable
  int count = 0;
  @observable
  int total = 1;
  @observable
  bool isEncoding = false;
  @observable
  int resetToken = 0;

  bool get isPaused => status == UgoiraStatus.paused;

  @action
  void togglePause() {
    if (status == UgoiraStatus.play) {
      status = UgoiraStatus.paused;
    } else if (status == UgoiraStatus.paused) {
      status = UgoiraStatus.play;
    }
  }

  @action
  void stop() {
    if (status == UgoiraStatus.play || status == UgoiraStatus.paused) {
      status = UgoiraStatus.paused;
      resetToken++;
    }
  }

  List<FileSystemEntity> drawPool = [];
  UgoiraMetadataResponse? ugoiraMetadataResponse;

  Future<void> export(Illusts illusts) async {
    try {
      Directory tempDir = await getTemporaryDirectory();
      String tempPath = tempDir.path;
      String fullPath = "$tempPath/${id}.zip";
      File fullPathFile = File(fullPath);
      if (await fullPathFile.exists()) {
        final data = await fullPathFile.readAsBytes();
        String zipFileName = await buildSaveFileName(illusts, 0, ".zip");
        zipFileName = applySingleFolder(illusts, zipFileName);
        if (Platform.isAndroid) {
          try {
            String? uriString = await SAFPlugin.createFile(
              zipFileName,
              "application/zip",
            );
            uriString!;
            await SAFPlugin.writeUri(uriString, data);
            BotToast.showText(text: "export success");
            return;
          } catch (e) {
            BotToast.showText(text: "export cancelled");
            return;
          }
        }
        final success = await DocumentPlugin.save(data, zipFileName);
        if (success == true) {
          BotToast.showText(text: "export success");
        } else {
          BotToast.showText(text: "export failed");
        }
      } else {
        BotToast.showText(text: "zip file not found, please download first");
      }
    } catch (e) {
      LPrinter.d(e);
      BotToast.showText(text: "export error: ${e.toString()}");
    }
  }

  @action
  Future<void> encodeGif(Illusts illusts) async {
    if (isEncoding) return;
    final frames = ugoiraMetadataResponse?.ugoiraMetadata.frames;
    if (drawPool.isEmpty || frames == null || frames.isEmpty) {
      BotToast.showText(text: "not ready");
      return;
    }
    try {
      isEncoding = true;
      final gifName = await buildSaveFileName(illusts, 0, ".gif");
      BotToast.showText(text: "[Encoding] $gifName");
      final frameDelays = frames.map((frame) => frame.delay).toList();
      final targetName = applySingleFolder(illusts, gifName);
      final files = {
        for (final file in drawPool.whereType<File>())
          file.uri.pathSegments.last: file.path,
      };
      final framePaths = [
        for (final frame in frames)
          files[frame.file] ??
              (throw FileSystemException('GIF frame not found', frame.file)),
      ];
      final tempDir = await (await getTemporaryDirectory()).createTemp('gif_');
      final gifFile = File.fromUri(tempDir.uri.resolve('encoded.gif'));
      final bool? saved;
      try {
        await encodeGifFrames(
          framePaths: framePaths,
          frameDelays: frameDelays,
          outputPath: gifFile.path,
        );
        saved = Platform.isWindows
            ? await DocumentPlugin.save(await gifFile.readAsBytes(), targetName)
            : await DocumentPlugin.saveFromPath(gifFile.path, targetName);
      } finally {
        await tempDir.delete(recursive: true);
      }
      if (saved != true) {
        BotToast.showText(text: "encode failed: could not save GIF");
        return;
      }
      BotToast.showText(text: "[GifSaved] $gifName");
      await _autoBookmarkAfterSave(illusts);
    } on PlatformException catch (e) {
      BotToast.showText(text: "encode failed: ${e.message ?? e.toString()}");
    } catch (e) {
      LPrinter.d(e);
      BotToast.showText(text: "encode failed: $e");
    } finally {
      isEncoding = false;
    }
  }

  Future<void> _autoBookmarkAfterSave(Illusts illusts) async {
    if (!userSetting.starAfterSave) return;
    final illustStore = IllustStore(illusts.id, illusts);
    if (illustStore.state != 0) return;
    final success = await illustStore.star(
      restrict: userSetting.defaultPrivateLike ? "private" : "public",
    );
    if (success && userSetting.followAfterStar) {
      await illustStore.followAfterStar();
    }
  }

  @action
  unZip() async {
    Directory tempDir = await getTemporaryDirectory();
    String tempPath = tempDir.path;
    String fullPath = "$tempPath/${id}.zip";
    String outputDirPath = "$tempPath/$id";
    File fullPathFile = File(fullPath);
    try {
      final extractedPaths = await Isolate.run(
        () => _extractUgoiraZip(fullPath, outputDirPath),
      );
      drawPool = extractedPaths.map<FileSystemEntity>(File.new).toList();
      status = UgoiraStatus.play;
    } catch (e) {
      if (await fullPathFile.exists()) {
        await fullPathFile.delete();
      }
      final extractDir = Directory(outputDirPath);
      if (await extractDir.exists()) {
        await extractDir.delete(recursive: true);
      }
      status = UgoiraStatus.pre;
    }
  }

  @action
  downloadAndUnzip() async {
    if (status == UgoiraStatus.progress) return;
    status = UgoiraStatus.progress;
    count = 0;
    total = 1;
    Directory tempDir = await getTemporaryDirectory();
    String tempPath = tempDir.path;
    String fullPath = "$tempPath/$id.zip";
    File fullPathFile = File(fullPath);
    try {
      ugoiraMetadataResponse = await apiClient.getUgoiraMetadata(id);
      String zipUrl = ugoiraMetadataResponse!.ugoiraMetadata.zipUrls.medium;
      final sourceZipUrl = PixivImageSource.resolve(
        zipUrl,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      if (!await fullPathFile.exists()) {
        var dio = Dio(
          BaseOptions(
            headers: Hoster.header(
              url: ugoiraMetadataResponse!.ugoiraMetadata.zipUrls.medium,
            ),
          ),
        );
        if (userSetting.networkMode.usesCompatibleConnection) {
          dio.httpClientAdapter = await ApiClient.createCompatibleClient();
        }
        await dio.download(
          sourceZipUrl,
          fullPath,
          onReceiveProgress: (int count, int total) {
            if (total > 0) {
              this.count = count.clamp(0, total);
              this.total = total;
            } else {
              this.count = 0;
              this.total = 1;
            }
          },
          deleteOnError: true,
        );
      }
      await unZip();
    } catch (e) {
      if (await fullPathFile.exists()) {
        await fullPathFile.delete();
      }
      final extractDir = Directory('$tempPath/$id');
      if (await extractDir.exists()) {
        await extractDir.delete(recursive: true);
      }
      status = UgoiraStatus.pre;
    }
  }
}
