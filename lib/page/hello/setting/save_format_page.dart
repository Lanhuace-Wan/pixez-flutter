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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/utils/haptic_util.dart';

class SaveFormatPage extends StatefulWidget {
  @override
  _SaveFormatPageState createState() => _SaveFormatPageState();
}

class _SaveFormatPageState extends State<SaveFormatPage> {
  late TextEditingController _textEditingController;
  final FocusNode _focusNode = FocusNode();
  final badText = ['/', '\\', ':', ' '];
  String? _errorText;

  @override
  void initState() {
    _textEditingController = TextEditingController(text: userSetting.format);
    super.initState();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _textEditingController.dispose();
    super.dispose();
  }

  String? _validateText(BuildContext context, String text) {
    if (text.isEmpty) {
      return I18n.of(context).save_format_empty_error;
    }
    if (badText.any((element) => text.contains(element))) {
      return I18n.of(context).save_format_illegal_char_error;
    }
    if (!text.contains('{part}')) {
      return I18n.of(context).save_format_lose_part_warning('{part}');
    }
    return null;
  }

  void _insertToken(String insertText) {
    final currentText = _textEditingController.text;
    final selection = _textEditingController.selection;
    final hasValidSelection =
        selection.isValid && selection.start >= 0 && selection.end >= 0;
    final start = hasValidSelection ? selection.start : currentText.length;
    final end = hasValidSelection ? selection.end : currentText.length;
    final newText = currentText.replaceRange(start, end, insertText);
    final newOffset = start + insertText.length;
    _textEditingController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newOffset),
    );
    _focusNode.requestFocus();
    setState(() {
      _errorText = _validateText(context, newText);
    });
  }

  _buildActionText(String text) => ActionChip(
      label: Text("$text"),
      onPressed: () {
        final insertText = text == "_" ? "_" : "{$text}";
        _insertToken(insertText);
      });
  String intialFormat = "{illust_id}_p{part}";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).save_format),
        actions: <Widget>[
          PixEzIconButton(
              icon: const Icon(Icons.refresh),
              semanticLabel: I18n.of(context).reset_to_default,
              onPressed: () async {
                _textEditingController.value = TextEditingValue(
                  text: intialFormat,
                  selection: TextSelection.collapsed(
                    offset: intialFormat.length,
                  ),
                );
                setState(() {
                  _errorText = null;
                });
                await userSetting.setFormat(intialFormat);
              }),
          PixEzIconButton(
              icon: const Icon(Icons.save),
              semanticLabel: I18n.of(context).save,
              onPressed: () {
                final text = _textEditingController.text;
                final error = _validateText(context, text);
                if (error != null) {
                  setState(() {
                    _errorText = error;
                  });
                  return;
                }
                Navigator.of(context).pop(text);
              }),
        ],
      ),
      body: Container(
        child: ListView(children: [
          // ListTile(
          //   onTap: () {
          //     Leader.push(context, SaveEvalPage());
          //   },
          //   title: Text("EVAL"),
          //   subtitle: Text("Eval"),
          // ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
                focusNode: _focusNode,
                controller: _textEditingController,
                onChanged: (value) {
                  setState(() {
                    _errorText = _validateText(context, value);
                  });
                },
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  hintText: I18n.of(context).input_file_name_format,
                  labelText: I18n.of(context).file_name_format,
                  errorText: _errorText,
                  errorMaxLines: 3,
                )),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Wrap(
              spacing: 4.0,
              children: <Widget>[
                _buildActionText("title"),
                _buildActionText("_"),
                _buildActionText("part"),
                _buildActionText("illust_id"),
                _buildActionText("user_id"),
                _buildActionText("user_name"),
              ],
            ),
          ),
          Observer(builder: (_) {
            return SwitchListTile(
              title: Text(I18n.of(context).clear_old_format_file),
              subtitle: Text(I18n.of(context).clear_old_format_file_message),
              onChanged: (bool value) {
                HapticUtil.light();
                userSetting.setIsClearnOldFormatFile(value);
              },
              value: userSetting.isClearOldFormatFile,
            );
          }),
          DataTable(
            columns: <DataColumn>[
              DataColumn(label: Text(I18n.of(context).format_table_name)),
              DataColumn(label: Text(I18n.of(context).format_table_result)),
            ],
            rows: <DataRow>[
              DataRow(cells: [
                DataCell(Text('{illust_id}')),
                DataCell(Text(I18n.of(context).illust_id)),
              ]),
              DataRow(cells: [
                DataCell(Text('{title}')),
                DataCell(Text(I18n.of(context).title)),
              ]),
              DataRow(cells: [
                DataCell(Text('{user_id}')),
                DataCell(Text(I18n.of(context).painter_id)),
              ]),
              DataRow(cells: [
                DataCell(Text('{user_name}')),
                DataCell(Text(I18n.of(context).painter_name)),
              ]),
              DataRow(cells: [
                DataCell(Text('{part}')),
                DataCell(Text(I18n.of(context).which_part)),
              ]),
            ],
          )
        ]),
      ),
    );
  }
}
