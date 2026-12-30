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
import 'package:pixez/i18n.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';

class CopyTextPage extends StatefulWidget {
  const CopyTextPage({Key? key}) : super(key: key);

  @override
  State<CopyTextPage> createState() => _CopyTextPageState();
}

class _CopyTextPageState extends State<CopyTextPage> {
  late TextEditingController _textEditingController;
  final FocusNode _focusNode = FocusNode();
  final badText = ['/', '\\', ':', ' '];

  @override
  void initState() {
    _textEditingController =
        TextEditingController(text: userSetting.copyInfoText);
    super.initState();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _textEditingController.dispose();
    super.dispose();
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
  }

  _buildActionNormalText(String text) => ActionChip(
      label: Text("$text"),
      onPressed: () {
        final insertText = text == "_" ? "_" : text;
        _insertToken(insertText);
      });

  _buildActionText(String text) => ActionChip(
      label: Text("$text"),
      onPressed: () {
        final insertText = text == "_" ? "_" : "{$text}";
        _insertToken(insertText);
      });

  String intialFormat =
      "title:{title}\npainter:{user_name}\nillust id:{illust_id}";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).share_info_format),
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
                await userSetting.setCopyInfoText(intialFormat);
              }),
          PixEzIconButton(
              icon: const Icon(Icons.save),
              semanticLabel: I18n.of(context).save,
              onPressed: () async {
                final text = _textEditingController.text;
                await userSetting.setCopyInfoText(text);
                if (!mounted) return;
                Navigator.of(context).pop();
              }),
        ],
      ),
      body: Container(
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: PixezTextFormField(
              focusNode: _focusNode,
              controller: _textEditingController,
              labelText: I18n.of(context).share_info_format,
              maxLines: null,
              border: const OutlineInputBorder(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Wrap(
              spacing: 6.0,
              children: <Widget>[
                _buildActionText("title"),
                _buildActionText("illust_id"),
                _buildActionText("user_id"),
                _buildActionText("user_name"),
                _buildActionText("tags"),
                _buildActionNormalText(
                    "https://www.pixiv.net/artworks/{illust_id}"),
                _buildActionNormalText("https://www.pixiv.net/users/{user_id}"),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
