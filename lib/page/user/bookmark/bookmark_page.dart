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
import 'dart:math';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/user/bookmark/tag/user_bookmark_tag_page.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/eink_epd_service.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class BookmarkPage extends StatefulWidget {
  final int id;
  final String restrict;
  final bool isNested;

  const BookmarkPage({
    Key? key,
    required this.id,
    this.restrict = "public",
    this.isNested = false,
  }) : super(key: key);

  @override
  _BookmarkPageState createState() => _BookmarkPageState();
}

class _BookmarkPageState extends State<BookmarkPage> {
  late LightSource futureGet;
  String restrict = 'public';
  late ScrollController _scrollController;
  late StreamSubscription<String> subscription;
  String? currentTag;

  @override
  void initState() {
    _scrollController = ScrollController();
    restrict = widget.restrict;
    futureGet = ApiForceSource(
      futureGet: (e) => apiClient.getBookmarksIllust(widget.id, restrict, null),
    );
    super.initState();
    subscription = topStore.topStream.listen((event) {
      if (event == "302") {
        if (_scrollController.hasClients) _scrollController.position.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (accountStore.now != null) {
      if (int.parse(accountStore.now!.userId) == widget.id) {
        final colorScheme = Theme.of(context).colorScheme;
        return Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  bottom: BorderSide(
                    color: colorScheme.outlineVariant.withValues(
                      alpha: userSetting.isEInkMode ? 1.0 : 0.45,
                    ),
                  ),
                ),
              ),
              child: SizedBox(
                height: 52,
                width: double.infinity,
                child: AppReadableContainer(
                  maxWidth: 720,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: buildTopChip(context),
                  ),
                ),
              ),
            ),
            Expanded(
              child: LightingList(
                source: futureGet,
                scrollController: _scrollController,
                isNested: widget.isNested,
              ),
            ),
          ],
        );
      }
      return LightingList(
        isNested: widget.isNested,
        scrollController: _scrollController,
        source: futureGet,
      );
    } else {
      return Container();
    }
  }

  Widget buildTopChip(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEInk = userSetting.isEInkMode;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SortGroup(
            children: [I18n.of(context).public, I18n.of(context).private],
            initIndex: restrict == 'private' ? 1 : 0,
            onChange: (index) {
              HapticUtil.selectionClick();
              if (index == 0)
                setState(() {
                  futureGet = ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict = 'public',
                      currentTag,
                    ),
                  );
                });
              if (index == 1)
                setState(() {
                  futureGet = ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict = 'private',
                      currentTag,
                    ),
                  );
                });
            },
          ),
          const SizedBox(width: 8.0),
          FilterChip(
            showCheckmark: false,
            avatar: const Icon(Icons.tag, size: 17),
            shape: const StadiumBorder(),
            side: BorderSide(
              color: isEInk
                  ? colorScheme.outline
                  : (currentTag != null
                        ? Colors.transparent
                        : colorScheme.outlineVariant.withValues(alpha: 0.6)),
            ),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                currentTag ?? I18n.of(context).tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            selected: currentTag != null,
            visualDensity: VisualDensity.compact,
            onSelected: (_) async {
              HapticUtil.selectionClick();
              final result = await Leader.push(
                context,
                UserBookmarkTagPage(currentTag: currentTag),
              );
              if (result != null && mounted) {
                String? tag = result['tag'];
                String nextRestrict = result['restrict'];
                setState(() {
                  currentTag = tag;
                  restrict = nextRestrict;
                  futureGet = ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict,
                      tag,
                    ),
                  );
                });
              }
            },
          ),
        ],
      ),
    );
  }
}

class BookMarkNestedPage extends StatefulWidget {
  final int id;
  final LightingStore store;
  final NovelLightingStore? novelStore;
  final String portal;

  const BookMarkNestedPage({
    Key? key,
    required this.id,
    required this.store,
    this.novelStore,
    required this.portal,
  }) : super(key: key);

  @override
  State<BookMarkNestedPage> createState() => _BookMarkNestedPageState();
}

class _BookMarkNestedPageState extends State<BookMarkNestedPage>
    with AutomaticKeepAliveClientMixin<BookMarkNestedPage> {
  late ScrollController _scrollController;
  late EasyRefreshController _easyRefreshController;
  late LightingStore _store;
  String restrict = 'public';
  String _novelRestrict = 'public';
  String? currentTag;
  bool _isNovelMode = false;
  bool _novelLoading = false;
  bool _novelHasFetched = false;
  int _illustFetchSeq = 0;
  Future<bool>? _inFlightIllustFetch;
  int _novelFetchSeq = 0;
  Future<void>? _inFlightNovelFetch;
  int _einkPageIndex = 0;
  bool _einkLoadingMore = false;
  bool _einkRefreshing = false;

  bool get _isNovel => _isNovelMode && widget.novelStore != null;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    _scrollController = ScrollController();
    _easyRefreshController = EasyRefreshController(
      controlFinishRefresh: true,
      controlFinishLoad: true,
    );
    _store = widget.store;
    _store.easyRefreshController = _easyRefreshController;
    super.initState();
    _fetchIllustStore();
  }

  @override
  void didUpdateWidget(covariant BookMarkNestedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      _store = widget.store;
      _store.easyRefreshController = _easyRefreshController;
    }
    if (oldWidget.novelStore != widget.novelStore) {
      _novelHasFetched = widget.novelStore?.novels.isNotEmpty ?? false;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _easyRefreshController.dispose();
    super.dispose();
  }

  void _resetRefreshFooter() {
    _easyRefreshController.resetFooter();
    widget.novelStore?.controller.resetFooter();
  }

  Future<void> _fetchIllustStore({bool force = false}) async {
    final int seq = ++_illustFetchSeq;
    final inFlight = _inFlightIllustFetch;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
      if (!mounted || seq != _illustFetchSeq || _isNovel) return;
    }
    final future = _store.fetch(force: force);
    _inFlightIllustFetch = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightIllustFetch, future)) {
        _inFlightIllustFetch = null;
      }
    }
  }

  Future<void> _fetchNovels({bool notifyStart = true}) async {
    final novelStore = widget.novelStore;
    if (novelStore == null) return;
    final int seq = ++_novelFetchSeq;
    final inFlight = _inFlightNovelFetch;
    if (inFlight != null) {
      try {
        await inFlight;
      } catch (_) {}
      if (!mounted || seq != _novelFetchSeq) return;
    }
    if (notifyStart) {
      if (mounted) {
        setState(() {
          _novelLoading = true;
        });
      }
    } else {
      _novelLoading = true;
    }
    final future = novelStore.fetch();
    _inFlightNovelFetch = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightNovelFetch, future)) {
        _inFlightNovelFetch = null;
      }
      if (mounted && seq == _novelFetchSeq) {
        setState(() {
          _novelLoading = false;
          _novelHasFetched = true;
        });
      }
    }
  }

  Widget _buildNovelSliver(BuildContext context) {
    final novelStore = widget.novelStore!;
    final visibleNovels = novelStore.novels
        .where(
          (element) => element.novel != null && !element.novel!.hateByUser(),
        )
        .toList(growable: false);

    if (_novelLoading && visibleNovels.isEmpty) {
      return const SliverToBoxAdapter(
        child: SizedBox(
          height: 200,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (novelStore.errorMessage != null && visibleNovels.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppErrorState(
          message: novelStore.errorMessage,
          onRetry: _fetchNovels,
        ),
      );
    }
    if (_novelHasFetched && visibleNovels.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppEmptyState(
          icon: Icons.bookmark_border_outlined,
          title: I18n.of(context).no_result,
        ),
      );
    }
    return buildResponsiveNovelSliver(
      itemCount: visibleNovels.length,
      tokens: AppTokens.of(context),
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

  int _resolveIllustCrossAxisCount(double availableWidth) {
    final bool isPortrait =
        MediaQuery.maybeOrientationOf(context) != Orientation.landscape;
    return AppFoldableSpec.resolveFeedCrossAxisCount(
      availableWidth: availableWidth,
      adapt: isPortrait ? userSetting.crossAdapt : userSetting.hCrossAdapt,
      adaptWidth: isPortrait
          ? userSetting.crossAdapterWidth
          : userSetting.hCrossAdapterWidth,
      fixedCount: isPortrait ? userSetting.crossCount : userSetting.hCrossCount,
    );
  }

  Future<void> _handleEInkNext({
    required int totalCount,
    required int pageSize,
    required bool hasMore,
  }) async {
    if (_einkLoadingMore || _einkRefreshing) return;
    final totalPages = max(1, (totalCount + pageSize - 1) ~/ max(1, pageSize));
    if (_einkPageIndex + 1 < totalPages) {
      setState(() => _einkPageIndex++);
      if (userSetting.isEInkMode) {
        unawaited(
          EinkEpdService.instance.onPageTurn(
            isTextHeavy: false,
            allowAutoFullRefresh: false,
          ),
        );
      }
      return;
    }
    if (!hasMore) return;
    final prevCount = totalCount;
    setState(() => _einkLoadingMore = true);
    try {
      if (_isNovel) {
        await widget.novelStore!.next();
      } else {
        await _store.fetchNext();
      }
    } finally {
      if (mounted) {
        final newCount = _isNovel
            ? widget.novelStore!.novels
                  .where((e) => e.novel != null && !e.novel!.hateByUser())
                  .length
            : _store.iStores
                  .where(
                    (e) => e.illusts != null && !e.illusts!.hateByUser(ai: false),
                  )
                  .length;
        final nextTotal = max(1, (newCount + pageSize - 1) ~/ max(1, pageSize));
        bool didAdvance = false;
        setState(() {
          _einkLoadingMore = false;
          if (newCount > prevCount && _einkPageIndex + 1 < nextTotal) {
            _einkPageIndex++;
            didAdvance = true;
          } else if (_einkPageIndex >= nextTotal) {
            _einkPageIndex = max(0, nextTotal - 1);
          }
        });
        if (didAdvance && userSetting.isEInkMode) {
          unawaited(
            EinkEpdService.instance.onPageTurn(
              isTextHeavy: false,
              allowAutoFullRefresh: false,
            ),
          );
        }
      }
    }
  }

  Future<void> _handleEInkRefresh() async {
    if (_einkRefreshing || _einkLoadingMore) return;
    setState(() => _einkRefreshing = true);
    try {
      if (_isNovel) {
        await _fetchNovels();
      } else {
        await _fetchIllustStore(force: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _einkRefreshing = false;
          _einkPageIndex = 0;
        });
        if (userSetting.isEInkMode) {
          unawaited(EinkEpdService.instance.refreshFull());
        }
      }
    }
  }

  Widget _buildEInkPagedBookmarks(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final tokens = AppTokens.of(context);
    final userIsMe =
        accountStore.now != null &&
        accountStore.now!.userId == widget.id.toString();
    final showHeader = widget.novelStore != null || userIsMe;
    final availW = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : MediaQuery.sizeOf(context).width;
    final availH = constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : MediaQuery.sizeOf(context).height;
    final cols = _isNovel
        ? novelResponsiveCrossAxisCount(availW)
        : _resolveIllustCrossAxisCount(availW);
    final pageSize = computeEInkPageSize(
      availableHeight: max(200.0, availH - 64.0),
      crossAxisCount: cols,
      isNovelList: _isNovel,
    );

    final visibleNovels = _isNovel
        ? widget.novelStore!.novels
              .where((e) => e.novel != null && !e.novel!.hateByUser())
              .toList(growable: false)
        : const [];
    final visibleIllusts = !_isNovel
        ? _store.iStores
              .where(
                (e) => e.illusts != null && !e.illusts!.hateByUser(ai: false),
              )
              .toList(growable: false)
        : const [];
    final int totalCount =
        _isNovel ? visibleNovels.length : visibleIllusts.length;
    final int totalPages =
        max(1, (totalCount + pageSize - 1) ~/ max(1, pageSize));
    final int safePage = _einkPageIndex.clamp(0, totalPages - 1).toInt();
    final int start = safePage * pageSize;
    final int end = min(totalCount, start + pageSize);
    final int sliceCount = max(0, end - start);
    final hasMore = _isNovel
        ? (widget.novelStore!.nextUrl != null &&
              widget.novelStore!.nextUrl!.isNotEmpty)
        : (_store.nextUrl != null && _store.nextUrl!.isNotEmpty);

    return EInkVerticalSwipePageWrapper(
      currentPage: safePage,
      totalPages: totalPages,
      hasMore: hasMore,
      isLoadingMore: _einkLoadingMore,
      isRefreshing: _einkRefreshing,
      onPrev: safePage > 0
          ? () {
              setState(() => _einkPageIndex = max(0, safePage - 1));
              if (userSetting.isEInkMode) {
                unawaited(
                  EinkEpdService.instance.onPageTurn(
                    isTextHeavy: false,
                    allowAutoFullRefresh: false,
                  ),
                );
              }
            }
          : null,
      onNext: () => _handleEInkNext(
        totalCount: totalCount,
        pageSize: pageSize,
        hasMore: hasMore,
      ),
      onRefresh: _handleEInkRefresh,
      child: CustomScrollView(
        physics: const NeverScrollableScrollPhysics(),
        key: PageStorageKey<String>('${widget.portal}_eink'),
        slivers: [
          showHeader
              ? SliverPinnedOverlapInjector(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                    context,
                  ),
                )
              : SliverOverlapInjector(
                  handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                    context,
                  ),
                ),
          if (showHeader)
            SliverPersistentHeader(
              delegate: SliverChipDelegate(
                Material(
                  color: Theme.of(context).colorScheme.surface,
                  child: Center(
                    child: buildTopChip(context, userIsMe: userIsMe),
                  ),
                ),
                height: 52,
              ),
              pinned: true,
            ),
          if (_isNovel)
            if (_novelLoading && visibleNovels.isEmpty)
              const SliverToBoxAdapter(
                child: SizedBox(
                  height: 200,
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (widget.novelStore!.errorMessage != null &&
                visibleNovels.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppErrorState(
                  message: widget.novelStore!.errorMessage,
                  onRetry: _fetchNovels,
                ),
              )
            else if (_novelHasFetched && visibleNovels.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppEmptyState(
                  icon: Icons.bookmark_border_outlined,
                  title: I18n.of(context).no_result,
                ),
              )
            else
              buildResponsiveNovelSliver(
                itemCount: sliceCount,
                tokens: tokens,
                itemBuilder: (context, localIdx, isGrid) {
                  final store = visibleNovels[start + localIdx];
                  final novel = store.novel!;
                  return NovelCard(
                    id: novel.id,
                    novel: novel,
                    novelStore: store,
                    margin: isGrid ? EdgeInsets.zero : null,
                  );
                },
              )
          else if (_store.errorMessage != null && visibleIllusts.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildErrorContent(context),
            )
          else if (_store.refreshing && visibleIllusts.isEmpty)
            const SliverToBoxAdapter(
              child: SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.all(tokens.spacingXs),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: tokens.spacingXs,
                  mainAxisSpacing: tokens.spacingXs,
                  childAspectRatio: 0.78,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, localIdx) => IllustCard(
                    lightingStore: _store,
                    store: visibleIllusts[start + localIdx],
                    iStores: _store.iStores,
                  ),
                  childCount: sliceCount,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildWorks(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: false,
      child: Builder(
        builder: (BuildContext context) {
          return LayoutBuilder(
            builder: (context, constraints) => Observer(
              builder: (_) {
                if (userSetting.eInkPagedBrowsing) {
                  return _buildEInkPagedBookmarks(context, constraints);
                }
                return EasyRefresh.builder(
                  controller: _isNovel
                      ? widget.novelStore!.controller
                      : _easyRefreshController,
                  onLoad: () {
                    if (_isNovel) {
                      return widget.novelStore!.next();
                    } else {
                      return _store.fetchNext();
                    }
                  },
                  onRefresh: () {
                    if (_isNovel) {
                      return _fetchNovels();
                    } else {
                      return _fetchIllustStore(force: true);
                    }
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
                  childBuilder: (context, phy) {
                    return Observer(
                      builder: (_) {
                        final userIsMe =
                            accountStore.now != null &&
                            accountStore.now!.userId == widget.id.toString();
                        final showHeader = widget.novelStore != null || userIsMe;
                        return CustomScrollView(
                          physics: phy,
                          key: PageStorageKey<String>(widget.portal),
                          slivers: [
                            showHeader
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
                            if (showHeader)
                              SliverPersistentHeader(
                                delegate: SliverChipDelegate(
                                  Material(
                                    color: Theme.of(context).colorScheme.surface,
                                    child: Center(
                                      child: buildTopChip(
                                        context,
                                        userIsMe: userIsMe,
                                      ),
                                    ),
                                  ),
                                  height: 52,
                                ),
                                pinned: true,
                              ),
                            const HeaderLocator.sliver(),
                            if (_isNovel)
                              _buildNovelSliver(context)
                            else if (_store.errorMessage != null &&
                                _store.iStores.isEmpty)
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: _buildErrorContent(context),
                              )
                            else ...[
                              if (_store.refreshing && _store.iStores.isEmpty)
                                const SliverToBoxAdapter(
                                  child: SizedBox(
                                    height: 200,
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                ),
                              SliverWaterfallFlow(
                                gridDelegate: _buildGridDelegate(
                                  constraints.maxWidth,
                                ),
                                delegate: _buildSliverChildBuilderDelegate(
                                  context,
                                ),
                              ),
                            ],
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
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (!_isNovel &&
        widget.novelStore == null &&
        _store.errorMessage != null &&
        _store.iStores.isEmpty) {
      return _buildErrorContent(context);
    }
    return _buildWorks(context);
  }

  Widget _buildErrorContent(BuildContext context) {
    return AppErrorState(
      message: _store.errorMessage?.contains("400") == true
          ? '${I18n.of(context).error_400_hint}\n${_store.errorMessage}'
          : '${_store.errorMessage}',
      onRetry: () {
        _store.fetch(force: true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.novelStore != null) {
      return _buildWorks(context);
    }
    return Observer(
      builder: (_) {
        return _buildContent(context);
      },
    );
  }

  SliverWaterfallFlowDelegate _buildGridDelegate(double availableWidth) {
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: _resolveIllustCrossAxisCount(availableWidth),
    );
  }

  SliverChildBuilderDelegate _buildSliverChildBuilderDelegate(
    BuildContext context,
  ) {
    _store.iStores.removeWhere(
      (element) => element.illusts!.hateByUser(ai: false),
    );
    return SliverChildBuilderDelegate((BuildContext context, int index) {
      return IllustCard(
        lightingStore: _store,
        store: _store.iStores[index],
        iStores: _store.iStores,
      );
    }, childCount: _store.iStores.length);
  }

  Widget buildTopChip(BuildContext context, {required bool userIsMe}) {
    final hasNovel = widget.novelStore != null;
    return Align(
      alignment: Alignment.center,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (hasNovel) ...[
              SortGroup(
                key: const ValueKey('bookmark_type_switcher'),
                children: [I18n.of(context).illust, I18n.of(context).novel],
                initIndex: _isNovelMode ? 1 : 0,
                onChange: (index) {
                  final nextIsNovel = index == 1;
                  if (_isNovelMode == nextIsNovel) return;
                  _resetRefreshFooter();
                  setState(() {
                    _isNovelMode = nextIsNovel;
                    _einkPageIndex = 0;
                  });
                  if (nextIsNovel &&
                      !_novelHasFetched &&
                      widget.novelStore!.novels.isEmpty) {
                    _fetchNovels();
                  }
                },
              ),
              if (userIsMe) const SizedBox(width: 8.0),
            ],
            if (userIsMe && !_isNovel) ...[
              SortGroup(
                key: const ValueKey('illust_bookmark_restrict'),
                children: [I18n.of(context).public, I18n.of(context).private],
                initIndex: restrict == 'private' ? 1 : 0,
                onChange: (index) {
                  final nextRestrict = index == 1 ? 'private' : 'public';
                  if (restrict == nextRestrict) return;
                  HapticUtil.selectionClick();
                  _resetRefreshFooter();
                  setState(() {
                    restrict = nextRestrict;
                    _einkPageIndex = 0;
                  });
                  _store.source = ApiForceSource(
                    futureGet: (bool e) => apiClient.getBookmarksIllust(
                      widget.id,
                      restrict,
                      currentTag,
                    ),
                  );
                  _fetchIllustStore();
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: FilterChip(
                  avatar: const Icon(Icons.tag, size: 18),
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      currentTag ?? I18n.of(context).all,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  selected: currentTag != null,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) async {
                    final result = await Leader.push(
                      context,
                      UserBookmarkTagPage(currentTag: currentTag),
                    );
                    if (result != null && mounted) {
                      String? tag = result['tag'];
                      String nextRestrict = result['restrict'];
                      _resetRefreshFooter();
                      setState(() {
                        currentTag = tag;
                        restrict = nextRestrict;
                        _einkPageIndex = 0;
                      });
                      _store.source = ApiForceSource(
                        futureGet: (bool e) => apiClient.getBookmarksIllust(
                          widget.id,
                          restrict,
                          tag,
                        ),
                      );
                      _fetchIllustStore();
                    }
                  },
                ),
              ),
            ],
            if (userIsMe && _isNovel)
              SortGroup(
                key: const ValueKey('novel_bookmark_restrict'),
                children: [I18n.of(context).public, I18n.of(context).private],
                initIndex: _novelRestrict == 'private' ? 1 : 0,
                onChange: (index) {
                  final nextRestrict = index == 1 ? 'private' : 'public';
                  if (_novelRestrict == nextRestrict) return;
                  HapticUtil.selectionClick();
                  _resetRefreshFooter();
                  setState(() {
                    _novelRestrict = nextRestrict;
                    _einkPageIndex = 0;
                  });
                  widget.novelStore!.novels.clear();
                  widget.novelStore!.source = () =>
                      apiClient.getUserBookmarkNovel(widget.id, nextRestrict);
                  _fetchNovels();
                },
              ),
          ],
        ),
      ),
    );
  }
}
