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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/user/works/works_page.dart';

class NovelUserBookmarkPage extends StatefulWidget {
  final int id;
  final NovelLightingStore store;

  NovelUserBookmarkPage({required this.id, required this.store});

  @override
  _NovelUserBookmarkPageState createState() => _NovelUserBookmarkPageState();
}

class _NovelUserBookmarkPageState extends State<NovelUserBookmarkPage> {
  String restrict = 'public';
  late NovelLightingStore _store;

  @override
  void initState() {
    _store = widget.store;
    super.initState();
    _store.fetch();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(builder: (context) {
        return EasyRefresh.builder(
            controller: _store.controller,
            onLoad: () {
              _store.next();
            },
            onRefresh: () {
              _store.fetch();
            },
            header: PixezDefault.header(context,
                position: IndicatorPosition.locator, safeArea: false),
            footer: PixezDefault.footer(
              context,
              position: IndicatorPosition.locator,
            ),
            childBuilder: (_, phy) {
              return Observer(builder: (_) {
                final userIsMe = accountStore.now != null &&
                    accountStore.now!.userId == widget.id.toString();
                return CustomScrollView(
                  physics: phy,
                  key: PageStorageKey("novel_bookmark"),
                  slivers: [
                    userIsMe
                        ? SliverPinnedOverlapInjector(
                            handle:
                                NestedScrollView.sliverOverlapAbsorberHandleFor(
                                    context),
                          )
                        : SliverOverlapInjector(
                            handle:
                                NestedScrollView.sliverOverlapAbsorberHandleFor(
                                    context),
                          ),
                    if (userIsMe)
                      SliverPersistentHeader(
                        delegate: SliverChipDelegate(
                          Container(
                            color: Theme.of(context).colorScheme.surface,
                            child: Center(
                              child: SortGroup(
                                children: [
                                  I18n.of(context).public,
                                  I18n.of(context).private,
                                ],
                                initIndex: restrict == 'private' ? 1 : 0,
                                onChange: (index) {
                                  final nextRestrict =
                                      index == 0 ? 'public' : 'private';
                                  setState(() {
                                    restrict = nextRestrict;
                                  });
                                  _store.source = () =>
                                      apiClient.getUserBookmarkNovel(
                                          widget.id, nextRestrict);
                                  _store.fetch();
                                },
                              ),
                            ),
                          ),
                          height: 52,
                        ),
                        pinned: true,
                      ),
                    const HeaderLocator.sliver(),
                    _buildListBody(context),
                    const FooterLocator.sliver(),
                  ],
                );
              });
            });
      }),
    );
  }

  Widget _buildListBody(BuildContext context) {
    final visibleNovels = _store.novels
        .where((element) =>
            element.novel != null && element.novel!.hateByUser() != true)
        .toList();

    if (visibleNovels.isEmpty) {
      if (_store.errorMessage != null) {
        return SliverFillRemaining(
          hasScrollBody: false,
          child: AppErrorView(
            rawError: _store.errorMessage,
            onRetry: () => _store.fetch(),
          ),
        );
      }
      if (_store.isLoading || !_store.hasLoaded) {
        return const SliverFillRemaining(
          hasScrollBody: false,
          child: AppLoadingView(),
        );
      }
      final l10n = I18n.of(context);
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppEmptyView(
          icon: Icons.bookmarks_outlined,
          title: l10n.state_empty_title,
          message: l10n.state_empty_message,
          actionLabel: l10n.refresh,
          actionIcon: Icons.refresh_rounded,
          useTonalAction: true,
          onAction: () => _store.fetch(),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final novelStore = visibleNovels[index];
          return NovelCard(
            novel: novelStore.novel!,
            novelStore: novelStore,
          );
        },
        childCount: visibleNovels.length,
      ),
    );
  }
}
