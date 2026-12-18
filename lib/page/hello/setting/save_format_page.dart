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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class SaveFormatPage extends StatefulWidget {
  const SaveFormatPage({super.key});

  @override
  State<SaveFormatPage> createState() => _SaveFormatPageState();
}

class _SaveFormatPageState extends State<SaveFormatPage> {
  late TextEditingController _textEditingController;
  final badText = const ['/', '\\', ':', ' '];
  static const String _initialFormat = '{illust_id}_p{part}';

  @override
  void initState() {
    _textEditingController = TextEditingController(text: userSetting.format);
    super.initState();
    _textEditingController.addListener(() {
      bool needBack = false;
      String beforeText = _textEditingController.text;
      for (final element in badText) {
        if (_textEditingController.text.contains(element)) {
          needBack = true;
          beforeText = beforeText.replaceAll(element, '');
        }
      }
      if (needBack) {
        AppFeedback.showError('illegal text');
        _textEditingController.text = beforeText;
      }
    });
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  Widget _buildActionText(String text) => ActionChip(
    label: Text(text),
    onPressed: () {
      if (_textEditingController.selection.end == -1) return;
      String insertText = '{$text}';
      if (text == '_') insertText = '_';
      final textSelection = _textEditingController.selection;
      _textEditingController.text = _textEditingController.text.replaceRange(
        textSelection.start,
        textSelection.end,
        insertText,
      );
      _textEditingController.selection = textSelection.copyWith(
        baseOffset: textSelection.start + insertText.length,
        extentOffset: textSelection.start + insertText.length,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final mediaPadding = MediaQuery.paddingOf(context);

    final placeholders = <(String, String)>[
      ('{illust_id}', l10n.illust_id),
      ('{title}', l10n.title),
      ('{user_id}', l10n.painter_id),
      ('{user_name}', l10n.painter_name),
      ('{part}', l10n.which_part),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.save_format),
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l10n.refresh,
            onPressed: () async {
              _textEditingController.text = _initialFormat;
              await userSetting.setFormat(_initialFormat);
            },
          ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: l10n.save,
            onPressed: () {
              bool needBack = false;
              for (final element in badText) {
                if (_textEditingController.text.contains(element)) {
                  needBack = true;
                }
              }
              if (!_textEditingController.text.contains('{part}')) {
                AppFeedback.showError(
                  l10n.save_format_lose_part_warning('{part}'),
                  context: context,
                );
                return;
              }
              if (_textEditingController.text.isNotEmpty && !needBack) {
                Navigator.of(context).pop(_textEditingController.text);
              }
            },
          ),
        ],
      ),
      body: AppReadableContainer(
        maxWidth: 720.0,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            tokens.spacingLg + mediaPadding.left,
            tokens.spacingLg,
            tokens.spacingLg + mediaPadding.right,
            tokens.spacingLg + mediaPadding.bottom,
          ),
          children: [
          TextField(
            controller: _textEditingController,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Input File Name Format',
              labelText: 'File Name Format',
            ),
          ),
          SizedBox(height: tokens.spacingMd),
          Wrap(
            spacing: tokens.spacingSm,
            runSpacing: tokens.spacingXs,
            children: <Widget>[
              _buildActionText('title'),
              _buildActionText('_'),
              _buildActionText('part'),
              _buildActionText('illust_id'),
              _buildActionText('user_id'),
              _buildActionText('user_name'),
            ],
          ),
          SizedBox(height: tokens.spacingMd),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Observer(
              builder: (_) {
                return SwitchListTile(
                  title: Text(l10n.clear_old_format_file),
                  subtitle: Text(l10n.clear_old_format_file_message),
                  onChanged: (bool value) {
                    HapticUtil.light();
                    userSetting.setIsClearnOldFormatFile(value);
                  },
                  value: userSetting.isClearOldFormatFile,
                );
              },
            ),
          ),
          AppSectionHeader(
            title: l10n.format,
            padding: EdgeInsets.fromLTRB(
              tokens.spacingXs,
              tokens.spacingLg,
              tokens.spacingXs,
              tokens.spacingSm,
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < placeholders.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ListTile(
                    dense: true,
                    title: Text(
                      placeholders[i].$1,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFamily: 'monospace',
                        color: colorScheme.primary,
                      ),
                    ),
                    trailing: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        placeholders[i].$2,
                        textAlign: TextAlign.end,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}
