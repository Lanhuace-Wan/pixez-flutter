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
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelNewList extends StatefulWidget {
  const NovelNewList({super.key});

  @override
  State<NovelNewList> createState() => _NovelNewListState();
}

class _NovelNewListState extends State<NovelNewList> {
  String _restrict = 'public';
  late FutureGet futureGet;

  @override
  void initState() {
    futureGet = () => apiClient.getNovelFollow(_restrict);
    super.initState();
  }

  void _selectRestrict(String next) {
    if (_restrict == next) return;
    HapticUtil.selectionClick();
    setState(() {
      _restrict = next;
      futureGet = () => apiClient.getNovelFollow(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spacingMd,
            vertical: tokens.spacingXs,
          ),
          child: Row(
            children: [
              ChoiceChip(
                label: Text(l10n.public),
                selected: _restrict == 'public',
                onSelected: (_) => _selectRestrict('public'),
              ),
              SizedBox(width: tokens.spacingSm),
              ChoiceChip(
                label: Text(l10n.private),
                selected: _restrict == 'private',
                onSelected: (_) => _selectRestrict('private'),
              ),
            ],
          ),
        ),
        Expanded(child: NovelLightingList(futureGet: futureGet)),
      ],
    );
  }
}
