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
import 'dart:io';

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/ranking/rank_store.dart';
import 'package:pixez/page/hello/ranking/ranking_mode/rank_mode_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class RankPage extends StatefulWidget {
  RankPage({Key? key});

  @override
  _RankPageState createState() => _RankPageState();
}

class _RankPageState extends State<RankPage>
    with AutomaticKeepAliveClientMixin {
  late RankStore rankStore;
  final modeList = [
    "day",
    "day_male",
    "day_female",
    "week_original",
    "week_rookie",
    "week",
    "month",
    "day_ai",
    "day_r18_ai",
    "day_r18",
    "week_r18",
    "week_r18g"
  ];
  var boolList = Map<int, bool>();
  late DateTime nowDate;
  late StreamSubscription<String> subscription;
  String? dateTime;

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  @override
  void initState() {
    nowDate = DateTime.now();
    rankStore = RankStore()..init();
    int i = 0;
    modeList.forEach((element) {
      boolList[i] = false;
      i++;
    });
    super.initState();
    subscription = topStore.topStream.listen((event) {
      if (event == "200") {
        topStore.setTop((201 + index).toString());
      }
    });
  }

  String? toRequestDate(DateTime dateTime) {
    return "${dateTime.year}-${dateTime.month}-${dateTime.day}";
  }

  DateTime nowDateTime = DateTime.now();
  int index = 0;
  int tapCount = 0;

  bool _shellShowsModeSwitcher(BuildContext context) {
    final scoped = MainShellScope.maybeChromeShowsModeSwitcher(context);
    if (scoped != null) return scoped;
    final shell = context.findAncestorWidgetOfExactType<MainShell>();
    if (shell == null) return false;
    if (shell.showCompactTopSwitcher) return true;
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 0.0;
    return windowSizeClassForWidth(width) != AppWindowSizeClass.compact;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rankListMean = I18n.of(context).mode_list.split(' ');
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final bool isEInk = userSetting.isEInkMode;
    final showInlineSwitcher = !_shellShowsModeSwitcher(context);

    return Observer(builder: (_) {
      if (rankStore.inChoice) {
        return _buildChoicePage(context, rankListMean);
      }
      if (rankStore.modeList.isNotEmpty) {
        var list = I18n.of(context).mode_list.split(' ');
        List<String> titles = [];
        for (var i = 0; i < rankStore.modeList.length; i++) {
          int idx = modeList.indexOf(rankStore.modeList[i]);
          titles.add(list[idx]);
        }
        final tabBar = TabBar(
          onTap: (i) {
            HapticUtil.selectionClick();
            setState(() {
              this.index = i;
            });
          },
          padding: const EdgeInsetsDirectional.only(start: 8, end: 16),
          tabAlignment: TabAlignment.start,
          indicatorSize: TabBarIndicatorSize.label,
          indicator: UnderlineTabIndicator(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
            borderSide: BorderSide(width: 3, color: colorScheme.primary),
          ),
          labelStyle: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w500,
          ),
          dividerColor: showInlineSwitcher
              ? (isEInk
                    ? colorScheme.outlineVariant
                    : colorScheme.outlineVariant.withValues(alpha: 0.45))
              : Colors.transparent,
          isScrollable: true,
          tabs: <Widget>[
            for (var i in titles)
              Tab(
                text: i,
              ),
          ],
        );
        final Widget titleTabBar = _buildTrailingFadedTabBar(
          context,
          tabBar,
          isEInk: isEInk,
        );
        final actions = <Widget>[
          if (Platform.isAndroid)
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.fullscreen),
              tooltip: 'Fullscreen',
              onPressed: () {
                HapticUtil.light();
                fullScreenStore.toggle();
              },
            ),
          if (index < rankStore.modeList.length)
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              isSelected: dateTime != null,
              style: dateTime != null && !isEInk
                  ? IconButton.styleFrom(
                      backgroundColor: colorScheme.secondaryContainer,
                    )
                  : null,
              icon: const Icon(Icons.calendar_today_outlined),
              selectedIcon: Icon(
                Icons.calendar_today,
                color: isEInk
                    ? colorScheme.primary
                    : colorScheme.onSecondaryContainer,
              ),
              tooltip: dateTime ?? I18n.of(context).date_asc,
              onPressed: () async {
                HapticUtil.selectionClick();
                await _showTimePicker(context);
              },
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.tune_outlined),
              tooltip: I18n.of(context).choice_you_like,
              onPressed: () {
                HapticUtil.selectionClick();
                _syncRankFilters(rankListMean);
                rankStore.reset();
              },
            ),
          ),
        ];

        final PreferredSizeWidget rankAppBar = AppBar(
          automaticallyImplyLeading: false,
          scrolledUnderElevation: showInlineSwitcher ? null : 0,
          surfaceTintColor: showInlineSwitcher ? null : Colors.transparent,
          titleSpacing: showInlineSwitcher ? null : 0,
          title: showInlineSwitcher
              ? const ContentModeSwitcher(
                  layout: ContentModeSwitcherLayout.compact,
                )
              : titleTabBar,
          actions: actions,
          bottom: showInlineSwitcher
              ? tabBar
              : PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: isEInk
                        ? colorScheme.outlineVariant
                        : colorScheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
        );
        final double topPadding = MediaQuery.paddingOf(context).top;

        return DefaultTabController(
          length: rankStore.modeList.length,
          child: Column(
            children: <Widget>[
              AnimatedSize(
                duration: AppMotion.resolve(context, AppMotion.medium1),
                curve: AppMotion.emphasized,
                child: fullScreenStore.fullscreen
                    ? SizedBox(height: topPadding)
                    : SizedBox(
                        height: rankAppBar.preferredSize.height + topPadding,
                        child: rankAppBar,
                      ),
              ),
              Expanded(
                child: TabBarView(children: [
                  for (var element in rankStore.modeList)
                    RankModePage(
                      date: dateTime,
                      mode: element,
                      index: rankStore.modeList.indexOf(element),
                    ),
                ]),
              )
            ],
          ),
        );
      } else {
        return _buildChoicePage(context, rankListMean);
      }
    });
  }

  Widget _buildTrailingFadedTabBar(
    BuildContext context,
    Widget tabBar, {
    required bool isEInk,
  }) {
    final bool isRtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final Widget padded = Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: tabBar,
    );
    if (isEInk) {
      return padded;
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (Rect bounds) {
          return LinearGradient(
            begin: isRtl ? Alignment.centerRight : Alignment.centerLeft,
            end: isRtl ? Alignment.centerLeft : Alignment.centerRight,
            stops: const <double>[0.0, 0.86, 1.0],
            colors: const <Color>[
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
          ).createShader(bounds);
        },
        child: tabBar,
      ),
    );
  }

  void _syncRankFilters(List<String> rankListMean) {
    _rankFilters = <String>[];
    for (int i = 0; i < modeList.length && i < rankListMean.length; i++) {
      final bool selected = rankStore.modeList.contains(modeList[i]);
      boolList[i] = selected;
      if (selected) {
        _rankFilters.add(rankListMean[i]);
      }
    }
  }

  Widget _buildChoicePage(BuildContext context, List<String> rankListMean) {
    final tokens = AppTokens.of(context);
    final theme = Theme.of(context);
    final showInlineSwitcher = !_shellShowsModeSwitcher(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        scrolledUnderElevation: showInlineSwitcher ? null : 0,
        surfaceTintColor: showInlineSwitcher ? null : Colors.transparent,
        title: Text(I18n.of(context).choice_you_like),
        actions: <Widget>[
          Padding(
            padding: EdgeInsetsDirectional.only(end: tokens.spacingMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(I18n.of(context).save),
                  onPressed: () async {
                    HapticUtil.light();
                    await rankStore.saveChange(boolList);
                    rankStore.inChoice = false;
                  },
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.paddingOf(context).left,
          0,
          MediaQuery.paddingOf(context).right,
          MediaQuery.paddingOf(context).bottom,
        ),
        child: AppReadableContainer(
          maxWidth: 720,
          padding: EdgeInsets.all(tokens.spacingLg),
          child: Card(
            margin: EdgeInsets.zero,
            color: theme.colorScheme.surfaceContainerLow,
            child: Padding(
              padding: EdgeInsets.all(tokens.spacingLg),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: tokens.spacingSm,
                  runSpacing: tokens.spacingSm,
                  children: [
                    for (var e in rankListMean)
                      FilterChip(
                        label: Text(e),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        selected: _rankFilters.contains(e),
                        onSelected: (v) {
                          HapticUtil.selectionClick();
                          boolList[rankListMean.indexOf(e)] = v;
                          setState(() {
                            if (v) {
                              _rankFilters.add(e);
                            } else {
                              _rankFilters.remove(e);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<String> _rankFilters = [];

  Future _showTimePicker(BuildContext context) async {
    var nowdate = DateTime.now();
    var date = await showDatePicker(
        context: context,
        initialDate: nowDateTime,
        locale: userSetting.locale,
        firstDate: DateTime(2007, 8),
        //pixiv于2007年9月10日由上谷隆宏等人首次推出第一个测试版...
        lastDate: nowdate,
        anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint);
    if (date != null && mounted) {
      nowDateTime = date;
      setState(() {
        this.dateTime = toRequestDate(date);
      });
    }
  }

  @override
  bool get wantKeepAlive => true;
}
