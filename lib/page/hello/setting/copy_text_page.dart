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
import 'package:pixez/main.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class CopyTextPage extends StatefulWidget {
  const CopyTextPage({super.key});

  @override
  State<CopyTextPage> createState() => _CopyTextPageState();
}

class _CopyTextPageState extends State<CopyTextPage> {
  late TextEditingController _textEditingController;
  final badText = ['/', '\\', ':', ' '];

  @override
  void initState() {
    _textEditingController = TextEditingController(
      text: userSetting.copyInfoText,
    );
    super.initState();
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  Widget _buildActionNormalText(String text) => ActionChip(
    label: Text(text),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    onPressed: () {
      HapticUtil.selectionClick();
      final textSelection = _textEditingController.selection;
      final int start = textSelection.end == -1
          ? _textEditingController.text.length
          : textSelection.start;
      final int end = textSelection.end == -1
          ? _textEditingController.text.length
          : textSelection.end;
      final insertText = text == "_" ? "_" : text;
      _textEditingController.text = _textEditingController.text.replaceRange(
        start,
        end,
        insertText,
      );
      _textEditingController.selection = TextSelection.collapsed(
        offset: start + insertText.length,
      );
    },
  );

  Widget _buildActionText(String text) => ActionChip(
    label: Text('{$text}'),
    materialTapTargetSize: MaterialTapTargetSize.padded,
    onPressed: () {
      HapticUtil.selectionClick();
      final textSelection = _textEditingController.selection;
      final int start = textSelection.end == -1
          ? _textEditingController.text.length
          : textSelection.start;
      final int end = textSelection.end == -1
          ? _textEditingController.text.length
          : textSelection.end;
      final insertText = text == "_" ? "_" : "{$text}";
      _textEditingController.text = _textEditingController.text.replaceRange(
        start,
        end,
        insertText,
      );
      _textEditingController.selection = TextSelection.collapsed(
        offset: start + insertText.length,
      );
    },
  );

  String intialFormat =
      "title:{title}\npainter:{user_name}\nillust id:{illust_id}";

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final mediaPadding = MediaQuery.paddingOf(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.share_info_format),
        actions: <Widget>[
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: l10n.refresh,
            icon: const Icon(Icons.restart_alt_rounded),
            onPressed: () async {
              HapticUtil.light();
              _textEditingController.text = intialFormat;
              await userSetting.setCopyInfoText(intialFormat);
            },
          ),
          Padding(
            padding: EdgeInsetsDirectional.only(end: tokens.spacingMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(l10n.save),
                  onPressed: () async {
                    HapticUtil.light();
                    final text = _textEditingController.text;
                    await userSetting.setCopyInfoText(text);
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      body: AppReadableContainer(
        maxWidth: 720,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            tokens.spacingLg + mediaPadding.left,
            tokens.spacingLg,
            tokens.spacingLg + mediaPadding.right,
            tokens.spacingXl + mediaPadding.bottom,
          ),
          children: [
            Card(
              margin: EdgeInsets.zero,
              color: colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusLg),
                side: userSetting.isEInkMode
                    ? BorderSide(color: colorScheme.outlineVariant, width: 1)
                    : BorderSide.none,
              ),
              child: Padding(
                padding: EdgeInsets.all(tokens.spacingLg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _textEditingController,
                      maxLines: null,
                      minLines: 4,
                      decoration: InputDecoration(
                        labelText: l10n.share_info_format,
                      ),
                    ),
                    SizedBox(height: tokens.spacingMd),
                    Wrap(
                      spacing: tokens.spacingSm,
                      runSpacing: tokens.spacingXs,
                      children: <Widget>[
                        _buildActionText("title"),
                        _buildActionText("illust_id"),
                        _buildActionText("user_id"),
                        _buildActionText("user_name"),
                        _buildActionText("tags"),
                        _buildActionNormalText(
                          "https://www.pixiv.net/artworks/{illust_id}",
                        ),
                        _buildActionNormalText(
                          "https://www.pixiv.net/users/{user_id}",
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
