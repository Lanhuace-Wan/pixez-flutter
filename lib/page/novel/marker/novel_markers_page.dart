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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_markers_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

/// Pixiv cloud novel reading markers (`GET /v2/novel/markers` / しおり).
///
/// Separate from Pixiv novel collections/favorites (`❤️` `/v1/user/bookmarks/novel`),
/// each entry remembers the user's cloud reading marker page (`1-based`) and
/// opens directly at that `[newpage]` page inside [NovelViewerPage].
class NovelMarkersPage extends StatefulWidget {
  const NovelMarkersPage({super.key});

  @override
  State<NovelMarkersPage> createState() => _NovelMarkersPageState();
}

class _NovelMarkersPageState extends State<NovelMarkersPage>
    with AutomaticKeepAliveClientMixin {
  final EasyRefreshController _controller = EasyRefreshController(
    controlFinishRefresh: true,
    controlFinishLoad: true,
  );
  final List<MarkedNovel> _items = <MarkedNovel>[];
  String? _nextUrl;
  String? _errorMessage;
  bool _isInitialLoading = true;
  bool _isFetching = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    if (accountStore.now == null) {
      if (mounted) {
        setState(() {
          _isInitialLoading = false;
          _errorMessage = null;
        });
      }
      return;
    }
    if (_isFetching) return;
    _isFetching = true;
    if (mounted && _items.isEmpty) {
      setState(() {
        _isInitialLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final response = await apiClient.getNovelMarkers();
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Unexpected novel markers payload');
      }
      final parsed = NovelMarkersResponse.fromJson(data);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(parsed.markedNovels);
        _nextUrl = parsed.nextUrl;
        _errorMessage = null;
        _isInitialLoading = false;
      });
      _controller.finishRefresh(IndicatorResult.success);
      _controller.finishLoad(
        _nextUrl == null ? IndicatorResult.noMore : IndicatorResult.success,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isInitialLoading = false;
      });
      _controller.finishRefresh(IndicatorResult.fail);
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _loadMore() async {
    final next = _nextUrl;
    if (next == null || next.isEmpty) {
      _controller.finishLoad(IndicatorResult.noMore);
      return;
    }
    if (_isFetching) return;
    _isFetching = true;
    try {
      final response = await apiClient.getNext(next);
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Unexpected novel markers next_url payload');
      }
      final parsed = NovelMarkersResponse.fromJson(data);
      if (!mounted) return;
      setState(() {
        final existingIds = _items.map((e) => e.novel.id).toSet();
        for (final entry in parsed.markedNovels) {
          if (existingIds.add(entry.novel.id)) {
            _items.add(entry);
          }
        }
        _nextUrl = parsed.nextUrl;
      });
      _controller.finishLoad(
        _nextUrl == null ? IndicatorResult.noMore : IndicatorResult.success,
      );
    } catch (_) {
      if (mounted) {
        _controller.finishLoad(IndicatorResult.fail);
      }
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _removeMarker(MarkedNovel entry) async {
    final index = _items.indexWhere((e) => e.novel.id == entry.novel.id);
    if (index < 0) return;
    final l10n = I18n.of(context);
    HapticUtil.light();
    setState(() {
      _items.removeAt(index);
    });
    try {
      await apiClient.postNovelMarkerDelete(entry.novel.id);
      if (!mounted) return;
      AppFeedback.showMessage(
        l10n.novel_marker_removed,
        context: context,
        duration: const Duration(seconds: 1),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final insertAt = index.clamp(0, _items.length);
        _items.insert(insertAt, entry);
      });
      AppFeedback.showMessage(
        l10n.failed,
        context: context,
        duration: const Duration(seconds: 1),
      );
    }
  }

  Widget _buildMarkedTile(BuildContext context, MarkedNovel entry) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = I18n.of(context);
    final page = entry.novelMarker.page;
    final isEInk = userSetting.isEInkMode;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: Border.all(
          color: isEInk
              ? colorScheme.outline
              : colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          NovelCard(
            id: entry.novel.id,
            novel: entry.novel,
            initialMarkerPage: page,
            margin: EdgeInsets.zero,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.spacingMd,
              2.0,
              tokens.spacingXs,
              tokens.spacingXs,
            ),
            child: Row(
              children: <Widget>[
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.spacingSm + 2,
                    vertical: 4.0,
                  ),
                  decoration: BoxDecoration(
                    color: isEInk
                        ? colorScheme.surfaceContainerLow
                        : colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(tokens.radiusFull),
                    border: isEInk
                        ? Border.all(color: colorScheme.outline)
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.bookmark,
                        size: 14,
                        color: isEInk
                            ? colorScheme.onSurface
                            : colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.novel_marker_page(page),
                        style: textTheme.labelSmall?.copyWith(
                          color: isEInk
                              ? colorScheme.onSurface
                              : colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: l10n.novel_reader_remove_bookmark_position,
                  onPressed: () => _removeMarker(entry),
                  icon: Icon(
                    Icons.bookmark_remove_outlined,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);

    return Observer(
      builder: (context) {
        if (accountStore.now == null) {
          return SafeArea(
            top: false,
            child: AppEmptyState(
              icon: Icons.bookmark_border,
              title: l10n.novel_markers,
              subtitle: l10n.novel_markers_empty_hint,
            ),
          );
        }

        final visibleItems = _items
            .where((entry) => !entry.novel.hateByUser())
            .toList(growable: false);

        return EasyRefresh.builder(
          controller: _controller,
          header: PixezDefault.header(context),
          footer: PixezDefault.footer(context),
          onRefresh: _fetch,
          onLoad: _loadMore,
          childBuilder: (context, physics) {
            if (_isInitialLoading && visibleItems.isEmpty) {
              return CustomScrollView(
                physics: physics,
                slivers: const <Widget>[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              );
            }
            if (_errorMessage != null && visibleItems.isEmpty) {
              return CustomScrollView(
                physics: physics,
                slivers: <Widget>[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: SafeArea(
                      top: false,
                      child: AppErrorState(
                        message: _errorMessage,
                        onRetry: _fetch,
                      ),
                    ),
                  ),
                ],
              );
            }
            if (visibleItems.isEmpty) {
              return CustomScrollView(
                physics: physics,
                slivers: <Widget>[
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: SafeArea(
                      top: false,
                      child: AppEmptyState(
                        icon: Icons.bookmark_border,
                        title: l10n.novel_markers_empty,
                        subtitle: l10n.novel_markers_empty_hint,
                      ),
                    ),
                  ),
                ],
              );
            }

            return LayoutBuilder(
              builder: (context, constraints) {
                final EdgeInsets mediaPadding =
                    MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
                final double maxWidth = constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final double usableWidth = max(
                  0.0,
                  maxWidth - mediaPadding.horizontal,
                );
                final int columnCount = usableWidth >= 720.0 ? 2 : 1;
                final double horizontalPad = tokens.spacingMd;
                final double gap = tokens.spacingSm;
                final EdgeInsets listPadding = EdgeInsets.fromLTRB(
                  horizontalPad + mediaPadding.left,
                  tokens.spacingSm,
                  horizontalPad + mediaPadding.right,
                  tokens.spacingLg + mediaPadding.bottom,
                );

                if (columnCount == 1) {
                  return ListView.separated(
                    physics: physics,
                    padding: listPadding,
                    itemCount: visibleItems.length,
                    separatorBuilder: (_, _) => SizedBox(height: gap),
                    itemBuilder: (context, index) =>
                        _buildMarkedTile(context, visibleItems[index]),
                  );
                }

                final int rowCount =
                    (visibleItems.length + columnCount - 1) ~/ columnCount;
                return ListView.separated(
                  physics: physics,
                  padding: listPadding,
                  itemCount: rowCount,
                  separatorBuilder: (_, _) => SizedBox(height: gap),
                  itemBuilder: (context, rowIndex) {
                    final int first = rowIndex * columnCount;
                    final int second = first + 1;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: _buildMarkedTile(context, visibleItems[first]),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          child: second < visibleItems.length
                              ? _buildMarkedTile(context, visibleItems[second])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}
