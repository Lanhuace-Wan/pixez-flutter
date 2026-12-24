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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/theme/app_tokens.dart';

class NovelRecomPage extends StatefulWidget {
  const NovelRecomPage({super.key});

  @override
  State<NovelRecomPage> createState() => _NovelRecomPageState();
}

class _NovelRecomPageState extends State<NovelRecomPage>
    with AutomaticKeepAliveClientMixin {
  late NovelLightingStore _store;
  late EasyRefreshController _easyRefreshController;
  late ScrollController _scrollController;
  StreamSubscription<String>? _topSubscription;

  @override
  void initState() {
    _scrollController = ScrollController();
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _store = NovelLightingStore(
      () => apiClient.getNovelRecommended(),
      _easyRefreshController,
    );
    super.initState();
    if (userSetting.eInkPagedBrowsing) {
      _store.fetch();
    }
    _topSubscription = topStore.topStream.listen((event) {
      if (event == '100' && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    _topSubscription?.cancel();
    _scrollController.dispose();
    _easyRefreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = AppTokens.of(context);
    final showSwitcher = shouldShowNovelInlineModeSwitcher(context);

    return Observer(
      builder: (context) {
        if (userSetting.eInkPagedBrowsing) {
          final visibleNovels = _store.novels
              .where(
                (element) =>
                    element.novel != null && !element.novel!.hateByUser(),
              )
              .toList(growable: false);
          return Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              scrolledUnderElevation: showSwitcher ? null : 0,
              surfaceTintColor: showSwitcher ? null : Colors.transparent,
              title: Text(
                I18n.of(context).recommend,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                if (showSwitcher)
                  Padding(
                    padding: EdgeInsetsDirectional.only(end: tokens.spacingMd),
                    child: const ContentModeSwitcher(),
                  ),
              ],
            ),
            body: _store.errorMessage != null
                ? SafeArea(
                    top: false,
                    child: AppErrorState(
                      message: _store.errorMessage,
                      onRetry: () => _store.fetch(),
                    ),
                  )
                : EInkPagedFeedView(
                    itemCount: visibleNovels.length,
                    isNovelList: true,
                    crossAxisCountBuilder: novelResponsiveCrossAxisCount,
                    hasMore: () =>
                        _store.nextUrl != null && _store.nextUrl!.isNotEmpty,
                    onLoadMore: () => _store.next(),
                    onRefresh: () => _store.fetch(),
                    emptyBuilder: (context) => AppEmptyState(
                      icon: Icons.menu_book_outlined,
                      title: I18n.of(context).no_result,
                      actionLabel: I18n.of(context).retry,
                      onAction: () => _store.fetch(),
                    ),
                    itemBuilder: (context, index, isGrid) {
                      final store = visibleNovels[index];
                      final novel = store.novel!;
                      return NovelCard(
                        id: novel.id,
                        novel: novel,
                        novelStore: store,
                        margin: isGrid ? EdgeInsets.zero : null,
                      );
                    },
                  ),
          );
        }

        return Scaffold(
          body: EasyRefresh.builder(
            header: PixezDefault.header(context),
            footer: PixezDefault.footer(context),
            onRefresh: () => _store.fetch(),
            onLoad: () => _store.next(),
            controller: _easyRefreshController,
            callRefreshOverOffset: 10,
            refreshOnStart: true,
            childBuilder: (context, physics) => Observer(
              builder: (context) {
                final visibleNovels = _store.novels
                    .where(
                      (element) =>
                          element.novel != null && !element.novel!.hateByUser(),
                    )
                    .toList(growable: false);

                return CustomScrollView(
                  controller: _scrollController,
                  physics: physics,
                  slivers: [
                    SliverAppBar(
                      pinned: true,
                      automaticallyImplyLeading: false,
                      scrolledUnderElevation: showSwitcher ? null : 0,
                      surfaceTintColor:
                          showSwitcher ? null : Colors.transparent,
                      title: Text(
                        I18n.of(context).recommend,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      actions: [
                        if (showSwitcher)
                          Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: tokens.spacingMd,
                            ),
                            child: const ContentModeSwitcher(),
                          ),
                      ],
                    ),
                    if (_store.errorMessage != null)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: SafeArea(
                          top: false,
                          child: AppErrorState(
                            message: _store.errorMessage,
                            onRetry: () => _store.fetch(),
                          ),
                        ),
                      )
                    else if (visibleNovels.isNotEmpty)
                      buildResponsiveNovelSliver(
                        itemCount: visibleNovels.length,
                        tokens: tokens,
                        itemBuilder:
                            (BuildContext context, int index, bool isGrid) {
                          final store = visibleNovels[index];
                          final novel = store.novel!;
                          return NovelCard(
                            id: novel.id,
                            novel: novel,
                            novelStore: store,
                            margin: isGrid ? EdgeInsets.zero : null,
                          );
                        },
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}
