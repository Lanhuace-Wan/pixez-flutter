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
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/bookmark/novel_bookmark_page.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/marker/novel_markers_page.dart';
import 'package:pixez/page/novel/new/novel_new_list.dart';
import 'package:pixez/page/novel/new/novel_watch_list.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelNewPage extends StatefulWidget {
  const NovelNewPage({super.key});

  @override
  State<NovelNewPage> createState() => _NovelNewPageState();
}

class _NovelNewPageState extends State<NovelNewPage>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController _tabController;

  @override
  void initState() {
    _tabController = TabController(length: 5, vsync: this);
    super.initState();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildAvatarAction(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Observer(
      builder: (context) {
        final account = accountStore.now;
        if (account == null) {
          return const SizedBox.shrink();
        }
        final userId = int.tryParse(account.userId);
        if (userId == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Center(
            child: Container(
              height: 28,
              width: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.outlineVariant,
                  width: 1.0,
                ),
              ),
              child: PainterAvatar(
                url: account.userImage,
                id: userId,
                onTap: () {
                  Leader.push(
                    context,
                    NovelUsersPage(id: userId),
                    icon: const Icon(Icons.person_outline),
                    title: Text(account.name),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final showSwitcher = shouldShowNovelInlineModeSwitcher(context);
    final colorScheme = Theme.of(context).colorScheme;
    final tabBar = TabBar(
      onTap: (i) {
        HapticUtil.selectionClick();
      },
      controller: _tabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      indicatorSize: TabBarIndicatorSize.label,
      dividerColor: showSwitcher
          ? colorScheme.outlineVariant
          : Colors.transparent,
      tabs: [
        Tab(text: l10n.news),
        Tab(text: l10n.bookmark),
        Tab(text: l10n.novel_markers),
        Tab(text: l10n.watchlist),
        Tab(text: l10n.follow),
      ],
    );

    return Scaffold(
      appBar: showSwitcher
          ? AppBar(
              automaticallyImplyLeading: false,
              scrolledUnderElevation: showSwitcher ? null : 0,
              surfaceTintColor: showSwitcher ? null : Colors.transparent,
              title: Text(
                l10n.news,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                Padding(
                  padding: EdgeInsetsDirectional.only(end: tokens.spacingXs),
                  child: const ContentModeSwitcher(),
                ),
                _buildAvatarAction(context),
              ],
              bottom: tabBar,
            )
          : AppBar(
              automaticallyImplyLeading: false,
              scrolledUnderElevation: showSwitcher ? null : 0,
              surfaceTintColor: showSwitcher ? null : Colors.transparent,
              titleSpacing: 0,
              title: tabBar,
              actions: [_buildAvatarAction(context)],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: colorScheme.outlineVariant,
                ),
              ),
            ),
      body: Observer(
        builder: (context) {
          final account = accountStore.now;
          final userId = account != null ? int.tryParse(account.userId) : null;
          return TabBarView(
            controller: _tabController,
            children: [
              const NovelNewList(),
              const NovelBookmarkPage(),
              const NovelMarkersPage(),
              userId != null
                  ? const NovelWatchList()
                  : SafeArea(
                      top: false,
                      child: AppEmptyState(
                        icon: Icons.auto_stories_outlined,
                        title: l10n.watchlist,
                      ),
                    ),
              userId != null
                  ? FollowList(id: userId, isNovel: true)
                  : SafeArea(
                      top: false,
                      child: AppEmptyState(
                        icon: Icons.people_outline,
                        title: l10n.follow,
                      ),
                    ),
            ],
          );
        },
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
