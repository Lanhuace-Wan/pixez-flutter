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
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:mobx/mobx.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/utils/adaptive_grid_helper.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class WaterFallLoading extends StatefulWidget {
  const WaterFallLoading({Key? key}) : super(key: key);

  @override
  State<WaterFallLoading> createState() => _WaterFallLoadingState();
}

class _WaterFallLoadingState extends State<WaterFallLoading> {
  @override
  Widget build(BuildContext context) {
    return const AppLoadingView();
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
  final IconData? emptyIcon;
  final String? emptyTitle;
  final String? emptyMessage;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  const LightingList(
      {Key? key,
      required this.source,
      this.header,
      this.isNested,
      this.scrollController,
      this.portal,
      this.ai,
      this.filter,
      this.emptyIcon,
      this.emptyTitle,
      this.emptyMessage,
      this.emptyActionLabel,
      this.onEmptyAction})
      : super(key: key);

  @override
  _LightingListState createState() => _LightingListState();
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

  _fetch() async {
    await _store.fetch(force: true);
    if (!_isNested &&
        _store.errorMessage == null &&
        !_store.iStores.isEmpty &&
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
        controlFinishLoad: true, controlFinishRefresh: true);
    _store = LightingStore(
      widget.source,
    );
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
    return Container(
      child: Observer(builder: (_) {
        return Container(child: _buildContent(context));
      }),
    );
  }

  late EasyRefreshController _refreshController;

  Widget _buildWithoutHeader(context) {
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
            return true;
          }
          ScrollMetrics metrics = notification.metrics;
          if (backToTopVisible == metrics.atEdge && mounted) {
            setState(() {
              backToTopVisible = !backToTopVisible;
            });
          }
          return true;
        },
        child: EasyRefresh.builder(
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
          childBuilder: (context, physics) => LayoutBuilder(
            builder: (context, constraints) => Observer(
              builder: (context) {
                final bottomPadding = fullScreenStore.fullscreen
                    ? 0.0
                    : MediaQuery.paddingOf(context).bottom;
                return WaterfallFlow.builder(
                  physics: physics,
                  controller: widget.isNested ?? false
                      ? null
                      : _scrollController,
                  padding: EdgeInsets.fromLTRB(
                    5.0,
                    5.0,
                    5.0,
                    5.0 + bottomPadding,
                  ),
                  itemCount: _store.iStores.length,
                  itemBuilder: (context, index) {
                    return _buildItem(index);
                  },
                  gridDelegate: AdaptiveGridHelper.buildGridDelegate(
                    constraints.maxWidth,
                    crossCount: userSetting.crossCount,
                    hCrossCount: userSetting.hCrossCount,
                    crossAdapt: userSetting.crossAdapt,
                    hCrossAdapt: userSetting.hCrossAdapt,
                    crossAdapterWidth: userSetting.crossAdapterWidth,
                    hCrossAdapterWidth: userSetting.hCrossAdapterWidth,
                  ),
                );
              },
            ),
          ),
        ));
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

  Widget _buildContent(BuildContext context) {
    return _store.errorMessage != null
        ? _buildErrorContent(context)
        : _store.iStores.isNotEmpty
            ? (widget.header != null
                ? _buildWithHeader(context)
                : _buildWithoutHeader(context))
            : _buildEmptyOrLoadingContent(context);
  }

  Widget _buildEmptyOrLoadingContent(BuildContext context) {
    final l10n = I18n.of(context);
    final isRefreshing = _store.refreshing;
    return EasyRefresh.builder(
      controller: _refreshController,
      header: PixezDefault.header(context),
      scrollController: _scrollController,
      onRefresh: () {
        _store.fetch(force: true);
      },
      childBuilder: (context, physics) {
        return CustomScrollView(
          physics: physics,
          controller: widget.isNested ?? false ? null : _scrollController,
          slivers: [
            if (widget.header != null)
              SliverToBoxAdapter(
                child: widget.header,
              ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: isRefreshing
                  ? const WaterFallLoading()
                  : AppEmptyView(
                      icon: widget.emptyIcon ?? Icons.inbox_outlined,
                      title: widget.emptyTitle ?? l10n.state_empty_title,
                      message: widget.emptyMessage ?? l10n.state_empty_message,
                      actionLabel: widget.emptyActionLabel ?? l10n.refresh,
                      actionIcon: widget.onEmptyAction == null
                          ? Icons.refresh_rounded
                          : null,
                      useTonalAction: true,
                      onAction: widget.onEmptyAction ??
                          () {
                            _store.fetch(force: true);
                          },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildErrorContent(BuildContext context) {
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 320),
        child: AppErrorView(
          rawError: _store.errorMessage,
          technicalDetails: AppErrorFormatter.formatTechnicalDetails(
            context,
            _store.errorMessage,
          ),
          onRetry: () {
            _store.fetch(force: true);
          },
        ),
      ),
    );
  }

  Widget _buildWithHeader(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        ScrollMetrics metrics = notification.metrics;
        if (backToTopVisible == metrics.atEdge && mounted) {
          setState(() {
            backToTopVisible = !backToTopVisible;
          });
        }
        return true;
      },
      child: EasyRefresh.builder(
        controller: _refreshController,
        scrollController: _scrollController,
        header: PixezDefault.header(context),
        footer:
            PixezDefault.footer(context, position: IndicatorPosition.locator),
        onRefresh: () {
          _store.fetch(force: true);
        },
        onLoad: () {
          _store.fetchNext();
        },
        childBuilder: ((context, physics) {
          return LayoutBuilder(
            builder: (context, constraints) => Observer(
              builder: (context) {
                final bottomPadding = fullScreenStore.fullscreen
                    ? 0.0
                    : MediaQuery.paddingOf(context).bottom;
                return CustomScrollView(
                  physics: physics,
                  controller: widget.isNested ?? false
                      ? null
                      : _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Container(child: widget.header),
                    ),
                    SliverWaterfallFlow(
                      gridDelegate: AdaptiveGridHelper.buildGridDelegate(
                        constraints.maxWidth,
                        crossCount: userSetting.crossCount,
                        hCrossCount: userSetting.hCrossCount,
                        crossAdapt: userSetting.crossAdapt,
                        hCrossAdapt: userSetting.hCrossAdapt,
                        crossAdapterWidth: userSetting.crossAdapterWidth,
                        hCrossAdapterWidth: userSetting.hCrossAdapterWidth,
                      ),
                      delegate: _buildSliverChildBuilderDelegate(context),
                    ),
                    const FooterLocator.sliver(),
                    SliverPadding(
                      padding: EdgeInsets.only(bottom: bottomPadding),
                      sliver: const SliverToBoxAdapter(
                        child: SizedBox.shrink(),
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        }),
      ),
    );
  }

  SliverChildBuilderDelegate _buildSliverChildBuilderDelegate(
      BuildContext context) {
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

  Widget _buildItem(int index) {
    return IllustCard(
      store: _store.iStores[index],
      lightingStore: _store,
      iStores: _store.iStores,
    );
  }
}
