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

import 'dart:async';

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/new/illust/new_illust_page.dart';
import 'package:pixez/page/preview/preview_page.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/page/watchlist/watchlist.dart';
import 'package:pixez/utils/haptic_util.dart';

class NewPage extends StatefulWidget {
  final String newRestrict, bookRestrict, painterRestrict;

  const NewPage(
      {Key? key,
      this.newRestrict = "public",
      this.bookRestrict = "public",
      this.painterRestrict = "public"})
      : super(key: key);

  @override
  _NewPageState createState() => _NewPageState();
}

class _NewPageState extends State<NewPage>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  late TabController _tabController;
  late StreamSubscription<String> subscription;

  @override
  void initState() {
    _tabController = TabController(length: 4, vsync: this);
    super.initState();
    subscription = topStore.topStream.listen((event) {
      if (event == "300") {
        String name = (300 + _tabController.index + 1).toString();
        topStore.setTop(name);
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    _tabController.dispose();
    super.dispose();
  }

  bool _shellShowsModeSwitcher(BuildContext context) {
    final scoped = MainShellScope.maybeChromeShowsModeSwitcher(context);
    if (scoped != null) return scoped;
    final shell = context.findAncestorWidgetOfExactType<MainShell>();
    if (shell == null) return false;
    if (shell.showCompactTopSwitcher) return true;
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 0.0;
    return windowSizeClassForWidth(width) != AppWindowSizeClass.compact;
  }

  bool _railShowsAvatar(BuildContext context) {
    final scope = MainShellScope.maybeOf(context);
    return scope != null && scope.sizeClass != AppWindowSizeClass.compact;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;
    final showInlineSwitcher = !_shellShowsModeSwitcher(context);
    final showAvatarAction = !_railShowsAvatar(context);

    return Observer(builder: (context) {
      if (accountStore.now != null) {
        final tabBar = TabBar(
          indicatorSize: TabBarIndicatorSize.label,
          tabAlignment: TabAlignment.start,
          dividerColor: showInlineSwitcher
              ? colorScheme.outlineVariant
              : Colors.transparent,
          controller: _tabController,
          isScrollable: true,
          onTap: (i) {
            HapticUtil.selectionClick();
            if (_tabController.index == i) {
              topStore.setTop((301 + i).toString());
            }
          },
          tabs: [
            Tab(text: I18n.of(context).news),
            Tab(text: I18n.of(context).bookmark),
            Tab(text: I18n.of(context).watchlist),
            Tab(text: I18n.of(context).news_follow_title),
          ],
        );

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            titleSpacing: showInlineSwitcher ? null : 0,
            title: showInlineSwitcher
                ? const ContentModeSwitcher(
                    layout: ContentModeSwitcherLayout.compact,
                  )
                : tabBar,
            bottom: showInlineSwitcher
                ? tabBar
                : PreferredSize(
                    preferredSize: const Size.fromHeight(1),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: colorScheme.outlineVariant,
                    ),
                  ),
            actions: showAvatarAction
                ? <Widget>[
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 4.0),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: InkResponse(
                          radius: 24,
                          onTap: () {
                            HapticUtil.selectionClick();
                            Leader.push(
                              context,
                              UsersPage(
                                id: int.parse(accountStore.now!.userId),
                              ),
                              rootNavigator: true,
                            );
                          },
                          child: Center(
                            child: Container(
                              height: 28,
                              width: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colorScheme.outlineVariant,
                                  width: 1.5,
                                ),
                              ),
                              child: IgnorePointer(
                                child: PainterAvatar(
                                  url: accountStore.now!.userImage,
                                  id: int.parse(accountStore.now!.userId),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]
                : null,
          ),
          body: TabBarView(
            controller: _tabController,
            children: <Widget>[
              const NewIllustPage(),
              BookmarkPage(
                isNested: false,
                id: int.parse(accountStore.now!.userId),
              ),
              WatchlistPage(),
              FollowList(
                id: int.parse(accountStore.now!.userId),
              ),
            ],
          ),
        );
      }

      final guestTabBar = TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: showInlineSwitcher
            ? colorScheme.outlineVariant
            : Colors.transparent,
        onTap: (i) {
          HapticUtil.selectionClick();
        },
        tabs: [
          Tab(
            text: '${I18n.of(context).follow}${I18n.of(context).news}',
          ),
          Tab(
            text: '${I18n.of(context).personal}${I18n.of(context).bookmark}',
          ),
          Tab(
            text: '${I18n.of(context).follow}${I18n.of(context).painter}',
          ),
        ],
      );

      return DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            titleSpacing: showInlineSwitcher ? null : 0,
            title: showInlineSwitcher
                ? const ContentModeSwitcher(
                    layout: ContentModeSwitcherLayout.compact,
                  )
                : guestTabBar,
            bottom: showInlineSwitcher
                ? guestTabBar
                : PreferredSize(
                    preferredSize: const Size.fromHeight(1),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: colorScheme.outlineVariant,
                    ),
                  ),
          ),
          body: TabBarView(
            children: <Widget>[
              LoginInFirst(),
              LoginInFirst(),
              LoginInFirst(),
            ],
          ),
        ),
      );
    });
  }

  @override
  bool get wantKeepAlive => true;
}
