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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/fluent_leader.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/rank/novel_rank_page.dart';
import 'package:pixez/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

/// Compatibility shell retained for `lib/fluent/page/hello/setting/setting_page.dart`
/// and legacy deep links into standalone novel navigation. On Material platforms
/// novels are now switched directly inside [MainShell].
class NovelRail extends StatefulWidget {
  const NovelRail({super.key});

  @override
  State<NovelRail> createState() => _NovelRailState();
}

class _NovelRailState extends State<NovelRail> {
  int selectedIndex = 0;
  DateTime? _preTime;
  final List<Widget> _pageList = <Widget>[
    NovelRecomPage(),
    NovelRankPage(),
    NovelNewPage(),
    const NovelSearchPage(),
    const SettingPage(),
  ];
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    Constants.type = 1;
    fetcher.context = context;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _returnToIllust() async {
    contentModeController.setMode(ContentMode.illust);
    if (!mounted) return;
    if (Constants.isFluent) {
      final popped = await Navigator.of(context).maybePop();
      if (!popped && mounted) {
        await FluentLeader.pushUntilHome(context);
      }
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    await Leader.pushUntilHome(context);
  }

  Brightness _resolveFallbackBrightness(BuildContext context) {
    switch (userSetting.themeMode) {
      case ThemeMode.dark:
        return Brightness.dark;
      case ThemeMode.light:
        return Brightness.light;
      case ThemeMode.system:
        return MediaQuery.maybePlatformBrightnessOf(context) ??
            Brightness.light;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasMaterialTheme =
        Theme.of(context).extension<AppTokens>() != null;
    if (hasMaterialTheme) {
      return _buildRailScaffold(context);
    }
    return Observer(
      builder: (context) {
        final ThemeData fallbackTheme = AppThemeBuilder.build(
          brightness: _resolveFallbackBrightness(context),
          seedColor: userSetting.seedColor,
          useDynamicColor: false,
          dynamicScheme: null,
          isAmoled: userSetting.isAMOLED,
          variant: userSetting.schemeVariant,
        );
        return Theme(
          data: fallbackTheme,
          child: Builder(builder: _buildRailScaffold),
        );
      },
    );
  }

  Widget _buildRailScaffold(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        userSetting.setAnimContainer(!userSetting.animContainer);
        if (didPop) {
          Constants.type = 0;
          return;
        }
        if (!userSetting.isReturnAgainToExit) {
          return;
        }
        if (_preTime == null ||
            DateTime.now().difference(_preTime!) > const Duration(seconds: 2)) {
          setState(() {
            _preTime = DateTime.now();
          });
          AppFeedback.showMessage(
            I18n.of(context).return_again_to_exit,
            context: context,
            duration: const Duration(seconds: 1),
          );
        }
      },
      canPop:
          Constants.isFluent ||
          !userSetting.isReturnAgainToExit ||
          (_preTime != null &&
              DateTime.now().difference(_preTime!) <=
                  const Duration(seconds: 2)),
      child: Scaffold(
        floatingActionButton: FloatingActionButton(
          tooltip: I18n.of(context).illust,
          onPressed: _returnToIllust,
          child: const Icon(Icons.brush_outlined),
        ),
        bottomNavigationBar: _buildNavigationBar(context),
        body: PageView.builder(
          itemCount: _pageList.length,
          controller: _pageController,
          onPageChanged: (index) {
            setState(() {
              selectedIndex = index;
            });
          },
          itemBuilder: (context, index) {
            return _pageList[index];
          },
        ),
      ),
    );
  }

  NavigationBar _buildNavigationBar(BuildContext context) {
    final l10n = I18n.of(context);
    return NavigationBar(
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.home,
        ),
        NavigationDestination(
          icon: const Icon(Icons.leaderboard_outlined),
          selectedIcon: const Icon(Icons.leaderboard),
          label: l10n.rank,
        ),
        NavigationDestination(
          icon: const Icon(Icons.favorite_outline),
          selectedIcon: const Icon(Icons.favorite),
          label: l10n.news,
        ),
        NavigationDestination(
          icon: const Icon(Icons.search_outlined),
          selectedIcon: const Icon(Icons.search),
          label: l10n.search,
        ),
        NavigationDestination(
          icon: const Icon(Icons.settings_outlined),
          selectedIcon: const Icon(Icons.settings),
          label: l10n.setting,
        ),
      ],
      selectedIndex: selectedIndex,
      onDestinationSelected: (index) {
        HapticUtil.selectionClick();
        if (selectedIndex == index) {
          topStore.setTop('${index + 1}00');
        }
        setState(() {
          selectedIndex = index;
        });
        if (_pageController.hasClients) {
          _pageController.jumpToPage(index);
        }
      },
    );
  }
}
