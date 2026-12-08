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
import 'package:pixez/main.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/page/painter/painter_list.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelResultPage extends StatefulWidget {
  final String word;
  final String? translatedName;

  const NovelResultPage({super.key, required this.word, this.translatedName});

  @override
  State<NovelResultPage> createState() => _NovelResultPageState();
}

class _NovelResultPageState extends State<NovelResultPage> {
  @override
  void initState() {
    super.initState();
    _recordTagHistory();
  }

  Future<void> _recordTagHistory() async {
    try {
      await tagHistoryStore.insert(
        TagsPersist(
          name: widget.word,
          translatedName: widget.translatedName ?? '',
        )..type = 1,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.word,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          bottom: TabBar(
            indicatorSize: TabBarIndicatorSize.label,
            onTap: (i) {
              HapticUtil.selectionClick();
            },
            tabs: [
              Tab(text: l10n.novel),
              Tab(text: l10n.illust),
              Tab(text: l10n.painter),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            NovelResultList(word: widget.word),
            ResultIllustList(word: widget.word),
            PainterList(
              futureGet: () => apiClient.getSearchUser(widget.word),
              isNovel: true,
            ),
          ],
        ),
      ),
    );
  }
}
