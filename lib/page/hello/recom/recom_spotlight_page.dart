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
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/hello/recom/recom_manga_page.dart';
import 'package:pixez/page/hello/recom/recom_user_road.dart';
import 'package:pixez/page/hello/recom/recom_user_store.dart';
import 'package:pixez/page/hello/recom/spotlight_store.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/soup/soup_page.dart';
import 'package:pixez/page/spotlight/spotlight_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';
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
    _lightingStore.dispose();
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

  Widget _buildTopBar(BuildContext context) {
    final tokens = AppTokens.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final showInlineSwitcher = !_shellShowsModeSwitcher(context);

    return AppBar(
      automaticallyImplyLeading: false,
      scrolledUnderElevation: showInlineSwitcher ? null : 0,
      surfaceTintColor: showInlineSwitcher ? null : Colors.transparent,
      title: showInlineSwitcher
          ? const ContentModeSwitcher(layout: ContentModeSwitcherLayout.compact)
          : Text(
              I18n.of(context).home,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
      actions: [
        Padding(
          padding: EdgeInsetsDirectional.only(end: tokens.spacingLg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: ActionChip(
                avatar: Icon(
                  Icons.auto_stories_outlined,
                  size: 18,
                  color: colorScheme.primary,
                ),
                label: Text(
                  I18n.of(context).manga,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                shape: const StadiumBorder(),
                side: BorderSide(
                  color: userSetting.isEInkMode
                      ? colorScheme.outline
                      : colorScheme.outlineVariant.withValues(alpha: 0.7),
                ),
                visualDensity: VisualDensity.standard,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onPressed: () {
                  HapticUtil.selectionClick();
                  Leader.push(context, const RecomMangaPage());
                },
              ),
            ),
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
              final bool isEInkPaged = userSetting.eInkPagedBrowsing;
              final bool isEInkMode = userSetting.isEInkMode;
              final bool isPortrait =
                  MediaQuery.maybeOrientationOf(context) !=
                  Orientation.landscape;
              final bool crossAdapt = isPortrait
                  ? userSetting.crossAdapt
                  : userSetting.hCrossAdapt;
              final int crossAdaptWidth = isPortrait
                  ? userSetting.crossAdapterWidth
                  : userSetting.hCrossAdapterWidth;
              final int crossCount = isPortrait
                  ? userSetting.crossCount
                  : userSetting.hCrossCount;
              final List<IllustStore> visibleStores = _lightingStore.iStores
                  .where(
                    (element) =>
                        element.illusts != null &&
                        !element.illusts!.hateByUser(),
                  )
                  .toList(growable: false);
              final List<SpotlightArticle> articles =
                  spotlightStore.articles.toList(growable: false);
              final String? errorMessage = _lightingStore.errorMessage;

              if (isEInkPaged) {
                if (errorMessage?.isNotEmpty == true &&
                    visibleStores.isEmpty) {
                  return AppErrorState(
                    message: errorMessage?.contains("400") == true
                        ? '${I18n.of(context).error_400_hint}\n$errorMessage'
                        : '$errorMessage',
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
                          _buildFirstRow(context, articles),
                          _buidTagSpotlightRow(
                            context,
                            contentWidth,
                            articles,
                            isEInkMode: isEInkMode,
                          ),
                          _buildSecondRow(
                            context,
                            I18n.of(context).recommend_for_you,
                          ),
                        ],
                      ),
                      persistHeader: false,
                      crossAxisCountBuilder: (availW) {
                        return AppFoldableSpec.resolveFeedCrossAxisCount(
                          availableWidth: availW,
                          adapt: crossAdapt,
                          adaptWidth: crossAdaptWidth,
                          fixedCount: crossCount,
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
                  childBuilder: (context, physics) => _buildWaterFall(
                    context,
                    physics,
                    constraints.maxWidth,
                    visibleStores: visibleStores,
                    articles: articles,
                    errorMessage: errorMessage,
                    isEInkMode: isEInkMode,
                    crossAdapt: crossAdapt,
                    crossAdaptWidth: crossAdaptWidth,
                    crossCount: crossCount,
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
    double availableWidth, {
    required List<IllustStore> visibleStores,
    required List<SpotlightArticle> articles,
    required String? errorMessage,
    required bool isEInkMode,
    required bool crossAdapt,
    required int crossAdaptWidth,
    required int crossCount,
  }) {
    final mediaPadding = MediaQuery.paddingOf(context);
    final double contentWidth =
        (availableWidth - mediaPadding.horizontal).clamp(0.0, double.infinity);
    return CustomScrollView(
      controller: _scrollController,
      physics: physics,
      slivers: [
        SliverToBoxAdapter(
          child: _buildFirstRow(context, articles),
        ),
        SliverToBoxAdapter(
          child: _buidTagSpotlightRow(
            context,
            contentWidth,
            articles,
            isEInkMode: isEInkMode,
          ),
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
          sliver: _buildWaterfall(
            context,
            contentWidth,
            visibleStores: visibleStores,
            errorMessage: errorMessage,
            crossAdapt: crossAdapt,
            crossAdaptWidth: crossAdaptWidth,
            crossCount: crossCount,
          ),
        ),
      ],
    );
  }

  Widget _buildWaterfall(
    BuildContext context,
    double availableWidth, {
    required List<IllustStore> visibleStores,
    required String? errorMessage,
    required bool crossAdapt,
    required int crossAdaptWidth,
    required int crossCount,
  }) {
    final int count = AppFoldableSpec.resolveFeedCrossAxisCount(
      availableWidth: availableWidth,
      adapt: crossAdapt,
      adaptWidth: crossAdaptWidth,
      fixedCount: crossCount,
    );
    return visibleStores.isNotEmpty
        ? SliverWaterfallFlow(
            gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
              crossAxisCount: count,
            ),
            delegate:
                SliverChildBuilderDelegate((BuildContext context, int index) {
              return IllustCard(
                lightingStore: _lightingStore,
                store: visibleStores[index],
                iStores: _lightingStore.iStores,
              );
            }, childCount: visibleStores.length),
          )
        : (errorMessage?.isNotEmpty == true
            ? SliverToBoxAdapter(
                child: AppErrorState(
                  message: errorMessage?.contains("400") == true
                      ? '${I18n.of(context).error_400_hint}\n$errorMessage'
                      : '$errorMessage',
                  onRetry: () {
                    _lightingStore.fetch(force: true);
                  },
                ),
              )
            : const SliverToBoxAdapter(
                child: SizedBox(height: 30),
              ));
  }

  Widget _buidTagSpotlightRow(
    BuildContext context,
    double availableWidth,
    List<SpotlightArticle> articles, {
    required bool isEInkMode,
  }) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final double maxCardWidth = availableWidth >= 600.0 ? 300.0 : 260.0;
    final double expectCardWidget =
        (availableWidth * 0.7).clamp(180.0, maxCardWidth);
    final double expectCardHeight = expectCardWidget * 0.54;

    if (articles.isEmpty) {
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
        itemCount: articles.length,
        separatorBuilder: (_, __) => SizedBox(width: tokens.spacingMd),
        itemBuilder: (context, index) {
          final spotlight = articles[index];
          return Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              side: isEInkMode
                  ? BorderSide(color: colorScheme.outlineVariant, width: 1)
                  : BorderSide.none,
            ),
            child: NullHero(
              tag: "spotlight_image_${spotlight.hashCode}",
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticUtil.selectionClick();
                    Leader.push(
                      context,
                      SoupPage(
                        url: spotlight.articleUrl,
                        spotlight: spotlight,
                        heroTag: 'spotlight_image_${spotlight.hashCode}',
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
                              Colors.black.withValues(alpha: 0.78),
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
                            fontWeight: FontWeight.w600,
                            height: 1.25,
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

  Widget _buildFirstRow(
    BuildContext context,
    List<SpotlightArticle> articles,
  ) {
    if (articles.isEmpty) {
      return const SizedBox.shrink();
    }
    final tokens = AppTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final mediaPadding = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg + mediaPadding.left,
        tokens.spacingXs,
        tokens.spacingSm + mediaPadding.right,
        tokens.spacingXs,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            I18n.of(context).spotlight,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.symmetric(horizontal: tokens.spacingMd),
            ),
            onPressed: () {
              HapticUtil.selectionClick();
              Leader.push(context, SpotLightPage());
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(I18n.of(context).more),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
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
        tokens.spacingMd + mediaPadding.right,
        tokens.spacingSm,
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
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(width: tokens.spacingMd),
          Expanded(child: RecomUserRoad(recomUserStore: _recomUserStore)),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
