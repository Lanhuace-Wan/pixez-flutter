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

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:mobx/mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/prefer.dart';

part 'directory_store.g.dart';

class DirectoryStore = _DirectoryStoreBase with _$DirectoryStore;

abstract class _DirectoryStoreBase with Store {
  @observable
  String? path;
  @observable
  bool checkSuccess = false;

  @observable
  ObservableList<FileSystemEntity> list = ObservableList();

  int _requestId = 0;

  @visibleForTesting
  String defaultPicturesPath = "/storage/emulated/0/Pictures";

  @action
  Future<void> enterFolder(Directory fileSystemEntity) async {
    final requestId = ++_requestId;
    try {
      path = fileSystemEntity.path;
      final entities = await fileSystemEntity.list().toList();
      if (requestId != _requestId) return;
      list = ObservableList.of(entities);
    } on Exception catch (e) {
      if (requestId != _requestId) return;
      print('Exception details:\n $e');
      BotToast.showText(text: e.toString());
    } catch (e, s) {
      if (requestId != _requestId) return;
      print('Exception details:\n $e');
      print('Stack trace:\n $s');
      BotToast.showText(text: s.toString());
    }
  }

  @action
  Future<void> undo() async {
    final requestId = ++_requestId;
    final targetPath = defaultPicturesPath;
    path = targetPath;
    final entities = await Directory(targetPath).list().toList();
    if (requestId != _requestId) return;
    list = ObservableList.of(entities);
  }

  @action
  Future<void> check() async {
    if (!path!.contains("/storage/emulated/0")) {
      return;
    }
    await Prefer.setString("store_path", path!);
    checkSuccess = true;
  }

  @action
  Future<void> backFolder() async {
    int? requestId;
    try {
      final fileSystemEntity = Directory(path!).parent;
      if (!fileSystemEntity.path.contains("/storage/emulated/0")) {
        return;
      }
      requestId = ++_requestId;
      path = fileSystemEntity.path;
      final entities = await fileSystemEntity.list().toList();
      if (requestId != _requestId) return;
      list = ObservableList.of(entities);
    } on Exception catch (e) {
      if (requestId != null && requestId != _requestId) return;
      print('Exception details:\n $e');
      BotToast.showText(text: e.toString());
    } catch (e, s) {
      if (requestId != null && requestId != _requestId) return;
      print('Exception details:\n $e');
      print('Stack trace:\n $s');
      BotToast.showText(text: s.toString());
    }
  }

  @action
  setPath(String result) {
    _requestId++;
    path = result;
  }

  @action
  Future<void> init(String? initPath) async {
    final requestId = ++_requestId;
    try {
      final targetPath = initPath ??
          Prefer.getString("store_path") ??
          (await getExternalStorageDirectory())!.path; //绝了
      if (requestId != _requestId) return;
      path = targetPath;
      final directory = Directory(targetPath);
      if (!await directory.exists()) {
        await directory.create();
      }
      if (requestId != _requestId) return;
      final entities = await directory.list().toList();
      if (requestId != _requestId) return;
      list = ObservableList.of(entities);
    } on Exception catch (e) {
      if (requestId != _requestId) return;
      print('Exception details:\n $e');
      BotToast.showText(text: e.toString());
    } catch (e, s) {
      if (requestId != _requestId) return;
      print('Exception details:\n $e');
      print('Stack trace:\n $s');
      BotToast.showText(text: s.toString());
    }
  }
}
