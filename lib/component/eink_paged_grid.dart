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
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/eink_epd_service.dart';

/// Compact zero-layout-height page indicator pill overlaid at bottom-right so
/// E-Ink paginated browsing preserves 100% of vertical screen real estate.
class EInkPageIndicatorBadge extends StatelessWidget {
  const EInkPageIndicatorBadge({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.hasMore,
    required this.isLoadingMore,
    this.isRefreshing = false,
  });

  final int currentPage;
  final int totalPages;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final safeTotal = max(1, totalPages);
    final displayPage = (currentPage + 1).clamp(1, safeTotal);

    final String label = (isLoadingMore || isRefreshing)
        ? (l10n?.paged_browsing_loading ?? 'Loading...')
        : '$displayPage / $safeTotal${hasMore ? '+' : ''}';

    return IgnorePointer(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            right: tokens.spacingSm,
            bottom: tokens.spacingXs,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(
                alpha: userSetting.isEInkMode ? 0.96 : 0.88,
              ),
              borderRadius: BorderRadius.circular(tokens.radiusSm),
              border: Border.all(
                color: userSetting.isEInkMode
                    ? colorScheme.outline
                    : colorScheme.outlineVariant,
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a paginated E-Ink feed pane with natural vertical-swipe page turns
/// (swipe UP -> next page, swipe DOWN -> previous page / refresh on page 1),
/// keyboard/page-turner keys, and a zero-height floating page indicator badge.
class EInkVerticalSwipePageWrapper extends StatefulWidget {
  const EInkVerticalSwipePageWrapper({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onPrev,
    required this.onNext,
    required this.child,
    this.onRefresh,
    this.isRefreshing = false,
  });

  final int currentPage;
  final int totalPages;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onRefresh;
  final bool isRefreshing;
  final Widget child;

  @override
  State<EInkVerticalSwipePageWrapper> createState() =>
      _EInkVerticalSwipePageWrapperState();
}

class _EInkVerticalSwipePageWrapperState
    extends State<EInkVerticalSwipePageWrapper> {
  static const double _swipeDistanceThreshold = 36.0;
  static const double _swipeVelocityThreshold = 220.0;
  static const double _refreshDistanceThreshold = 64.0;
  static const double _refreshVelocityThreshold = 320.0;

  double _dragDy = 0.0;

  void _handleDragStart(DragStartDetails details) {
    _dragDy = 0.0;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _dragDy += details.delta.dy;
  }

  void _handleDragEnd(DragEndDetails details) {
    final dy = _dragDy;
    _dragDy = 0.0;
    if (widget.isLoadingMore || widget.isRefreshing) return;

    final velocity = details.primaryVelocity ?? 0.0;
    // Swipe UP (finger moves toward top, negative dy) -> next page (downward).
    if (dy <= -_swipeDistanceThreshold ||
        (dy < -8.0 && velocity <= -_swipeVelocityThreshold)) {
      widget.onNext?.call();
      return;
    }
    // Swipe DOWN (finger moves toward bottom, positive dy) -> previous page
    // (upward), or pull-to-refresh when already on page 1.
    if (dy >= _swipeDistanceThreshold ||
        (dy > 8.0 && velocity >= _swipeVelocityThreshold)) {
      if (widget.currentPage > 0) {
        widget.onPrev?.call();
      } else if (dy >= _refreshDistanceThreshold ||
          velocity >= _refreshVelocityThreshold) {
        widget.onRefresh?.call();
      }
    }
  }

  void _handleDragCancel() {
    _dragDy = 0.0;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.mediaTrackNext) {
      widget.onNext?.call();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.mediaTrackPrevious) {
      widget.onPrev?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: _handleKeyEvent,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _handleDragStart,
        onVerticalDragUpdate: _handleDragUpdate,
        onVerticalDragEnd: _handleDragEnd,
        onVerticalDragCancel: _handleDragCancel,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            Align(
              alignment: Alignment.bottomRight,
              child: EInkPageIndicatorBadge(
                currentPage: widget.currentPage,
                totalPages: widget.totalPages,
                hasMore: widget.hasMore,
                isLoadingMore: widget.isLoadingMore,
                isRefreshing: widget.isRefreshing,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Computes an optimal discrete page size for an E-Ink grid or novel list given
/// viewport dimensions, avoiding partial scrollbars and excessive refreshes.
int computeEInkPageSize({
  required double availableHeight,
  required int crossAxisCount,
  required bool isNovelList,
}) {
  final cols = max(1, crossAxisCount);
  final usableHeight = max(200.0, availableHeight);
  if (isNovelList) {
    final rows = (usableHeight / 140.0).floor().clamp(3, 6);
    return cols * rows;
  }
  final rows = (usableHeight / 220.0).floor().clamp(2, 4);
  return cols * rows;
}

/// Discrete page-by-page browsing container for illustration grids and novel
/// lists, replacing continuous waterfall scrolling on E-Ink displays to cut
/// partial/full screen refreshes and ghosting while keeping full screen height
/// via vertical swipe turns (swipe UP -> next page, swipe DOWN -> previous).
class EInkPagedFeedView extends StatefulWidget {
  const EInkPagedFeedView({
    super.key,
    required this.itemCount,
    required this.crossAxisCountBuilder,
    required this.itemBuilder,
    this.isNovelList = false,
    this.header,
    this.persistHeader = false,
    this.hasMore,
    this.onLoadMore,
    this.onRefresh,
    this.resetKey,
    this.emptyBuilder,
  });

  final int itemCount;
  final int Function(double availableWidth) crossAxisCountBuilder;
  final Widget Function(BuildContext context, int index, bool isGrid)
  itemBuilder;
  final bool isNovelList;
  final Widget? header;
  final bool persistHeader;
  final bool Function()? hasMore;
  final Future<void> Function()? onLoadMore;
  final Future<void> Function()? onRefresh;
  final Object? resetKey;
  final WidgetBuilder? emptyBuilder;

  @override
  State<EInkPagedFeedView> createState() => _EInkPagedFeedViewState();
}

class _EInkPagedFeedViewState extends State<EInkPagedFeedView> {
  int _pageIndex = 0;
  bool _loadingMore = false;
  bool _refreshing = false;
  int _lastPageSize = 6;
  bool _pendingAdvanceAfterLoad = false;
  int _countBeforeLoadMore = 0;

  @override
  void didUpdateWidget(covariant EInkPagedFeedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetKey != widget.resetKey) {
      _pageIndex = 0;
      _pendingAdvanceAfterLoad = false;
    } else if (_pendingAdvanceAfterLoad &&
        widget.itemCount > _countBeforeLoadMore) {
      final nextTotalPages = _totalPagesFor(_lastPageSize);
      if (_pageIndex + 1 < nextTotalPages) {
        _pageIndex++;
        if (userSetting.isEInkMode) {
          unawaited(
            EinkEpdService.instance.onPageTurn(
              isTextHeavy: false,
              allowAutoFullRefresh: false,
            ),
          );
        }
      }
      _pendingAdvanceAfterLoad = false;
    }
  }

  int _totalPagesFor(int pageSize) {
    if (widget.itemCount <= 0) return 1;
    return (widget.itemCount + pageSize - 1) ~/ max(1, pageSize);
  }

  void _goPrev() {
    if (_pageIndex <= 0 || _loadingMore || _refreshing) return;
    setState(() {
      _pendingAdvanceAfterLoad = false;
      _pageIndex = max(0, _pageIndex - 1);
    });
    if (userSetting.isEInkMode) {
      unawaited(
        EinkEpdService.instance.onPageTurn(
          isTextHeavy: false,
          allowAutoFullRefresh: false,
        ),
      );
    }
  }

  Future<void> _goNext(int pageSize) async {
    if (_loadingMore || _refreshing) return;
    final totalPages = _totalPagesFor(pageSize);
    if (_pageIndex + 1 < totalPages) {
      setState(() {
        _pendingAdvanceAfterLoad = false;
        _pageIndex++;
      });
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
    final canLoadMore = widget.hasMore?.call() ?? false;
    if (!canLoadMore || widget.onLoadMore == null) return;

    _countBeforeLoadMore = widget.itemCount;
    _pendingAdvanceAfterLoad = true;
    setState(() {
      _loadingMore = true;
    });
    try {
      await widget.onLoadMore!();
    } finally {
      if (mounted) {
        final nextTotalPages = _totalPagesFor(pageSize);
        bool didAdvance = false;
        setState(() {
          _loadingMore = false;
          if (_pendingAdvanceAfterLoad &&
              widget.itemCount > _countBeforeLoadMore &&
              _pageIndex + 1 < nextTotalPages) {
            _pageIndex++;
            _pendingAdvanceAfterLoad = false;
            didAdvance = true;
          } else if (_pageIndex >= nextTotalPages) {
            _pageIndex = max(0, nextTotalPages - 1);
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

  Future<void> _handleRefresh() async {
    if (_refreshing || _loadingMore || widget.onRefresh == null) return;
    setState(() {
      _pendingAdvanceAfterLoad = false;
      _refreshing = true;
    });
    try {
      await widget.onRefresh!();
    } finally {
      if (mounted) {
        setState(() {
          _refreshing = false;
          _pageIndex = 0;
        });
        if (userSetting.isEInkMode) {
          unawaited(EinkEpdService.instance.refreshFull());
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final maxH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.sizeOf(context).height;
        final contentWidth = max(120.0, maxW - mediaPadding.horizontal);
        final cols = max(1, widget.crossAxisCountBuilder(contentWidth));
        final isGrid = cols > 1;
        final gridAreaHeight = max(180.0, maxH - mediaPadding.bottom);
        final pageSize = computeEInkPageSize(
          availableHeight: gridAreaHeight,
          crossAxisCount: cols,
          isNovelList: widget.isNovelList,
        );
        _lastPageSize = pageSize;

        final int totalPages = _totalPagesFor(pageSize);
        final int safePage = _pageIndex.clamp(0, max(0, totalPages - 1)).toInt();
        final int startIndex = safePage * pageSize;
        final int endIndex = min(widget.itemCount, startIndex + pageSize);
        final int sliceCount = max(0, endIndex - startIndex);
        final showHeader =
            widget.header != null && (widget.persistHeader || safePage == 0);

        final Widget pageBody;
        if (widget.itemCount == 0 && widget.emptyBuilder != null) {
          pageBody = widget.emptyBuilder!(context);
        } else if (widget.isNovelList) {
          pageBody = _buildNovelPageBody(
            context,
            tokens: tokens,
            mediaPadding: mediaPadding,
            cols: cols,
            isGrid: isGrid,
            startIndex: startIndex,
            sliceCount: sliceCount,
          );
        } else {
          pageBody = LayoutBuilder(
            builder: (gridContext, gridConstraints) {
              final availH = gridConstraints.maxHeight.isFinite
                  ? gridConstraints.maxHeight
                  : gridAreaHeight;
              return _buildIllustPageBody(
                gridContext,
                tokens: tokens,
                mediaPadding: mediaPadding,
                cols: cols,
                isGrid: isGrid,
                startIndex: startIndex,
                sliceCount: sliceCount,
                pageSize: pageSize,
                contentWidth: contentWidth,
                gridAreaHeight: availH,
              );
            },
          );
        }

        return EInkVerticalSwipePageWrapper(
          currentPage: safePage,
          totalPages: totalPages,
          hasMore: widget.hasMore?.call() ?? false,
          isLoadingMore: _loadingMore,
          isRefreshing: _refreshing,
          onPrev: safePage > 0 ? _goPrev : null,
          onNext: () => _goNext(pageSize),
          onRefresh: widget.onRefresh != null ? _handleRefresh : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHeader) widget.header!,
              Expanded(child: pageBody),
            ],
          ),
        );
      },
    );
  }

  Widget _buildIllustPageBody(
    BuildContext context, {
    required AppTokens tokens,
    required EdgeInsets mediaPadding,
    required int cols,
    required bool isGrid,
    required int startIndex,
    required int sliceCount,
    required int pageSize,
    required double contentWidth,
    required double gridAreaHeight,
  }) {
    final rows = max(1, (pageSize / cols).ceil());
    final spacing = tokens.spacingXs;
    final horizontalPad = spacing * 2;
    final verticalPad = spacing * 2 + mediaPadding.bottom;
    final effectiveHeight = max(160.0, gridAreaHeight);
    final cellWidth = max(
      48.0,
      (contentWidth - horizontalPad - spacing * (cols - 1)) / cols,
    );
    final cellHeight = max(
      72.0,
      (effectiveHeight - verticalPad - spacing * (rows - 1)) / rows,
    );
    final aspectRatio = (cellWidth / cellHeight).clamp(0.55, 1.55);

    return GridView.builder(
      key: ValueKey<String>('eink_illust_page_$startIndex'),
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        spacing + mediaPadding.left,
        spacing,
        spacing + mediaPadding.right,
        spacing + mediaPadding.bottom,
      ),
      itemCount: sliceCount,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
        childAspectRatio: aspectRatio,
      ),
      itemBuilder: (context, localIndex) {
        return widget.itemBuilder(context, startIndex + localIndex, isGrid);
      },
    );
  }

  Widget _buildNovelPageBody(
    BuildContext context, {
    required AppTokens tokens,
    required EdgeInsets mediaPadding,
    required int cols,
    required bool isGrid,
    required int startIndex,
    required int sliceCount,
  }) {
    final spacing = userSetting.isEInkMode
        ? tokens.spacingXs
        : tokens.spacingSm;
    if (!isGrid) {
      return SingleChildScrollView(
        key: ValueKey<String>('eink_novel_list_page_$startIndex'),
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          mediaPadding.left,
          spacing,
          mediaPadding.right,
          spacing + mediaPadding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < sliceCount; i++)
              widget.itemBuilder(context, startIndex + i, false),
          ],
        ),
      );
    }

    final rowCount = (sliceCount + cols - 1) ~/ cols;
    return SingleChildScrollView(
      key: ValueKey<String>('eink_novel_grid_page_$startIndex'),
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        tokens.spacingMd + mediaPadding.left,
        spacing,
        tokens.spacingMd + mediaPadding.right,
        spacing + mediaPadding.bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var r = 0; r < rowCount; r++) ...[
            if (r > 0) SizedBox(height: tokens.spacingSm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = 0; c < cols; c++) ...[
                  if (c > 0) SizedBox(width: tokens.spacingSm),
                  Expanded(
                    child: (r * cols + c) < sliceCount
                        ? widget.itemBuilder(
                            context,
                            startIndex + r * cols + c,
                            true,
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
