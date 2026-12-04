/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:device_info_plus/device_info_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:url_launcher/url_launcher_string.dart';

import 'directory_page.dart';

Future<dynamic> showPathDialog(BuildContext context, {bool isFirst = false}) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => SaveModeChoicePage(isFirst: isFirst),
    ),
  );
}

class SaveModeChoicePage extends StatefulWidget {
  final bool isFirst;

  const SaveModeChoicePage({super.key, required this.isFirst});

  @override
  State<SaveModeChoicePage> createState() => _SaveModeChoicePageState();
}

class _SaveModeChoicePageState extends State<SaveModeChoicePage> {
  int _groupValue = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final bool isLegacyMode = _groupValue == 2;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l10n.save_path),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: l10n.what_is_saf,
            onPressed: () {
              final url =
                  Constants.isGooglePlay ||
                      userSetting.networkMode == NetworkMode.standard
                  ? 'https://developer.android.com/training/data-storage/shared/documents-files'
                  : 'https://developer.android.google.cn/training/data-storage/shared/documents-files';
              launchUrlString(url);
              Navigator.of(context).pop();
            },
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: l10n.cancel,
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        backgroundColor: isLegacyMode
            ? colorScheme.errorContainer
            : colorScheme.primaryContainer,
        foregroundColor: isLegacyMode
            ? colorScheme.onErrorContainer
            : colorScheme.onPrimaryContainer,
        icon: const Icon(Icons.next_plan_outlined),
        onPressed: () async => _onPress(context),
        label: Text(l10n.start),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spacingLg,
                tokens.spacingSm,
                tokens.spacingLg,
                tokens.spacingMd,
              ),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  selected: <int>{_groupValue},
                  onSelectionChanged: (Set<int> selection) {
                    if (selection.isEmpty) return;
                    setState(() {
                      _groupValue = selection.first;
                    });
                  },
                  segments: <ButtonSegment<int>>[
                    const ButtonSegment<int>(
                      value: 0,
                      label: Text(
                        'Media',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const ButtonSegment<int>(
                      value: 1,
                      label: Text(
                        'SAF',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment<int>(
                      value: 2,
                      label: Text(
                        l10n.old_way,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _buildModeContent(context, theme, colorScheme, tokens),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeContent(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    AppTokens tokens,
  ) {
    if (_groupValue == 0) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          tokens.spacingLg,
          tokens.spacingSm,
          tokens.spacingLg,
          96,
        ),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.all(tokens.spacingLg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('MediaStore', style: theme.textTheme.titleMedium),
                  SizedBox(height: tokens.spacingSm),
                  Text(
                    I18n.of(context).media_hint,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (_groupValue == 1) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          tokens.spacingLg,
          tokens.spacingSm,
          tokens.spacingLg,
          96,
        ),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.all(tokens.spacingLg),
              child: Text(
                I18n.of(context).saf_hint,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          SizedBox(height: tokens.spacingMd),
          Text(
            '${I18n.of(context).step} 1',
            style: theme.textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
            ),
          ),
          SizedBox(height: tokens.spacingSm),
          ClipRRect(
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            child: Image.asset('assets/images/step1.png', fit: BoxFit.fitWidth),
          ),
          SizedBox(height: tokens.spacingMd),
          Text(
            '${I18n.of(context).step} 2',
            style: theme.textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
            ),
          ),
          SizedBox(height: tokens.spacingSm),
          ClipRRect(
            borderRadius: BorderRadius.circular(tokens.radiusMd),
            child: Image.asset('assets/images/step2.png', fit: BoxFit.fitWidth),
          ),
        ],
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingSm,
        tokens.spacingLg,
        96,
      ),
      children: [
        Card(
          margin: EdgeInsets.zero,
          color: colorScheme.errorContainer,
          child: Padding(
            padding: EdgeInsets.all(tokens.spacingLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  I18n.of(context).old_way_message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onErrorContainer,
                  ),
                ),
                SizedBox(height: tokens.spacingSm),
                Text(
                  I18n.of(context).legacy_mode_warning,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _onPress(BuildContext context) async {
    if (_groupValue == 0) {
      await userSetting.setSaveMode(0);
      if (context.mounted) Navigator.of(context).pop();
    } else if (_groupValue == 1) {
      await _saffun(context);
      if (context.mounted) Navigator.of(context).pop();
    } else if (_groupValue == 2) {
      final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      debugPrint('Running on ${androidInfo.version.sdkInt}');
      if (androidInfo.version.sdkInt > 29 && context.mounted) {
        AppFeedback.showError(
          I18n.of(context).legacy_mode_warning,
          context: context,
        );
      }
      if (!context.mounted) return;
      await _helplessfun(context, isFirst: widget.isFirst);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

Future<void> _saffun(BuildContext context) async {
  await userSetting.setSaveMode(1);
  await DocumentPlugin.choiceFolder();
}

Future<void> _helplessfun(BuildContext context, {bool isFirst = false}) async {
  await userSetting.setSaveMode(2);
  final String? initPath = isFirst ? '/storage/emulated/0/Pictures/pixez' : null;
  final path = await Navigator.of(context).push(
    MaterialPageRoute(builder: (context) => DirectoryPage(initPath: initPath)),
  );
  if (path != null) {
    await Prefer.setString('store_path', path);
  }
}
