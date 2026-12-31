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
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_nao_modal.dart';
import 'package:pixez/page/search/component/search_history_section.dart';
import 'package:pixez/page/search/component/search_trending_grid.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/search/search_bar.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/search/trend_tags_store.dart';
import 'package:pixez/page/webview/saucenao_webview_page.dart';
import 'package:pixez/utils/motion_util.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({Key? key}) : super(key: key);

  @override
  _SearchPageState createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  String editString = "";
  late TrendTagsStore _trendTagsStore;
  late AnimationController _animationController;
  late Animation<double> animation;
  late StreamSubscription<String> _topSubscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final duration = MotionUtil.resolveDuration(
      context,
      const Duration(milliseconds: 500),
    );
    _animationController.duration = duration;
    if (duration == Duration.zero) {
      _animationController.value = 1.0;
    } else {
      _animationController.forward();
    }
  }

  @override
  void initState() {
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    animation = Tween(begin: 0.0, end: 0.25).animate(_animationController);

    _trendTagsStore = TrendTagsStore();
    _tabController = TabController(length: 3, vsync: this);
    super.initState();
    tagHistoryStore.fetch();
    _trendTagsStore.fetch();
    _topSubscription = topStore.topStream.listen((event) {
      if (event == "400") {
        _openSearch();
      }
    });
  }

  void _openSearch() {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SearchSuggestionPage(),
      ),
    );
  }

  @override
  void dispose() {
    _topSubscription.cancel();
    _animationController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildFirstRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Container(
            child: Padding(
              child: Text(
                I18n.of(context).search,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              padding: EdgeInsets.only(left: 16.0, bottom: 10.0),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return LayoutBuilder(
      builder: (context, snapshot) {
        return Observer(
          builder: (_) {
            if (accountStore.now != null)
              return NestedScrollView(
                body: _buildContent(context, snapshot),
                headerSliverBuilder:
                    (BuildContext context, bool innerBoxIsScrolled) {
                      return [
                        SliverToBoxAdapter(
                          child: Container(
                            height: MediaQuery.of(context).padding.top,
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: PixezSearchBar(
                            onSaucenao: () {
                              if (userSetting.useSaunceNaoWebview) {
                                Leader.push(context, SauncenaoWebview());
                              } else {
                                SauceNaoModal.show(context);
                              }
                            },
                          ),
                        ),
                      ];
                    },
              );
            return Column(
              children: <Widget>[
                AppBar(
                  automaticallyImplyLeading: false,
                  title: Text(
                    I18n.of(context).search,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  actions: <Widget>[
                    PixEzIconButton(
                      semanticLabel: I18n.of(context).search,
                      icon: const Icon(Icons.search),
                      onPressed: () {
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(
                            builder: (context) => const SearchSuggestionPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, BoxConstraints snapshot) {
    final visibleTags = _trendTagsStore.visibleTrendTags;
    final isLoading = _trendTagsStore.isLoading;
    final error = _trendTagsStore.error;
    return RefreshIndicator(
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
      onRefresh: () {
        return _trendTagsStore.fetch();
      },
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildFirstRow(context)),
          SliverToBoxAdapter(
            child: Observer(
              builder: (context) {
                final targetTags = tagHistoryStore.tags
                    .where(
                      (element) => element.type == null || element.type == 0,
                    )
                    .toList();
                return SearchHistorySection(
                  tags: targetTags,
                  onTagTap: (tag) {
                    Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (context) => ResultPage(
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
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Text(
                I18n.of(context).recommand_tag,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
          SliverSearchTrendingGrid(
            tags: visibleTags,
            availableWidth: snapshot.maxWidth,
            isLoading: isLoading,
            error: error,
            onRetry: () => _trendTagsStore.fetch(),
            onTap: (tag) {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) {
                    return ResultPage(word: tag.tag);
                  },
                ),
              );
            },
            onLongPress: (tag) {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) {
                    return IllustLightingPage(
                      id: tag.illust.id,
                    );
                  },
                ),
              );
            },
          ),
          SliverToBoxAdapter(
            child: Container(
              height: (MediaQuery.of(context).size.width / 3) - 16,
            ),
          ),
        ],
      ),
    );
  }

  late TabController _tabController;

  @override
  bool get wantKeepAlive => true;
}
