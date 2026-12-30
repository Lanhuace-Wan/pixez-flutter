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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/collapsible_chrome_bar.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/hello/ranking/rank_store.dart';
import 'package:pixez/page/hello/ranking/ranking_mode/rank_mode_page.dart';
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final rankListMean = I18n.of(context).mode_list.split(' ');
    return Observer(builder: (_) {
      if (rankStore.inChoice) {
        return _buildChoicePage(context, rankListMean);
      }
      if (rankStore.modeList.isNotEmpty) {
        var list = I18n.of(context).mode_list.split(' ');
        List<String> titles = [];
        for (var i = 0; i < rankStore.modeList.length; i++) {
          int index = modeList.indexOf(rankStore.modeList[i]);
          titles.add(list[index]);
        }
        final appBar = AppBar(
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.vertical &&
              notification.depth <= 1,
          title: Text(I18n.of(context).rank),
          bottom: TabBar(
            onTap: (i) {
              HapticUtil.selectionClick();
              setState(() {
                this.index = i;
              });
            },
            tabAlignment: TabAlignment.start,
            indicatorSize: TabBarIndicatorSize.label,
            isScrollable: true,
            tabs: <Widget>[
              for (var i in titles)
                Tab(
                  text: i,
                ),
            ],
          ),
          actions: <Widget>[
            if (Platform.isAndroid)
              PixEzIconButton(
                icon: const Icon(Icons.fullscreen),
                semanticLabel: I18n.of(context).fullscreen,
                onPressed: () {
                  fullScreenStore.toggle();
                },
              ),
            Visibility(
              visible: index < rankStore.modeList.length,
              child: PixEzIconButton(
                icon: const Icon(Icons.date_range),
                semanticLabel: I18n.of(context).select_date,
                onPressed: () async {
                  await _showTimePicker(context);
                },
              ),
            ),
            PixEzIconButton(
              icon: const Icon(Icons.tune),
              semanticLabel: I18n.of(context).customize_ranking_tabs,
              onPressed: () {
                _enterChoiceMode(rankListMean);
              },
            )
          ],
        );
        return DefaultTabController(
          length: rankStore.modeList.length,
          child: Scaffold(
            appBar: _CollapsibleAppBar(
              collapsed: fullScreenStore.fullscreen,
              appBar: appBar,
            ),
            body: TabBarView(children: [
              for (var element in rankStore.modeList)
                RankModePage(
                  date: dateTime,
                  mode: element,
                  index: rankStore.modeList.indexOf(element),
                ),
            ]),
          ),
        );
      } else {
        return _buildChoicePage(context, rankListMean);
      }
    });
  }

  void _enterChoiceMode(List<String> rankListMean) {
    final selectedModes = rankStore.modeList.toSet();
    final nextBoolList = <int, bool>{};
    final nextFilters = <String>[];
    for (int i = 0; i < modeList.length; i++) {
      final isSelected = selectedModes.contains(modeList[i]);
      nextBoolList[i] = isSelected;
      if (isSelected && i < rankListMean.length) {
        nextFilters.add(rankListMean[i]);
      }
    }
    setState(() {
      boolList = nextBoolList;
      _rankFilters = nextFilters;
    });
    rankStore.setInChoice(true);
  }

  Widget _buildChoicePage(BuildContext context, List<String> rankListMean) {
    return Scaffold(
      appBar: AppBar(
        leading: rankStore.modeList.isNotEmpty
            ? PixEzIconButton(
                icon: const Icon(Icons.close),
                semanticLabel: I18n.of(context).cancel,
                onPressed: () {
                  rankStore.setInChoice(false);
                },
              )
            : null,
        title: Text(I18n.of(context).choice_you_like),
        actions: <Widget>[
          PixEzIconButton(
            icon: const Icon(Icons.save),
            semanticLabel: I18n.of(context).save,
            onPressed: () async {
              await rankStore.saveChange(boolList);
              if (rankStore.modeList.isNotEmpty) {
                if (index >= rankStore.modeList.length) {
                  setState(() {
                    index = 0;
                  });
                }
                rankStore.setInChoice(false);
              }
            },
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (int i = 0; i < rankListMean.length; i++)
              FilterChip(
                label: Text(rankListMean[i]),
                selected: _rankFilters.contains(rankListMean[i]),
                onSelected: (v) {
                  setState(() {
                    boolList[i] = v;
                    if (v) {
                      if (!_rankFilters.contains(rankListMean[i])) {
                        _rankFilters.add(rankListMean[i]);
                      }
                    } else {
                      _rankFilters.remove(rankListMean[i]);
                    }
                  });
                },
              ),
          ],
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
        lastDate: nowdate);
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

class _CollapsibleAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final bool collapsed;
  final PreferredSizeWidget appBar;

  const _CollapsibleAppBar({
    required this.collapsed,
    required this.appBar,
  });

  @override
  Size get preferredSize => appBar.preferredSize;

  @override
  Widget build(BuildContext context) {
    return CollapsibleChromeBar(
      collapsed: collapsed,
      child: appBar,
    );
  }
}
