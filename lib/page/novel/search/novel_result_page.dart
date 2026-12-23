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

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/search/novel_result_list.dart';
import 'package:pixez/page/painter/painter_list.dart';
import 'package:pixez/page/search/result_illust_list.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelResultPage extends StatefulWidget {
  final String word;
  final String? translatedName;

  const NovelResultPage({super.key, required this.word, this.translatedName});

  @override
  State<NovelResultPage> createState() => _NovelResultPageState();
}

class _NovelResultPageState extends State<NovelResultPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _lastIndex = 0;
  bool _changedViaController = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_onTabControllerChanged);
    _recordTagHistory();
  }

  void _onTabControllerChanged() {
    if (_tabController.index != _lastIndex) {
      _changedViaController = true;
      _lastIndex = _tabController.index;
      scheduleMicrotask(() {
        _changedViaController = false;
      });
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabControllerChanged);
    _tabController.dispose();
    super.dispose();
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
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final translated = (widget.translatedName ?? '').trim();
    final hasTranslation =
        translated.isNotEmpty && translated != widget.word.trim();

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HapticUtil.selectionClick();
            Leader.pushSearchView(
              context,
              SearchSuggestionPage(preword: widget.word, isNovel: true),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.word,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (hasTranslation)
                  Text(
                    translated,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: l10n.search,
            onPressed: () {
              HapticUtil.selectionClick();
              Leader.pushSearchView(
                context,
                SearchSuggestionPage(preword: widget.word, isNovel: true),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: colorScheme.outlineVariant,
          onTap: (i) {
            HapticUtil.selectionClick();
            if (!_changedViaController && i == _lastIndex) {
              topStore.setTop("401");
            }
            _changedViaController = false;
            _lastIndex = i;
          },
          tabs: [
            Tab(text: l10n.novel),
            Tab(text: l10n.illust),
            Tab(text: l10n.painter),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          NovelResultList(word: widget.word),
          ResultIllustList(word: widget.word),
          PainterList(
            futureGet: () => apiClient.getSearchUser(widget.word),
            isNovel: true,
          ),
        ],
      ),
    );
  }
}
