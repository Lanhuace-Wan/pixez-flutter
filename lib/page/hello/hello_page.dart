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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/adaptive_navigation_shell.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/constants.dart';
import 'package:pixez_deep_link/pixez_deep_link.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/Init/guide_page.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/hello/recom/recom_spotlight_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/preview/preview_page.dart';
import 'package:pixez/page/search/search_page.dart';
import 'package:pixez/utils/haptic_util.dart';

class HelloPage extends StatefulWidget {
  @override
  _HelloPageState createState() => _HelloPageState();
}

class _HelloPageState extends State<HelloPage> {
  StreamSubscription? _sub;
  late int index;
  late PageController _pageController;
  late List<Widget> _lists;

  @override
  void dispose() {
    _sub?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    _lists = <Widget>[
      Observer(
        builder: (context) {
          if (accountStore.now != null)
            return RecomSpolightPage();
          else
            return PreviewPage();
        },
      ),
      Observer(
        builder: (context) {
          if (accountStore.now != null)
            return RankPage();
          else
            return Column(
              children: [
                AppBar(title: Text('rank(day)')),
                Expanded(child: PreviewPage()),
              ],
            );
        },
      ),
      NewPage(),
      SearchPage(),
      SettingPage(),
    ];
    Constants.type = 0;
    fetcher.context = context;
    index = userSetting.materialWelcomePageIndex;
    _pageController = PageController(
      initialPage: userSetting.materialWelcomePageIndex,
    );
    super.initState();
    saveStore.ctx = this.context;
    saveStore.saveStream.listen((stream) {
      saveStore.listenBehavior(stream);
    });
    initLinksStream();
    initPlatformState();
  }

  Future<void> initPlatformState() async {
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      if (mounted && Prefer.getInt('language_num') == null) {
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (context) => GuidePage()));
      }
    });
  }

  Future<void> initLinksStream() async {
    try {
      Uri? initialLink = await DeepLinkPlugin.getInitialUri();
      if (initialLink != null && mounted) {
        Leader.pushWithUri(context, initialLink);
      }
      if (!mounted) return;
      _sub = DeepLinkPlugin.uriLinkStream.listen((Uri? link) {
        if (link != null && mounted) Leader.pushWithUri(context, link);
      });
    } catch (e) {
      print(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdaptiveNavigationShell(
      destinations: _buildDestinations(context),
      selectedIndex: index,
      onDestinationSelected: _onDestinationSelected,
      body: _buildPageView(context),
      extendBody: true,
      useFrostedNavigationBar: true,
      railTrailing: _buildRailAvatar(context),
      bottomNavigationBarWrapper: (context, navigationBar) => Observer(
        builder: (context) {
          final isFullscreen = fullScreenStore.fullscreen;
          final bottomSlideOffset =
              MediaQuery.paddingOf(context).bottom +
              FullscreenMotionTokens.navigationBarHeight;
          return IgnorePointer(
            ignoring: isFullscreen,
            child: AnimatedContainer(
              duration: isFullscreen
                  ? FullscreenMotionTokens.exitDuration
                  : FullscreenMotionTokens.enterDuration,
              curve: isFullscreen
                  ? FullscreenMotionTokens.exitCurve
                  : FullscreenMotionTokens.enterCurve,
              transform: Matrix4.translationValues(
                0,
                isFullscreen ? bottomSlideOffset : 0,
                0,
              ),
              child: navigationBar,
            ),
          );
        },
      ),
    );
  }

  List<AdaptiveNavigationDestination> _buildDestinations(BuildContext context) {
    return [
      AdaptiveNavigationDestination(
        icon: Icon(Icons.home),
        label: I18n.of(context).home,
      ),
      AdaptiveNavigationDestination(
        icon: Icon(Icons.leaderboard),
        label: I18n.of(context).rank,
      ),
      AdaptiveNavigationDestination(
        icon: Icon(Icons.favorite),
        label: I18n.of(context).quick_view,
      ),
      AdaptiveNavigationDestination(
        icon: Icon(Icons.search),
        label: I18n.of(context).search,
      ),
      AdaptiveNavigationDestination(
        icon: Icon(Icons.more_horiz),
        label: I18n.of(context).more,
      ),
    ];
  }

  void _onDestinationSelected(int value) {
    HapticUtil.selectionClick();
    if (this.index == value) {
      topStore.setTop("${value + 1}00");
    }
    setState(() {
      this.index = value;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(value);
  }

  Widget _buildRailAvatar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.primary,
          width: 2,
        ),
      ),
      child: SizedBox(
        width: 40,
        height: 40,
        child: accountStore.now != null
            ? PainterAvatar(
                url: accountStore.now!.userImage,
                id: int.tryParse(accountStore.now!.userId) ?? 0,
              )
            : Container(),
      ),
    );
  }

  PageView _buildPageView(BuildContext context) {
    return PageView.builder(
      itemCount: 5,
      controller: _pageController,
      onPageChanged: (index) {
        setState(() {
          this.index = index;
        });
      },
      itemBuilder: (context, index) {
        return _lists[index];
      },
    );
  }
}
