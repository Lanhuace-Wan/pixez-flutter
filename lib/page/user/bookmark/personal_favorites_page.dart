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
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/login/login_page.dart';
import 'package:pixez/page/novel/bookmark/novel_bookmark_page.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/utils/haptic_util.dart';

/// Unified personal Pixiv heart-favorites page ("收藏 / 点爱心列表") combining
/// both Illustration/Manga and Novel favorites for the signed-in account.
class PersonalFavoritesPage extends StatelessWidget {
  const PersonalFavoritesPage({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final safeInitialTab = initialTabIndex.clamp(0, 1);

    return Observer(
      builder: (context) {
        final userId = int.tryParse(accountStore.now?.userId ?? '');
        if (userId == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.bookmark)),
            body: SafeArea(
              top: false,
              child: AppEmptyState(
                icon: Icons.favorite_border,
                title: l10n.bookmark,
                subtitle: l10n.login_message,
                action: FilledButton(
                  onPressed: () {
                    HapticUtil.selectionClick();
                    Leader.push(context, LoginPage());
                  },
                  child: Text(l10n.login),
                ),
              ),
            ),
          );
        }

        return DefaultTabController(
          length: 2,
          initialIndex: safeInitialTab,
          child: Scaffold(
            appBar: AppBar(
              title: Text(l10n.bookmark),
              bottom: TabBar(
                onTap: (_) => HapticUtil.selectionClick(),
                tabs: [
                  Tab(text: l10n.illust),
                  Tab(text: l10n.novel),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _KeepAliveTab(
                  key: ValueKey('fav_illust_$userId'),
                  child: BookmarkPage(isNested: false, id: userId),
                ),
                _KeepAliveTab(
                  key: ValueKey('fav_novel_$userId'),
                  child: NovelBookmarkPage(id: userId),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({super.key, required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
