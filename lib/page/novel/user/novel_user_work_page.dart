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
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/theme/app_tokens.dart';

class NovelUserWorkPage extends StatefulWidget {
  final int id;
  final NovelLightingStore store;

  const NovelUserWorkPage({super.key, required this.id, required this.store});

  @override
  State<NovelUserWorkPage> createState() => _NovelUserWorkPageState();
}

class _NovelUserWorkPageState extends State<NovelUserWorkPage> {
  late NovelLightingStore _store;

  @override
  void initState() {
    _store = widget.store;
    super.initState();
    _store.fetch();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (context) {
          return EasyRefresh.builder(
            controller: _store.controller,
            onLoad: () {
              _store.next();
            },
            onRefresh: () {
              _store.fetch();
            },
            header: PixezDefault.header(
              context,
              position: IndicatorPosition.locator,
              safeArea: false,
            ),
            footer: PixezDefault.footer(
              context,
              position: IndicatorPosition.locator,
            ),
            childBuilder: (_, phy) {
              return Observer(
                builder: (_) {
                  final userIsMe =
                      accountStore.now != null &&
                      accountStore.now!.userId == widget.id.toString();
                  return CustomScrollView(
                    physics: phy,
                    key: const PageStorageKey('novel_work'),
                    slivers: [
                      userIsMe
                          ? SliverPinnedOverlapInjector(
                              handle:
                                  NestedScrollView.sliverOverlapAbsorberHandleFor(
                                    context,
                                  ),
                            )
                          : SliverOverlapInjector(
                              handle:
                                  NestedScrollView.sliverOverlapAbsorberHandleFor(
                                    context,
                                  ),
                            ),
                      const HeaderLocator.sliver(),
                      if (_store.errorMessage != null)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: AppErrorState(
                            message: _store.errorMessage,
                            onRetry: () => _store.fetch(),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: EdgeInsets.symmetric(
                            vertical: tokens.spacingSm,
                          ),
                          sliver: _buildListBody(),
                        ),
                      const FooterLocator.sliver(),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  SliverList _buildListBody() {
    final visibleNovels = _store.novels
        .where((element) => element.novel != null && !element.novel!.hateByUser())
        .toList(growable: false);

    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final store = visibleNovels[index];
        final novel = store.novel!;
        return NovelCard(id: novel.id, novel: novel, novelStore: store);
      }, childCount: visibleNovels.length),
    );
  }
}
