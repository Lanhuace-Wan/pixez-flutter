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

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/component/accessible_text_box.dart';
import 'package:pixez/fluent/page/shield/user_show_ai_setting.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/ban_user_id.dart';
import 'package:pixez/models/show_ai_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/shield/shield_page.dart' show isValidBanTagRule;

class ShieldPage extends StatefulWidget {
  @override
  _ShieldPageState createState() => _ShieldPageState();
}

class _ShieldPageState extends State<ShieldPage> {
  @override
  void initState() {
    muteStore.ensureBanAILoaded();
    muteStore.ensureBanIllustsLoaded();
    muteStore.ensureBanUserIdsLoaded();
    muteStore.ensureBanCommentsLoaded();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        final sortedBanTags = muteStore.banTags.toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
        return ScaffoldPage.scrollable(
          header: PageHeader(
            title: Text(I18n.of(context).shielding_settings),
          ),
          children: [
            ListTile(
              leading: Icon(FluentIcons.robot),
              title: Text(I18n.of(context).ai_work_display_settings),
              trailing: Icon(FluentIcons.chevron_right),
              onPressed: () async {
                try {
                  BotToast.showLoading();
                  Response response = await apiClient.getUserAISettings();
                  var showAIResponse = ShowAIResponse.fromJson(response.data);
                  Leader.push(
                    context,
                    UserShowAISetting(showAI: showAIResponse.showAI),
                    icon: Icon(FluentIcons.robot),
                    title: Text(I18n.of(context).ai_work_display_settings),
                  );
                } catch (e) {
                } finally {
                  BotToast.closeAllLoading();
                }
              },
            ),
            ListTile(
              leading: Icon(FluentIcons.hide),
              title: Text(
                I18n.of(context).make_works_with_ai_generated_flags_invisible,
              ),
              trailing: ToggleSwitch(
                checked: muteStore.banAIIllust,
                onChanged: (v) {
                  muteStore.changeBanAI(v);
                },
              ),
            ),
            const Divider(),
            ListTile(
              leading: Icon(FluentIcons.tag),
              title: Text(I18n.of(context).tag),
              trailing: PixEzFluentIconButton(
                semanticLabel: I18n.of(context).add,
                onPressed: () => _showBanTagAddDialog(context),
                icon: Icon(FluentIcons.add),
              ),
            ),
            if (sortedBanTags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: sortedBanTags
                      .map(
                        (f) => GestureDetector(
                          onLongPress: () {
                            Clipboard.setData(ClipboardData(text: f.name));
                            BotToast.showText(
                              text: I18n.of(context).copied_to_clipboard,
                            );
                          },
                          child: Button(
                            onPressed: () => deleteTag(context, f),
                            child: Text(f.name),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            const Divider(),
            ListTile(
              leading: Icon(FluentIcons.contact),
              title: Text(I18n.of(context).painter),
            ),
            if (muteStore.banUserIds.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: muteStore.banUserIds
                      .map(
                        (f) => Button(
                          onPressed: () => _deleteUserIdTag(context, f),
                          child: Text(f.name ?? ""),
                        ),
                      )
                      .toList(),
                ),
              ),
            const Divider(),
            ListTile(
              leading: Icon(FluentIcons.photo2),
              title: Text(I18n.of(context).illust),
            ),
            if (muteStore.banillusts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: muteStore.banillusts
                      .map(
                        (f) => Button(
                          onPressed: () => _deleteIllust(context, f),
                          child: Text(f.name),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        );
      },
    );
  }

  Future deleteTag(BuildContext context, BanTagPersist f) async {
    final result = await showDialog(
      context: context,
      useRootNavigator: false,
      builder: (context) {
        return ContentDialog(
          title: Text(I18n.of(context).delete),
          content: Text(I18n.of(context).delete_tag),
          actions: [
            Button(
              child: Text(I18n.of(context).cancel),
              onPressed: () {
                Navigator.pop(context);
              },
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, "OK");
              },
              child: Text(I18n.of(context).ok),
            ),
          ],
        );
      },
    );
    switch (result) {
      case "OK":
        {
          muteStore.deleteBanTag(f.id!);
        }
        break;
    }
  }

  _showBanTagAddDialog(BuildContext context) async {
    final result = await showDialog<String>(
      context: context,
      useRootNavigator: false,
      builder: (context) => const _FluentBanTagAddDialog(),
    );
    if (result != null && result.isNotEmpty) {
      muteStore.insertBanTag(BanTagPersist(name: result, translateName: ""));
    }
  }

  Future _deleteIllust(BuildContext context, BanIllustIdPersist f) async {
    final result = await showDialog(
      context: context,
      useRootNavigator: false,
      builder: (context) {
        return ContentDialog(
          title: Text(I18n.of(context).delete),
          content: Text(I18n.of(context).delete_tag),
          actions: [
            Button(
              child: Text(I18n.of(context).cancel),
              onPressed: () {
                Navigator.pop(context);
              },
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, "OK");
              },
              child: Text(I18n.of(context).ok),
            ),
          ],
        );
      },
    );
    switch (result) {
      case "OK":
        {
          muteStore.deleteBanIllusts(f.id!);
        }
        break;
    }
  }

  Future _deleteUserIdTag(BuildContext context, BanUserIdPersist f) async {
    final result = await showDialog(
      context: context,
      useRootNavigator: false,
      builder: (context) {
        return ContentDialog(
          title: Text(I18n.of(context).delete),
          content: Text(I18n.of(context).delete_tag),
          actions: [
            Button(
              child: Text(I18n.of(context).cancel),
              onPressed: () {
                Navigator.pop(context);
              },
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, "OK");
              },
              child: Text(I18n.of(context).ok),
            ),
          ],
        );
      },
    );
    switch (result) {
      case "OK":
        {
          muteStore.deleteBanUserId(f.id!);
        }
        break;
    }
  }
}

class _FluentBanTagAddDialog extends StatefulWidget {
  const _FluentBanTagAddDialog();

  @override
  State<_FluentBanTagAddDialog> createState() => _FluentBanTagAddDialogState();
}

class _FluentBanTagAddDialogState extends State<_FluentBanTagAddDialog> {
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
      announceFluentAccessibleError(
        context,
        I18n.of(context).invalid_regex_pattern,
      );
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return ContentDialog(
      title: Text(I18n.of(context).input),
      content: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(I18n.of(context).regex_example_hint),
            const SizedBox(height: 8),
            PixezFluentTextFormBox(
              controller: _controller,
              label: I18n.of(context).tag,
              placeholder: I18n.of(context).input_regexp_hint,
              autofocus: true,
              onFieldSubmitted: (_) => _submit(),
              validator: (value) {
                if (!isValidBanTagRule(value ?? '')) {
                  return I18n.of(context).invalid_regex_pattern;
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        Button(
          child: Text(I18n.of(context).cancel),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(I18n.of(context).ok),
        ),
      ],
    );
  }
}
