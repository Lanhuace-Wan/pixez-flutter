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

import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/ban_page.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/detail_jump_button.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_about_store.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

/// Active layout posture resolved by [IllustLightingPage].
enum IllustDetailLayoutMode { vertical, sideBySide, tabletop }

/// Default artwork pane ratio in flat wide side-by-side mode.
const double _kDefaultArtworkSplitRatio = 0.62;

/// Computes a safe, strictly clamped artwork pane width for flat wide
/// side-by-side artwork detail layouts.
///
/// Supports both normalized ratio offsets (`[-0.5, 0.5]`) and legacy pixel
/// offsets (`|dragOffset| > 0.5`) while guaranteeing non-negative widths even
/// on narrow viewports.
double computeClampedArtworkPaneWidth({
  required double totalWidth,
  required double dragOffset,
  double dividerWidth = 1.0,
  double defaultRatio = _kDefaultArtworkSplitRatio,
  double minArtworkWidth = 240.0,
  double minDetailWidth = 280.0,
}) {
  if (!totalWidth.isFinite || totalWidth <= 0.0) {
    return 0.0;
  }
  final double safeDivider = dividerWidth.isFinite && dividerWidth >= 0.0
      ? dividerWidth
      : 0.0;
  final double usable = math.max(0.0, totalWidth - safeDivider);
  if (usable <= 0.0) {
    return 0.0;
  }

  final double effectiveMinArtwork = math.min(minArtworkWidth, usable * 0.45);
  final double effectiveMinDetail = math.min(minDetailWidth, usable * 0.45);
  final double maxArtwork = math.max(
    effectiveMinArtwork,
    usable - effectiveMinDetail,
  );

  final double rawWidth;
  if (dragOffset.isFinite && dragOffset.abs() <= 0.5) {
    rawWidth = usable * (defaultRatio + dragOffset);
  } else if (dragOffset.isFinite) {
    rawWidth = usable * defaultRatio + dragOffset;
  } else {
    rawWidth = usable * defaultRatio;
  }

  return rawWidth.clamp(effectiveMinArtwork, maxArtwork);
}

/// Exact size of the first artwork slot (the shared-element landing rect),
/// derived from `illust.width/height` so it is correct on the very first frame.
///
/// When [maxHeight] is given the slot is contain-fitted inside
/// `paneWidth x maxHeight` (tabletop posture).
Size illustHeroSlotSize(Illusts data, double paneWidth, {double? maxHeight}) {
  final double width = math.max(0.0, paneWidth);
  final double ratio = (data.width > 0 && data.height > 0)
      ? data.height.toDouble() / data.width.toDouble()
      : 1.0;
  final double height = width * ratio;
  if (maxHeight != null &&
      maxHeight.isFinite &&
      maxHeight > 0 &&
      height > maxHeight) {
    return Size(maxHeight / ratio, maxHeight);
  }
  return Size(width, height);
}

/// Mirrors `PixivImage`'s memory-cache width bucketing so precached providers
/// share the exact [ImageCache] key with the detail page's images.
int? _pixivMemCacheWidth(BuildContext context, double logicalWidth) {
  if (!logicalWidth.isFinite || logicalWidth <= 0) return null;
  final double dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
  final int rawPx = (logicalWidth * dpr).round();
  if (rawPx <= 0) return null;
  const int maxPx = 1200;
  if (rawPx >= maxPx) return maxPx;
  final int bucketed = ((rawPx + 63) ~/ 64) * 64;
  return math.min(bucketed, maxPx);
}

/// Best-effort estimate of the detail page artwork pane width for the current
/// window, used only to pick the precache decode width.
double _estimateDetailArtworkWidth(BuildContext context) {
  final AppFoldableSpec spec = AppFoldableSpec.of(context);
  final EdgeInsets padding = MediaQuery.paddingOf(context);
  final double totalWidth = spec.viewportSize.width;
  final bool sideBySide = switch (userSetting.padMode) {
    0 => !spec.isTabletop && spec.preferArtworkTwoPane,
    2 => true,
    _ => false,
  };
  if (!sideBySide) {
    return spec.isTabletop && userSetting.padMode == 0
        ? math.max(0.0, totalWidth - padding.horizontal)
        : totalWidth;
  }
  if (spec.hasVerticalHinge &&
      spec.leftPaneWidth > 0 &&
      spec.rightPaneWidth > 0) {
    return math.max(0.0, spec.leftPaneWidth - padding.left);
  }
  return math.max(
    0.0,
    computeClampedArtworkPaneWidth(
          totalWidth: totalWidth,
          dragOffset: userSetting.dragStartX,
        ) -
        padding.left,
  );
}

/// Precaches the image(s) [IllustLightingPage] shows first for page 0 (the
/// shared-element destination) with the same cache keys the page will use:
/// the `medium` placeholder plus the configured detail quality. Original
/// quality is not prefetched on tap-down (bandwidth); its placeholder is.
void precacheIllustDetailHeroImage(BuildContext context, Illusts illust) {
  try {
    if (illust.type == "ugoira") return;
    final int? memCacheWidth = _pixivMemCacheWidth(
      context,
      _estimateDetailArtworkWidth(context),
    );
    final bool isManga = illust.type == "manga";
    final int quality = isManga
        ? userSetting.mangaQuality
        : userSetting.pictureQuality;
    final List<String> urls = <String>[];
    if (illust.pageCount == 1 || illust.metaPages.isEmpty) {
      final String url = isManga
          ? illust.managaDetailUrl
          : illust.illustDetailUrl;
      urls.add(illust.imageUrls.medium);
      if (quality < 2) urls.add(url);
    } else {
      final String? medium = illust.metaPages[0].imageUrls?.medium;
      if (medium != null) urls.add(medium);
      if (isManga) {
        if (quality < 2) urls.add(illust.managaDetailImageUrl(0));
      } else if (quality == 1) {
        urls.add(illust.illustDetailImageUrl(0));
      }
    }
    for (final String url in urls.toSet()) {
      final ImageProvider provider = ResizeImage.resizeIfNeeded(
        memCacheWidth,
        null,
        PixivProvider.url(url, preUrl: url),
      );
      precacheImage(provider, context, onError: (Object _, StackTrace? __) {});
    }
  } catch (_) {}
}

/// Detail-side shared element: square corners at both ends (the card supplies
/// its own rounded `closedRadius`).
class _DetailHero extends StatelessWidget {
  const _DetailHero({required this.tag, required this.child});

  final String? tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Md3SharedElement(
      tag: tag,
      closedRadius: 0.0,
      openRadius: 0.0,
      child: child,
    );
  }
}

class IllustLightingPage extends StatefulWidget {
  final int id;
  final String? heroString;
  final IllustStore? store;
  final GestureDragEndCallback? onHorizontalDragEnd;
  final IllustDetailLayoutMode? forcedLayoutMode;

  const IllustLightingPage({
    Key? key,
    required this.id,
    this.heroString,
    this.store,
    this.onHorizontalDragEnd,
    this.forcedLayoutMode,
  }) : super(key: key);

  @override
  State<IllustLightingPage> createState() => _IllustLightingPageState();
}

/// Legacy vertical-only wrapper retained for backwards source compatibility.
class IllustVerticalPage extends StatelessWidget {
  final int id;
  final String? heroString;
  final IllustStore? store;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustVerticalPage({
    Key? key,
    required this.id,
    this.heroString,
    this.store,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return IllustLightingPage(
      id: id,
      heroString: heroString,
      store: store,
      onHorizontalDragEnd: onHorizontalDragEnd,
      forcedLayoutMode: IllustDetailLayoutMode.vertical,
    );
  }
}

class _IllustLightingPageState extends State<IllustLightingPage>
    with AutomaticKeepAliveClientMixin, SingleTickerProviderStateMixin {
  UserStore? userStore;
  late IllustStore _illustStore;
  late bool _ownsIllustStore;
  late IllustAboutStore _aboutStore;
  late ScrollController _scrollController;
  late ScrollController _artworkScrollController;
  late EasyRefreshController _refreshController;
  bool tempView = false;
  final GlobalKey _detailKey = GlobalKey();
  late final ValueNotifier<double?> _liveDragRatioOffsetNotifier =
      ValueNotifier<double?>(null);
  IllustDetailLayoutMode? _lastLayoutMode;
  late AnimationController _modeFadeController;
  late Animation<double> _modeFadeAnimation;

  @override
  void initState() {
    super.initState();
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _scrollController = ScrollController();
    _artworkScrollController = ScrollController();
    _ownsIllustStore = widget.store == null;
    _illustStore = widget.store ?? IllustStore(widget.id, null);
    _illustStore.fetch();
    _aboutStore = IllustAboutStore(widget.id, _refreshController);
    _modeFadeController = AnimationController(
      vsync: this,
      value: 1.0,
      duration: AppMotion.short4,
    );
    _modeFadeAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(
        parent: _modeFadeController,
        curve: AppMotion.emphasizedDecelerate,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant IllustLightingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store || oldWidget.id != widget.id) {
      if (_ownsIllustStore) {
        _illustStore.dispose();
      }
      _ownsIllustStore = widget.store == null;
      _illustStore = widget.store ?? IllustStore(widget.id, null);
      _illustStore.fetch();
      _aboutStore = IllustAboutStore(widget.id, _refreshController);
      userStore = null;
      LPrinter.d("state change");
    }
  }

  void _loadAbout() {
    if (mounted &&
        _scrollController.hasClients &&
        _aboutStore.illusts.isEmpty &&
        !_aboutStore.fetching) {
      _aboutStore.next();
    }
  }

  Future<void> _autoBookmarkAfterSave(Illusts illust) async {
    if (!userSetting.starAfterSave) {
      return;
    }
    final targetStore = illust.id == _illustStore.id
        ? _illustStore
        : IllustStore(illust.id, illust);
    if (targetStore.state == 0) {
      await targetStore.star(
        restrict: userSetting.defaultPrivateLike ? "private" : "public",
      );
      try {
        final targetIllust = _aboutStore.illusts.firstWhere(
          (e) => e.id == illust.id,
        );
        targetIllust.isBookmarked = true;
        if (mounted) {
          setState(() {});
        }
      } catch (e) {}
    }
  }

  @override
  void dispose() {
    if (widget.store == null && _ownsIllustStore) {
      _illustStore.dispose();
    }
    _scrollController.dispose();
    _artworkScrollController.dispose();
    _refreshController.dispose();
    _modeFadeController.dispose();
    _liveDragRatioOffsetNotifier.dispose();
    super.dispose();
  }

  IllustDetailLayoutMode _resolveLayoutMode(AppFoldableSpec spec) {
    if (widget.forcedLayoutMode != null) {
      return widget.forcedLayoutMode!;
    }
    switch (userSetting.padMode) {
      case 0:
        if (spec.isTabletop) {
          return IllustDetailLayoutMode.tabletop;
        }
        if (spec.preferArtworkTwoPane) {
          return IllustDetailLayoutMode.sideBySide;
        }
        return IllustDetailLayoutMode.vertical;
      case 1:
        return IllustDetailLayoutMode.vertical;
      case 2:
        return IllustDetailLayoutMode.sideBySide;
      default:
        return IllustDetailLayoutMode.vertical;
    }
  }

  void _syncLayoutTransition(
    BuildContext context,
    IllustDetailLayoutMode mode,
  ) {
    if (_lastLayoutMode == null) {
      _lastLayoutMode = mode;
      return;
    }
    if (_lastLayoutMode == mode) {
      return;
    }
    _lastLayoutMode = mode;
    final Duration duration = AppMotion.resolve(context, AppMotion.short4);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (duration == Duration.zero) {
        _modeFadeController.value = 1.0;
      } else {
        _modeFadeController.duration = duration;
        _modeFadeController.forward(from: 0.0);
      }
    });
  }

  String _heroTagForPage(Illusts data, int index) {
    if (index == 0 && widget.heroString != null) {
      return widget.heroString!;
    }
    return 'illust_zoom_${data.id}_${index}_${identityHashCode(this)}';
  }

  Widget _buildAppbar(
    BuildContext context,
    IllustDetailLayoutMode mode, {
    required bool hasSideBySideSplit,
  }) {
    final Duration motionDuration = AppMotion.resolve(
      context,
      AppMotion.short4,
    );
    final bool showJumpButton = mode == IllustDetailLayoutMode.vertical;
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final IconButtonThemeData overlayButtonTheme = IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: Colors.black.withValues(alpha: 0.38),
      ),
    );

    final Widget moreButton = Builder(
      builder: (buttonContext) {
        return IconButton(
          icon: const Icon(Icons.more_vert),
          color: hasSideBySideSplit ? colorScheme.onSurface : null,
          onPressed: () {
            final illust = _illustStore.illusts;
            if (illust == null) return;
            HapticUtil.selectionClick();
            buildShowModalBottomSheet(buttonContext, illust);
          },
        );
      },
    );

    if (hasSideBySideSplit) {
      return SafeArea(
        bottom: false,
        child: Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            IconTheme(
              data: const IconThemeData(color: Colors.white),
              child: IconButtonTheme(
                data: overlayButtonTheme,
                child: const CommonBackArea(),
              ),
            ),
            moreButton,
          ],
        ),
      );
    }

    return DecoratedBox(
      key: const Key('illust_top_appbar_scrim'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.45),
            Colors.transparent,
          ],
        ),
      ),
      child: IconTheme(
        data: const IconThemeData(color: Colors.white),
        child: IconButtonTheme(
          data: overlayButtonTheme,
          child: SafeArea(
            bottom: false,
            child: Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const CommonBackArea(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: motionDuration,
                      curve: AppMotion.standard,
                      child: showJumpButton
                          ? DetailJumpButton(
                              anchorKey: _detailKey,
                              scrollController: _scrollController,
                            )
                          : const SizedBox.shrink(),
                    ),
                    moreButton,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return _buildBody(context);
  }

  Widget _buildBody(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: true,
        floatingActionButton: GestureDetector(
          onLongPress: () {
            _showBookMarkTag();
          },
          onHorizontalDragEnd: (DragEndDetails detail) {
            if (widget.onHorizontalDragEnd != null) {
              widget.onHorizontalDragEnd!(detail);
            }
          },
          child: Observer(
            builder: (context) {
              return Visibility(
                visible: _illustStore.errorMessage == null,
                child: FloatingActionButton(
                  heroTag: widget.id,
                  onPressed: () async {
                    final illust = _illustStore.illusts;
                    if (illust == null) return;
                    if (userSetting.saveAfterStar &&
                        (_illustStore.state == 0)) {
                      saveStore.saveImage(illust);
                    }
                    final List<String>? tags;
                    if (userSetting.autoTagWhenStar) {
                      final filters = [RegExp(r"\d+users入り")];
                      tags = illust.tags
                          .map((tag) => tag.name)
                          .where(
                            (tag) =>
                                !filters.any((regex) => regex.hasMatch(tag)),
                          )
                          .toList();
                    } else {
                      tags = null;
                    }
                    bool success = await _illustStore.star(
                      restrict: userSetting.defaultPrivateLike
                          ? "private"
                          : "public",
                      tags: tags,
                    );
                    if (success && userSetting.followAfterStar) {
                      bool followSuccess = await _illustStore.followAfterStar();
                      if (followSuccess) {
                        userStore?.isFollow = true;
                        AppFeedback.showMessage(
                          "${illust.user.name} ${I18n.ofContext().followed}",
                          context: mounted ? context : null,
                        );
                      }
                    }
                  },
                  child: Observer(
                    builder: (_) {
                      return StarIcon(state: _illustStore.state);
                    },
                  ),
                ),
              );
            },
          ),
        ),
        body: Observer(
          builder: (observerContext) {
            final AppFoldableSpec spec = AppFoldableSpec.of(observerContext);
            final IllustDetailLayoutMode mode = _resolveLayoutMode(spec);
            _syncLayoutTransition(observerContext, mode);

            final banWidget = banLogic(observerContext);
            if (banWidget != null) {
              return banWidget;
            }
            final bool hasSideBySideSplit =
                mode == IllustDetailLayoutMode.sideBySide &&
                _illustStore.illusts != null &&
                _illustStore.errorMessage == null;
            return Stack(
              children: [
                FadeTransition(
                  opacity: _modeFadeAnimation,
                  child: _buildContent(
                    observerContext,
                    _illustStore.illusts,
                    spec,
                    mode,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _buildAppbar(
                    observerContext,
                    mode,
                    hasSideBySideSplit: hasSideBySideSplit,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget? banLogic(BuildContext context) {
    if (tempView) return null;
    for (var i in muteStore.banillusts) {
      if (i.illustId == widget.id.toString()) {
        return BanPage(
          name: "${I18n.of(context).illust}\n${i.name}\n",
          onPressed: () {
            setState(() {
              tempView = true;
            });
          },
        );
      }
    }
    if (_illustStore.illusts != null) {
      for (var j in muteStore.banUserIds) {
        if (j.userId == _illustStore.illusts!.user.id.toString()) {
          return BanPage(
            name: "${I18n.of(context).painter}\n${j.name}\n",
            onPressed: () {
              setState(() {
                tempView = true;
              });
            },
          );
        }
      }
      for (var t in muteStore.banTags) {
        final tags = _illustStore.illusts!.tags;
        for (var t1 in tags) {
          if (t.isRegexMatch(t1.name)) {
            return BanPage(
              name: "${I18n.of(context).tag}\n${t.name}\n",
              onPressed: () {
                setState(() {
                  tempView = true;
                });
              },
            );
          }
        }
        final allText = tags.map((e) => '#${e.name}').join('');
        if (t.isRegexMatch(allText)) {
          return BanPage(
            name: "${I18n.of(context).tag}\n${t.name}\n",
            onPressed: () {
              setState(() {
                tempView = true;
              });
            },
          );
        }
      }
    }
    return null;
  }

  Widget _buildContent(
    BuildContext context,
    Illusts? data,
    AppFoldableSpec spec,
    IllustDetailLayoutMode mode,
  ) {
    if (_illustStore.errorMessage != null) return _buildErrorContent(context);
    if (data == null) {
      return Center(
        child: CircularProgressIndicator(
          color: Theme.of(context).colorScheme.secondary,
        ),
      );
    }
    userStore ??= UserStore(data.user.id, null, data.user);

    return LayoutBuilder(
      builder: (BuildContext layoutContext, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : spec.viewportSize.width;
        final double maxHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : spec.viewportSize.height;

        switch (mode) {
          case IllustDetailLayoutMode.vertical:
            return _buildVerticalContent(layoutContext, data, maxWidth);
          case IllustDetailLayoutMode.sideBySide:
            return _buildSideBySideContent(
              layoutContext,
              data,
              spec,
              maxWidth,
              maxHeight,
            );
          case IllustDetailLayoutMode.tabletop:
            return _buildTabletopContent(
              layoutContext,
              data,
              spec,
              maxWidth,
              maxHeight,
            );
        }
      },
    );
  }

  Widget _buildVerticalContent(
    BuildContext context,
    Illusts data,
    double paneWidth,
  ) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final bool needsTopPad =
        userSetting.isBangs ||
        (data.height > 0 && (data.width / data.height) > 5);
    return KeyedSubtree(
      key: const Key('illust_vertical_layout'),
      child: EasyRefresh(
        controller: _refreshController,
        header: PixezDefault.header(context),
        footer: PixezDefault.footer(context),
        onLoad: () {
          _aboutStore.next();
        },
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            if (needsTopPad)
              SliverToBoxAdapter(
                child: SizedBox(height: padding.top),
              ),
            ..._buildPhotoList(
              context,
              data,
              paneWidth: paneWidth,
              centerSinglePage: false,
            ),
            SliverToBoxAdapter(child: SizedBox.shrink(key: _detailKey)),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  left: padding.left,
                  right: padding.right,
                ),
                child: Md3SharedElementContentReveal(
                  child: IllustDetailContent(
                    illusts: data,
                    userStore: userStore,
                    illustStore: _illustStore,
                    loadAbout: _loadAbout,
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.only(
                left: padding.left,
                right: padding.right,
              ),
              sliver: _buildRelatedSliverGrid(
                context,
                math.max(0.0, paneWidth - padding.horizontal),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: padding.bottom + 72),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideBySideContent(
    BuildContext context,
    Illusts data,
    AppFoldableSpec spec,
    double totalWidth,
    double totalHeight,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final bool hasVerticalHinge =
        spec.hasVerticalHinge &&
        spec.leftPaneWidth > 0 &&
        spec.rightPaneWidth > 0;
    const double handleHitWidth = 24.0;
    final double aspectRatio = data.width > 0
        ? (data.height.toDouble() / data.width)
        : 1.0;
    final double availableArtworkHeight = math.max(
      0.0,
      totalHeight - padding.top - padding.bottom,
    );

    return ValueListenableBuilder<double?>(
      valueListenable: _liveDragRatioOffsetNotifier,
      builder: (BuildContext splitContext, double? liveDragOffset, _) {
        final double gapWidth;
        final double artworkPaneWidth;
        final double detailPaneWidth;

        if (hasVerticalHinge) {
          final double scale = spec.viewportSize.width > 0
              ? (totalWidth / spec.viewportSize.width).clamp(0.0, 1.0)
              : 1.0;
          gapWidth = (spec.hingeGapWidth * scale).clamp(1.0, totalWidth * 0.25);
          final double maxLeft = math.max(0.0, totalWidth - gapWidth);
          artworkPaneWidth = (spec.leftPaneWidth * scale).clamp(0.0, maxLeft);
          detailPaneWidth = math.max(
            0.0,
            totalWidth - artworkPaneWidth - gapWidth,
          );
        } else {
          gapWidth = 1.0;
          final double dragOffset = liveDragOffset ?? userSetting.dragStartX;
          artworkPaneWidth = computeClampedArtworkPaneWidth(
            totalWidth: totalWidth,
            dragOffset: dragOffset,
            dividerWidth: gapWidth,
          );
          detailPaneWidth = math.max(
            0.0,
            totalWidth - artworkPaneWidth - gapWidth,
          );
        }

        final double artworkContentWidth = math.max(
          0.0,
          artworkPaneWidth - padding.left,
        );
        final double detailContentWidth = math.max(
          0.0,
          detailPaneWidth - padding.right,
        );
        final double estimatedImageHeight = aspectRatio * artworkContentWidth;
        final bool centerSinglePage =
            data.type != "ugoira" &&
            data.pageCount == 1 &&
            estimatedImageHeight <= availableArtworkHeight;

        return Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  key: const Key('illust_side_artwork_pane'),
                  width: artworkPaneWidth,
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.only(left: padding.left),
                        child: CustomScrollView(
                          controller: _artworkScrollController,
                          slivers: [
                            SliverToBoxAdapter(
                              child: SizedBox(height: padding.top),
                            ),
                            ..._buildPhotoList(
                              splitContext,
                              data,
                              paneWidth: artworkContentWidth,
                              centerSinglePage: centerSinglePage,
                              maxSinglePageHeight: availableArtworkHeight,
                              centeredBottomPadding: padding.bottom,
                            ),
                            if (!centerSinglePage)
                              SliverToBoxAdapter(
                                child: SizedBox(height: padding.bottom),
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: padding.top + kToolbarHeight,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            key: const Key('illust_top_appbar_scrim'),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.45),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  key: const Key('illust_side_hinge_gutter'),
                  width: gapWidth,
                  child: Center(
                    child: ColoredBox(
                      color: colorScheme.outlineVariant,
                      child: const SizedBox(
                        width: 1.0,
                        height: double.infinity,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  key: const Key('illust_side_detail_pane'),
                  width: detailPaneWidth,
                  child: Material(
                    color: colorScheme.surfaceContainerLow,
                    child: Padding(
                      padding: EdgeInsets.only(right: padding.right),
                      child: EasyRefresh(
                        controller: _refreshController,
                        header: PixezDefault.header(splitContext),
                        footer: PixezDefault.footer(splitContext),
                        onLoad: () {
                          _aboutStore.next();
                        },
                        child: CustomScrollView(
                          controller: _scrollController,
                          slivers: [
                            SliverToBoxAdapter(
                              child: SizedBox(
                                height: padding.top + kToolbarHeight,
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: Md3SharedElementContentReveal(
                                child: IllustDetailContent(
                                  illusts: data,
                                  userStore: userStore,
                                  illustStore: _illustStore,
                                  loadAbout: _loadAbout,
                                ),
                              ),
                            ),
                            _buildRelatedSliverGrid(
                              splitContext,
                              detailContentWidth,
                            ),
                            SliverToBoxAdapter(
                              child: SizedBox(height: padding.bottom + 72),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (!hasVerticalHinge && totalWidth > handleHitWidth)
              Positioned(
                left: (artworkPaneWidth - handleHitWidth * 0.5).clamp(
                  0.0,
                  math.max(0.0, totalWidth - handleHitWidth),
                ),
                top: 0,
                bottom: 0,
                width: handleHitWidth,
                child: MouseRegion(
                  cursor: SystemMouseCursors.resizeColumn,
                  child: GestureDetector(
                    key: const Key('illust_split_drag_handle'),
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragUpdate: (DragUpdateDetails details) {
                      final double usable = math.max(
                        1.0,
                        totalWidth - gapWidth,
                      );
                      final double targetOffset =
                          ((artworkPaneWidth + details.delta.dx) / usable) -
                          _kDefaultArtworkSplitRatio;
                      final double clampedWidth =
                          computeClampedArtworkPaneWidth(
                            totalWidth: totalWidth,
                            dragOffset: targetOffset,
                            dividerWidth: gapWidth,
                          );
                      _liveDragRatioOffsetNotifier.value =
                          ((clampedWidth / usable) -
                                  _kDefaultArtworkSplitRatio)
                              .clamp(-0.35, 0.35);
                    },
                    onHorizontalDragEnd: (_) {
                      final double? offset = _liveDragRatioOffsetNotifier.value;
                      if (offset != null) {
                        userSetting.setDragStartX(offset);
                      }
                    },
                    child: Center(
                      child: Container(
                        width: 4,
                        height: 36,
                        decoration: BoxDecoration(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.8,
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildTabletopContent(
    BuildContext context,
    Illusts data,
    AppFoldableSpec spec,
    double totalWidth,
    double totalHeight,
  ) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double scale = spec.viewportSize.height > 0
        ? (totalHeight / spec.viewportSize.height).clamp(0.0, 1.0)
        : 1.0;
    final double gapHeight = (spec.hingeGapWidth * scale).clamp(
      1.0,
      totalHeight * 0.25,
    );
    final double maxTop = math.max(0.0, totalHeight - gapHeight);
    final double topPaneHeight = (spec.topPaneHeight * scale).clamp(
      0.0,
      maxTop,
    );
    final double bottomPaneHeight = math.max(
      0.0,
      totalHeight - topPaneHeight - gapHeight,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: const Key('illust_tabletop_top_pane'),
          height: topPaneHeight,
          width: totalWidth,
          child: Material(
            color: colorScheme.surface,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                padding.left,
                padding.top,
                padding.right,
                0.0,
              ),
              child: _buildTabletopArtworkPane(
                context,
                data,
                math.max(0.0, totalWidth - padding.horizontal),
                math.max(0.0, topPaneHeight - padding.top),
              ),
            ),
          ),
        ),
        SizedBox(
          key: const Key('illust_tabletop_hinge_gutter'),
          height: gapHeight,
          width: totalWidth,
          child: Center(
            child: ColoredBox(
              color: colorScheme.outlineVariant,
              child: const SizedBox(width: double.infinity, height: 1.0),
            ),
          ),
        ),
        SizedBox(
          key: const Key('illust_tabletop_bottom_pane'),
          height: bottomPaneHeight,
          width: totalWidth,
          child: Material(
            color: colorScheme.surfaceContainerLow,
            child: Padding(
              padding: EdgeInsets.only(
                left: padding.left,
                right: padding.right,
              ),
              child: EasyRefresh(
                controller: _refreshController,
                header: PixezDefault.header(context),
                footer: PixezDefault.footer(context),
                onLoad: () {
                  _aboutStore.next();
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Md3SharedElementContentReveal(
                        child: IllustDetailContent(
                          illusts: data,
                          userStore: userStore,
                          illustStore: _illustStore,
                          loadAbout: _loadAbout,
                        ),
                      ),
                    ),
                    _buildRelatedSliverGrid(
                      context,
                      math.max(0.0, totalWidth - padding.horizontal),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: padding.bottom + 72),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabletopArtworkPane(
    BuildContext context,
    Illusts data,
    double paneWidth,
    double paneHeight,
  ) {
    if (data.type == "ugoira") {
      return Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: paneWidth,
            maxHeight: paneHeight,
          ),
          child: _DetailHero(
            tag: _heroTagForPage(data, 0),
            child: UgoiraLoader(id: widget.id, illusts: data),
          ),
        ),
      );
    }
    if (data.pageCount == 1) {
      return Center(
        child: _buildSinglePicture(
          context,
          data,
          paneWidth: paneWidth,
          placeholderHeight: paneHeight,
          fit: BoxFit.contain,
          maxHeight: paneHeight,
        ),
      );
    }
    return CustomScrollView(
      controller: _artworkScrollController,
      slivers: [
        SliverList(
          delegate: SliverChildBuilderDelegate((
            BuildContext itemContext,
            int index,
          ) {
            return InkWell(
              onLongPress: () {
                _pressSave(data, index);
              },
              onTap: () {
                Leader.push(
                  itemContext,
                  PhotoZoomPage(
                    index: index,
                    illusts: data,
                    illustStore: _illustStore,
                    heroTag: _heroTagForPage(data, index),
                    heroTagBuilder: (pageIndex) =>
                        _heroTagForPage(data, pageIndex),
                  ),
                );
              },
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: paneWidth,
                  maxHeight: paneHeight,
                ),
                child: _buildIllustsItem(
                  itemContext,
                  index,
                  data,
                  paneWidth: paneWidth,
                  placeholderHeight: paneHeight,
                  fit: BoxFit.contain,
                ),
              ),
            );
          }, childCount: data.metaPages.length),
        ),
      ],
    );
  }

  Widget _buildRelatedSliverGrid(
    BuildContext context,
    double availableWidth,
  ) {
    final int crossAxisCount = AppFoldableSpec.waterfallCrossAxisCount(
      availableWidth,
      adapt: true,
      adaptWidth: 120,
      minColumns: 2,
      maxColumns: 6,
    );
    final double? tileWidth = availableWidth > 0 && crossAxisCount > 0
        ? availableWidth / crossAxisCount
        : null;
    return Observer(
      builder: (_) {
        final illusts = _aboutStore.illusts;
        return SliverGrid(
          delegate: SliverChildBuilderDelegate((
            BuildContext itemContext,
            int index,
          ) {
            final illust = illusts[index];
            return InkWell(
              onTap: () {
                HapticUtil.selectionClick();
                final list = _aboutStore.illusts
                    .map((element) => IllustStore(element.id, element))
                    .toList(growable: false);
                Leader.push(
                  itemContext,
                  PictureListPage(
                    iStores: list,
                    lightingStore: null,
                    store: list[index],
                  ),
                );
              },
              onLongPress: () async {
                HapticUtil.heavy();
                if (userSetting.longPressSaveConfirm) {
                  final result = await showDialog<bool>(
                    context: itemContext,
                    anchorPoint: AppFoldableSpec.of(
                      itemContext,
                    ).dialogAnchorPoint,
                    builder: (dialogContext) {
                      return AlertDialog(
                        title: Text(I18n.of(dialogContext).save),
                        content: Text(illust.title),
                        actions: <Widget>[
                          TextButton(
                            child: Text(I18n.of(dialogContext).cancel),
                            onPressed: () {
                              Navigator.of(dialogContext).pop(false);
                            },
                          ),
                          TextButton(
                            child: Text(I18n.of(dialogContext).ok),
                            onPressed: () {
                              Navigator.of(dialogContext).pop(true);
                            },
                          ),
                        ],
                      );
                    },
                  );
                  if (result != true) {
                    return;
                  }
                }
                saveStore.saveImage(illust);
                await _autoBookmarkAfterSave(illust);
              },
              child: PixivImage(
                illust.imageUrls.squareMedium,
                enableMemoryCache: false,
                cacheWidth: tileWidth,
                fit: BoxFit.cover,
              ),
            );
          }, childCount: illusts.length),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
          ),
        );
      },
    );
  }

  List<Widget> _buildPhotoList(
    BuildContext context,
    Illusts data, {
    required double paneWidth,
    required bool centerSinglePage,
    double? maxSinglePageHeight,
    double centeredBottomPadding = 0.0,
  }) {
    final double aspectRatio = data.width > 0
        ? (data.height.toDouble() / data.width)
        : 1.0;
    final double height = aspectRatio * paneWidth;
    return [
      if (data.type == "ugoira")
        SliverToBoxAdapter(
          child: _DetailHero(
            tag: _heroTagForPage(data, 0),
            child: UgoiraLoader(id: widget.id, illusts: data),
          ),
        ),
      if (data.type != "ugoira")
        data.pageCount == 1
            ? (centerSinglePage
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: centeredBottomPadding),
                        child: Center(
                          child: _buildSinglePicture(
                            context,
                            data,
                            paneWidth: paneWidth,
                            placeholderHeight: height,
                            maxHeight: maxSinglePageHeight,
                          ),
                        ),
                      ),
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate((
                        BuildContext itemContext,
                        int index,
                      ) {
                        return _buildSinglePicture(
                          itemContext,
                          data,
                          paneWidth: paneWidth,
                          placeholderHeight: height,
                        );
                      }, childCount: 1),
                    ))
            : SliverList(
                delegate: SliverChildBuilderDelegate((
                  BuildContext itemContext,
                  int index,
                ) {
                  return InkWell(
                    onLongPress: () {
                      _pressSave(data, index);
                    },
                    onTap: () {
                      Leader.push(
                        itemContext,
                        PhotoZoomPage(
                          index: index,
                          illusts: data,
                          illustStore: _illustStore,
                          heroTag: _heroTagForPage(data, index),
                          heroTagBuilder: (pageIndex) =>
                              _heroTagForPage(data, pageIndex),
                        ),
                      );
                    },
                    child: _buildIllustsItem(
                      itemContext,
                      index,
                      data,
                      paneWidth: paneWidth,
                      placeholderHeight: height,
                    ),
                  );
                }, childCount: data.metaPages.length),
              ),
    ];
  }

  Widget _buildSinglePicture(
    BuildContext context,
    Illusts data, {
    required double paneWidth,
    required double placeholderHeight,
    BoxFit? fit,
    double? maxHeight,
  }) {
    String url = data.illustDetailUrl;
    if (data.type == "manga") {
      url = data.managaDetailUrl;
    }
    final double resolvedPlaceholderHeight = maxHeight != null
        ? math.min(placeholderHeight, maxHeight)
        : placeholderHeight;
    final Widget placeWidget = SizedBox(
      width: paneWidth,
      height: resolvedPlaceholderHeight,
    );
    final String heroTag = _heroTagForPage(data, 0);

    Widget imageWidget = PixivImage(
      url,
      fade: false,
      width: paneWidth,
      height: fit == BoxFit.contain ? maxHeight : null,
      fit: fit,
      cacheHeaderData: PixEzCacheHeaderData(
        key: '${data.id}_0',
        quality: IllustQualityExtension.fromValue(
          data.type == "manga"
              ? userSetting.mangaQuality
              : userSetting.pictureQuality,
        ),
      ),
      placeWidget: (url != data.imageUrls.medium)
          ? PixivImage(
              data.imageUrls.medium,
              width: paneWidth,
              height: fit == BoxFit.contain ? maxHeight : null,
              fit: fit,
              placeWidget: placeWidget,
              fade: false,
            )
          : placeWidget,
    );

    if (maxHeight != null && fit == BoxFit.contain) {
      imageWidget = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: paneWidth, maxHeight: maxHeight),
        child: imageWidget,
      );
    }

    // Size the hero-destination slot from illust.width/height on the very
    // first frame so the shared element lands on its exact final rect (no
    // post-landing jump when the placeholder/hi-res image resolves).
    imageWidget = SizedBox.fromSize(
      size: illustHeroSlotSize(
        data,
        paneWidth,
        maxHeight: fit == BoxFit.contain ? maxHeight : null,
      ),
      child: imageWidget,
    );

    return InkWell(
      onLongPress: () {
        _pressSave(data, 0);
      },
      onTap: () {
        Leader.push(
          context,
          PhotoZoomPage(
            index: 0,
            illusts: data,
            illustStore: _illustStore,
            heroTag: heroTag,
            heroTagBuilder: (pageIndex) => _heroTagForPage(data, pageIndex),
          ),
        );
      },
      child: _DetailHero(tag: heroTag, child: imageWidget),
    );
  }

  Widget _buildErrorContent(BuildContext context) {
    return AppErrorState(
      message: '${_illustStore.errorMessage}',
      retryLabel: I18n.of(context).refresh,
      onRetry: () {
        _illustStore.fetch();
      },
    );
  }

  Widget _buildIllustsItem(
    BuildContext context,
    int index,
    Illusts illust, {
    required double paneWidth,
    required double placeholderHeight,
    BoxFit? fit,
  }) {
    final String heroTag = _heroTagForPage(illust, index);
    // Page 0 is the shared-element destination: give it its exact final size
    // on the first frame (see [illustHeroSlotSize]).
    Widget firstSlot(Widget image) => SizedBox.fromSize(
      size: illustHeroSlotSize(
        illust,
        paneWidth,
        maxHeight: fit == BoxFit.contain ? placeholderHeight : null,
      ),
      child: image,
    );
    if (illust.type == "manga") {
      String url = illust.managaDetailImageUrl(index);
      if (index == 0) {
        return _DetailHero(
          tag: heroTag,
          child: firstSlot(
            PixivImage(
              url,
              placeWidget: PixivImage(
                illust.metaPages[index].imageUrls!.medium,
                width: paneWidth,
                fit: fit,
                fade: false,
              ),
              cacheHeaderData: PixEzCacheHeaderData(
                key: '${illust.id}_$index',
                quality: IllustQualityExtension.fromValue(
                  userSetting.mangaQuality,
                ),
              ),
              width: paneWidth,
              fit: fit,
              fade: false,
            ),
          ),
        );
      }
      return _DetailHero(
        tag: heroTag,
        child: PixivImage(
          url,
          fade: false,
          width: paneWidth,
          fit: fit,
          cacheHeaderData: PixEzCacheHeaderData(
            key: '${illust.id}_$index',
            quality: IllustQualityExtension.fromValue(userSetting.mangaQuality),
          ),
          placeWidget: SizedBox(
            width: paneWidth,
            height: placeholderHeight,
            child: Center(
              child: Text(
                '$index',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
        ),
      );
    }
    return index == 0
        ? (userSetting.pictureQuality >= 1
              ? _DetailHero(
                  tag: heroTag,
                  child: firstSlot(
                    PixivImage(
                      illust.illustDetailImageUrl(index),
                      width: paneWidth,
                      fit: fit,
                      placeWidget: PixivImage(
                        illust.metaPages[index].imageUrls!.medium,
                        width: paneWidth,
                        fit: fit,
                        fade: false,
                      ),
                      fade: false,
                      cacheHeaderData: PixEzCacheHeaderData(
                        key: '${illust.id}_$index',
                        quality: IllustQualityExtension.fromValue(
                          userSetting.pictureQuality,
                        ),
                      ),
                    ),
                  ),
                )
              : _DetailHero(
                  tag: heroTag,
                  child: firstSlot(
                    PixivImage(
                      illust.metaPages[index].imageUrls!.medium,
                      width: paneWidth,
                      fit: fit,
                      fade: false,
                      cacheHeaderData: PixEzCacheHeaderData(
                        key: '${illust.id}_$index',
                        quality: IllustQuality.medium,
                      ),
                    ),
                  ),
                ))
        : _DetailHero(
            tag: heroTag,
            child: PixivImage(
              illust.illustDetailImageUrl(index),
              width: paneWidth,
              fit: fit,
              cacheHeaderData: PixEzCacheHeaderData(
                key: '${illust.id}_$index',
                quality: IllustQualityExtension.fromValue(
                  userSetting.pictureQuality,
                ),
              ),
              fade: false,
              placeWidget: SizedBox(
                width: paneWidth,
                height: placeholderHeight,
                child: Center(
                  child: Text(
                    '$index',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
              ),
            ),
          );
  }

  Widget _buildNameAvatar(BuildContext context, Illusts illust) {
    userStore ??= UserStore(illust.user.id, null, illust.user);
    return Observer(
      builder: (_) {
        Future.delayed(const Duration(seconds: 2), () {
          _loadAbout();
        });
        return InkWell(
          onTap: () async {
            await _push2UserPage(context, illust);
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(left: 16.0),
                child: Hero(
                  tag:
                      illust.user.profileImageUrls.medium + hashCode.toString(),
                  child: PainterAvatar(
                    url: illust.user.profileImageUrls.medium,
                    id: illust.user.id,
                    size: const Size(32, 32),
                    onTap: () async {
                      await Leader.push(
                        context,
                        UsersPage(
                          id: illust.user.id,
                          userStore: userStore,
                          heroTag: hashCode.toString(),
                        ),
                      );
                      _illustStore.illusts?.user.isFollowed =
                          userStore?.isFollow;
                    },
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: <Widget>[
                      Hero(
                        tag: illust.user.name + hashCode.toString(),
                        child: SelectionArea(
                          child: Text(
                            illust.user.name,
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(
                                context,
                              ).textTheme.bodySmall?.color,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              UserFollowButton(
                id: illust.user.id,
                followed:
                    userStore?.isFollow ?? illust.user.isFollowed ?? false,
                onPressed: () async {
                  await userStore?.follow();
                  if (userStore?.isFollow != null) {
                    _illustStore.illusts?.user.isFollowed = userStore?.isFollow;
                  }
                },
                onConfirm: (follow, restrict) {
                  userStore?.followWithRestrict(follow, restrict);
                  if (userStore?.isFollow != null) {
                    _illustStore.illusts?.user.isFollowed = userStore?.isFollow;
                  }
                },
              ),
              const SizedBox(width: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _push2UserPage(BuildContext context, Illusts illust) async {
    await Leader.push(
      context,
      UsersPage(
        id: illust.user.id,
        userStore: userStore,
        heroTag: hashCode.toString(),
      ),
    );
    _illustStore.illusts?.user.isFollowed = userStore?.isFollow;
  }

  Future<void> _pressSave(Illusts illust, int index) async {
    HapticUtil.heavy();
    if (userSetting.illustDetailSaveSkipLongPress) {
      saveStore.saveImage(illust, index: index);
      await _autoBookmarkAfterSave(illust);
      return;
    }
    showAppModalSheet<void>(
      context: context,
      builder: (c1) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (illust.metaPages.isNotEmpty)
                ListTile(
                  title: Text(I18n.of(c1).muti_choice_save),
                  leading: const Icon(Icons.collections_outlined),
                  onTap: () async {
                    Navigator.of(c1).pop();
                    _showMutiChoiceDialog(illust, context);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.save_alt),
                onTap: () async {
                  Navigator.of(c1).pop();
                  saveStore.saveImage(illust, index: index);
                  await _autoBookmarkAfterSave(illust);
                },
                onLongPress: () async {
                  Navigator.of(c1).pop();
                  saveStore.saveImage(illust, index: index);
                },
                title: Text(I18n.of(c1).save),
              ),
              ListTile(
                leading: const Icon(Icons.close),
                onTap: () => Navigator.of(c1).pop(),
                title: Text(I18n.of(c1).cancel),
              ),
            ],
          ),
        );
      },
    );
  }

  Future _showMutiChoiceDialog(Illusts illust, BuildContext context) async {
    List<bool> indexs = List<bool>.filled(illust.metaPages.length, false);
    bool allOn = false;
    final result = await showAppModalSheet<String>(
      context: context,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setDialogState) {
            final tokens = AppTokens.of(sheetContext);
            final colorScheme = Theme.of(sheetContext).colorScheme;
            final double preferredHeight =
                MediaQuery.sizeOf(sheetContext).height * 0.78;

            return SafeArea(
              child: LayoutBuilder(
                builder: (layoutContext, sheetConstraints) {
                  final double sheetHeight = sheetConstraints.maxHeight.isFinite
                      ? math.min(sheetConstraints.maxHeight, preferredHeight)
                      : preferredHeight;

                  return SizedBox(
                    height: sheetHeight,
                    child: Column(
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: tokens.spacingLg,
                            vertical: tokens.spacingSm,
                          ),
                          child: Text(
                            illust.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(sheetContext).textTheme.titleMedium,
                          ),
                        ),
                        Divider(height: 1, color: colorScheme.outlineVariant),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (gridContext, gridConstraints) {
                              final int crossAxisCount =
                                  AppFoldableSpec.waterfallCrossAxisCount(
                                    gridConstraints.maxWidth,
                                    adapt: true,
                                    adaptWidth: 120,
                                    minColumns: 2,
                                    maxColumns: 6,
                                  );
                              return GridView.builder(
                                padding: EdgeInsets.all(tokens.spacingSm),
                                itemBuilder: (itemContext, index) {
                                  final data = illust.metaPages[index];
                                  return ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      tokens.radiusSm,
                                    ),
                                    child: InkWell(
                                      onTap: () {
                                        setDialogState(() {
                                          indexs[index] = !indexs[index];
                                        });
                                      },
                                      onLongPress: () {
                                        Leader.push(
                                          itemContext,
                                          PhotoZoomPage(
                                            index: index,
                                            illusts: illust,
                                            illustStore: _illustStore,
                                            heroTag: _heroTagForPage(
                                              illust,
                                              index,
                                            ),
                                            heroTagBuilder: (pageIndex) =>
                                                _heroTagForPage(
                                                  illust,
                                                  pageIndex,
                                                ),
                                          ),
                                        );
                                      },
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          PixivImage(
                                            data.imageUrls!.squareMedium,
                                            fit: BoxFit.cover,
                                            placeWidget: Center(
                                              child: Text(index.toString()),
                                            ),
                                          ),
                                          if (indexs[index])
                                            Align(
                                              alignment: Alignment.bottomRight,
                                              child: Padding(
                                                padding: const EdgeInsets.all(
                                                  6.0,
                                                ),
                                                child: Icon(
                                                  Icons.check_circle,
                                                  color: colorScheme.primary,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                                itemCount: illust.metaPages.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: crossAxisCount,
                                      mainAxisSpacing: tokens.spacingSm,
                                      crossAxisSpacing: tokens.spacingSm,
                                    ),
                              );
                            },
                          ),
                        ),
                        Divider(height: 1, color: colorScheme.outlineVariant),
                        ListTile(
                          leading: Icon(
                            !allOn
                                ? Icons.check_circle_outline
                                : Icons.check_circle,
                          ),
                          title: Text(I18n.of(sheetContext).all),
                          onTap: () {
                            allOn = !allOn;
                            for (var i = 0; i < indexs.length; i++) {
                              indexs[i] = allOn;
                            }
                            setDialogState(() {});
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.save_outlined),
                          title: Text(I18n.of(sheetContext).save),
                          onTap: () async {
                            Navigator.of(sheetContext).pop("OK");
                            if (userSetting.starAfterSave &&
                                (_illustStore.state == 0)) {
                              bool success = await _illustStore.star(
                                restrict: userSetting.defaultPrivateLike
                                    ? "private"
                                    : "public",
                              );
                              if (success && userSetting.followAfterStar) {
                                await _illustStore.followAfterStar();
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
    switch (result) {
      case "OK":
        saveStore.saveChoiceImage(illust, indexs);
        break;
    }
  }

  Future buildShowModalBottomSheet(BuildContext context, Illusts illusts) {
    final buttonBox = context.findRenderObject() as RenderBox?;
    final shareOrigin = buttonBox != null
        ? buttonBox.localToGlobal(Offset.zero) & buttonBox.size
        : null;
    return showAppModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _buildNameAvatar(sheetContext, illusts),
                Divider(height: 1, color: colorScheme.outlineVariant),
                if (illusts.metaPages.isNotEmpty)
                  ListTile(
                    title: Text(I18n.of(sheetContext).muti_choice_save),
                    leading: const Icon(Icons.collections_outlined),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      _showMutiChoiceDialog(illusts, context);
                    },
                  ),
                ListTile(
                  title: Text(I18n.of(sheetContext).copymessage),
                  leading: const Icon(Icons.copy_outlined),
                  onTap: () async {
                    final str = userSetting.illustToShareInfoText(illusts);
                    final msg = I18n.of(sheetContext).copied_to_clipboard;
                    await Clipboard.setData(ClipboardData(text: str));
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    AppFeedback.showMessage(msg);
                  },
                ),
                ListTile(
                  title: Text(I18n.of(sheetContext).share),
                  leading: const Icon(Icons.share_outlined),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    SharePlus.instance.share(
                      ShareParams(
                        text: "https://www.pixiv.net/artworks/${widget.id}",
                        sharePositionOrigin: shareOrigin,
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: Text(I18n.of(sheetContext).link),
                  onTap: () async {
                    final msg = I18n.of(sheetContext).copied_to_clipboard;
                    await Clipboard.setData(
                      ClipboardData(
                        text: "https://www.pixiv.net/artworks/${widget.id}",
                      ),
                    );
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    AppFeedback.showMessage(msg);
                  },
                ),
                Divider(height: 1, color: colorScheme.outlineVariant),
                ListTile(
                  title: Text(I18n.of(sheetContext).ban),
                  leading: Icon(Icons.block_outlined, color: colorScheme.error),
                  onTap: () {
                    muteStore.insertBanIllusts(
                      BanIllustIdPersist(
                        illustId: widget.id.toString(),
                        name: illusts.title,
                      ),
                    );
                    Navigator.of(sheetContext).pop();
                  },
                ),
                ListTile(
                  title: Text(I18n.of(sheetContext).report),
                  leading: Icon(Icons.flag_outlined, color: colorScheme.error),
                  onTap: () async {
                    if (Platform.isAndroid) {
                      Navigator.of(sheetContext).pop();
                      await Reporter.show(
                        context,
                        () async => await muteStore.insertBanIllusts(
                          BanIllustIdPersist(
                            illustId: widget.id.toString(),
                            name: illusts.title,
                          ),
                        ),
                      );
                    } else {
                      await showDialog<String>(
                        context: sheetContext,
                        anchorPoint: AppFoldableSpec.of(
                          sheetContext,
                        ).dialogAnchorPoint,
                        builder: (dialogContext) {
                          return AlertDialog(
                            title: Text(I18n.of(dialogContext).report),
                            content: Text(
                              I18n.of(dialogContext).report_message,
                            ),
                            actions: <Widget>[
                              TextButton(
                                child: Text(I18n.of(dialogContext).cancel),
                                onPressed: () {
                                  Navigator.of(dialogContext).pop("CANCEL");
                                },
                              ),
                              TextButton(
                                child: Text(I18n.of(dialogContext).ok),
                                onPressed: () {
                                  Navigator.of(dialogContext).pop("OK");
                                },
                              ),
                            ],
                          );
                        },
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showBookMarkTag() async {
    HapticUtil.heavy();
    final result = await Leader.pushWithScaffold(
      context,
      TagForIllustPage(id: widget.id),
    );
    if (result is Map) {
      LPrinter.d(result);
      String restrict = result['restrict'];
      List<String>? tags = result['tags'];
      if (userSetting.saveAfterStar &&
          (_illustStore.state == 0) &&
          _illustStore.illusts != null) {
        saveStore.saveImage(_illustStore.illusts!);
      }
      bool success = await _illustStore.star(
        restrict: restrict,
        tags: tags,
        force: true,
      );
      if (success && userSetting.followAfterStar) {
        await _illustStore.followAfterStar();
      }
    }
  }

  @override
  bool get wantKeepAlive => false;
}

class TextSelectionFix {
  static TextSelectionControls? buildControls(BuildContext context) {
    TextSelectionControls? controls;
    switch (Theme.of(context).platform) {
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
        controls ??= materialTextSelectionControls;
        break;
      case TargetPlatform.iOS:
        controls ??= cupertinoTextSelectionControls;
        break;
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        controls ??= desktopTextSelectionControls;
        break;
      case TargetPlatform.macOS:
        controls ??= cupertinoDesktopTextSelectionControls;
        break;
    }
    return controls;
  }
}
