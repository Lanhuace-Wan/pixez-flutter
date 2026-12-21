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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/md3_staggered_entrance.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/theme/app_tokens.dart';

class NovelLightingList extends StatefulWidget {
  final FutureGet futureGet;
  final bool? isNested;

  const NovelLightingList({super.key, required this.futureGet, this.isNested});

  @override
  State<NovelLightingList> createState() => _NovelLightingListState();
}

class _NovelLightingListState extends State<NovelLightingList>
    with SingleTickerProviderStateMixin {
  late EasyRefreshController _easyRefreshController;
  late NovelLightingStore _store;
  late final Md3StaggerController _stagger = Md3StaggerController(vsync: this);

  @override
  void initState() {
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _store = NovelLightingStore(widget.futureGet, _easyRefreshController);
    super.initState();
    _refresh();
  }

  /// Arms the staggered entrance and runs a fresh (non-paging) fetch.
  Future<void> _refresh() {
    _stagger.arm();
    return _store.fetch();
  }

  @override
  void didUpdateWidget(NovelLightingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.futureGet != widget.futureGet) {
      _store.source = widget.futureGet;
      _refresh();
    }
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    _stagger.dispose();
    super.dispose();
  }

  Widget _buildListBody(BuildContext context, List<NovelStore> visibleNovels) {
    final tokens = AppTokens.of(context);
    return buildResponsiveNovelListView(
      itemCount: visibleNovels.length,
      tokens: tokens,
      itemBuilder: (context, index, isGrid) {
        final store = visibleNovels[index];
        final novel = store.novel!;
        return Md3StaggeredEntrance(
          index: index,
          controller: _stagger,
          child: NovelCard(
            id: novel.id,
            novel: novel,
            novelStore: store,
            margin: isGrid ? EdgeInsets.zero : null,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (context) {
        if (_store.errorMessage != null) {
          _stagger.disarm();
          return SafeArea(
            top: false,
            child: AppErrorState(
              message: _store.errorMessage,
              onRetry: () => _refresh(),
            ),
          );
        }
        final visibleNovels = _store.novels
            .where(
              (element) =>
                  element.novel != null && !element.novel!.hateByUser(),
            )
            .toList(growable: false);
        final isInitialLoading = _store.isLoading || !_store.hasFetched;

        if (userSetting.eInkPagedBrowsing) {
          return EInkPagedFeedView(
            itemCount: visibleNovels.length,
            isNovelList: true,
            isLoading: isInitialLoading,
            resetKey: widget.futureGet,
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
          );
        }

        if (visibleNovels.isEmpty) {
          _stagger.sync(context, null);
          if (isInitialLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          return SafeArea(
            top: false,
            child: AppEmptyState(
              icon: Icons.menu_book_outlined,
              title: I18n.of(context).no_result,
              actionLabel: I18n.of(context).retry,
              onAction: () => _refresh(),
            ),
          );
        }

        _stagger.sync(context, visibleNovels.first);
        return EasyRefresh(
          onLoad: () => _store.next(),
          onRefresh: () => _refresh(),
          controller: _easyRefreshController,
          header: PixezDefault.header(context),
          footer: PixezDefault.footer(context),
          child: _buildListBody(context, visibleNovels),
        );
      },
    );
  }
}
