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

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/search/component/numeric_id_shortcuts.dart';
import 'package:pixez/page/search/component/search_history_section.dart';
import 'package:pixez/page/search/component/search_trending_grid.dart';

class NovelSearchPage extends StatefulWidget {
  final String? initialQuery;

  const NovelSearchPage({Key? key, this.initialQuery}) : super(key: key);

  @override
  _NovelSearchPageState createState() => _NovelSearchPageState();
}

class _NovelSearchPageState extends State<NovelSearchPage> {
  late TextEditingController _textEditingController;
  List<TrendTags> _tags = [];
  bool _isLoading = false;
  Object? _error;

  @override
  void initState() {
    tagHistoryStore.fetch();
    final initialText = widget.initialQuery ?? '';
    _textEditingController = TextEditingController(text: initialText);
    _id = int.tryParse(initialText);
    super.initState();
    fetch();
  }

  Future<void> fetch() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      Response response = await apiClient.getNovelTrendTags();
      TrendingTag trendingTag = TrendingTag.fromJson(response.data);
      if (!mounted) return;
      setState(() {
        _tags = trendingTag.trend_tags;
        _isLoading = false;
      });
    } catch (e) {
      LPrinter.d(e);
      if (!mounted) return;
      setState(() {
        _error = e;
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  int? _id;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = I18n.of(context);

    final shortcutItems = <NumericIdShortcutItem>[
      if (_id != null) ...[
        NumericIdShortcutItem(
          icon: Icons.menu_book_outlined,
          idText: '$_id',
          label: l10n.novel_id,
          onTap: () {
            Leader.push(context, NovelViewerPage(id: _id!));
          },
        ),
        NumericIdShortcutItem(
          icon: Icons.collections_bookmark_outlined,
          idText: '$_id',
          label: l10n.series_id,
          onTap: () {
            Leader.push(context, NovelSeriesPage(_id!));
          },
        ),
        NumericIdShortcutItem(
          icon: Icons.person_outline,
          idText: '$_id',
          label: l10n.author_id,
          onTap: () {
            Leader.push(context, NovelUsersPage(id: _id!));
          },
        ),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        return RefreshIndicator(
          onRefresh: fetch,
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                toolbarHeight: 72,
                title: Semantics(
                  label: l10n.search,
                  container: true,
                  child: SearchBar(
                    controller: _textEditingController,
                    constraints: const BoxConstraints(
                      minHeight: 56.0,
                      maxHeight: 56.0,
                    ),
                    shape: const WidgetStatePropertyAll(StadiumBorder()),
                    backgroundColor: WidgetStatePropertyAll(
                      colorScheme.surfaceContainerHigh,
                    ),
                    elevation: const WidgetStatePropertyAll(0),
                    hintText: l10n.search_word_hint,
                    hintStyle: WidgetStatePropertyAll(
                      theme.textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    textStyle: WidgetStatePropertyAll(
                      theme.textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    leading: PixEzIconButton(
                      semanticLabel: l10n.search,
                      icon: const Icon(Icons.search),
                      onPressed: () {
                        final value = _textEditingController.text.trim();
                        if (value.isNotEmpty) {
                          Leader.push(
                            context,
                            NovelResultPage(word: value),
                          );
                        }
                      },
                    ),
                    trailing: [
                      if (_textEditingController.text.isNotEmpty)
                        PixEzIconButton(
                          semanticLabel: l10n.clear,
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _textEditingController.clear();
                            setState(() {
                              _id = null;
                            });
                          },
                        ),
                    ],
                    onChanged: (v) {
                      final i = int.tryParse(v);
                      setState(() {
                        _id = i;
                      });
                    },
                    onSubmitted: (v) {
                      if (v.trim().isEmpty) return;
                      String value = v.trim();
                      Leader.push(
                        context,
                        NovelResultPage(word: value),
                      );
                    },
                  ),
                ),
              ),
              if (shortcutItems.isNotEmpty)
                SliverNumericIdShortcuts(items: shortcutItems),
              SliverToBoxAdapter(
                child: Observer(
                  builder: (context) {
                    final targetTags = tagHistoryStore.tags
                        .where((element) => element.type == 1)
                        .toList();
                    return SearchHistorySection(
                      tags: targetTags,
                      onTagTap: (tag) {
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(
                            builder: (context) => NovelResultPage(
                              word: tag.name,
                              translatedName: tag.translatedName,
                            ),
                          ),
                        );
                      },
                      onTagDelete: (tag) async {
                        if (tag.id != null) {
                          await tagHistoryStore.delete(tag.id!);
                        }
                      },
                      onClearAll: () async {
                        await tagHistoryStore.deleteAll();
                      },
                    );
                  },
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16.0, vertical: 4.0),
                  child: Text(
                    l10n.recommand_tag,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
              SliverSearchTrendingGrid(
                tags: _tags,
                availableWidth: constraints.maxWidth,
                isLoading: _isLoading,
                error: _error,
                onRetry: fetch,
                onTap: (tag) {
                  Leader.push(context, NovelResultPage(word: tag.tag));
                },
                onLongPress: (tag) {
                  Leader.push(context, IllustLightingPage(id: tag.illust.id));
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
