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
import 'dart:io';

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/recom/recom_manga_page.dart';
import 'package:pixez/page/hello/recom/recom_user_road.dart';
import 'package:pixez/page/hello/recom/recom_user_store.dart';
import 'package:pixez/page/hello/recom/spotlight_store.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/spotlight/spotlight_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class RecomSpolightPage extends StatefulWidget {
  RecomSpolightPage({Key? key}) : super(key: key);

  @override
  _RecomSpolightPageState createState() => _RecomSpolightPageState();
}

class _RecomSpolightPageState extends State<RecomSpolightPage>
    with AutomaticKeepAliveClientMixin {
  late SpotlightStore spotlightStore;
  late LightingStore _lightingStore;
  late RecomUserStore _recomUserStore;
  late StreamSubscription<String> subscription;
  late EasyRefreshController _easyRefreshController;
  late ScrollController _scrollController;

  @override
  void dispose() {
    subscription.cancel();
    _scrollController.dispose();
    _easyRefreshController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    _scrollController = ScrollController();
    _easyRefreshController = EasyRefreshController(
        controlFinishLoad: true, controlFinishRefresh: true);
    _recomUserStore = RecomUserStore(_easyRefreshController);
    spotlightStore = SpotlightStore(null);
    _lightingStore = LightingStore(
      ApiForceSource(
          futureGet: (e) => apiClient.getRecommend(), glanceKey: "recom"),
    )..easyRefreshController = _easyRefreshController;
    super.initState();
    if (userSetting.eInkPagedBrowsing) {
      fetchT();
    }
    subscription = topStore.topStream.listen((event) {
      if (event == "100" && _scrollController.hasClients) {
        _scrollController.position.jumpTo(0);
      }
    });
  }

  Future<void> fetchT() async {
    await spotlightStore.fetch();
    _lightingStore.fetch();
    _recomUserStore.fetch();
  }

  bool _shellShowsModeSwitcher(BuildContext context) {
    final scoped = MainShellScope.maybeChromeShowsModeSwitcher(context);
    if (scoped != null) return scoped;
    final shell = context.findAncestorWidgetOfExactType<MainShell>();
    if (shell == null) return false;
    if (shell.showCompactTopSwitcher) return true;
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 0.0;
    return windowSizeClassForWidth(width) != AppWindowSizeClass.compact;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return buildEasyRefresh(context);
  }

  bool backToTopVisible = false;

  Widget _buildTopBar(BuildContext context) {
    final tokens = AppTokens.of(context);
    final showInlineSwitcher = !_shellShowsModeSwitcher(context);

    return AppBar(
      automaticallyImplyLeading: false,
      title: showInlineSwitcher
          ? const ContentModeSwitcher(layout: ContentModeSwitcherLayout.compact)
          : Text(I18n.of(context).home),
      actions: [
        Padding(
          padding: EdgeInsets.only(right: tokens.spacingMd),
          child: ActionChip(
            avatar: const Icon(Icons.auto_stories_outlined, size: 18),
            label: Text(I18n.of(context).manga),
            visualDensity: VisualDensity.standard,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onPressed: () {
              Leader.push(context, const RecomMangaPage());
            },
          ),
        ),
      ],
    );
  }

  Widget buildEasyRefresh(BuildContext context) {
    return Column(
      children: [
        _buildTopBar(context),
        Expanded(
          child: Observer(
            builder: (context) {
              if (userSetting.eInkPagedBrowsing) {
                final visibleStores = _lightingStore.iStores
                    .where(
                      (element) =>
                          element.illusts != null &&
                          !element.illusts!.hateByUser(),
                    )
                    .toList(growable: false);
                if (_lightingStore.errorMessage?.isNotEmpty == true &&
                    visibleStores.isEmpty) {
                  return AppErrorState(
                    message: _lightingStore.errorMessage?.contains("400") == true
                        ? '${I18n.of(context).error_400_hint}\n${_lightingStore.errorMessage}'
                        : '${_lightingStore.errorMessage}',
                    onRetry: () => fetchT(),
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final mediaPadding = MediaQuery.paddingOf(context);
                    final double contentWidth =
                        (constraints.maxWidth - mediaPadding.horizontal).clamp(
                          0.0,
                          double.infinity,
                        );
                    return EInkPagedFeedView(
                      itemCount: visibleStores.length,
                      header: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildFirstRow(context),
                          _buidTagSpotlightRow(context, contentWidth),
                          _buildSecondRow(
                            context,
                            I18n.of(context).recommend_for_you,
                          ),
                        ],
                      ),
                      persistHeader: false,
                      crossAxisCountBuilder: (availW) {
                        final bool isPortrait =
                            MediaQuery.maybeOrientationOf(context) !=
                            Orientation.landscape;
                        return AppFoldableSpec.resolveFeedCrossAxisCount(
                          availableWidth: availW,
                          adapt: isPortrait
                              ? userSetting.crossAdapt
                              : userSetting.hCrossAdapt,
                          adaptWidth: isPortrait
                              ? userSetting.crossAdapterWidth
                              : userSetting.hCrossAdapterWidth,
                          fixedCount: isPortrait
                              ? userSetting.crossCount
                              : userSetting.hCrossCount,
                        );
                      },
                      hasMore: () =>
                          _lightingStore.nextUrl != null &&
                          _lightingStore.nextUrl!.isNotEmpty,
                      onLoadMore: () => _lightingStore.fetchNext(),
                      onRefresh: () => fetchT(),
                      itemBuilder: (context, index, _) => IllustCard(
                        lightingStore: _lightingStore,
                        store: visibleStores[index],
                        iStores: _lightingStore.iStores,
                      ),
                    );
                  },
                );
              }
              return LayoutBuilder(
                builder: (context, constraints) => EasyRefresh.builder(
                  controller: _easyRefreshController,
                  callLoadOverOffset: Platform.isIOS ? 2 : 5,
                  header: PixezDefault.header(context),
                  footer: PixezDefault.footer(context),
                  onRefresh: () async {
                    await fetchT();
                  },
                  refreshOnStart: true,
                  onLoad: () async {
                    await _lightingStore.fetchNext();
                  },
                  childBuilder: (context, physics) => Observer(
                    builder: (context) => _buildWaterFall(
                      context,
                      physics,
                      constraints.maxWidth,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWaterFall(
    BuildContext context,
    ScrollPhysics physics,
    double availableWidth,
  ) {
    _lightingStore.iStores
        .removeWhere((element) => element.illusts!.hateByUser());
    final mediaPadding = MediaQuery.paddingOf(context);
    final double contentWidth =
        (availableWidth - mediaPadding.horizontal).clamp(0.0, double.infinity);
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
      child: CustomScrollView(
        controller: _scrollController,
        physics: physics,
        slivers: [
          SliverToBoxAdapter(
            child: _buildFirstRow(context),
          ),
          SliverToBoxAdapter(
            child: _buidTagSpotlightRow(context, contentWidth),
          ),
          SliverToBoxAdapter(
            child: _buildSecondRow(context, I18n.of(context).recommend_for_you),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              mediaPadding.left,
              0,
              mediaPadding.right,
              mediaPadding.bottom,
            ),
            sliver: _buildWaterfall(context, contentWidth),
          ),
        ],
      ),
    );
  }

  Widget _buildWaterfall(BuildContext context, double availableWidth) {
    final bool isPortrait =
        MediaQuery.maybeOrientationOf(context) != Orientation.landscape;
    final int count = AppFoldableSpec.resolveFeedCrossAxisCount(
      availableWidth: availableWidth,
      adapt: isPortrait ? userSetting.crossAdapt : userSetting.hCrossAdapt,
      adaptWidth: isPortrait
          ? userSetting.crossAdapterWidth
          : userSetting.hCrossAdapterWidth,
      fixedCount: isPortrait ? userSetting.crossCount : userSetting.hCrossCount,
    );
    return _lightingStore.iStores.isNotEmpty
        ? SliverWaterfallFlow(
            gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
              crossAxisCount: count,
            ),
            delegate:
                SliverChildBuilderDelegate((BuildContext context, int index) {
              return IllustCard(
                lightingStore: _lightingStore,
                store: _lightingStore.iStores[index],
                iStores: _lightingStore.iStores,
              );
            }, childCount: _lightingStore.iStores.length),
          )
        : (_lightingStore.errorMessage?.isNotEmpty == true
            ? SliverToBoxAdapter(
                child: AppErrorState(
                  message: _lightingStore.errorMessage?.contains("400") == true
                      ? '${I18n.of(context).error_400_hint}\n${_lightingStore.errorMessage}'
                      : '${_lightingStore.errorMessage}',
                  onRetry: () {
                    _lightingStore.fetch(force: true);
                  },
                ),
              )
            : const SliverToBoxAdapter(
                child: SizedBox(height: 30),
              ));
  }

  Widget _buidTagSpotlightRow(BuildContext context, double availableWidth) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final double maxCardWidth = availableWidth >= 600.0 ? 300.0 : 260.0;
    final double expectCardWidget =
        (availableWidth * 0.7).clamp(180.0, maxCardWidth);
    final double expectCardHeight = expectCardWidget * 0.54;

    if (spotlightStore.articles.isEmpty) {
      return const SizedBox.shrink();
    }

    final mediaPadding = MediaQuery.paddingOf(context);
    return SizedBox(
      height: expectCardHeight,
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(
          tokens.spacingLg + mediaPadding.left,
          0,
          tokens.spacingLg + mediaPadding.right,
          0,
        ),
        scrollDirection: Axis.horizontal,
        itemCount: spotlightStore.articles.length,
        separatorBuilder: (_, __) => SizedBox(width: tokens.spacingMd),
        itemBuilder: (context, index) {
          final spotlight = spotlightStore.articles[index];
          return Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              side: userSetting.isEInkMode
                  ? BorderSide(color: colorScheme.outlineVariant, width: 1)
                  : BorderSide.none,
            ),
            child: NullHero(
              tag: "spotlight_image_${spotlight.hashCode}",
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (BuildContext context) {
                          return SoupPage(
                            url: spotlight.articleUrl,
                            spotlight: spotlight,
                            heroTag: 'spotlight_image_${spotlight.hashCode}',
                          );
                        },
                      ),
                    );
                  },
                  child: Ink(
                    width: expectCardWidget,
                    height: expectCardHeight,
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        fit: BoxFit.cover,
                        image: PixivProvider.url(spotlight.thumbnail),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spacingMd,
                          vertical: tokens.spacingSm,
                        ),
                        child: Text(
                          "${spotlight.title}",
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFirstRow(BuildContext context) {
    if (spotlightStore.articles.isEmpty) {
      return const SizedBox.shrink();
    }
    final tokens = AppTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final mediaPadding = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg + mediaPadding.left,
        tokens.spacingSm,
        tokens.spacingSm + mediaPadding.right,
        tokens.spacingSm,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            I18n.of(context).spotlight,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (BuildContext context) => SpotLightPage(),
                ),
              );
            },
            child: Text(I18n.of(context).more),
          ),
        ],
      ),
    );
  }

  Widget _buildSecondRow(BuildContext context, String title) {
    final tokens = AppTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final mediaPadding = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg + mediaPadding.left,
        tokens.spacingMd,
        mediaPadding.right,
        tokens.spacingXs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: RecomUserRoad()),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
