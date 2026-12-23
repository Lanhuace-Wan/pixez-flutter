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
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_page_curl.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_reader_status_bar.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/eink_epd_service.dart';
import 'package:pixez/utils/haptic_util.dart';

String _formatLocalDateTime(DateTime dt) {
  final local = dt.toLocal();
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$m-$d $h:$min';
}

String _seriesPrevLabel(AppLocalizations? l10n) {
  final raw = l10n?.pre;
  if (raw == null || raw.isEmpty || raw == 'Pre') return 'Previous';
  return raw;
}

/// Height of the reader cover slot. Shared by the scroll-mode header, the
/// paged Cover Page, and the first-frame cover skeleton so the container
/// transform's cover Hero lands on identical geometry.
///
/// [pageContentHeight] is null for the scroll-mode header.
double novelReaderCoverHeight({double? pageContentHeight}) {
  if (pageContentHeight == null) return 168.0;
  return min(168.0, max(96.0, pageContentHeight * 0.38));
}

/// The reader cover (rounded portrait thumbnail) used by both reading modes
/// and their skeletons. When [heroTag] is non-null the image participates in
/// the novel card -> reader shared-element flight.
Widget buildNovelReaderCover(
  BuildContext context, {
  required String coverUrl,
  required double height,
  required bool fade,
  Object? heroTag,
  bool showFrame = true,
}) {
  final tokens = AppTokens.of(context);
  final theme = Theme.of(context);
  final isEInk = !fade || userSetting.isEInkMode;
  final borderColor = isEInk
      ? theme.colorScheme.outline
      : theme.colorScheme.outlineVariant.withValues(alpha: 0.45);
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(tokens.radiusMd),
      boxShadow: (!showFrame || isEInk)
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
    ),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        border: showFrame ? Border.all(color: borderColor, width: 1.0) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        child: SizedBox(
          height: height,
          child: AspectRatio(
            aspectRatio: 0.72,
            child: Md3SharedElement(
              tag: heroTag,
              closedRadius: tokens.radiusSm,
              openRadius: tokens.radiusMd,
              child: PixivImage(coverUrl, fit: BoxFit.cover, fade: fade),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Cover-only placeholder pagination used while real pagination is deferred
/// (route transition in flight / text still loading).
final NovelPaginationResult _kSkeletonPagination = NovelPaginationResult(
  pages: const <NovelPageData>[
    NovelPageData(
      pageIndex: 0,
      kind: NovelPageKind.cover,
      elements: <NovelPageElement>[],
      anchor: NovelProgressAnchor(spanIndex: -1, charOffset: 0, fraction: 0.0),
    ),
  ],
  chapters: const <NovelChapterEntry>[],
  totalBodyChars: 0,
);

/// Responsive single-page / two-page spread geometry for [NovelPagedView].
@immutable
class NovelSpreadLayoutSpec {
  const NovelSpreadLayoutSpec({
    required this.isTwoPageSpread,
    required this.leftPaneWidth,
    required this.rightPaneWidth,
    required this.hingeGapWidth,
    required this.pageContentWidth,
    required this.pageContentHeight,
    required this.horizontalPadding,
    required this.verticalPadding,
    this.topHudClearance = 0.0,
    this.isTabletopMode = false,
    this.tabletopTopPaneHeight,
    this.tabletopHingeGapHeight = 0.0,
    this.tabletopBottomPaneHeight,
  });

  final bool isTwoPageSpread;
  final double leftPaneWidth;
  final double? rightPaneWidth;
  final double hingeGapWidth;
  final double pageContentWidth;
  final double pageContentHeight;
  final double horizontalPadding;
  final double verticalPadding;
  final double topHudClearance;
  final bool isTabletopMode;
  final double? tabletopTopPaneHeight;
  final double tabletopHingeGapHeight;
  final double? tabletopBottomPaneHeight;

  int get step => isTwoPageSpread ? 2 : 1;

  int alignedLeftIndex(int focusedPageIndex, int totalPages) {
    if (totalPages <= 0) return 0;
    final clamped = focusedPageIndex.clamp(0, totalPages - 1);
    return isTwoPageSpread ? (clamped ~/ 2) * 2 : clamped;
  }

  static NovelSpreadLayoutSpec resolve(
    Size viewportSize,
    List<DisplayFeature> displayFeatures,
    NovelSpreadLayoutMode spreadMode,
    EdgeInsets safePadding,
    AppTokens tokens,
  ) {
    final rawUsableWidth = max(0.0, viewportSize.width - safePadding.horizontal);
    final rawUsableHeight = max(0.0, viewportSize.height - safePadding.vertical);

    // 1. Detect horizontal half-opened fold / separating hinge (Tabletop mode).
    bool isTabletopMode = false;
    double? tabletopTopPaneHeight;
    double tabletopHingeGapHeight = 0.0;
    double? tabletopBottomPaneHeight;

    for (final feature in displayFeatures) {
      final isHorizontalSplit =
          ((feature.type == DisplayFeatureType.hinge &&
                  feature.bounds.height > 0) ||
              (feature.type == DisplayFeatureType.fold &&
                  feature.state == DisplayFeatureState.postureHalfOpened)) &&
          feature.bounds.width > feature.bounds.height;
      if (!isHorizontalSplit) continue;

      final rawTop = (feature.bounds.top - safePadding.top).clamp(
        0.0,
        rawUsableHeight,
      );
      final rawHorizHinge = feature.bounds.height.clamp(0.0, 64.0);
      final rawBottom =
          (viewportSize.height - feature.bounds.bottom - safePadding.bottom)
              .clamp(0.0, rawUsableHeight);
      if (rawTop >= 180.0 &&
          rawBottom >= 100.0 &&
          (rawTop + rawHorizHinge + rawBottom) <= rawUsableHeight + 0.5) {
        final double effectiveHorizGap = rawHorizHinge >= 16.0
            ? rawHorizHinge
            : min(16.0, rawUsableHeight * 0.04)
                .clamp(rawHorizHinge, max(rawHorizHinge, rawUsableHeight))
                .toDouble();
        final extraGap = max(0.0, effectiveHorizGap - rawHorizHinge);
        final trimTop = min(rawTop, extraGap / 2.0);
        final trimBottom = min(rawBottom, extraGap - trimTop);
        final topPane = rawTop - trimTop;
        final bottomPane = min(
          rawBottom - trimBottom,
          max(0.0, rawUsableHeight - topPane - effectiveHorizGap),
        );
        if (topPane >= 160.0 && bottomPane >= 96.0) {
          isTabletopMode = true;
          tabletopTopPaneHeight = topPane;
          tabletopHingeGapHeight = effectiveHorizGap;
          tabletopBottomPaneHeight = bottomPane;
          break;
        }
      }
    }

    // 2. Detect vertical fold / hinge (Book mode or flat wide foldable).
    DisplayFeature? activeHinge;
    var rawLeft = 0.0;
    var rawHinge = 0.0;
    var rawRight = 0.0;

    for (final feature in displayFeatures) {
      final isVerticalSplit =
          (feature.type == DisplayFeatureType.hinge ||
              feature.type == DisplayFeatureType.fold) &&
          feature.bounds.height > feature.bounds.width;
      if (!isVerticalSplit) continue;

      final left = (feature.bounds.left - safePadding.left).clamp(
        0.0,
        rawUsableWidth,
      );
      final hinge = feature.bounds.width.clamp(0.0, 64.0);
      final right =
          (viewportSize.width - feature.bounds.right - safePadding.right).clamp(
            0.0,
            rawUsableWidth,
          );
      final isPhysicalHingeOrBook =
          feature.type == DisplayFeatureType.hinge ||
          feature.state == DisplayFeatureState.postureHalfOpened;
      final minRequiredPane = isPhysicalHingeOrBook ? 220.0 : 260.0;
      if (left >= minRequiredPane &&
          right >= minRequiredPane &&
          (left + hinge + right) <= rawUsableWidth + 0.5) {
        activeHinge = feature;
        rawLeft = left;
        rawHinge = hinge;
        rawRight = right;
        break;
      }
    }

    final isWideLandscape =
        viewportSize.width >= 720.0 &&
        viewportSize.width > viewportSize.height * 1.15;

    final useTwoPage = switch (spreadMode) {
      NovelSpreadLayoutMode.single => false,
      NovelSpreadLayoutMode.spread =>
        activeHinge != null || viewportSize.width >= 600.0,
      NovelSpreadLayoutMode.auto =>
        activeHinge != null ||
        (!userSetting.isEInkMode &&
            (viewportSize.width >= 840.0 || isWideLandscape)),
    };

    final effectiveAreaHeight = isTabletopMode
        ? tabletopTopPaneHeight!
        : rawUsableHeight;
    final double baseVerticalPadding;
    if (userSetting.isEInkMode) {
      baseVerticalPadding = isTabletopMode ? tokens.spacingSm : tokens.spacingMd;
    } else if (isTabletopMode) {
      baseVerticalPadding =
          effectiveAreaHeight >= 480.0 ? tokens.spacingLg : tokens.spacingMd;
    } else {
      baseVerticalPadding =
          viewportSize.height >= 720.0 ? tokens.spacingXl : tokens.spacingLg;
    }
    final verticalPadding = min(
      baseVerticalPadding,
      effectiveAreaHeight * (isTabletopMode ? 0.12 : 0.15),
    );
    const headerReserve = 22.0;
    const footerReserve = 28.0;
    final double targetTopBand =
        kToolbarHeight + (userSetting.isEInkMode ? 8.0 : 12.0);
    final double topHudClearance =
        (!isTabletopMode && effectiveAreaHeight >= 360.0)
        ? max(0.0, targetTopBand - (verticalPadding + headerReserve))
        : 0.0;
    final pageContentHeight = max(
      1.0,
      effectiveAreaHeight -
          verticalPadding * 2 -
          headerReserve -
          topHudClearance -
          footerReserve,
    );

    if (useTwoPage) {
      if (activeHinge != null) {
        final double hingeGapWidth;
        final double leftPaneWidth;
        final double rightPaneWidth;
        if (rawHinge >= 16.0) {
          hingeGapWidth = rawHinge;
          leftPaneWidth = rawLeft;
          rightPaneWidth = min(
            rawRight,
            max(0.0, rawUsableWidth - leftPaneWidth - hingeGapWidth),
          );
        } else {
          // Reserve a symmetric visual crease gutter for 0-width OLED folds so
          // text never hugs the physical crease and the 1dp spine stays visible.
          hingeGapWidth = min(20.0, rawUsableWidth * 0.05)
              .clamp(rawHinge, max(rawHinge, rawUsableWidth))
              .toDouble();
          final extra = max(0.0, hingeGapWidth - rawHinge);
          final trimLeft = min(rawLeft, extra / 2.0);
          final trimRight = min(rawRight, extra - trimLeft);
          leftPaneWidth = rawLeft - trimLeft;
          rightPaneWidth = min(
            rawRight - trimRight,
            max(0.0, rawUsableWidth - leftPaneWidth - hingeGapWidth),
          );
        }
        final minPane = min(leftPaneWidth, rightPaneWidth);
        final baseHorizontalPadding = minPane < 260.0
            ? tokens.spacingMd
            : tokens.spacingLg;
        final horizontalPadding = min(baseHorizontalPadding, minPane * 0.15);
        final rawContentWidth = max(1.0, minPane - horizontalPadding * 2);
        final pageContentWidth = minPane >= 120.0 + horizontalPadding * 2
            ? rawContentWidth.clamp(120.0, 560.0)
            : min(rawContentWidth, 560.0);
        return NovelSpreadLayoutSpec(
          isTwoPageSpread: true,
          leftPaneWidth: leftPaneWidth,
          rightPaneWidth: rightPaneWidth,
          hingeGapWidth: hingeGapWidth,
          pageContentWidth: pageContentWidth,
          pageContentHeight: pageContentHeight,
          horizontalPadding: horizontalPadding,
          verticalPadding: verticalPadding,
          topHudClearance: topHudClearance,
          isTabletopMode: isTabletopMode,
          tabletopTopPaneHeight: tabletopTopPaneHeight,
          tabletopHingeGapHeight: tabletopHingeGapHeight,
          tabletopBottomPaneHeight: tabletopBottomPaneHeight,
        );
      }

      final hingeGapWidth = min(24.0, rawUsableWidth);
      final paneWidth = max(0.0, (rawUsableWidth - hingeGapWidth) / 2);
      final baseHorizontalPadding = paneWidth < 300.0
          ? tokens.spacingLg
          : tokens.spacingXl;
      final horizontalPadding = min(baseHorizontalPadding, paneWidth * 0.15);
      final rawContentWidth = max(1.0, paneWidth - horizontalPadding * 2);
      final pageContentWidth = paneWidth >= 120.0 + horizontalPadding * 2
          ? rawContentWidth.clamp(120.0, 560.0)
          : min(rawContentWidth, 560.0);
      return NovelSpreadLayoutSpec(
        isTwoPageSpread: true,
        leftPaneWidth: paneWidth,
        rightPaneWidth: paneWidth,
        hingeGapWidth: hingeGapWidth,
        pageContentWidth: pageContentWidth,
        pageContentHeight: pageContentHeight,
        horizontalPadding: horizontalPadding,
        verticalPadding: verticalPadding,
        topHudClearance: topHudClearance,
        isTabletopMode: isTabletopMode,
        tabletopTopPaneHeight: tabletopTopPaneHeight,
        tabletopHingeGapHeight: tabletopHingeGapHeight,
        tabletopBottomPaneHeight: tabletopBottomPaneHeight,
      );
    }

    final effectivePaneWidth = min(rawUsableWidth, 680.0);
    final baseHorizontalPadding = viewportSize.width >= 600.0
        ? tokens.spacingXl
        : tokens.spacingLg;
    final horizontalPadding = min(
      baseHorizontalPadding,
      effectivePaneWidth * 0.15,
    );
    final rawContentWidth = max(1.0, effectivePaneWidth - horizontalPadding * 2);
    final pageContentWidth = effectivePaneWidth >= 120.0 + horizontalPadding * 2
        ? rawContentWidth.clamp(120.0, 632.0)
        : min(rawContentWidth, 632.0);
    return NovelSpreadLayoutSpec(
      isTwoPageSpread: false,
      leftPaneWidth: effectivePaneWidth,
      rightPaneWidth: null,
      hingeGapWidth: 0.0,
      pageContentWidth: pageContentWidth,
      pageContentHeight: pageContentHeight,
      horizontalPadding: horizontalPadding,
      verticalPadding: verticalPadding,
      topHudClearance: topHudClearance,
      isTabletopMode: isTabletopMode,
      tabletopTopPaneHeight: tabletopTopPaneHeight,
      tabletopHingeGapHeight: tabletopHingeGapHeight,
      tabletopBottomPaneHeight: tabletopBottomPaneHeight,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovelSpreadLayoutSpec &&
        other.isTwoPageSpread == isTwoPageSpread &&
        other.leftPaneWidth == leftPaneWidth &&
        other.rightPaneWidth == rightPaneWidth &&
        other.hingeGapWidth == hingeGapWidth &&
        other.pageContentWidth == pageContentWidth &&
        other.pageContentHeight == pageContentHeight &&
        other.horizontalPadding == horizontalPadding &&
        other.verticalPadding == verticalPadding &&
        other.topHudClearance == topHudClearance &&
        other.isTabletopMode == isTabletopMode &&
        other.tabletopTopPaneHeight == tabletopTopPaneHeight &&
        other.tabletopHingeGapHeight == tabletopHingeGapHeight &&
        other.tabletopBottomPaneHeight == tabletopBottomPaneHeight;
  }

  @override
  int get hashCode => Object.hash(
    isTwoPageSpread,
    leftPaneWidth,
    rightPaneWidth,
    hingeGapWidth,
    pageContentWidth,
    pageContentHeight,
    horizontalPadding,
    verticalPadding,
    topHudClearance,
    isTabletopMode,
    tabletopTopPaneHeight,
    tabletopHingeGapHeight,
    tabletopBottomPaneHeight,
  );
}

/// Paginated novel reading viewport supporting single-page and two-page spread
/// layouts, cover/body/end pages, ruby annotations, inline images, and
/// interactive page turns.
class NovelPagedView extends StatefulWidget {
  const NovelPagedView({
    super.key,
    required this.novelId,
    required this.novelTextResponse,
    required this.novel,
    required this.spans,
    required this.settings,
    required this.palette,
    required this.focusedPageIndex,
    required this.onFocusedPageChanged,
    required this.onToggleHud,
    required this.onOpenChapter,
    required this.onOpenComments,
    this.onPaginationChanged,
    this.onReachedEndPastLast,
    this.onSelectionTextChanged,
    this.selectionContextMenuBuilder,
    this.contentSafePadding,
    this.paginationRevision = 0,
    this.tabletopBottomBuilder,
    this.hudVisible = true,
    this.deferPagination = false,
    this.coverHeroTag,
  });

  final int novelId;

  /// Null only while [deferPagination] renders the cover skeleton before the
  /// chapter text has loaded.
  final NovelWebResponse? novelTextResponse;
  final Novel? novel;
  final List<NovelSpansData> spans;
  final NovelReaderSettings settings;
  final NovelReaderPalette palette;
  final int focusedPageIndex;
  final ValueChanged<int> onFocusedPageChanged;
  final VoidCallback onToggleHud;
  final ValueChanged<PrevNovel> onOpenChapter;
  final VoidCallback onOpenComments;
  final void Function(
    NovelPaginationResult result,
    NovelSpreadLayoutSpec layout,
  )?
  onPaginationChanged;
  final VoidCallback? onReachedEndPastLast;
  final ValueChanged<String>? onSelectionTextChanged;
  final SelectableRegionContextMenuBuilder? selectionContextMenuBuilder;
  final EdgeInsets? contentSafePadding;
  final int paginationRevision;
  final Widget Function(
    BuildContext context,
    NovelSpreadLayoutSpec layout,
    NovelPaginationResult result,
    int focusedPageIndex,
  )?
  tabletopBottomBuilder;
  final bool hudVisible;

  /// When true, skips (heavy) pagination and renders only the Cover Page with
  /// the exact final geometry. No pagination callbacks fire and no restore /
  /// anchor bookkeeping is touched, so the first real pagination behaves
  /// exactly as an initial build.
  final bool deferPagination;

  /// Shared-element tag of the cover (novel card -> reader flight).
  final Object? coverHeroTag;

  @override
  State<NovelPagedView> createState() => _NovelPagedViewState();
}

class _NovelPagedViewState extends State<NovelPagedView> {
  final Map<int, bool> _paneSelectionActive = <int, bool>{};
  NovelPaginationResult? _lastNotifiedResult;
  NovelSpreadLayoutSpec? _lastNotifiedLayout;
  NovelPaginationResult? _lastBuiltResult;
  NovelSpreadLayoutSpec? _lastBuiltLayout;
  int? _pendingAnchorFocus;
  NovelPaginationResult? _pendingAnchorResult;
  int? _staleFocusedWhenAnchored;
  int _localLayoutRevision = 0;
  bool _pendingSelectionUpdateScheduled = false;
  bool _pendingContextMenuDismissScheduled = false;
  late int _lastEpdPageIndex;
  Size? _stableInsetViewportSize;
  List<DisplayFeature>? _stableInsetDisplayFeatures;
  EdgeInsets? _stableMediaPadding;
  int? _pinnedAnchorCharOffset;
  NovelProgressAnchor? _activeReadingAnchor;
  bool _userNavigatedSinceLayoutPin = true;
  int _paginationNotifyToken = 0;
  ({
    double width,
    double height,
    double fontSize,
    double lineHeight,
    String? fontFamily,
    TextScaler textScaler,
    String? localeTag,
  })? _lastPaginationMetrics;

  bool get _hasActiveSelection =>
      _paneSelectionActive.values.any((active) => active);

  static bool _sameDisplayFeatures(
    List<DisplayFeature>? a,
    List<DisplayFeature> b,
  ) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final fa = a[i];
      final fb = b[i];
      if (fa.type != fb.type || fa.state != fb.state) return false;
      if ((fa.bounds.left - fb.bounds.left).abs() > 0.5 ||
          (fa.bounds.top - fb.bounds.top).abs() > 0.5 ||
          (fa.bounds.right - fb.bounds.right).abs() > 0.5 ||
          (fa.bounds.bottom - fb.bounds.bottom).abs() > 0.5) {
        return false;
      }
    }
    return true;
  }

  /// Locks the reader's safe padding for the current `(viewportSize,
  /// displayFeatures)` to shield against transient `immersiveSticky` status and
  /// navigation bar peeks without permanently zeroing flipped cutouts on 180°
  /// rotations or equal-size split-screen swaps.
  EdgeInsets _resolveStableSafePadding({
    required Size viewportSize,
    required List<DisplayFeature> displayFeatures,
    required EdgeInsets rawPadding,
    required EdgeInsets rawViewPadding,
  }) {
    if (widget.contentSafePadding != null) {
      return widget.contentSafePadding!;
    }
    final candidate = EdgeInsets.fromLTRB(
      max(rawPadding.left, rawViewPadding.left),
      max(rawPadding.top, rawViewPadding.top),
      max(rawPadding.right, rawViewPadding.right),
      max(rawPadding.bottom, rawViewPadding.bottom),
    );
    final prevSize = _stableInsetViewportSize;
    final bool viewportChanged =
        prevSize == null ||
        (prevSize.width - viewportSize.width).abs() > 0.5 ||
        (prevSize.height - viewportSize.height).abs() > 0.5 ||
        !_sameDisplayFeatures(_stableInsetDisplayFeatures, displayFeatures);
    if (viewportChanged || _stableMediaPadding == null) {
      _stableInsetViewportSize = viewportSize;
      _stableInsetDisplayFeatures = List<DisplayFeature>.unmodifiable(
        displayFeatures,
      );
      _stableMediaPadding = candidate;
      return candidate;
    }
    final prev = _stableMediaPadding!;
    final bool horizontalEdgeFlipped =
        (prev.left > candidate.left + 0.5 &&
            candidate.right > prev.right + 0.5) ||
        (prev.right > candidate.right + 0.5 &&
            candidate.left > prev.left + 0.5);
    final bool verticalEdgeFlipped =
        (prev.top > candidate.top + 0.5 &&
            candidate.bottom > prev.bottom + 0.5) ||
        (prev.bottom > candidate.bottom + 0.5 &&
            candidate.top > prev.top + 0.5);
    if (horizontalEdgeFlipped || verticalEdgeFlipped) {
      _stableMediaPadding = candidate;
      return candidate;
    }
    final stabilized = EdgeInsets.fromLTRB(
      max(min(prev.left, candidate.left), rawViewPadding.left),
      min(prev.top, candidate.top),
      max(min(prev.right, candidate.right), rawViewPadding.right),
      min(prev.bottom, candidate.bottom),
    );
    _stableMediaPadding = stabilized;
    return stabilized;
  }

  @override
  void initState() {
    super.initState();
    _lastEpdPageIndex = widget.focusedPageIndex;
  }

  void _handleFocusedPageChanged(int nextPageIndex) {
    _userNavigatedSinceLayoutPin = true;
    final built = _lastBuiltResult;
    if (built != null && built.pages.isNotEmpty) {
      _activeReadingAnchor =
          built.pages[nextPageIndex.clamp(0, built.pages.length - 1)].anchor;
    }
    if (nextPageIndex != _lastEpdPageIndex) {
      _lastEpdPageIndex = nextPageIndex;
      if (userSetting.isEInkMode) {
        unawaited(
          EinkEpdService.instance.onPageTurn(
            isTextHeavy: true,
            fullRefreshInterval: userSetting.eInkFullRefreshInterval,
          ),
        );
      }
    }
    widget.onFocusedPageChanged(nextPageIndex);
  }

  @override
  void didUpdateWidget(covariant NovelPagedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.novelId != widget.novelId) {
      _paneSelectionActive.clear();
      _lastBuiltResult = null;
      _lastBuiltLayout = null;
      _pendingAnchorFocus = null;
      _pendingAnchorResult = null;
      _staleFocusedWhenAnchored = null;
      _stableInsetViewportSize = null;
      _stableInsetDisplayFeatures = null;
      _stableMediaPadding = null;
      _pinnedAnchorCharOffset = null;
      _activeReadingAnchor = null;
      _userNavigatedSinceLayoutPin = true;
      _paginationNotifyToken++;
      _lastPaginationMetrics = null;
      _lastEpdPageIndex = widget.focusedPageIndex;
      if (userSetting.isEInkMode) {
        unawaited(EinkEpdService.instance.refreshFull());
      }
    } else if (oldWidget.focusedPageIndex != widget.focusedPageIndex ||
        oldWidget.settings.spreadLayout != widget.settings.spreadLayout) {
      _paneSelectionActive.clear();
      if (oldWidget.focusedPageIndex != widget.focusedPageIndex) {
        final bool isAnchorSyncAck =
            _pendingAnchorFocus != null &&
            identical(_pendingAnchorResult, _lastBuiltResult) &&
            widget.focusedPageIndex == _pendingAnchorFocus;
        if (isAnchorSyncAck) {
          _pendingAnchorFocus = null;
          _pendingAnchorResult = null;
          _staleFocusedWhenAnchored = null;
        } else {
          _pendingAnchorFocus = null;
          _pendingAnchorResult = null;
          _staleFocusedWhenAnchored = null;
          _userNavigatedSinceLayoutPin = true;
          final built = _lastBuiltResult;
          if (built != null && built.pages.isNotEmpty) {
            _activeReadingAnchor = built
                .pages[widget.focusedPageIndex.clamp(0, built.pages.length - 1)]
                .anchor;
          }
        }
        if (widget.focusedPageIndex != _lastEpdPageIndex) {
          _lastEpdPageIndex = widget.focusedPageIndex;
          if (userSetting.isEInkMode) {
            unawaited(
              EinkEpdService.instance.onPageTurn(
                isTextHeavy: true,
                fullRefreshInterval: userSetting.eInkFullRefreshInterval,
              ),
            );
          }
        }
      }
    }
  }

  void _scheduleDismissContextMenu() {
    if (_pendingContextMenuDismissScheduled) return;
    _pendingContextMenuDismissScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingContextMenuDismissScheduled = false;
      ContextMenuController.removeAny();
    });
  }

  void _handlePaneSelectionChanged(
    int pageIndex,
    bool hasSelection,
    String plainText, {
    bool fromDispose = false,
  }) {
    final prevHasAny = _hasActiveSelection;
    final prevForPage = _paneSelectionActive[pageIndex] ?? false;
    if (hasSelection) {
      _paneSelectionActive[pageIndex] = true;
    } else {
      _paneSelectionActive.remove(pageIndex);
    }

    if (!fromDispose) {
      widget.onSelectionTextChanged?.call(plainText);
    }

    final nextHasAny = _hasActiveSelection;
    if (prevHasAny != nextHasAny || (!fromDispose && prevForPage != hasSelection)) {
      if (fromDispose) {
        if (!_pendingSelectionUpdateScheduled) {
          _pendingSelectionUpdateScheduled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _pendingSelectionUpdateScheduled = false;
            if (mounted) {
              setState(() {});
            }
          });
        }
      } else if (mounted) {
        setState(() {});
      }
    }
  }

  void _schedulePaginationNotify(
    NovelPaginationResult result,
    NovelSpreadLayoutSpec layout,
  ) {
    if (identical(_lastNotifiedResult, result) &&
        _lastNotifiedLayout == layout) {
      return;
    }
    _lastNotifiedResult = result;
    _lastNotifiedLayout = layout;
    final callback = widget.onPaginationChanged;
    if (callback == null) return;
    final token = ++_paginationNotifyToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || token != _paginationNotifyToken) return;
      callback(result, layout);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ensureMaterialViewerContext(
      context,
      Builder(
        builder: (materialContext) {
          final tokens = AppTokens.of(materialContext);
          final rawMediaPadding = MediaQuery.paddingOf(materialContext);
          final rawViewPadding = MediaQuery.viewPaddingOf(materialContext);
          final displayFeatures = MediaQuery.displayFeaturesOf(materialContext);
          final textScaler = MediaQuery.textScalerOf(materialContext);
          final locale = Localizations.maybeLocaleOf(materialContext);
          final bodyStyle = widget.palette.buildBodyTextStyle(
            materialContext,
            fontSize: widget.settings.fontSize,
            lineHeight: widget.settings.lineHeight,
            fontPreset: widget.settings.fontPreset,
          );

          return LayoutBuilder(
            builder: (context, constraints) {
              final mediaSize = MediaQuery.sizeOf(context);
              final viewportSize = Size(
                constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : mediaSize.width,
                constraints.maxHeight.isFinite
                    ? constraints.maxHeight
                    : mediaSize.height,
              );

              final safePadding = _resolveStableSafePadding(
                viewportSize: viewportSize,
                displayFeatures: displayFeatures,
                rawPadding: rawMediaPadding,
                rawViewPadding: rawViewPadding,
              );

              final layout = NovelSpreadLayoutSpec.resolve(
                viewportSize,
                displayFeatures,
                widget.settings.spreadLayout,
                safePadding,
                tokens,
              );

              final bool skeleton = widget.deferPagination;
              final NovelPaginationResult result;
              if (skeleton) {
                result = _kSkeletonPagination;
              } else {
              final currentMetrics = (
                width: layout.pageContentWidth,
                height: layout.pageContentHeight,
                fontSize: bodyStyle.fontSize ?? 16.0,
                lineHeight: bodyStyle.height ?? 1.7,
                fontFamily: bodyStyle.fontFamily,
                textScaler: textScaler,
                localeTag: locale?.toLanguageTag(),
              );
              final prevMetrics = _lastPaginationMetrics;
              final bool metricsChanged =
                  prevMetrics != null &&
                  ((prevMetrics.width - currentMetrics.width).abs() > 0.5 ||
                      (prevMetrics.height - currentMetrics.height).abs() > 0.5 ||
                      prevMetrics.fontSize != currentMetrics.fontSize ||
                      prevMetrics.lineHeight != currentMetrics.lineHeight ||
                      prevMetrics.fontFamily != currentMetrics.fontFamily ||
                      prevMetrics.textScaler != currentMetrics.textScaler ||
                      prevMetrics.localeTag != currentMetrics.localeTag);

              final prevResult = _lastBuiltResult;
              final prevLayout = _lastBuiltLayout;
              final bool preTopologyFlipped =
                  prevLayout != null &&
                  (prevLayout.isTwoPageSpread != layout.isTwoPageSpread ||
                      prevLayout.isTabletopMode != layout.isTabletopMode);
              if ((metricsChanged || preTopologyFlipped) &&
                  prevResult != null &&
                  prevResult.pages.isNotEmpty) {
                if (_userNavigatedSinceLayoutPin ||
                    _activeReadingAnchor == null) {
                  final int effectivePrevIdx =
                      (_pendingAnchorFocus != null &&
                          identical(_pendingAnchorResult, prevResult) &&
                          _staleFocusedWhenAnchored == widget.focusedPageIndex)
                      ? _pendingAnchorFocus!
                      : widget.focusedPageIndex;
                  final prevPage = prevResult.pages[effectivePrevIdx.clamp(
                    0,
                    prevResult.pages.length - 1,
                  )];
                  _activeReadingAnchor = prevPage.anchor;
                  if (prevPage.kind == NovelPageKind.body &&
                      prevPage.anchor.charOffset > 0) {
                    _pinnedAnchorCharOffset = prevPage.anchor.charOffset;
                  } else {
                    _pinnedAnchorCharOffset = null;
                  }
                  _userNavigatedSinceLayoutPin = false;
                }
              }
              _lastPaginationMetrics = currentMetrics;

              final paginated = NovelPaginator.paginate(
                novelId: widget.novelId,
                spans: widget.spans,
                bodyStyle: bodyStyle,
                pageContentWidth: layout.pageContentWidth,
                pageContentHeight: layout.pageContentHeight,
                textScaler: textScaler,
                locale: locale,
                anchorCharOffset: _pinnedAnchorCharOffset,
              );
              result = paginated;

              final bool resultChanged =
                  prevResult != null && !identical(prevResult, result);
              final bool topologyFlipped = preTopologyFlipped;

              if (resultChanged || topologyFlipped) {
                if ((resultChanged || topologyFlipped) &&
                    prevResult != null &&
                    prevResult.pages.isNotEmpty) {
                  final int effectivePrevIdx =
                      (_pendingAnchorFocus != null &&
                          identical(_pendingAnchorResult, prevResult) &&
                          _staleFocusedWhenAnchored == widget.focusedPageIndex)
                      ? _pendingAnchorFocus!
                      : widget.focusedPageIndex;
                  final prevIdx = effectivePrevIdx.clamp(
                    0,
                    prevResult.pages.length - 1,
                  );
                  final anchorToPreserve =
                      _activeReadingAnchor ?? prevResult.pages[prevIdx].anchor;
                  _pendingAnchorFocus = result.pageIndexForAnchor(
                    anchorToPreserve,
                  );
                  _pendingAnchorResult = result;
                  _staleFocusedWhenAnchored = widget.focusedPageIndex;
                }
                _localLayoutRevision++;
                if (_paneSelectionActive.isNotEmpty) {
                  _paneSelectionActive.clear();
                }
                _scheduleDismissContextMenu();
              }
              _lastBuiltResult = result;
              _lastBuiltLayout = layout;

              _schedulePaginationNotify(result, layout);
              }

              final totalPages = result.pages.length;
              final rawFocused =
                  (_pendingAnchorFocus != null &&
                      identical(_pendingAnchorResult, result) &&
                      _staleFocusedWhenAnchored == widget.focusedPageIndex)
                  ? _pendingAnchorFocus!
                  : widget.focusedPageIndex;
              final clampedFocused = totalPages > 0
                  ? rawFocused.clamp(0, totalPages - 1)
                  : 0;
              final hasSelection = _hasActiveSelection;
              final effectiveRevision =
                  widget.paginationRevision + _localLayoutRevision;

              final double? spineOffsetX = layout.isTwoPageSpread
                  ? layout.leftPaneWidth + (layout.hingeGapWidth / 2.0)
                  : null;

              final bool globalDisableAnimations =
                  userSetting.disableAnimations ||
                  (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
              final NovelPageTransitionMode effectiveTransitionMode =
                  (userSetting.isEInkMode || globalDisableAnimations)
                  ? NovelPageTransitionMode.eInk
                  : widget.settings.pageTransition;

              final turnContainer = NovelPageTurnContainer(
                currentIndex: clampedFocused,
                totalCount: totalPages,
                step: layout.step,
                transitionMode: effectiveTransitionMode,
                paperColor: widget.palette.background,
                backfaceColor: widget.palette.backfaceColor,
                shadowColor: widget.palette.shadowColor,
                spineOffsetX: spineOffsetX,
                canDrag: !hasSelection && !skeleton,
                allowTapZoneTurn: !hasSelection && !skeleton,
                canTapTurnSide: (pageIndex, {required bool isNext}) {
                  if (skeleton) return false;
                  if (pageIndex < 0 || pageIndex >= result.pages.length) {
                    return false;
                  }
                  final kind = result.pages[pageIndex].kind;
                  if (kind == NovelPageKind.body) return true;
                  // Allow right-edge tap on Cover page to turn forward to page 1.
                  if (kind == NovelPageKind.cover) return isNext;
                  // Allow left-edge tap on End page to return to last body page,
                  // and right-edge tap when next-chapter turn callback is wired.
                  if (kind == NovelPageKind.end) {
                    return !isNext || widget.onReachedEndPastLast != null;
                  }
                  return false;
                },
                onTapSideBlocked: (pageIndex, {required bool isNext}) {
                  if (hasSelection ||
                      pageIndex < 0 ||
                      pageIndex >= result.pages.length) {
                    return;
                  }
                  if (!isNext &&
                      result.pages[pageIndex].kind == NovelPageKind.cover &&
                      !widget.hudVisible) {
                    widget.onToggleHud();
                  }
                },
                onCenterTap: () {
                  if (!hasSelection) {
                    widget.onToggleHud();
                  }
                },
                onPageChanged: _handleFocusedPageChanged,
                onReachedEndPastLast: widget.onReachedEndPastLast,
                paginationRevision: effectiveRevision,
                spreadLeafBuilder: layout.isTwoPageSpread
                    ? (leafContext, pageIndex, {required bool isLeftLeaf}) =>
                          _buildSpreadLeaf(
                            leafContext,
                            pageIndex: pageIndex,
                            isLeftLeaf: isLeftLeaf,
                            layout: layout,
                            result: result,
                            bodyStyle: bodyStyle,
                            textScaler: textScaler,
                            locale: locale,
                          )
                    : null,
                pageBuilder: (pageContext, startIndex) {
                  return _buildSpreadOrSingle(
                    pageContext,
                    startIndex: startIndex,
                    layout: layout,
                    result: result,
                    bodyStyle: bodyStyle,
                    textScaler: textScaler,
                    locale: locale,
                  );
                },
              );

              final Widget contentChild;
              if (layout.isTabletopMode &&
                  layout.tabletopTopPaneHeight != null &&
                  layout.tabletopBottomPaneHeight != null) {
                contentChild = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: layout.tabletopTopPaneHeight,
                      child: turnContainer,
                    ),
                    SizedBox(
                      height: layout.tabletopHingeGapHeight,
                      child: Center(
                        child: Divider(
                          height: 1.0,
                          thickness: 1.0,
                          color: widget.palette.divider,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: layout.tabletopBottomPaneHeight,
                      child:
                          widget.tabletopBottomBuilder?.call(
                            context,
                            layout,
                            result,
                            clampedFocused,
                          ) ??
                          ColoredBox(color: widget.palette.cardSurface),
                    ),
                  ],
                );
              } else {
                contentChild = turnContainer;
              }

              return ColoredBox(
                color: widget.palette.background,
                child: Padding(
                  padding: safePadding,
                  child: contentChild,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSpreadOrSingle(
    BuildContext context, {
    required int startIndex,
    required NovelSpreadLayoutSpec layout,
    required NovelPaginationResult result,
    required TextStyle bodyStyle,
    required TextScaler textScaler,
    required Locale? locale,
  }) {
    if (!layout.isTwoPageSpread) {
      return Center(
        child: SizedBox(
          width: layout.leftPaneWidth,
          height: double.infinity,
          child: _buildPane(
            context,
            pageIndex: startIndex,
            paneWidth: layout.leftPaneWidth,
            layout: layout,
            result: result,
            bodyStyle: bodyStyle,
            textScaler: textScaler,
            locale: locale,
            footerAlignment: Alignment.center,
          ),
        ),
      );
    }

    final leftIndex = layout.alignedLeftIndex(startIndex, result.pages.length);
    final rightIndex = leftIndex + 1;
    final rightPaneWidth = layout.rightPaneWidth ?? layout.leftPaneWidth;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: layout.leftPaneWidth,
          child: _buildPane(
            context,
            pageIndex: leftIndex,
            paneWidth: layout.leftPaneWidth,
            layout: layout,
            result: result,
            bodyStyle: bodyStyle,
            textScaler: textScaler,
            locale: locale,
            footerAlignment: Alignment.centerLeft,
          ),
        ),
        SizedBox(
          width: layout.hingeGapWidth,
          child: Center(
            child: Container(
              width: 1.0,
              height: double.infinity,
              color: widget.palette.divider,
            ),
          ),
        ),
        SizedBox(
          width: rightPaneWidth,
          child: rightIndex < result.pages.length
              ? _buildPane(
                  context,
                  pageIndex: rightIndex,
                  paneWidth: rightPaneWidth,
                  layout: layout,
                  result: result,
                  bodyStyle: bodyStyle,
                  textScaler: textScaler,
                  locale: locale,
                  footerAlignment: Alignment.centerRight,
                )
              : _buildBlankEndleaf(context, layout),
        ),
      ],
    );
  }

  Widget _buildSpreadLeaf(
    BuildContext context, {
    required int pageIndex,
    required bool isLeftLeaf,
    required NovelSpreadLayoutSpec layout,
    required NovelPaginationResult result,
    required TextStyle bodyStyle,
    required TextScaler textScaler,
    required Locale? locale,
  }) {
    final halfGap = layout.hingeGapWidth / 2.0;
    final paneWidth = isLeftLeaf
        ? layout.leftPaneWidth
        : (layout.rightPaneWidth ?? layout.leftPaneWidth);
    final Widget paneChild =
        (pageIndex >= 0 && pageIndex < result.pages.length)
        ? _buildPane(
            context,
            pageIndex: pageIndex,
            paneWidth: paneWidth,
            layout: layout,
            result: result,
            bodyStyle: bodyStyle,
            textScaler: textScaler,
            locale: locale,
            footerAlignment: isLeftLeaf
                ? Alignment.centerLeft
                : Alignment.centerRight,
          )
        : _buildBlankEndleaf(context, layout);

    return Padding(
      padding: isLeftLeaf
          ? EdgeInsets.only(right: halfGap)
          : EdgeInsets.only(left: halfGap),
      child: SizedBox(width: paneWidth, height: double.infinity, child: paneChild),
    );
  }

  Widget _buildBlankEndleaf(
    BuildContext context,
    NovelSpreadLayoutSpec layout,
  ) {
    final bridge = NovelPageTurnContainer.gestureBridgeOf(context);
    final child = ColoredBox(
      color: widget.palette.background,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: layout.verticalPadding),
        child: const SizedBox.expand(),
      ),
    );
    if (_hasActiveSelection || bridge == null) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: bridge.onTapUp,
      onHorizontalDragStart: bridge.onHorizontalDragStart,
      onHorizontalDragUpdate: bridge.onHorizontalDragUpdate,
      onHorizontalDragEnd: bridge.onHorizontalDragEnd,
      onHorizontalDragCancel: bridge.onHorizontalDragCancel,
      child: child,
    );
  }

  Widget _buildPane(
    BuildContext context, {
    required int pageIndex,
    required double paneWidth,
    required NovelSpreadLayoutSpec layout,
    required NovelPaginationResult result,
    required TextStyle bodyStyle,
    required TextScaler textScaler,
    required Locale? locale,
    required Alignment footerAlignment,
  }) {
    final page = result.pages[pageIndex];
    final theme = Theme.of(context);
    final labelSmall =
        (theme.textTheme.labelSmall ?? const TextStyle(fontSize: 11)).copyWith(
          color: widget.palette.mutedForeground,
        );
    final effectiveContentWidth = min(layout.pageContentWidth, paneWidth);

    final innerContent = switch (page.kind) {
      NovelPageKind.cover => _buildCoverPage(
        context,
        contentWidth: effectiveContentWidth,
        layout: layout,
      ),
      NovelPageKind.body => _buildBodyPage(
        context,
        page: page,
        result: result,
        contentWidth: effectiveContentWidth,
        layout: layout,
        bodyStyle: bodyStyle,
        textScaler: textScaler,
        locale: locale,
      ),
      NovelPageKind.end => _buildEndPage(
        context,
        contentWidth: effectiveContentWidth,
        layout: layout,
      ),
    };

    final bridge = NovelPageTurnContainer.gestureBridgeOf(context);
    final hasSelection = _hasActiveSelection;

    final activeChapter = page.activeChapterTitle?.trim();
    final novelTitle =
        widget.novel?.title ?? widget.novelTextResponse?.title ?? '';
    final hasChapterHeadingOnPage = page.elements.any(
      (e) => e is NovelTextParagraphElement && e.isChapterHeading,
    );
    var partnerHasSameChapterHeading = false;
    if (layout.isTwoPageSpread &&
        activeChapter != null &&
        activeChapter.isNotEmpty) {
      final leftIndex = layout.alignedLeftIndex(pageIndex, result.pages.length);
      final partnerIndex = pageIndex == leftIndex ? leftIndex + 1 : leftIndex;
      if (partnerIndex >= 0 && partnerIndex < result.pages.length) {
        final partnerPage = result.pages[partnerIndex];
        partnerHasSameChapterHeading = partnerPage.elements.any(
          (e) =>
              e is NovelTextParagraphElement &&
              e.isChapterHeading &&
              e.tokens.map((t) => t.text).join().trim() == activeChapter,
        );
      }
    }
    final showRunningChapter =
        activeChapter != null &&
        activeChapter.isNotEmpty &&
        !hasChapterHeadingOnPage &&
        !partnerHasSameChapterHeading;
    final isLeftSpreadLeaf =
        layout.isTwoPageSpread && footerAlignment == Alignment.centerLeft;
    final topTitle = (!isLeftSpreadLeaf && showRunningChapter)
        ? activeChapter
        : novelTitle;
    final showDeviceInfo =
        !layout.isTwoPageSpread || footerAlignment == Alignment.centerRight;

    final pageCounter = Text(
      '${pageIndex + 1} / ${result.pages.length}',
      style: labelSmall,
    );
    final progressPercent =
        (((pageIndex + 1) / max(1, result.pages.length)) * 100).round();
    final progressText = Text(
      '$progressPercent%',
      style: labelSmall,
    );
    final Widget footerChild;
    if (widget.deferPagination) {
      // Page count is unknown until pagination runs; keep the slot height.
      footerChild = const SizedBox.shrink();
    } else if (!layout.isTwoPageSpread) {
      footerChild = Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [pageCounter, progressText],
      );
    } else if (footerAlignment == Alignment.centerLeft) {
      footerChild = Align(alignment: Alignment.centerLeft, child: pageCounter);
    } else {
      footerChild = Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          progressText,
          const SizedBox(width: 10),
          pageCounter,
        ],
      );
    }

    final bool hideBottomFooter = widget.hudVisible && !layout.isTabletopMode;
    final bool disableFooterFade =
        widget.settings.isEInkMode ||
        userSetting.isEInkMode ||
        userSetting.disableAnimations ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final Widget resolvedFooter = IgnorePointer(
      ignoring: hideBottomFooter,
      child: disableFooterFade
          ? Opacity(
              opacity: hideBottomFooter ? 0.0 : 1.0,
              child: footerChild,
            )
          : AnimatedOpacity(
              opacity: hideBottomFooter ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: footerChild,
            ),
    );

    final paneColumn = Padding(
      padding: EdgeInsets.symmetric(vertical: layout.verticalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: effectiveContentWidth,
            height: 22.0,
            child: NovelReaderTopStatusBar(
              title: topTitle,
              foregroundColor: widget.palette.mutedForeground,
              showDeviceInfo: showDeviceInfo,
            ),
          ),
          if (layout.topHudClearance > 0)
            SizedBox(height: layout.topHudClearance),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: effectiveContentWidth,
                child: innerContent,
              ),
            ),
          ),
          SizedBox(
            width: effectiveContentWidth,
            height: 28.0,
            child: resolvedFooter,
          ),
        ],
      ),
    );

    final gestureWrapped = (!hasSelection && bridge != null)
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: bridge.onTapUp,
            onHorizontalDragStart: bridge.onHorizontalDragStart,
            onHorizontalDragUpdate: bridge.onHorizontalDragUpdate,
            onHorizontalDragEnd: bridge.onHorizontalDragEnd,
            onHorizontalDragCancel: bridge.onHorizontalDragCancel,
            child: paneColumn,
          )
        : paneColumn;

    return _PageSelectionScope(
      pageIndex: pageIndex,
      contextMenuBuilder: widget.selectionContextMenuBuilder,
      onSelectionChanged: _handlePaneSelectionChanged,
      child: gestureWrapped,
    );
  }

  Widget _buildCoverPage(
    BuildContext context, {
    required double contentWidth,
    required NovelSpreadLayoutSpec layout,
  }) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final novel = widget.novel;
    final resp = widget.novelTextResponse;
    final isEInk = widget.settings.isEInkMode || userSetting.isEInkMode;
    final coverUrl = novel?.imageUrls.medium ?? resp?.coverUrl ?? '';
    final title = novel?.title ?? resp?.title ?? '';
    final caption = novel?.caption ?? resp?.caption ?? '';
    final totalComments = novel?.totalComments ?? 0;

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: tokens.spacingMd),
      child: SizedBox(
        width: contentWidth,
        child: Column(
          children: [
            if (coverUrl.isNotEmpty)
              Center(
                child: buildNovelReaderCover(
                  context,
                  coverUrl: coverUrl,
                  height: novelReaderCoverHeight(
                    pageContentHeight: layout.pageContentHeight,
                  ),
                  fade: !isEInk,
                  heroTag: widget.coverHeroTag,
                  showFrame: !widget.deferPagination,
                ),
              ),
            SizedBox(height: tokens.spacingMd),
            Text(
              title,
              textAlign: TextAlign.center,
              style:
                  (textTheme.titleLarge ??
                          const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                          ))
                      .copyWith(color: widget.palette.foreground),
            ),
            if (novel != null) ...[
              SizedBox(height: tokens.spacingXs),
              () {
                final String authorHeroTag =
                    'user_avatar_reader_paged_${novel.user.id}_${identityHashCode(this)}';
                void openAuthor() {
                  HapticUtil.selectionClick();
                  Leader.pushSharedElement(
                    context,
                    NovelUsersPage(id: novel.user.id, heroTag: authorHeroTag),
                  );
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(tokens.radiusFull),
                  onTap: openAuthor,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: tokens.spacingSm + 2,
                      vertical: tokens.spacingXs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Md3SharedElement(
                          tag: authorHeroTag,
                          closedRadius: 12.0,
                          openRadius: 40.0,
                          child: PainterAvatar(
                            url: novel.user.profileImageUrls.medium,
                            id: novel.user.id,
                            size: const Size(24, 24),
                            onTap: openAuthor,
                          ),
                        ),
                        SizedBox(width: tokens.spacingSm),
                        Flexible(
                          child: Text(
                            novel.user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                (textTheme.labelLarge ??
                                        const TextStyle(fontSize: 14))
                                    .copyWith(color: widget.palette.accent),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }(),
              if (novel.series.id != null) ...[
                SizedBox(height: tokens.spacingXs),
                ActionChip(
                  backgroundColor: widget.palette.cardSurface,
                  side: BorderSide(color: widget.palette.divider),
                  avatar: Icon(
                    Icons.auto_stories_outlined,
                    size: 16,
                    color: widget.palette.accent,
                  ),
                  label: Text(
                    novel.series.title ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: widget.palette.foreground),
                  ),
                  onPressed: () {
                    Leader.push(
                      context,
                      NovelSeriesPage(novel.series.id!),
                      icon: const Icon(Icons.auto_stories_outlined),
                      title: Text(novel.series.title ?? ''),
                    );
                  },
                ),
              ],
              SizedBox(height: tokens.spacingSm),
              _buildCountsRow(
                context,
                bookmarks: novel.totalBookmarks,
                views: novel.totalView,
              ),
              SizedBox(height: tokens.spacingXs),
              Text(
                _formatLocalDateTime(novel.createDate),
                style:
                    (textTheme.labelSmall ?? const TextStyle(fontSize: 11))
                        .copyWith(color: widget.palette.mutedForeground),
              ),
              SizedBox(height: tokens.spacingMd),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (novel.NovelAIType == 2)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: userSetting.isEInkMode
                            ? theme.colorScheme.surfaceContainerLow
                            : tokens.aiBadge.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(tokens.radiusSm),
                        border: userSetting.isEInkMode
                            ? Border.all(color: theme.colorScheme.outline)
                            : null,
                      ),
                      child: Text(
                        l10n?.ai_generated ?? 'AI-generated',
                        style:
                            (textTheme.labelSmall ??
                                    const TextStyle(fontSize: 11))
                                .copyWith(
                                  color: userSetting.isEInkMode
                                      ? theme.colorScheme.onSurface
                                      : tokens.aiBadge,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                    ),
                  for (final tag in novel.tags) _buildTagChip(context, tag),
                ],
              ),
            ] else if (resp != null) ...[
              SizedBox(height: tokens.spacingSm),
              _buildCountsRow(
                context,
                bookmarks: resp.rating.bookmark,
                views: resp.rating.view,
              ),
              SizedBox(height: tokens.spacingXs),
              Text(
                resp.cdate.toShortTime(),
                style:
                    (textTheme.labelSmall ?? const TextStyle(fontSize: 11))
                        .copyWith(color: widget.palette.mutedForeground),
              ),
              if (resp.tags.isNotEmpty) ...[
                SizedBox(height: tokens.spacingMd),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tagName in resp.tags)
                      _buildTagChip(
                        context,
                        Tag(
                          name: tagName,
                          translatedName: null,
                          addedByUploadedUser: false,
                        ),
                      ),
                  ],
                ),
              ],
            ],
            if (caption.trim().isNotEmpty) ...[
              SizedBox(height: tokens.spacingMd),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: Card(
                  elevation: 0,
                  margin: EdgeInsets.zero,
                  color: widget.palette.cardSurface,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(tokens.radiusMd),
                    side: isEInk
                        ? BorderSide(color: widget.palette.divider)
                        : BorderSide.none,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(tokens.spacingMd),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: widget.palette.foreground),
                      child: SelectableHtml(data: caption),
                    ),
                  ),
                ),
              ),
            ],
            SizedBox(height: tokens.spacingSm),
            TextButton.icon(
              onPressed: widget.onOpenComments,
              icon: Icon(
                Icons.comment_outlined,
                size: 18,
                color: widget.palette.accent,
              ),
              label: Text(
                '${l10n?.view_comment ?? 'Comments'} ($totalComments)',
                style: TextStyle(color: widget.palette.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCountsRow(
    BuildContext context, {
    required int bookmarks,
    required int views,
  }) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final labelStyle =
        (textTheme.bodySmall ?? const TextStyle(fontSize: 12)).copyWith(
          color: widget.palette.mutedForeground,
        );
    final valueStyle = labelStyle.copyWith(
      color: widget.palette.accent,
      fontWeight: FontWeight.w600,
    );

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 4,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_outline,
              size: 13,
              color: widget.palette.mutedForeground,
            ),
            const SizedBox(width: 4),
            Text('${l10n?.total_bookmark ?? 'Bookmarks'} ', style: labelStyle),
            Text('$bookmarks', style: valueStyle),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.visibility_outlined,
              size: 13,
              color: widget.palette.mutedForeground,
            ),
            const SizedBox(width: 4),
            Text('${l10n?.total_view ?? 'Views'} ', style: labelStyle),
            Text('$views', style: valueStyle),
          ],
        ),
      ],
    );
  }

  Widget _buildTagChip(BuildContext context, Tag tag) {
    final tokens = AppTokens.of(context);
    final labelStyle =
        (Theme.of(context).textTheme.labelSmall ??
                const TextStyle(fontSize: 12))
            .copyWith(color: widget.palette.accent);

    return GestureDetector(
      onLongPress: () => _longPressTag(context, tag),
      onTap: () {
        Leader.push(
          context,
          NovelResultPage(
            word: tag.name,
            translatedName: tag.translatedName ?? '',
          ),
          icon: const Icon(Icons.tag),
          title: Text('#${tag.name}'),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: widget.palette.cardSurface,
          borderRadius: BorderRadius.circular(tokens.radiusFull),
          border: Border.all(color: widget.palette.divider),
        ),
        child: Text.rich(
          TextSpan(
            text: '#${tag.name}',
            style: labelStyle,
            children: [
              if (tag.translatedName != null && tag.translatedName!.isNotEmpty)
                TextSpan(
                  text: ' ${tag.translatedName}',
                  style: labelStyle.copyWith(
                    color: widget.palette.mutedForeground,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _longPressTag(BuildContext hostContext, Tag tag) async {
    final l10n = AppLocalizations.of(hostContext);
    final cancelLabel = l10n?.cancel ?? 'Cancel';
    final banLabel = l10n?.ban ?? 'Ban';
    final copyLabel = l10n?.copy ?? 'Copy';
    final copiedLabel = l10n?.copied_to_clipboard ?? 'Copied';

    Widget buildDialog(BuildContext innerContext) {
      final colorScheme = Theme.of(innerContext).colorScheme;
      final tokens = AppTokens.of(innerContext);
      return AlertDialog(
        title: Text(tag.name),
        contentPadding: EdgeInsets.symmetric(
          horizontal: tokens.spacingSm,
          vertical: tokens.spacingMd,
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.block_outlined,
                  color: colorScheme.error,
                ),
                title: Text(
                  banLabel,
                  style: TextStyle(color: colorScheme.error),
                ),
                onTap: () => Navigator.of(innerContext).pop(0),
              ),
              ListTile(
                leading: Icon(
                  Icons.copy_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                title: Text(copyLabel),
                onTap: () => Navigator.of(innerContext).pop(2),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(innerContext).pop(),
            child: Text(cancelLabel),
          ),
        ],
      );
    }

    final navigatorContext = Navigator.of(hostContext).context;
    final navHasMaterialL10n =
        Localizations.of<MaterialLocalizations>(
          navigatorContext,
          MaterialLocalizations,
        ) !=
        null;

    final int? chosen;
    if (navHasMaterialL10n) {
      chosen = await showDialog<int>(
        context: hostContext,
        builder: (dialogContext) => ensureMaterialViewerContext(
          dialogContext,
          Builder(builder: buildDialog),
          hintContext: hostContext,
        ),
      );
    } else {
      chosen = await showGeneralDialog<int>(
        context: hostContext,
        barrierDismissible: true,
        barrierLabel: 'Dismiss',
        pageBuilder: (dialogContext, _, _) => ensureMaterialViewerContext(
          dialogContext,
          Center(child: Builder(builder: buildDialog)),
          hintContext: hostContext,
        ),
      );
    }

    if (!hostContext.mounted) return;
    switch (chosen) {
      case 0:
        await muteStore.insertBanTag(
          BanTagPersist(
            name: tag.name,
            translateName: tag.translatedName ?? '',
          ),
        );
      case 2:
        await Clipboard.setData(ClipboardData(text: tag.name));
        AppFeedback.showMessage(
          copiedLabel,
          context: hostContext.mounted ? hostContext : null,
          duration: const Duration(seconds: 1),
        );
    }
  }

  Widget _buildBodyPage(
    BuildContext context, {
    required NovelPageData page,
    required NovelPaginationResult result,
    required double contentWidth,
    required NovelSpreadLayoutSpec layout,
    required TextStyle bodyStyle,
    required TextScaler textScaler,
    required Locale? locale,
  }) {
    final isEInk = widget.settings.isEInkMode || userSetting.isEInkMode;
    return SizedBox(
      width: contentWidth,
      height: layout.pageContentHeight,
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final element in page.elements)
              switch (element) {
                NovelSpacerElement() => SizedBox(height: element.height),
                NovelTextParagraphElement() => _BodyParagraphText(
                  tokens: element.tokens,
                  spans: widget.spans,
                  isChapterHeading: element.isChapterHeading,
                  bodyStyle: bodyStyle,
                  accentColor: widget.palette.accent,
                  textScaler: textScaler,
                  locale: locale,
                  onJumpToPixivPage: (pixivPage) {
                    _handleFocusedPageChanged(
                      result.pageIndexForPixivPage(pixivPage),
                    );
                  },
                ),
                NovelPixivImageElement() => _FetchedPixivNovelImage(
                  illustId: element.illustId,
                  targetIndex: element.targetIndex,
                  illust: element.illust,
                  maxWidth: contentWidth,
                  reservedHeight: element.reservedHeight,
                  fade: !isEInk,
                  mutedColor: widget.palette.mutedForeground,
                ),
                NovelUploadedImageElement() => Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: contentWidth,
                      maxHeight: element.reservedHeight,
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _showUploadedImagePreview(
                        context,
                        element.imageUrl,
                        fade: !isEInk,
                      ),
                      onLongPress: () =>
                          UploadedImageSpan.showSaveUploadedImageDialog(
                            context,
                            element.imageUrl,
                          ),
                      child: PixivImage(
                        element.imageUrl,
                        fade: !isEInk,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              },
          ],
        ),
      ),
    );
  }

  Future<void> _showUploadedImagePreview(
    BuildContext hostContext,
    String imageUrl, {
    required bool fade,
  }) async {
    Widget buildPreview(BuildContext innerContext) {
      final l10n = AppLocalizations.of(innerContext);
      return Material(
        color: Colors.black.withValues(alpha: 0.92),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(innerContext).pop(),
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: Center(
                      child: PixivImage(
                        imageUrl,
                        fade: fade,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n?.save ?? 'Save',
                      icon: const Icon(
                        Icons.download_outlined,
                        color: Colors.white,
                      ),
                      onPressed: () {
                        UploadedImageSpan.saveUploadedImage(
                          innerContext,
                          imageUrl,
                        );
                      },
                    ),
                    IconButton(
                      tooltip: l10n?.cancel ?? 'Close',
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(innerContext).pop(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final navigatorContext = Navigator.of(hostContext).context;
    final navHasMaterialL10n =
        Localizations.of<MaterialLocalizations>(
          navigatorContext,
          MaterialLocalizations,
        ) !=
        null;

    if (navHasMaterialL10n) {
      await showDialog<void>(
        context: hostContext,
        useSafeArea: false,
        barrierColor: Colors.black87,
        builder: (dialogContext) => ensureMaterialViewerContext(
          dialogContext,
          Builder(builder: buildPreview),
          hintContext: hostContext,
        ),
      );
    } else {
      await showGeneralDialog<void>(
        context: hostContext,
        barrierDismissible: true,
        barrierLabel: 'Dismiss',
        barrierColor: Colors.black87,
        pageBuilder: (dialogContext, _, _) => ensureMaterialViewerContext(
          dialogContext,
          Builder(builder: buildPreview),
          hintContext: hostContext,
        ),
      );
    }
  }

  Widget _buildEndPage(
    BuildContext context, {
    required double contentWidth,
    required NovelSpreadLayoutSpec layout,
  }) {
    final l10n = AppLocalizations.of(context);
    final tokens = AppTokens.of(context);
    final nav = widget.novelTextResponse?.seriesNavigation;
    final hasSeriesNav = nav?.prevNovel != null || nav?.nextNovel != null;
    final totalComments = widget.novel?.totalComments ?? 0;
    final isEInk = widget.settings.isEInkMode || userSetting.isEInkMode;

    final nextNovel = nav?.nextNovel;
    final prevNovel = nav?.prevNovel;
    final Color ctaFg = isEInk
        ? widget.palette.background
        : (ThemeData.estimateBrightnessForColor(widget.palette.accent) ==
                  Brightness.dark
              ? Colors.white
              : Colors.black);

    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: contentWidth,
          maxWidth: contentWidth,
          minHeight: layout.pageContentHeight,
        ),
        child: Center(
          child: SizedBox(
            width: contentWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: tokens.spacingMd),
                Row(
                  children: [
                    Expanded(
                      child: Divider(height: 1, color: widget.palette.divider),
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingMd,
                      ),
                      child: Icon(
                        Icons.auto_stories_outlined,
                        size: 18,
                        color: widget.palette.mutedForeground,
                      ),
                    ),
                    Expanded(
                      child: Divider(height: 1, color: widget.palette.divider),
                    ),
                  ],
                ),
                SizedBox(height: tokens.spacingLg),
                if (hasSeriesNav) ...[
                  Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    color: widget.palette.cardSurface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                      side: BorderSide(
                        color: widget.palette.divider,
                        width: isEInk ? 1.2 : 1.0,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (nextNovel != null)
                          InkWell(
                            onTap: nextNovel.viewable
                                ? () {
                                    HapticUtil.selectionClick();
                                    widget.onOpenChapter(nextNovel);
                                  }
                                : null,
                            child: Padding(
                              padding: EdgeInsets.all(tokens.spacingMd),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (l10n?.next ?? 'Next').toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.6,
                                      color: widget.palette.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    nextNovel.title ?? nextNovel.contentOrder,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      height: 1.3,
                                      color: widget.palette.foreground,
                                    ),
                                  ),
                                  if (nextNovel.viewable) ...[
                                    SizedBox(height: tokens.spacingMd),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              widget.palette.accent,
                                          foregroundColor: ctaFg,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              tokens.radiusFull,
                                            ),
                                          ),
                                        ),
                                        onPressed: () {
                                          HapticUtil.selectionClick();
                                          widget.onOpenChapter(nextNovel);
                                        },
                                        icon: const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                        ),
                                        label: Text(l10n?.next ?? 'Next'),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        if (prevNovel != null && nextNovel != null)
                          Divider(height: 1, color: widget.palette.divider),
                        if (prevNovel != null)
                          _buildEndChapterTile(
                            context,
                            label: _seriesPrevLabel(l10n),
                            chapter: prevNovel,
                            icon: Icons.arrow_back_outlined,
                          ),
                      ],
                    ),
                  ),
                  SizedBox(height: tokens.spacingLg),
                ],
                Center(
                  child: FilledButton.tonalIcon(
                    onPressed: widget.onOpenComments,
                    icon: const Icon(Icons.comment_outlined, size: 18),
                    label: Text(
                      '${l10n?.view_comment ?? 'Comments'} ($totalComments)',
                    ),
                  ),
                ),
                SizedBox(height: tokens.spacingLg),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEndChapterTile(
    BuildContext context, {
    required String label,
    required PrevNovel chapter,
    required IconData icon,
  }) {
    return ListTile(
      leading: Icon(icon, color: widget.palette.accent),
      title: Text(
        chapter.title ?? chapter.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: widget.palette.foreground),
      ),
      subtitle: Text(
        label,
        style: TextStyle(color: widget.palette.mutedForeground),
      ),
      enabled: chapter.viewable,
      onTap: chapter.viewable ? () => widget.onOpenChapter(chapter) : null,
    );
  }
}

class _PageSelectionScope extends StatefulWidget {
  const _PageSelectionScope({
    required this.pageIndex,
    required this.onSelectionChanged,
    required this.child,
    this.contextMenuBuilder,
  });

  final int pageIndex;
  final void Function(
    int pageIndex,
    bool hasSelection,
    String plainText, {
    bool fromDispose,
  })
  onSelectionChanged;
  final Widget child;
  final SelectableRegionContextMenuBuilder? contextMenuBuilder;

  @override
  State<_PageSelectionScope> createState() => _PageSelectionScopeState();
}

class _PageSelectionScopeState extends State<_PageSelectionScope> {
  @override
  void dispose() {
    widget.onSelectionChanged(
      widget.pageIndex,
      false,
      '',
      fromDispose: true,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SelectionArea(
      onSelectionChanged: (content) {
        final plainText = content?.plainText ?? '';
        widget.onSelectionChanged(
          widget.pageIndex,
          plainText.isNotEmpty,
          plainText,
        );
      },
      contextMenuBuilder:
          widget.contextMenuBuilder ??
          (context, editableTextState) {
            return AdaptiveTextSelectionToolbar.buttonItems(
              anchors: editableTextState.contextMenuAnchors,
              buttonItems: editableTextState.contextMenuButtonItems,
            );
          },
      child: widget.child,
    );
  }
}

class _BodyParagraphText extends StatefulWidget {
  const _BodyParagraphText({
    required this.tokens,
    required this.spans,
    required this.isChapterHeading,
    required this.bodyStyle,
    required this.accentColor,
    required this.textScaler,
    required this.locale,
    this.onJumpToPixivPage,
  });

  final List<NovelInlineToken> tokens;
  final List<NovelSpansData> spans;
  final bool isChapterHeading;
  final TextStyle bodyStyle;
  final Color accentColor;
  final TextScaler textScaler;
  final Locale? locale;
  final ValueChanged<int>? onJumpToPixivPage;

  @override
  State<_BodyParagraphText> createState() => _BodyParagraphTextState();
}

class _BodyParagraphTextState extends State<_BodyParagraphText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(covariant _BodyParagraphText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tokens, widget.tokens) ||
        !identical(oldWidget.spans, widget.spans) ||
        (oldWidget.onJumpToPixivPage == null) !=
            (widget.onJumpToPixivPage == null)) {
      _disposeRecognizers();
      _rebuildRecognizers();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  JumpPageSpanData? _jumpPageDataFor(NovelInlineToken token) {
    final idx = token.spanIndex;
    if (idx >= 0 && idx < widget.spans.length) {
      final span = widget.spans[idx];
      if (span is JumpPageSpanData) return span;
    }
    return null;
  }

  void _rebuildRecognizers() {
    for (final token in widget.tokens) {
      if (token.rubyText != null) continue;
      final uri = token.jumpUri;
      if (uri != null) {
        _recognizers.add(
          TapGestureRecognizer()
            ..onTap = () {
              NovelSpansGenerator.openJumpUriDialog(context, uri);
            },
        );
      } else {
        final jumpPage = _jumpPageDataFor(token);
        if (jumpPage != null && widget.onJumpToPixivPage != null) {
          _recognizers.add(
            TapGestureRecognizer()
              ..onTap = () {
                widget.onJumpToPixivPage!(jumpPage.pageNumber);
              },
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isChapterHeading) {
      final chapterStyle = widget.bodyStyle.copyWith(
        fontSize: (widget.bodyStyle.fontSize ?? 16.0) * 1.25,
        fontWeight: FontWeight.w700,
        height: 1.35,
      );
      return Text.rich(
        TextSpan(
          text: widget.tokens.map((t) => t.text).join(),
          style: chapterStyle,
        ),
        textHeightBehavior: const TextHeightBehavior(
          applyHeightToLastDescent: true,
        ),
      );
    }

    var recognizerIndex = 0;
    final rubyStyle = widget.bodyStyle.copyWith(
      fontSize: (widget.bodyStyle.fontSize ?? 16.0) * 0.52,
      height: 1.1,
    );

    final children = <InlineSpan>[];
    for (final token in widget.tokens) {
      if (token.rubyText != null) {
        final rubyText = token.rubyText!;
        final metrics = measureRubyDimensions(
          base: token.text,
          ruby: rubyText,
          bodyStyle: widget.bodyStyle,
          textScaler: widget.textScaler,
          locale: widget.locale,
        );
        children.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Semantics(
              container: true,
              label: '${token.text} ($rubyText)',
              child: ExcludeSemantics(
                child: SizedBox(
                  width: metrics.width,
                  height: metrics.height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.topCenter,
                    children: [
                      Positioned(
                        top: 0,
                        child: IgnoreBaseline(
                          child: Text(
                            rubyText,
                            style: rubyStyle,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                          ),
                        ),
                      ),
                      Positioned(
                        top: metrics.rubyHeight,
                        child: Text(
                          token.text,
                          style: widget.bodyStyle,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (token.jumpUri != null) {
        final recognizer = _recognizers[recognizerIndex++];
        children.add(
          TextSpan(
            text: token.text,
            style: TextStyle(
              color: widget.accentColor,
              decoration: TextDecoration.underline,
            ),
            recognizer: recognizer,
          ),
        );
      } else {
        final jumpPage = _jumpPageDataFor(token);
        if (jumpPage != null && widget.onJumpToPixivPage != null) {
          final recognizer = _recognizers[recognizerIndex++];
          children.add(
            TextSpan(
              text: token.text,
              style: TextStyle(
                color: widget.accentColor,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
              recognizer: recognizer,
            ),
          );
        } else {
          children.add(TextSpan(text: token.text));
        }
      }
    }

    return Text.rich(
      TextSpan(style: widget.bodyStyle, children: children),
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToLastDescent: true,
      ),
    );
  }
}

class _FetchedPixivNovelImage extends StatefulWidget {
  const _FetchedPixivNovelImage({
    required this.illustId,
    required this.targetIndex,
    required this.illust,
    required this.maxWidth,
    required this.reservedHeight,
    required this.fade,
    required this.mutedColor,
  });

  final int illustId;
  final int targetIndex;
  final NovelIllusts? illust;
  final double maxWidth;
  final double reservedHeight;
  final bool fade;
  final Color mutedColor;

  @override
  State<_FetchedPixivNovelImage> createState() =>
      _FetchedPixivNovelImageState();
}

class _FetchedPixivNovelImageState extends State<_FetchedPixivNovelImage> {
  static const int _maxCacheEntries = 200;
  static final Map<int, Illusts?> _illustCache = <int, Illusts?>{};
  static final Map<int, Future<Illusts?>> _inFlight = <int, Future<Illusts?>>{};

  Illusts? _fetchedIllust;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _syncOrFetch();
  }

  @override
  void didUpdateWidget(covariant _FetchedPixivNovelImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.illustId != widget.illustId ||
        oldWidget.illust != widget.illust) {
      if (oldWidget.illustId != widget.illustId) {
        _fetchedIllust = _illustCache[widget.illustId];
      }
      _syncOrFetch();
    }
  }

  void _syncOrFetch() {
    if (_resolvePreloadedUrl() != null) {
      _fetchedIllust = null;
      _loading = false;
      return;
    }
    final cached = _illustCache[widget.illustId];
    if (cached != null) {
      _fetchedIllust = cached;
      _loading = false;
      return;
    }
    _fetchedIllust = null;
    _fetchDetail();
  }

  String? _resolvePreloadedUrl() {
    return widget.illust?.illust.images.medium ??
        widget.illust?.illust.images.original ??
        widget.illust?.illust.images.small;
  }

  String? _resolveFetchedUrl(Illusts? data) {
    if (data == null) return null;
    return PixivImageSpan.resolveFetchedImageUrl(data, widget.targetIndex);
  }

  Future<void> _fetchDetail() async {
    if (widget.illustId <= 0) return;
    _loading = true;
    final id = widget.illustId;
    final future = _inFlight.putIfAbsent(id, () async {
      try {
        final Response response = await apiClient.getIllustDetail(id);
        final illust = Illusts.fromJson(response.data['illust']);
        _rememberCache(id, illust);
        return illust;
      } catch (e) {
        LPrinter.d(e);
        return null;
      } finally {
        _inFlight.remove(id);
      }
    });

    final result = await future;
    if (!mounted || widget.illustId != id) return;
    setState(() {
      _fetchedIllust = result;
      _loading = false;
    });
  }

  static void _rememberCache(int id, Illusts? illust) {
    _illustCache.remove(id);
    if (_illustCache.length >= _maxCacheEntries) {
      _illustCache.remove(_illustCache.keys.first);
    }
    _illustCache[id] = illust;
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl =
        _resolvePreloadedUrl() ?? _resolveFetchedUrl(_fetchedIllust);

    final Widget content;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      content = PixivImage(
        imageUrl,
        fade: widget.fade,
        fit: BoxFit.contain,
      );
    } else {
      content = SizedBox(
        width: min(widget.maxWidth, widget.reservedHeight),
        height: widget.reservedHeight,
        child: Center(
          child: _loading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.0),
                )
              : Icon(
                  Icons.image_outlined,
                  size: 32,
                  color: widget.mutedColor,
                ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: widget.maxWidth,
          maxHeight: widget.reservedHeight,
        ),
        child: GestureDetector(
          onTap: () {
            final illustLabel =
                AppLocalizations.of(context)?.illust ?? 'Illust';
            Leader.push(
              context,
              IllustLightingPage(id: widget.illustId),
              icon: const Icon(Icons.image_outlined),
              title: Text('$illustLabel ${widget.illustId}'),
            );
          },
          child: content,
        ),
      ),
    );
  }
}
