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

import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/page/directory/directory_store.dart';

/// Sanitizes user-entered folder names by stripping path separators and
/// filesystem-reserved characters.
String sanitizeFolderName(String input) {
  return input
      .replaceAll("/", "")
      .replaceAll("\\", "")
      .replaceAll(":", "")
      .replaceAll("*", "")
      .replaceAll("?", "")
      .replaceAll(">", "")
      .replaceAll("|", "")
      .replaceAll(".", "")
      .replaceAll("<", "")
      .trim();
}

class DirectoryPage extends StatefulWidget {
  final String? initPath;

  const DirectoryPage({Key? key, this.initPath}) : super(key: key);

  @override
  _DirectoryPageState createState() => _DirectoryPageState();
}

class _DirectoryPageState extends State<DirectoryPage> {
  late DirectoryStore directoryStore;
  ReactionDisposer? _checkReactionDisposer;

  @override
  void initState() {
    directoryStore = DirectoryStore();
    super.initState();
    _initMethod();
    _checkReactionDisposer = reaction((_) => directoryStore.checkSuccess, (value) {
      if (value && mounted) {
        Navigator.of(context).pop(directoryStore.path);
      }
    });
  }

  @override
  void dispose() {
    _checkReactionDisposer?.call();
    super.dispose();
  }

  Future<void> _initMethod() async {
    PermissionStatus statuses =
        await Permission.storage.request();
    if (statuses == PermissionStatus.denied) {
      Toaster.showText(I18n.of(context).permission_denied);
      Navigator.of(context).pop();
    }
    directoryStore.init(widget.initPath);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: PixEzFab.extended(
        semanticLabel: I18n.of(context).ok,
        onPressed: () async {
          if (directoryStore.path == '/storage/emulated/0') {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(I18n.of(context).select_subfolder_hint),
              ),
            );
            return;
          }
          await directoryStore.check();
        },
        label: Text(I18n.of(context).ok),
        icon: Icon(Icons.check),
      ),
      appBar: AppBar(
        title: Text(I18n.of(context).choose_directory),
        actions: <Widget>[
          PixEzIconButton(
              semanticLabel: I18n.of(context).back,
              icon: Icon(Icons.undo),
              onPressed: () {
                directoryStore.undo();
              }),
          PixEzIconButton(
              icon: Icon(Icons.create_new_folder_outlined),
              semanticLabel: I18n.of(context).create_folder,
              onPressed: () async {
                final result = await showDialog<String>(
                  context: context,
                  builder: (context) => const _CreateFolderDialog(),
                );
                if (result != null) {
                  final folderName = sanitizeFolderName(result);
                  if (folderName.isEmpty) {
                    return;
                  }
                  Directory directory =
                      Directory('${directoryStore.path}/$folderName');
                  if (!await directory.exists()) {
                    await directory.create(recursive: true);
                    await directoryStore.enterFolder(directory);
                  }
                }
              })
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.max,
        children: <Widget>[
          Observer(builder: (_) {
            return ListTile(
              title: Text(directoryStore.path ?? ""),
            );
          }),
          ListTile(
            leading: Icon(Icons.arrow_upward),
            title: Text("..."),
            onTap: () {
              directoryStore.backFolder();
            },
          ),
          Expanded(
            child: Observer(builder: (_) {
              final list = directoryStore.list;
              list.sort((a, b) => a.path.compareTo(b.path));
              if (list.isNotEmpty)
                return Container(
                    child: ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (context, index) {
                          FileSystemEntity fileSystemEntity = list[index];
                          return Visibility(
                            visible: !(fileSystemEntity.path
                                    .split("/")
                                    .last
                                    .startsWith(".")),
                            child: ListTile(
                              leading: fileSystemEntity is Directory
                                  ? Icon(Icons.folder)
                                  : Icon(Icons.attach_file),
                              title:
                                  Text(fileSystemEntity.path.split("/").last),
                              onTap: () {
                                if (fileSystemEntity is Directory) {
                                  directoryStore.enterFolder(fileSystemEntity);
                                }
                              },
                            ),
                          );
                        }));
              else
                return Container();
            }),
          ),
        ],
      ),
    );
  }
}

class _CreateFolderDialog extends StatefulWidget {
  const _CreateFolderDialog();

  @override
  State<_CreateFolderDialog> createState() => _CreateFolderDialogState();
}

class _CreateFolderDialogState extends State<_CreateFolderDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      announceAccessibleError(context, I18n.of(context).folder_name_required);
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(I18n.of(context).create_folder),
      content: Form(
        key: _formKey,
        child: PixezTextFormField(
          controller: _controller,
          labelText: I18n.of(context).folder_name,
          autofocus: true,
          onFieldSubmitted: (_) => _submit(),
          validator: (value) {
            if (sanitizeFolderName(value ?? '').isEmpty) {
              return I18n.of(context).folder_name_required;
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          child: Text(I18n.of(context).cancel),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        TextButton(
          child: Text(I18n.of(context).ok),
          onPressed: _submit,
        ),
      ],
    );
  }
}
