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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelBookmarkPage extends StatefulWidget {
  final int? id;

  const NovelBookmarkPage({super.key, this.id});

  @override
  State<NovelBookmarkPage> createState() => _NovelBookmarkPageState();
}

class _NovelBookmarkPageState extends State<NovelBookmarkPage> {
  String restrict = 'public';
  FutureGet? futureGet;
  int? id;

  @override
  void initState() {
    id = widget.id ?? int.tryParse(accountStore.now?.userId ?? '');
    if (id != null) {
      futureGet = () => apiClient.getUserBookmarkNovel(id!, restrict);
    }
    super.initState();
  }

  void _selectRestrict(String next) {
    if (restrict == next || id == null) return;
    HapticUtil.selectionClick();
    setState(() {
      restrict = next;
      futureGet = () => apiClient.getUserBookmarkNovel(id!, next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);

    return Observer(
      builder: (context) {
        final currentUserId = int.tryParse(accountStore.now?.userId ?? '');
        final resolvedId = id ?? currentUserId;
        if (resolvedId == null) {
          return AppEmptyState(
            icon: Icons.bookmark_border,
            title: l10n.bookmark,
          );
        }
        final activeFuture =
            futureGet ??
            () => apiClient.getUserBookmarkNovel(resolvedId, restrict);

        if (currentUserId == resolvedId) {
          return Column(
            children: <Widget>[
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingMd,
                  vertical: tokens.spacingXs,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: tokens.spacingSm,
                    runSpacing: tokens.spacingXs,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.public),
                        selected: restrict == 'public',
                        onSelected: (_) => _selectRestrict('public'),
                      ),
                      ChoiceChip(
                        label: Text(l10n.private),
                        selected: restrict == 'private',
                        onSelected: (_) => _selectRestrict('private'),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(child: NovelLightingList(futureGet: activeFuture)),
            ],
          );
        }
        return NovelLightingList(futureGet: activeFuture);
      },
    );
  }
}
