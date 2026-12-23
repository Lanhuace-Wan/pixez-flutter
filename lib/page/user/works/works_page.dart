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
import 'package:flutter/rendering.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/eink_epd_service.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class WorksPage extends StatefulWidget {
  final int id;
  final String portal;
  final LightingStore store;
  final NovelLightingStore? novelStore;
  final String workType;
  final ValueChanged<String> onWorkTypeChange;

  const WorksPage({
    Key? key,
    required this.id,
    required this.store,
    this.novelStore,
    required this.portal,
    required this.workType,
    required this.onWorkTypeChange,
  }) : super(key: key);

  @override
  _WorksPageState createState() => _WorksPageState();
}

class _WorksPageState extends State<WorksPage>
    with AutomaticKeepAliveClientMixin<WorksPage> {
  late LightingStore _store;
  late EasyRefreshController _easyRefreshController;
  late String _workType;
  bool _novelLoading = false;
  bool _novelHasFetched = false;
  int _illustFetchSeq = 0;
  Future<bool>? _inFlightIllustFetch;
  int _novelFetchSeq = 0;
  Future<void>? _inFlightNovelFetch;
  int _einkPageIndex = 0;
  bool _einkLoadingMore = false;
  bool _einkRefreshing = false;

  bool get _isNovel => _workType == 'novel' && widget.novelStore != null;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    _easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _store = widget.store;
    _store.easyRefreshController = _easyRefreshController;
    _workType = widget.workType;
    super.initState();
    if (_isNovel) {
      if (widget.novelStore!.novels.isEmpty) {
        _fetchNovels(notifyStart: false);
      } else {
        _novelHasFetched = true;
      }
    } else {
      _fetchIllustStore();
    }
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

  @override
  void didUpdateWidget(covariant WorksPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      _store = widget.store;
      _store.easyRefreshController = _easyRefreshController;
    }
    if (oldWidget.novelStore != widget.novelStore) {
      _novelHasFetched = widget.novelStore?.novels.isNotEmpty ?? false;
    }
    if (widget.workType != _workType) {
      _workType = widget.workType;
      _resetRefreshFooter();
      if (_isNovel) {
        if (!_novelHasFetched && widget.novelStore!.novels.isEmpty) {
          _fetchNovels(notifyStart: false);
        }
      } else {
        final apiType = _workType == 'manga' ? 'manga' : 'illust';
        _store.source = ApiForceSource(
          futureGet: (bool e) => apiClient.getUserIllusts(widget.id, apiType),
        );
        _fetchIllustStore();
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

  @override
  void dispose() {
    _easyRefreshController.dispose();
    _store.dispose();
    super.dispose();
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
          icon: Icons.menu_book_outlined,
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

  Widget _buildEInkPagedWorks(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final tokens = AppTokens.of(context);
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
          SliverPinnedOverlapInjector(
            handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          ),
          SliverPersistentHeader(
            delegate: SliverChipDelegate(
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(
                    bottom: BorderSide(
                      color: Theme.of(
                        context,
                      ).colorScheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                child: Center(child: _buildSortChip()),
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
                  icon: Icons.menu_book_outlined,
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
                  return _buildEInkPagedWorks(context, constraints);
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
                        return CustomScrollView(
                          physics: phy,
                          key: PageStorageKey<String>(widget.portal),
                          slivers: [
                            SliverPinnedOverlapInjector(
                              handle:
                                  NestedScrollView.sliverOverlapAbsorberHandleFor(
                                    context,
                                  ),
                            ),
                            const HeaderLocator.sliver(),
                            SliverPersistentHeader(
                              delegate: SliverChipDelegate(
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.surface,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .outlineVariant
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                  ),
                                  child: Center(child: _buildSortChip()),
                                ),
                                height: 52,
                              ),
                              pinned: true,
                            ),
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

  Widget _buildSortChip() {
    final hasNovel = widget.novelStore != null;
    final initIndex = _workType == 'novel' && hasNovel
        ? 2
        : (_workType == 'manga' ? 1 : 0);
    return SortGroup(
      onChange: (index) {
        final String type = switch (index) {
          2 when hasNovel => 'novel',
          1 => 'manga',
          _ => 'illust',
        };
        if (type == _workType) return;
        _resetRefreshFooter();
        setState(() {
          _workType = type;
          _einkPageIndex = 0;
        });
        widget.onWorkTypeChange(_workType);
        if (type == 'novel' && hasNovel) {
          if (!_novelHasFetched && widget.novelStore!.novels.isEmpty) {
            _fetchNovels();
          }
        } else {
          _store.source = ApiForceSource(
            futureGet: (bool e) => apiClient.getUserIllusts(widget.id, type),
          );
          _fetchIllustStore();
        }
      },
      children: [
        I18n.of(context).illust,
        I18n.of(context).manga,
        if (hasNovel) I18n.of(context).novel,
      ],
      initIndex: initIndex,
    );
  }
}

class SliverPinnedOverlapInjector extends SingleChildRenderObjectWidget {
  const SliverPinnedOverlapInjector({
    required this.handle,
    Key? key,
  }) : super(key: key);

  final SliverOverlapAbsorberHandle handle;

  @override
  RenderSliverPinnedOverlapInjector createRenderObject(BuildContext context) {
    return RenderSliverPinnedOverlapInjector(
      handle: handle,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSliverPinnedOverlapInjector renderObject,
  ) {
    renderObject.handle = handle;
  }
}

class RenderSliverPinnedOverlapInjector extends RenderSliver {
  RenderSliverPinnedOverlapInjector({
    required SliverOverlapAbsorberHandle handle,
  }) : _handle = handle;

  double? _currentLayoutExtent;
  double? _currentMaxExtent;

  SliverOverlapAbsorberHandle get handle => _handle;
  SliverOverlapAbsorberHandle _handle;

  set handle(SliverOverlapAbsorberHandle value) {
    if (handle == value) return;
    if (attached) {
      handle.removeListener(markNeedsLayout);
    }
    _handle = value;
    if (attached) {
      handle.addListener(markNeedsLayout);
      if (handle.layoutExtent != _currentLayoutExtent ||
          handle.scrollExtent != _currentMaxExtent) markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    handle.addListener(markNeedsLayout);
    if (handle.layoutExtent != _currentLayoutExtent ||
        handle.scrollExtent != _currentMaxExtent) markNeedsLayout();
  }

  @override
  void detach() {
    handle.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    _currentLayoutExtent = handle.layoutExtent;

    final paintedExtent = min(
      _currentLayoutExtent!,
      constraints.remainingPaintExtent - constraints.overlap,
    );

    geometry = SliverGeometry(
      paintExtent: paintedExtent,
      maxPaintExtent: _currentLayoutExtent!,
      maxScrollObstructionExtent: _currentLayoutExtent!,
      paintOrigin: constraints.overlap,
      scrollExtent: _currentLayoutExtent!,
      layoutExtent: max(0, paintedExtent - constraints.scrollOffset),
      hasVisualOverflow: paintedExtent < _currentLayoutExtent!,
    );
  }
}

class SliverChipDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  double height = 45;

  SliverChipDelegate(this.child, {this.height = 45});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(SliverChipDelegate oldDelegate) {
    return oldDelegate.child != child || oldDelegate.height != height;
  }
}
