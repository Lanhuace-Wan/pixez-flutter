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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/page/hello/main_shell.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/md3_container_transform.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

/// Responsive column count for variable-height novel cards based on the actual
/// available content width (post-NavigationRail when hosted inside [MainShell]).
int novelResponsiveCrossAxisCount(double availableWidth) {
  if (availableWidth >= 1080.0) return 3;
  if (availableWidth >= 600.0) return 2;
  return 1;
}

/// Builds a responsive novel sliver: single-column [SliverList] on compact
/// widths (`< 600dp`) and multi-column [SliverWaterfallFlow] on medium/expanded
/// unfolded & tablet widths (`>= 600dp`).
Widget buildResponsiveNovelSliver({
  required int itemCount,
  required Widget Function(BuildContext context, int index, bool isGrid)
  itemBuilder,
  required AppTokens tokens,
}) {
  return SliverLayoutBuilder(
    builder: (context, constraints) {
      final safePadding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
      final contentWidth = math.max(
        0.0,
        constraints.crossAxisExtent - safePadding.left - safePadding.right,
      );
      final crossAxisCount = novelResponsiveCrossAxisCount(contentWidth);
      if (crossAxisCount <= 1) {
        return SliverPadding(
          padding: EdgeInsets.fromLTRB(
            safePadding.left,
            tokens.spacingSm,
            safePadding.right,
            tokens.spacingSm + safePadding.bottom,
          ),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => itemBuilder(context, index, false),
              childCount: itemCount,
            ),
          ),
        );
      }
      return SliverPadding(
        padding: EdgeInsets.fromLTRB(
          tokens.spacingMd + safePadding.left,
          tokens.spacingSm,
          tokens.spacingMd + safePadding.right,
          tokens.spacingSm + safePadding.bottom,
        ),
        sliver: SliverWaterfallFlow(
          gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: tokens.spacingMd,
            mainAxisSpacing: tokens.spacingSm,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => itemBuilder(context, index, true),
            childCount: itemCount,
          ),
        ),
      );
    },
  );
}

/// Builds a responsive scrollable novel list: single-column [ListView.builder]
/// on compact widths (`< 600dp`) and multi-column [WaterfallFlow.builder] on
/// medium/expanded unfolded & tablet widths (`>= 600dp`).
Widget buildResponsiveNovelListView({
  required int itemCount,
  required Widget Function(BuildContext context, int index, bool isGrid)
  itemBuilder,
  required AppTokens tokens,
  ScrollPhysics? physics,
  ScrollController? controller,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      final safePadding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
      final rawWidth = constraints.maxWidth.isFinite
          ? constraints.maxWidth
          : (MediaQuery.maybeSizeOf(context)?.width ?? 360.0);
      final availableWidth = math.max(
        0.0,
        rawWidth - safePadding.left - safePadding.right,
      );
      final crossAxisCount = novelResponsiveCrossAxisCount(availableWidth);
      if (crossAxisCount <= 1) {
        return ListView.builder(
          controller: controller,
          physics: physics,
          padding: EdgeInsets.fromLTRB(
            safePadding.left,
            tokens.spacingSm,
            safePadding.right,
            tokens.spacingSm + safePadding.bottom,
          ),
          itemCount: itemCount,
          itemBuilder: (context, index) => itemBuilder(context, index, false),
        );
      }
      return WaterfallFlow.builder(
        controller: controller,
        physics: physics,
        padding: EdgeInsets.fromLTRB(
          tokens.spacingMd + safePadding.left,
          tokens.spacingSm,
          tokens.spacingMd + safePadding.right,
          tokens.spacingSm + safePadding.bottom,
        ),
        gridDelegate: SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: tokens.spacingMd,
          mainAxisSpacing: tokens.spacingSm,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) => itemBuilder(context, index, true),
      );
    },
  );
}

/// Determines whether a top-level Novel tab should render an inline
/// [ContentModeSwitcher] inside its own AppBar.
///
/// When hosted inside [MainShell]:
/// - Medium/Expanded layouts already show [ContentModeSwitcher] in the rail.
/// - Compact layout shows `_CompactModeBar` above the page when
///   `showCompactTopSwitcher` is true.
/// When rendered standalone (or inside [MainShell] with
/// `showCompactTopSwitcher == false`), the page embeds [ContentModeSwitcher]
/// directly in its AppBar so switching Illust <-> Novel remains 1-tap.
bool shouldShowNovelInlineModeSwitcher(BuildContext context) {
  final chromeShows = MainShellScope.maybeChromeShowsModeSwitcher(context);
  if (chromeShows != null) {
    return !chromeShows;
  }
  final shell = context.findAncestorWidgetOfExactType<MainShell>();
  if (shell == null) {
    return true;
  }
  final size = MediaQuery.maybeSizeOf(context);
  if (size == null) {
    return !shell.showCompactTopSwitcher;
  }
  final sizeClass = windowSizeClassForWidth(size.width);
  return sizeClass == AppWindowSizeClass.compact &&
      !shell.showCompactTopSwitcher;
}

/// Canonical MD3 Baseline novel list card (`surfaceContainerLow`, 12dp
/// `Clip.antiAlias`, crisp portrait cover thumbnail, high information density,
/// Fluent-safe theme fallback).
class NovelCard extends StatelessWidget {
  final int id;
  final Novel novel;
  final NovelStore? novelStore;
  final int? initialMarkerPage;
  final String? titlePrefix;
  final VoidCallback? onTap;
  final VoidCallback? onAuthorTap;
  final Widget? coverOverride;
  final EdgeInsetsGeometry? margin;

  const NovelCard({
    super.key,
    required this.id,
    required this.novel,
    this.novelStore,
    this.initialMarkerPage,
    this.titlePrefix,
    this.onTap,
    this.onAuthorTap,
    this.coverOverride,
    this.margin,
  });

  String _formatCount(int count) {
    if (count >= 10000) {
      return '${(count / 1000).toStringAsFixed(1)}k';
    }
    return '$count';
  }

  void _defaultOpenNovel(BuildContext context) {
    HapticUtil.selectionClick();
    Leader.push(
      context,
      NovelViewerPage(
        id: novel.id,
        novelStore: novelStore,
        initialMarkerPage: initialMarkerPage,
        initialTitle: novel.title,
      ),
      icon: const Icon(Icons.menu_book_outlined),
      title: Text(novel.title),
    );
  }

  void _defaultOpenAuthor(BuildContext context) {
    HapticUtil.selectionClick();
    Leader.push(
      context,
      NovelUsersPage(id: novel.user.id),
      icon: const Icon(Icons.person_outline),
      title: Text(novel.user.name),
    );
  }

  @override
  Widget build(BuildContext context) {
    final candidateTheme = Theme.of(context);
    final theme = candidateTheme.extension<AppTokens>() != null
        ? candidateTheme
        : null;
    final colorScheme = theme?.colorScheme;
    final textTheme = theme?.textTheme;
    final tokens = AppTokens.of(context);
    final isDark =
        (theme?.brightness ?? MediaQuery.maybePlatformBrightnessOf(context)) ==
        Brightness.dark;

    final cardColor =
        colorScheme?.surfaceContainerLow ??
        (isDark ? const Color(0xFF1D1B20) : const Color(0xFFF7F2FA));
    final placeholderColor =
        colorScheme?.surfaceContainerHighest ??
        (isDark ? const Color(0xFF36343B) : const Color(0xFFE6E0E9));
    final tagBgColor =
        colorScheme?.surfaceContainerHigh ??
        (isDark ? const Color(0xFF2B2930) : const Color(0xFFECE6F0));
    final onSurface =
        colorScheme?.onSurface ??
        (isDark ? const Color(0xFFE6E0E9) : const Color(0xFF1D1B20));
    final onSurfaceVariant =
        colorScheme?.onSurfaceVariant ??
        (isDark ? const Color(0xFFCAC4D0) : const Color(0xFF49454F));
    final authorColor =
        colorScheme?.primary ??
        (isDark ? const Color(0xFFD0BCFF) : const Color(0xFF6750A4));
    final outlineVariant =
        colorScheme?.outlineVariant ??
        (isDark ? const Color(0xFF8C8C8C) : const Color(0xFF757575));
    final hasThemeCardBorder =
        theme?.cardTheme.shape is RoundedRectangleBorder &&
        (theme!.cardTheme.shape! as RoundedRectangleBorder).side !=
            BorderSide.none;
    final showEInkBorder = userSetting.isEInkMode || hasThemeCardBorder;
    final bool compactEInk =
        userSetting.isEInkMode && userSetting.eInkPagedBrowsing;

    final titleStyle =
        (textTheme?.titleMedium ??
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w500))
            .copyWith(color: onSurface, height: 1.25);
    final bodySmallStyle =
        (textTheme?.bodySmall ?? const TextStyle(fontSize: 12)).copyWith(
          color: onSurfaceVariant,
        );
    final labelSmallStyle =
        (textTheme?.labelSmall ?? const TextStyle(fontSize: 11)).copyWith(
          color: onSurfaceVariant,
        );

    final displayTitle = titlePrefix != null
        ? '$titlePrefix${novel.title}'
        : novel.title;
    final visibleTags = novel.tags
        .take(compactEInk ? 4 : 5)
        .toList(growable: false);
    final hasSeries =
        novel.series.title != null && novel.series.title!.trim().isNotEmpty;

    // MD3 container transform (card grows into the reader) for the default
    // open action; custom onTap and Fluent keep their existing behavior.
    final bool useContainerTransform = onTap == null && !Leader.isFluent;
    // Unique per card instance (the element is stable across rebuilds) and
    // shared with the destination reader cover.
    final String coverHeroTag =
        'novel_cover_${novel.id}_${identityHashCode(context)}';
    final String? effectiveHeroTag = useContainerTransform
        ? coverHeroTag
        : null;

    Widget buildCard(BuildContext cardContext, VoidCallback onCardTap) {
      final bool hideStaticCover =
          Md3ContainerTransformScope.isFadingClosedCopyOf(cardContext);
      return Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: cardColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          side: showEInkBorder
              ? BorderSide(color: outlineVariant, width: 1)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onCardTap,
          child: Padding(
            padding: compactEInk
                ? EdgeInsets.symmetric(
                    horizontal: tokens.spacingSm + 4,
                    vertical: tokens.spacingSm,
                  )
                : EdgeInsets.all(tokens.spacingMd),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Visibility(
                  visible: !hideStaticCover,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: _buildCoverThumbnail(
                    tokens,
                    placeholderColor,
                    compact: compactEInk,
                    heroTag: effectiveHeroTag,
                  ),
                ),
                SizedBox(
                  width: compactEInk ? tokens.spacingSm + 2 : tokens.spacingMd,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: titleStyle,
                      ),
                      SizedBox(height: tokens.spacingXs),
                      Row(
                        children: [
                          Flexible(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap:
                                  onAuthorTap ??
                                  () => _defaultOpenAuthor(context),
                              child: Text(
                                novel.user.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: bodySmallStyle.copyWith(
                                  color: authorColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('·', style: bodySmallStyle),
                          ),
                          Icon(
                            Icons.article_outlined,
                            size: 13,
                            color: onSurfaceVariant,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _formatCount(novel.textLength),
                            style: bodySmallStyle,
                            maxLines: 1,
                          ),
                        ],
                      ),
                      if (hasSeries) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Icon(
                              Icons.auto_stories_outlined,
                              size: 12,
                              color: onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                novel.series.title!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: labelSmallStyle,
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (visibleTags.isNotEmpty) ...[
                        SizedBox(height: compactEInk ? 4 : tokens.spacingSm),
                        if (compactEInk)
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const NeverScrollableScrollPhysics(),
                            clipBehavior: Clip.hardEdge,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < visibleTags.length; i++) ...[
                                  if (i > 0) const SizedBox(width: 4),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 160,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tagBgColor,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        visibleTags[i].name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: labelSmallStyle,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final tag in visibleTags)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: tagBgColor,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    tag.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: labelSmallStyle,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
                SizedBox(width: tokens.spacingXs),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    NovelBookmarkButton(novel: novel),
                    Text(
                      _formatCount(novel.totalBookmarks),
                      style: labelSmallStyle,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final EdgeInsetsGeometry effectiveMargin =
        margin ??
        EdgeInsets.symmetric(
          horizontal: tokens.spacingMd,
          vertical: compactEInk ? 3 : tokens.spacingXs,
        );

    if (!useContainerTransform) {
      return Padding(
        padding: effectiveMargin,
        child: buildCard(context, onTap ?? () => _defaultOpenNovel(context)),
      );
    }

    return Padding(
      padding: effectiveMargin,
      child: Md3OpenContainer(
        closedRadius: tokens.radiusMd,
        closedColor: cardColor,
        openColor: NovelReaderPalette.resolve(
          context,
          NovelReaderPrefs.loadSurfacePreset(),
        ).background,
        closedBuilder: (closedCtx, open) => buildCard(closedCtx, () {
          HapticUtil.selectionClick();
          open();
        }),
        openBuilder: (_) => NovelViewerPage(
          id: novel.id,
          novelStore: novelStore ?? NovelStore(novel.id, novel),
          initialMarkerPage: initialMarkerPage,
          initialTitle: novel.title,
          coverHeroTag: coverHeroTag,
        ),
      ),
    );
  }

  /// Corner radius of the cover thumbnail (shared-element source radius).
  static double coverThumbRadius(AppTokens tokens) => tokens.radiusSm;

  Widget _buildCoverThumbnail(
    AppTokens tokens,
    Color placeholderColor, {
    bool compact = false,
    String? heroTag,
  }) {
    final bool isR18 = novel.xRestrict >= 1;
    final bool isAi = novel.NovelAIType == 2;

    return SizedBox(
      width: compact ? 60 : 72,
      child: AspectRatio(
        aspectRatio: 0.72,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(coverThumbRadius(tokens)),
          child: ColoredBox(
            color: placeholderColor,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Md3SharedElement(
                  tag: heroTag,
                  closedRadius: coverThumbRadius(tokens),
                  openRadius: tokens.radiusMd,
                  child:
                      coverOverride ??
                      PixivImage(novel.imageUrls.medium, fit: BoxFit.cover),
                ),
                if (isR18 || isAi)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isR18 ? tokens.r18Badge : tokens.aiBadge,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isR18 ? 'R-18' : 'AI',
                        style: TextStyle(
                          color: isR18 ? tokens.onR18Badge : tokens.onAiBadge,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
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
