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
import 'package:pixez/component/md3_navigation_shell.dart';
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
            return Scaffold(
              appBar: AppBar(title: Text(I18n.of(context).rank)),
              body: PreviewPage(),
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
    return Observer(
      builder: (context) {
        final currentAccount = accountStore.now;
        return Md3NavigationShell(
          destinations: Md3NavigationDestinations.illust(I18n.of(context)),
          selectedIndex: index,
          onDestinationSelected: _onDestinationSelected,
          isFullscreen: fullScreenStore.fullscreen,
          extendBody: true,
          railTrailing: currentAccount != null
              ? Md3RailAvatarFrame(
                  child: PainterAvatar(
                    url: currentAccount.userImage,
                    id: int.tryParse(currentAccount.userId) ?? 0,
                    size: const Size(40, 40),
                  ),
                )
              : null,
          body: _buildPageView(context),
        );
      },
    );
  }

  void _onDestinationSelected(int value) {
    HapticUtil.selectionClick();
    if (index == value) {
      topStore.setTop("${value + 1}00");
    }
    setState(() {
      index = value;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(value);
  }

  PageView _buildPageView(BuildContext context) {
    return PageView.builder(
      physics: const NeverScrollableScrollPhysics(),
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
