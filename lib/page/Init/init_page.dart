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
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/about/languages.dart';
import 'package:pixez/theme/app_tokens.dart';

class InitPage extends StatefulWidget {
  const InitPage({super.key});

  @override
  State<InitPage> createState() => _InitPageState();
}

class _InitPageState extends State<InitPage> {
  final languageList = Languages.map((e) => e.language).toList();

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: <Widget>[
                SizedBox(height: tokens.spacingXl),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
                  child: Text(
                    l10n.select_language,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(tokens.spacingLg),
                  child: Text(
                    'Select Language\n语言选择\n語言選擇\n言語を選択してください',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Observer(
                    builder: (_) {
                      return ListView.separated(
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spacingLg,
                          vertical: tokens.spacingSm,
                        ),
                        itemCount: languageList.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(height: tokens.spacingXs),
                        itemBuilder: (context, index) {
                          final title = languageList[index];
                          final isSelected = userSetting.languageNum == index;
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                tokens.radiusMd,
                              ),
                            ),
                            selected: isSelected,
                            selectedTileColor: colorScheme.secondaryContainer,
                            selectedColor: colorScheme.onSecondaryContainer,
                            title: Text(title),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check,
                                    color: colorScheme.onSecondaryContainer,
                                  )
                                : null,
                            onTap: () async {
                              await userSetting.setLanguageNum(index);
                              if (mounted) setState(() {});
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
