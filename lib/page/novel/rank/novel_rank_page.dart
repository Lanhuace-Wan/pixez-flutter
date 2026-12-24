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
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelRankPage extends StatefulWidget {
  const NovelRankPage({super.key});

  @override
  State<NovelRankPage> createState() => _NovelRankPageState();
}

class _NovelRankPageState extends State<NovelRankPage>
    with AutomaticKeepAliveClientMixin {
  final modeList = [
    'day',
    'day_male',
    'day_female',
    'week',
    'week_ai',
    'week_ai_r18',
    'day_r18',
    'week_r18',
    'week_r18g',
  ];
  late FutureGet futureGet;

  @override
  void initState() {
    futureGet = () {
      return apiClient.getNovelRanking(modeList.first, null);
    };
    super.initState();
  }

  String toRequestDate(DateTime dateTime) {
    return '${dateTime.year}-${dateTime.month}-${dateTime.day}';
  }

  String? dateTime;
  DateTime nowDateTime = DateTime.now();

  Widget _buildDateButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: dateTime ?? I18n.of(context).rank,
      icon: Icon(
        Icons.date_range_outlined,
        color: dateTime != null ? colorScheme.primary : null,
      ),
      onPressed: () async {
        final nowdate = DateTime.now();
        final date = await showDatePicker(
          context: context,
          initialDate: nowDateTime,
          locale: userSetting.locale,
          firstDate: DateTime(2007, 8),
          lastDate: nowdate,
          anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
        );
        if (date != null && mounted) {
          nowDateTime = date;
          setState(() {
            dateTime = toRequestDate(date);
          });
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = AppTokens.of(context);
    final showSwitcher = shouldShowNovelInlineModeSwitcher(context);
    final labels = I18n.of(context).novel_mode_list.split(' ');
    final colorScheme = Theme.of(context).colorScheme;
    final tabBar = TabBar(
      onTap: (i) {
        HapticUtil.selectionClick();
      },
      indicatorSize: TabBarIndicatorSize.label,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      dividerColor: showSwitcher
          ? colorScheme.outlineVariant
          : Colors.transparent,
      tabs: [for (final label in labels) Tab(text: label)],
    );

    return DefaultTabController(
      length: modeList.length,
      child: Scaffold(
        appBar: showSwitcher
            ? AppBar(
                automaticallyImplyLeading: false,
                scrolledUnderElevation: showSwitcher ? null : 0,
                surfaceTintColor: showSwitcher ? null : Colors.transparent,
                title: Text(
                  I18n.of(context).rank,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: tokens.spacingXs),
                    child: const ContentModeSwitcher(),
                  ),
                  _buildDateButton(context),
                ],
                bottom: tabBar,
              )
            : AppBar(
                automaticallyImplyLeading: false,
                scrolledUnderElevation: showSwitcher ? null : 0,
                surfaceTintColor: showSwitcher ? null : Colors.transparent,
                titleSpacing: 0,
                title: tabBar,
                actions: [_buildDateButton(context)],
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color: colorScheme.outlineVariant,
                  ),
                ),
              ),
        body: TabBarView(
          children: [
            for (final mode in modeList)
              NovelLightingList(
                futureGet: () => apiClient.getNovelRanking(mode, dateTime),
              ),
          ],
        ),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
