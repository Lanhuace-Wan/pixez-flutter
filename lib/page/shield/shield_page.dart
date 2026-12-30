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

import 'package:pixez/er/toaster.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/show_ai_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/shield/user_show_ai_setting.dart';
import 'package:pixez/utils/haptic_util.dart';

/// Validates a mute tag rule. Plain tag strings are valid as long as they are
/// non-empty; regex rules prefixed with `r'` must end with `'` and compile as
/// a valid non-empty [RegExp].
bool isValidBanTagRule(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  if (trimmed.startsWith("r'")) {
    if (trimmed.length <= 3 || !trimmed.endsWith("'")) {
      return false;
    }
    final pattern = trimmed.substring(2, trimmed.length - 1);
    if (pattern.isEmpty) {
      return false;
    }
    try {
      RegExp(pattern);
      return true;
    } on FormatException {
      return false;
    }
  }
  return true;
}

class ShieldPage extends StatefulWidget {
  @override
  _ShieldPageState createState() => _ShieldPageState();
}

class _ShieldPageState extends State<ShieldPage> {
  bool _isLoadingAISettings = false;

  @override
  void initState() {
    muteStore.ensureBanAILoaded();
    muteStore.ensureBanIllustsLoaded();
    muteStore.ensureBanUserIdsLoaded();
    muteStore.ensureBanCommentsLoaded();
    super.initState();
  }

  Future<void> _openAISettings() async {
    if (_isLoadingAISettings) return;
    setState(() {
      _isLoadingAISettings = true;
    });
    try {
      final Response response = await apiClient.getUserAISettings();
      final showAIResponse = ShowAIResponse.fromJson(response.data);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => UserShowAISetting(showAI: showAIResponse.showAI),
        ),
      );
    } catch (e) {
      if (mounted) {
        Toaster.showAction(
          I18n.of(context).failed,
          actionLabel: I18n.of(context).retry,
          onAction: () {
            if (mounted) {
              _openAISettings();
            }
          },
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingAISettings = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        final sortedBanTags = muteStore.banTags.toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        return Scaffold(
          appBar: AppBar(title: Text(I18n.of(context).shielding_settings)),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Card(
                  margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.smart_toy_outlined),
                        title: Text(I18n.of(context).ai_work_display_settings),
                        trailing: _isLoadingAISettings
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(Icons.chevron_right),
                        onTap: _isLoadingAISettings ? null : _openAISettings,
                      ),
                      SwitchListTile(
                        secondary: Icon(Icons.visibility_off_outlined),
                        title: Text(
                          I18n.of(
                            context,
                          ).make_works_with_ai_generated_flags_invisible,
                        ),
                        value: muteStore.banAIIllust,
                        onChanged: (v) {
                          HapticUtil.light();
                          muteStore.changeBanAI(v);
                        },
                      ),
                    ],
                  ),
                ),
                _buildBanSection(
                  context,
                  title: I18n.of(context).tag,
                  icon: Icons.label_outline,
                  onAdd: () => _showBanTagAddDialog(context),
                  children: sortedBanTags
                      .map(
                        (f) => GestureDetector(
                          onLongPress: () {
                            HapticUtil.heavy();
                            Clipboard.setData(ClipboardData(text: f.name));
                            Toaster.showText(I18n.of(context).copied_to_clipboard,
                            );
                          },
                          child: InputChip(
                            onDeleted: () => deleteTag(context, f),
                            deleteButtonTooltipMessage: I18n.of(context).delete,
                            label: Text(f.name),
                          ),
                        ),
                      )
                      .toList(),
                ),
                _buildBanSection(
                  context,
                  title: I18n.of(context).painter,
                  icon: Icons.person_outline,
                  children: muteStore.banUserIds
                      .map(
                        (f) => InputChip(
                          onDeleted: () => _deleteUserIdTag(context, f),
                          deleteButtonTooltipMessage: I18n.of(context).delete,
                          label: Text(f.name ?? ""),
                        ),
                      )
                      .toList(),
                ),
                _buildBanSection(
                  context,
                  title: I18n.of(context).illust,
                  icon: Icons.image_outlined,
                  children: muteStore.banillusts
                      .map(
                        (f) => InputChip(
                          onDeleted: () => _deleteIllust(context, f),
                          deleteButtonTooltipMessage: I18n.of(context).delete,
                          label: Text(f.name),
                        ),
                      )
                      .toList(),
                ),
                Container(height: MediaQuery.of(context).padding.bottom + 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBanSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<Widget> children,
    VoidCallback? onAdd,
  }) {
    return Card(
      margin: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            trailing: onAdd == null
                ? null
                : PixEzIconButton(
                    semanticLabel: I18n.of(context).add,
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                  ),
          ),
          if (children.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Wrap(spacing: 8.0, runSpacing: 8.0, children: children),
            )
          else
            const SizedBox(height: 8),
        ],
      ),
    );
  }

  Future deleteTag(BuildContext context, BanTagPersist f) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: I18n.of(context).delete,
      content: I18n.of(context).delete_muted_item_confirm(
        I18n.of(context).tag,
        f.name,
      ),
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      muteStore.deleteBanTag(f.id!);
    }
  }

  _showBanTagAddDialog(BuildContext context) async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => const _BanTagAddDialog(),
    );
    if (result != null && result.isNotEmpty) {
      muteStore.insertBanTag(BanTagPersist(name: result, translateName: ""));
    }
  }

  Future _deleteIllust(BuildContext context, BanIllustIdPersist f) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: I18n.of(context).delete,
      content: I18n.of(context).delete_muted_item_confirm(
        I18n.of(context).illust,
        f.name,
      ),
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      muteStore.deleteBanIllusts(f.id!);
    }
  }

  Future _deleteUserIdTag(BuildContext context, BanUserIdPersist f) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: I18n.of(context).delete,
      content: I18n.of(context).delete_muted_item_confirm(
        I18n.of(context).painter,
        f.name ?? f.userId ?? "",
      ),
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      muteStore.deleteBanUserId(f.id!);
    }
  }
}

class _BanTagAddDialog extends StatefulWidget {
  const _BanTagAddDialog();

  @override
  State<_BanTagAddDialog> createState() => _BanTagAddDialogState();
}

class _BanTagAddDialogState extends State<_BanTagAddDialog> {
  late final TextEditingController _controller;
  String? _errorText;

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
    final value = _controller.text.trim();
    if (!isValidBanTagRule(value)) {
      final message = I18n.of(context).invalid_regex_pattern;
      setState(() {
        _errorText = message;
      });
      announceAccessibleError(context, message);
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(I18n.of(context).input),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(I18n.of(context).regex_example_hint),
          const SizedBox(height: 8),
          PixezTextFormField(
            controller: _controller,
            labelText: I18n.of(context).tag,
            hintText: I18n.of(context).input_regexp_hint,
            errorText: _errorText,
            autofocus: true,
            onChanged: (_) {
              if (_errorText != null) {
                setState(() {
                  _errorText = null;
                });
              }
            },
            onFieldSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          child: Text(I18n.of(context).cancel),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        TextButton(
          onPressed: _submit,
          child: Text(I18n.of(context).ok),
        ),
      ],
    );
  }
}
