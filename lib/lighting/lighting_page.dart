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
import 'package:mobx/mobx.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class WaterFallLoading extends StatefulWidget {
  const WaterFallLoading({super.key});

  @override
  State<WaterFallLoading> createState() => _WaterFallLoadingState();
}

class _WaterFallLoadingState extends State<WaterFallLoading> {
  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator());
  }
}

class LightingList extends StatefulWidget {
  final LightSource source;
  final Widget? header;
  final bool? isNested;
  final ScrollController? scrollController;
  final String? portal;
  final bool? ai;
  final bool Function(Illusts)? filter;

  const LightingList({
    super.key,
    required this.source,
    this.header,
    this.isNested,
    this.scrollController,
    this.portal,
    this.ai,
    this.filter,
  });

  @override
  State<LightingList> createState() => _LightingListState();
}

class _LightingListState extends State<LightingList> {
  late LightingStore _store;
  late bool _isNested;
  late ScrollController _scrollController;
  late bool _ai;

  @override
  void didUpdateWidget(LightingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) {
      _store.source = widget.source;
      _fetch();
    }
  }

  Future<void> _fetch() async {
    await _store.fetch(force: true);
    if (!_isNested &&
        _store.errorMessage == null &&
        _store.iStores.isNotEmpty &&
        _scrollController.hasClients) {
      _scrollController.position.jumpTo(0.0);
    }
  }

  ReactionDisposer? disposer;

  @override
  void initState() {
    _ai = widget.ai ?? false;
    _isNested = widget.isNested ?? false;
    _scrollController = widget.scrollController ?? ScrollController();
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _store = LightingStore(widget.source);
    _store.easyRefreshController = _refreshController;
    super.initState();
    _store.fetch();
  }

  @override
  void dispose() {
    if (widget.scrollController == null) {
      _scrollController.dispose();
    }
    _store.dispose();
    _refreshController.dispose();
    super.dispose();
  }

  bool backToTopVisible = false;

  @override
  Widget build(BuildContext context) {
    return Observer(builder: (_) => _buildContent(context));
  }

  late EasyRefreshController _refreshController;

  Widget _buildWithoutHeader(BuildContext context) {
    final tokens = AppTokens.of(context);
    _store.iStores.removeWhere((element) {
      if (element.illusts!.hateByUser(ai: _ai)) return true;
      if (widget.filter != null && !widget.filter!(element.illusts!)) {
        return true;
      }
      return false;
    });
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (widget.isNested == true) {
          return false;
        }
        ScrollMetrics metrics = notification.metrics;
        if (backToTopVisible == metrics.atEdge && mounted) {
          setState(() {
            backToTopVisible = !backToTopVisible;
          });
        }
        return false;
      },
      child: LayoutBuilder(
        builder: (context, constraints) => EasyRefresh.builder(
          controller: _refreshController,
          header: PixezDefault.header(context),
          footer: PixezDefault.footer(context),
          scrollController: _scrollController,
          onRefresh: () {
            _store.fetch(force: true);
          },
          onLoad: () {
            _store.fetchNext();
          },
          childBuilder: (context, physics) {
            final mediaPadding = MediaQuery.paddingOf(context);
            final double contentWidth =
                (constraints.maxWidth - mediaPadding.horizontal).clamp(
                  0.0,
                  double.infinity,
                );
            return WaterfallFlow.builder(
              physics: physics,
              controller: widget.isNested ?? false ? null : _scrollController,
              padding: EdgeInsets.fromLTRB(
                tokens.spacingXs + mediaPadding.left,
                tokens.spacingXs,
                tokens.spacingXs + mediaPadding.right,
                tokens.spacingXs + mediaPadding.bottom,
              ),
              itemCount: _store.iStores.length,
              itemBuilder: (context, index) {
                return _buildItem(index);
              },
              gridDelegate: _buildGridDelegate(contentWidth),
            );
          },
        ),
      ),
    );
  }

  bool needToBan(Illusts illust) {
    for (var i in muteStore.banillusts) {
      if (i.illustId == illust.id.toString()) return true;
    }
    for (var j in muteStore.banUserIds) {
      if (j.userId == illust.user.id.toString()) return true;
    }
    for (var t in muteStore.banTags) {
      for (var f in illust.tags) {
        if (f.name == t.name) return true;
      }
    }
    return false;
  }

  Widget _buildEInkPagedBody(BuildContext context) {
    final visibleStores = _store.iStores
        .where((element) {
          if (element.illusts == null) return false;
          if (element.illusts!.hateByUser(ai: _ai)) return false;
          if (widget.filter != null && !widget.filter!(element.illusts!)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    return EInkPagedFeedView(
      itemCount: visibleStores.length,
      header: widget.header,
      persistHeader: true,
      resetKey: widget.source,
      crossAxisCountBuilder: _resolveCrossAxisCount,
      hasMore: () => _store.nextUrl != null && _store.nextUrl!.isNotEmpty,
      onLoadMore: () => _store.fetchNext(),
      onRefresh: () => _store.fetch(force: true),
      emptyBuilder: (context) => AppEmptyState(
        icon: Icons.collections_outlined,
        title: I18n.of(context).no_result,
        actionLabel: I18n.of(context).retry,
        onAction: () => _store.fetch(force: true),
      ),
      itemBuilder: (context, index, _) => IllustCard(
        lightingStore: _store,
        store: visibleStores[index],
        iStores: _store.iStores,
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_store.errorMessage != null) {
      return _buildErrorContent(context);
    }
    if (_store.iStores.isNotEmpty) {
      if (userSetting.eInkPagedBrowsing) {
        return _buildEInkPagedBody(context);
      }
      return widget.header != null
          ? _buildWithHeader(context)
          : _buildWithoutHeader(context);
    }
    if (_store.refreshing) {
      return const WaterFallLoading();
    }
    return AppEmptyState(
      icon: Icons.collections_outlined,
      title: I18n.of(context).no_result,
      actionLabel: I18n.of(context).retry,
      onAction: () => _store.fetch(force: true),
    );
  }

  Widget _buildErrorContent(BuildContext context) {
    final errorText = _buildErrorText(context);
    return AppErrorState(
      title: I18n.of(context).loading_failed_retry_message,
      message: errorText,
      retryLabel: I18n.of(context).retry,
      onRetry: () {
        _store.fetch(force: true);
      },
    );
  }

  String _buildErrorText(BuildContext context) {
    final errorMessage = _store.errorMessage;
    final message = errorMessage?.contains('400') == true
        ? '${I18n.of(context).error_400_hint}\n $errorMessage'
        : '$errorMessage';
    return '(${Constants.tagName}) $message';
  }

  Widget _buildWithHeader(BuildContext context) {
    final tokens = AppTokens.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        ScrollMetrics metrics = notification.metrics;
        if (backToTopVisible == metrics.atEdge && mounted) {
          setState(() {
            backToTopVisible = !backToTopVisible;
          });
        }
        return false;
      },
      child: LayoutBuilder(
        builder: (context, constraints) => EasyRefresh.builder(
          controller: _refreshController,
          scrollController: _scrollController,
          header: PixezDefault.header(context),
          footer: PixezDefault.footer(
            context,
            position: IndicatorPosition.locator,
          ),
          onRefresh: () {
            _store.fetch(force: true);
          },
          onLoad: () {
            _store.fetchNext();
          },
          childBuilder: (context, physics) {
            final mediaPadding = MediaQuery.paddingOf(context);
            final double contentWidth =
                (constraints.maxWidth - mediaPadding.horizontal).clamp(
                  0.0,
                  double.infinity,
                );
            return CustomScrollView(
              physics: physics,
              controller: widget.isNested ?? false ? null : _scrollController,
              slivers: [
                SliverToBoxAdapter(child: widget.header),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    tokens.spacingXs + mediaPadding.left,
                    0,
                    tokens.spacingXs + mediaPadding.right,
                    tokens.spacingXs + mediaPadding.bottom,
                  ),
                  sliver: SliverWaterfallFlow(
                    gridDelegate: _buildGridDelegate(contentWidth),
                    delegate: _buildSliverChildBuilderDelegate(context),
                  ),
                ),
                const FooterLocator.sliver(),
              ],
            );
          },
        ),
      ),
    );
  }

  SliverChildBuilderDelegate _buildSliverChildBuilderDelegate(
    BuildContext context,
  ) {
    _store.iStores.removeWhere((element) {
      if (element.illusts!.hateByUser(ai: _ai)) return true;
      if (widget.filter != null && !widget.filter!(element.illusts!)) {
        return true;
      }
      return false;
    });
    return SliverChildBuilderDelegate((BuildContext context, int index) {
      return IllustCard(
        lightingStore: _store,
        store: _store.iStores[index],
        iStores: _store.iStores,
      );
    }, childCount: _store.iStores.length);
  }

  int _resolveCrossAxisCount(double availableWidth) {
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

  SliverWaterfallFlowDelegate _buildGridDelegate(double availableWidth) {
    return SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
      crossAxisCount: _resolveCrossAxisCount(availableWidth),
    );
  }

  Widget _buildItem(int index) {
    return IllustCard(
      store: _store.iStores[index],
      lightingStore: _store,
      iStores: _store.iStores,
    );
  }
}
