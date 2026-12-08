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

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/show_ai_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/shield/user_show_ai_setting.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class ShieldPage extends StatefulWidget {
  const ShieldPage({super.key});

  @override
  State<ShieldPage> createState() => _ShieldPageState();
}

class _ShieldPageState extends State<ShieldPage> {
  @override
  void initState() {
    muteStore.fetchBanAI();
    muteStore.fetchBanIllusts();
    muteStore.fetchBanUserIds();
    muteStore.fetchBanComments();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);

    return Observer(
      builder: (_) {
        final sortedBanTags = muteStore.banTags.toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        return Scaffold(
          appBar: AppBar(title: Text(l10n.shielding_settings)),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              tokens.spacingLg,
              tokens.spacingSm,
              tokens.spacingLg,
              tokens.spacingXl,
            ),
            children: <Widget>[
              Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.smart_toy_outlined),
                      title: Text(l10n.ai_work_display_settings),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        final cancel = AppFeedback.showLoading();
                        try {
                          final Response response = await apiClient
                              .getUserAISettings();
                          final showAIResponse = ShowAIResponse.fromJson(
                            response.data,
                          );
                          if (!context.mounted) return;
                          Leader.push(
                            context,
                            UserShowAISetting(showAI: showAIResponse.showAI),
                          );
                        } catch (_) {
                        } finally {
                          cancel();
                        }
                      },
                    ),
                    Divider(
                      height: 1,
                      color: Theme.of(
                        context,
                      ).colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.visibility_off_outlined),
                      title: Text(
                        l10n.make_works_with_ai_generated_flags_invisible,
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
              SizedBox(height: tokens.spacingLg),
              _buildBanSection(
                context,
                title: l10n.tag,
                icon: Icons.label_outline,
                onAdd: () => _showBanTagAddDialog(context),
                children: sortedBanTags
                    .map(
                      (f) => GestureDetector(
                        onLongPress: () {
                          HapticUtil.heavy();
                          Clipboard.setData(ClipboardData(text: f.name));
                          AppFeedback.showMessage(
                            l10n.copied_to_clipboard,
                            context: context,
                          );
                        },
                        child: InputChip(
                          label: Text(f.name),
                          onDeleted: () => deleteTag(context, f),
                          onPressed: () => deleteTag(context, f),
                        ),
                      ),
                    )
                    .toList(),
              ),
              SizedBox(height: tokens.spacingLg),
              _buildBanSection(
                context,
                title: l10n.painter,
                icon: Icons.person_outline,
                children: muteStore.banUserIds
                    .map(
                      (f) => InputChip(
                        label: Text(f.name ?? ''),
                        onDeleted: () => _deleteUserIdTag(context, f),
                        onPressed: () => _deleteUserIdTag(context, f),
                      ),
                    )
                    .toList(),
              ),
              SizedBox(height: tokens.spacingLg),
              _buildBanSection(
                context,
                title: l10n.illust,
                icon: Icons.image_outlined,
                children: muteStore.banillusts
                    .map(
                      (f) => InputChip(
                        label: Text(f.name),
                        onDeleted: () => _deleteIllust(context, f),
                        onPressed: () => _deleteIllust(context, f),
                      ),
                    )
                    .toList(),
              ),
            ],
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
    final tokens = AppTokens.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            trailing: onAdd == null
                ? null
                : IconButton(onPressed: onAdd, icon: const Icon(Icons.add)),
          ),
          if (children.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spacingLg,
                0,
                tokens.spacingLg,
                tokens.spacingLg,
              ),
              child: Wrap(
                spacing: tokens.spacingSm,
                runSpacing: tokens.spacingSm,
                children: children,
              ),
            )
          else
            SizedBox(height: tokens.spacingSm),
        ],
      ),
    );
  }

  Future<bool?> _confirmDelete(BuildContext context) {
    final l10n = I18n.of(context);
    return showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.delete),
          content: Text(l10n.delete_tag),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.cancel),
              onPressed: () => Navigator.pop(dialogContext, false),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
  }

  Future<void> deleteTag(BuildContext context, BanTagPersist f) async {
    final result = await _confirmDelete(context);
    if (result == true && f.id != null) {
      muteStore.deleteBanTag(f.id!);
    }
  }

  Future<void> _showBanTagAddDialog(BuildContext context) async {
    final controller = TextEditingController();
    final l10n = I18n.of(context);
    try {
      final result = await showDialog<String>(
        context: context,
        anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(l10n.input),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'regex example: "r\'pattern\'"',
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: l10n.input_regexp_hint,
                  ),
                  onSubmitted: (value) => Navigator.pop(dialogContext, value),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                child: Text(l10n.cancel),
                onPressed: () => Navigator.pop(dialogContext),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, controller.text),
                child: Text(l10n.ok),
              ),
            ],
          );
        },
      );
      if (result != null && result.isNotEmpty) {
        muteStore.insertBanTag(BanTagPersist(name: result, translateName: ''));
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _deleteIllust(BuildContext context, BanIllustIdPersist f) async {
    final result = await _confirmDelete(context);
    if (result == true && f.id != null) {
      muteStore.deleteBanIllusts(f.id!);
    }
  }

  Future<void> _deleteUserIdTag(
    BuildContext context,
    BanUserIdPersist f,
  ) async {
    final result = await _confirmDelete(context);
    if (result == true && f.id != null) {
      muteStore.deleteBanUserId(f.id!);
    }
  }
}
