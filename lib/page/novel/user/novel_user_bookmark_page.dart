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
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelUserBookmarkPage extends StatefulWidget {
  final int id;
  final NovelLightingStore store;

  const NovelUserBookmarkPage({
    super.key,
    required this.id,
    required this.store,
  });

  @override
  State<NovelUserBookmarkPage> createState() => _NovelUserBookmarkPageState();
}

class _NovelUserBookmarkPageState extends State<NovelUserBookmarkPage>
    with AutomaticKeepAliveClientMixin<NovelUserBookmarkPage> {
  String restrict = 'public';
  late NovelLightingStore _store;
  bool _isLoading = false;
  bool _hasFetched = false;
  int _fetchSeq = 0;
  Future<void>? _inFlightFetch;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    _store = widget.store;
    super.initState();
    if (_store.novels.isEmpty) {
      _fetch(notifyStart: false);
    } else {
      _hasFetched = true;
    }
  }

  @override
  void didUpdateWidget(covariant NovelUserBookmarkPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      _store = widget.store;
      _hasFetched = _store.novels.isNotEmpty;
    }
  }

  Future<void> _fetch({bool notifyStart = true}) async {
    final int seq = ++_fetchSeq;
    final inFlight = _inFlightFetch;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
      if (!mounted || seq != _fetchSeq) return;
    }
    if (notifyStart) {
      if (mounted) {
        setState(() {
          _isLoading = true;
        });
      }
    } else {
      _isLoading = true;
    }
    final future = _store.fetch();
    _inFlightFetch = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightFetch, future)) {
        _inFlightFetch = null;
      }
      if (mounted && seq == _fetchSeq) {
        setState(() {
          _isLoading = false;
          _hasFetched = true;
        });
      }
    }
  }

  void _selectRestrict(String next) {
    if (restrict == next) return;
    HapticUtil.selectionClick();
    _store.controller.resetFooter();
    setState(() {
      restrict = next;
    });
    _store.novels.clear();
    _store.source = () => apiClient.getUserBookmarkNovel(widget.id, next);
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (context) {
          return EasyRefresh.builder(
            controller: _store.controller,
            onLoad: () {
              return _store.next();
            },
            onRefresh: () {
              return _fetch();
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
                  final visibleNovels = _store.novels
                      .where(
                        (element) =>
                            element.novel != null &&
                            !element.novel!.hateByUser(),
                      )
                      .toList(growable: false);
                  return CustomScrollView(
                    physics: phy,
                    key: const PageStorageKey('novel_bookmark'),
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
                      if (userIsMe)
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: SliverChipDelegate(
                            Material(
                              color: colorScheme.surface,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: tokens.spacingMd,
                                  ),
                                  child: Row(
                                    children: [
                                      ChoiceChip(
                                        label: Text(l10n.public),
                                        selected: restrict == 'public',
                                        onSelected: (_) =>
                                            _selectRestrict('public'),
                                      ),
                                      SizedBox(width: tokens.spacingSm),
                                      ChoiceChip(
                                        label: Text(l10n.private),
                                        selected: restrict == 'private',
                                        onSelected: (_) =>
                                            _selectRestrict('private'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            height: 52,
                          ),
                        ),
                      const HeaderLocator.sliver(),
                      if (_isLoading && visibleNovels.isEmpty)
                        const SliverToBoxAdapter(
                          child: SizedBox(
                            height: 200,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        )
                      else if (_store.errorMessage != null &&
                          visibleNovels.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: AppErrorState(
                            message: _store.errorMessage,
                            onRetry: _fetch,
                          ),
                        )
                      else if (_hasFetched && visibleNovels.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: AppEmptyState(
                            icon: Icons.bookmark_border_outlined,
                            title: l10n.no_result,
                          ),
                        )
                      else
                        _buildListBody(tokens, visibleNovels),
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

  Widget _buildListBody(AppTokens tokens, List<NovelStore> visibleNovels) {
    return buildResponsiveNovelSliver(
      itemCount: visibleNovels.length,
      tokens: tokens,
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
}
