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

import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_tokens.dart';

/// Compact high-contrast bottom pagination bar tuned for E-Ink displays.
class EInkPaginationBar extends StatelessWidget {
  const EInkPaginationBar({
    super.key,
    required this.currentPage,
    required this.totalPages,
    required this.hasMore,
    required this.isLoadingMore,
    required this.onPrev,
    required this.onNext,
    this.onRefresh,
    this.isRefreshing = false,
  });

  /// Zero-based page index.
  final int currentPage;
  final int totalPages;
  final bool hasMore;
  final bool isLoadingMore;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onRefresh;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final safeTotal = max(1, totalPages);
    final displayPage = (currentPage + 1).clamp(1, safeTotal);
    final canPrev = currentPage > 0 && !isLoadingMore && !isRefreshing;
    final canNext =
        (currentPage + 1 < safeTotal || hasMore) &&
        !isLoadingMore &&
        !isRefreshing;

    final String pageText = isLoadingMore || isRefreshing
        ? (l10n?.paged_browsing_loading ?? 'Loading...')
        : '$displayPage / $safeTotal${hasMore ? '+' : ''}';

    final BorderSide borderSide = BorderSide(
      color: userSetting.isEInkMode
          ? colorScheme.outline
          : colorScheme.outlineVariant,
      width: 1,
    );

    return Material(
      color: colorScheme.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: borderSide)),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingSm,
              vertical: tokens.spacingXs,
            ),
            child: Row(
              children: [
                if (onRefresh != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n?.retry ?? 'Refresh',
                    onPressed: (isRefreshing || isLoadingMore)
                        ? null
                        : onRefresh,
                    icon: const Icon(Icons.refresh, size: 20),
                  ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: canPrev ? onPrev : null,
                    style: OutlinedButton.styleFrom(
                      side: borderSide,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingSm,
                        vertical: tokens.spacingXs,
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: Text(
                      l10n?.paged_browsing_prev ?? 'Prev',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: tokens.spacingMd),
                  child: Text(
                    pageText,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: canNext ? onNext : null,
                    style: OutlinedButton.styleFrom(
                      side: borderSide,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingSm,
                        vertical: tokens.spacingXs,
                      ),
                    ),
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: Text(
                      l10n?.paged_browsing_next ?? 'Next',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
    final rows = (usableHeight / 172.0).floor().clamp(3, 6);
    return cols * rows;
  }
  final rows = (usableHeight / 220.0).floor().clamp(2, 4);
  return cols * rows;
}

/// Discrete page-by-page browsing container for illustration grids and novel
/// lists, replacing continuous waterfall scrolling on E-Ink displays to cut
/// partial/full screen refreshes and ghosting.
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
  }

  Future<void> _goNext(int pageSize) async {
    if (_loadingMore || _refreshing) return;
    final totalPages = _totalPagesFor(pageSize);
    if (_pageIndex + 1 < totalPages) {
      setState(() {
        _pendingAdvanceAfterLoad = false;
        _pageIndex++;
      });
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
        setState(() {
          _loadingMore = false;
          if (_pendingAdvanceAfterLoad &&
              widget.itemCount > _countBeforeLoadMore &&
              _pageIndex + 1 < nextTotalPages) {
            _pageIndex++;
            _pendingAdvanceAfterLoad = false;
          } else if (_pageIndex >= nextTotalPages) {
            _pageIndex = max(0, nextTotalPages - 1);
          }
        });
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
      }
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.mediaTrackNext) {
      _goNext(_lastPageSize);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.mediaTrackPrevious) {
      _goPrev();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);

    return Focus(
      onKeyEvent: _handleKeyEvent,
      child: LayoutBuilder(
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
          const barReserve = 58.0;
          final gridAreaHeight = max(180.0, maxH - barReserve);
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

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHeader) widget.header!,
              Expanded(child: pageBody),
              EInkPaginationBar(
                currentPage: safePage,
                totalPages: totalPages,
                hasMore: widget.hasMore?.call() ?? false,
                isLoadingMore: _loadingMore,
                isRefreshing: _refreshing,
                onPrev: safePage > 0 ? _goPrev : null,
                onNext: () => _goNext(pageSize),
                onRefresh: widget.onRefresh != null ? _handleRefresh : null,
              ),
            ],
          );
        },
      ),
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
    final verticalPad = spacing * 2;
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
        spacing,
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
    final spacing = tokens.spacingSm;
    if (!isGrid) {
      return SingleChildScrollView(
        key: ValueKey<String>('eink_novel_list_page_$startIndex'),
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          mediaPadding.left,
          spacing,
          mediaPadding.right,
          spacing,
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
      physics: const ClampingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        tokens.spacingMd + mediaPadding.left,
        spacing,
        tokens.spacingMd + mediaPadding.right,
        spacing,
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
