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
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobx/mobx.dart';
import 'package:path/path.dart' as Path;
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/novel_markers_response.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/search/novel_result_page.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/image_text.dart';
import 'package:pixez/page/novel/viewer/novel_paged_view.dart';
import 'package:pixez/page/novel/viewer/novel_paginator.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_reader_sheets.dart';
import 'package:pixez/page/novel/viewer/novel_reader_status_bar.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart'
    show AppFoldablePosture, AppFoldableSpec, AppMotion;
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez_saf/pixez_saf.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';

String _formatLocalNovelDate(DateTime dt) {
  final local = dt.toLocal();
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '${local.year}-$m-$d $h:$min';
}

String _readerPrevLabel(AppLocalizations? l10n) {
  final raw = l10n?.pre;
  if (raw == null || raw.isEmpty || raw == 'Pre') return 'Previous';
  return raw;
}

class NovelViewerPage extends StatefulWidget {
  final int id;
  final NovelStore? novelStore;

  /// Optional 1-based Pixiv `[newpage]` marker page (for example when opened
  /// from `NovelMarkersPage`).
  final int? initialMarkerPage;

  /// Optional title displayed immediately in the loading AppBar while chapter
  /// data is being fetched.
  final String? initialTitle;

  /// Shared-element tag of the cover on the source card (container transform
  /// open from `NovelCard`). The reader cover (and its first-frame skeleton)
  /// uses the same tag so the cover flies into place.
  final String? coverHeroTag;

  const NovelViewerPage({
    super.key,
    required this.id,
    this.novelStore,
    this.initialMarkerPage,
    this.initialTitle,
    this.coverHeroTag,
  });

  /// Decides whether the novel reader should request `SystemUiMode.immersiveSticky`
  /// on mobile platforms.
  ///
  /// - Always enabled in E-Ink mode (including large E-Ink tablets) so OS status
  ///   bars do not flash on page turns.
  /// - Disabled on unfolded foldables / large screens / multi-window layouts
  ///   (`width >= 600dp` or non-compact foldable posture) so the OS top
  ///   window-operations bar is never swallowed on enter or restored with a
  ///   layout jump on exit.
  static bool shouldUseImmersiveSystemUiFor({
    required bool isEInk,
    required AppFoldableSpec foldable,
  }) {
    if (isEInk) return true;
    return foldable.posture == AppFoldablePosture.compact &&
        foldable.viewportSize.width < 600.0;
  }

  @override
  State<NovelViewerPage> createState() => _NovelViewerPageState();
}

class _NovelViewerPageState extends State<NovelViewerPage> {
  static const Duration _progressSaveDelay = Duration(milliseconds: 400);
  static const double _scrollTitleRevealOffset = 180.0;
  static int _activeReaderCount = 0;

  ScrollController? _controller;
  late NovelStore _novelStore;
  ReactionDisposer? _offsetDisposer;
  double _localOffset = 0.0;
  bool _showScrollAppBarTitle = false;
  bool supportTranslate = false;
  String _selectedText = '';
  NovelSpansGenerator novelSpansGenerator = NovelSpansGenerator();

  late NovelReaderSettings _settings;
  int _focusedPageIndex = 0;
  bool _hasRestoredPagedInitial = false;
  bool _hasRestoredScrollInitial = false;
  bool _scrollRestoredFromHigherPriority = false;
  bool _hadSelectionAtScrollTapDown = false;
  DateTime? _lastEndTurnAttemptAt;
  NovelPaginationResult? _latestPagination;
  NovelSpreadLayoutSpec? _latestLayout;
  NovelProgressAnchor? _pendingAnchorRestore;
  NovelProgressAnchor? _authoritativeAnchor;
  double? _pendingScrollFraction;
  int _paginationRevision = 0;
  Timer? _progressSaveDebounce;
  bool _hudVisible = true;
  double? _scrubberPreviewValue;
  double? _lastScrollViewportWidth;
  double? _pendingResizeScrollFraction;
  bool _scrollResizeRestoreScheduled = false;
  List<NovelSpansData>? _cachedScrollSpansSource;
  int _cachedScrollSpansLength = -1;
  List<_ScrollContentBlock> _cachedScrollBlocks = const <_ScrollContentBlock>[];

  /// Whether the hosting route's push transition has finished. Heavy work
  /// (pagination, full scroll content) is deferred until then so the
  /// container transform never janks; a cover skeleton with the final
  /// geometry is shown meanwhile.
  bool _routeSettled = false;
  ModalRoute<dynamic>? _hostRoute;
  Animation<double>? _routeAnimation;
  bool _shownSkeleton = false;
  bool _revealScrollBodyOnMount = false;
  bool _immersiveApplied = false;

  bool get _contentReady =>
      _routeSettled &&
      _novelStore.novelTextResponse != null &&
      _novelStore.novel != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncReaderSystemUi(context);
    if (_routeSettled) return;
    final route = ModalRoute.of(context);
    _hostRoute = route;
    final animation = route?.animation;
    if (route == null ||
        animation == null ||
        Md3MotionPolicy.isInstant(context)) {
      _detachRouteAnimation();
      _routeSettled = true;
      return;
    }
    // While a route is offstage (its first frame, used for Hero measurement)
    // its animation proxy reports "completed"; only trust it once onstage.
    if (!route.offstage && animation.isCompleted) {
      _detachRouteAnimation();
      _routeSettled = true;
      return;
    }
    if (!identical(animation, _routeAnimation)) {
      _detachRouteAnimation();
      _routeAnimation = animation;
      animation.addStatusListener(_handleRouteAnimationStatus);
    }
    if (route.offstage) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkRouteSettled());
    }
  }

  void _handleRouteAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _checkRouteSettled();
  }

  void _checkRouteSettled() {
    if (!mounted || _routeSettled) return;
    final route = _hostRoute;
    if (route != null && route.isActive) {
      if (route.offstage) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _checkRouteSettled(),
        );
        return;
      }
      if (!(route.animation?.isCompleted ?? true)) return;
    }
    _detachRouteAnimation();
    setState(() {
      _routeSettled = true;
    });
  }

  void _detachRouteAnimation() {
    _routeAnimation?.removeStatusListener(_handleRouteAnimationStatus);
    _routeAnimation = null;
  }

  Future<void> initMethod() async {
    if (!Platform.isAndroid) return;
    bool results = await SupportorPlugin.processText();
    if (mounted) {
      setState(() {
        supportTranslate = results;
      });
    }
  }

  Future<void> _recordHistorySafely(Novel novel) async {
    try {
      await novelHistoryStore.insert(novel);
    } catch (_) {}
  }

  Future<void> _fetchOffsetSafely() async {
    try {
      await _novelStore.fetchOffset();
    } catch (_) {}
  }

  bool _shouldUseImmersiveSystemUi(BuildContext context) {
    if (kIsWeb) return false;
    if (!Platform.isAndroid && !Platform.isIOS) return false;
    return NovelViewerPage.shouldUseImmersiveSystemUiFor(
      isEInk: _settings.isEInkMode || userSetting.isEInkMode,
      foldable: AppFoldableSpec.of(context),
    );
  }

  void _syncReaderSystemUi(BuildContext context) {
    final wantImmersive = _shouldUseImmersiveSystemUi(context);
    if (wantImmersive == _immersiveApplied) return;
    if (wantImmersive) {
      _immersiveApplied = true;
      _activeReaderCount++;
      try {
        unawaited(
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
        );
      } catch (_) {}
    } else {
      _releaseImmersiveSystemUi();
    }
  }

  void _releaseImmersiveSystemUi() {
    if (!_immersiveApplied) return;
    _immersiveApplied = false;
    _activeReaderCount = max(0, _activeReaderCount - 1);
    if (_activeReaderCount > 0) return;
    if (kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
      );
    } catch (_) {}
  }

  @override
  void initState() {
    _settings = NovelReaderSettings.load();
    _novelStore = widget.novelStore ?? NovelStore(widget.id, null);
    final initialCloudMarker =
        widget.initialMarkerPage ??
        parseNovelMarkerPage(_novelStore.novelTextResponse?.marker);
    if (initialCloudMarker != null && _novelStore.cloudMarkerPage == null) {
      runInAction(() {
        _novelStore.markerPage.value = initialCloudMarker;
        _novelStore.positionBooked = true;
      });
    }
    _offsetDisposer = reaction((_) => _novelStore.bookedOffset, (double offset) {
      LPrinter.d('jump to $offset');
      if (_settings.readingMode == NovelReadingMode.scroll &&
          !_scrollRestoredFromHigherPriority &&
          _pendingScrollFraction == null &&
          _controller?.hasClients == true) {
        _controller!.jumpTo(offset);
      } else if (_settings.readingMode == NovelReadingMode.paged &&
          !_hasRestoredPagedInitial &&
          _latestPagination != null &&
          NovelReaderProgressStore.get(widget.id) == null &&
          offset > 0 &&
          mounted) {
        final restored = _restorePageFromLegacyOffset(
          context,
          result: _latestPagination!,
          layout: _latestLayout,
          bookedOffset: offset,
        );
        if (restored != null) {
          final pages = _latestPagination!.pages;
          if (pages.isNotEmpty) {
            _authoritativeAnchor =
                pages[restored.clamp(0, pages.length - 1)].anchor;
          }
          setState(() {
            _hasRestoredPagedInitial = true;
            _focusedPageIndex = restored;
          });
        }
      }
    });

    if (_novelStore.novelTextResponse == null) {
      _novelStore.fetch();
    } else {
      if (_novelStore.spans.isEmpty) {
        _novelStore.spans = novelSpansGenerator.buildSpans(
          _novelStore.novelTextResponse!,
        );
      }
      if (_novelStore.novel != null) {
        _recordHistorySafely(_novelStore.novel!);
      }
      if (_novelStore.bookedOffset == 0.0 || _novelStore.positionBooked) {
        _fetchOffsetSafely();
      }
    }

    super.initState();
    initMethod();
  }

  @override
  void dispose() {
    _detachRouteAnimation();
    _releaseImmersiveSystemUi();
    _progressSaveDebounce?.cancel();
    _offsetDisposer?.call();
    if (_settings.readingMode == NovelReadingMode.paged) {
      if (_novelStore.novelTextResponse != null && _latestPagination != null) {
        unawaited(
          NovelReaderProgressStore.save(widget.id, _currentPagedAnchor()),
        );
      }
    } else if (_novelStore.positionBooked && _controller != null) {
      _novelStore.bookPosition(_localOffset);
    }
    _controller?.dispose();
    super.dispose();
  }

  NovelProgressAnchor _currentPagedAnchor([int? pageIndexOverride]) {
    final result = _latestPagination;
    if (result == null || result.pages.isEmpty) {
      return const NovelProgressAnchor(
        spanIndex: -1,
        charOffset: 0,
        fraction: 0.0,
      );
    }
    final targetIndex = (pageIndexOverride ?? _focusedPageIndex).clamp(
      0,
      result.pages.length - 1,
    );
    return result.pages[targetIndex].anchor;
  }

  double _estimateScrollHeightForContext(
    BuildContext context, {
    double? contentWidthOverride,
  }) {
    final palette = NovelReaderPalette.resolve(context, _settings.surfacePreset);
    final bodyStyle = palette.buildBodyTextStyle(
      context,
      fontSize: _settings.fontSize,
      lineHeight: _settings.lineHeight,
      fontPreset: _settings.fontPreset,
    );
    final tokens = AppTokens.of(context);
    final fallbackWidth = max(
      120.0,
      MediaQuery.sizeOf(context).width - tokens.spacingLg * 2,
    );
    final contentWidth = contentWidthOverride ?? _latestLayout?.pageContentWidth ?? fallbackWidth;
    return NovelReaderProgressStore.estimateScrollHeight(
      _novelStore.spans,
      bodyStyle,
      contentWidth,
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
  }

  int? _restorePageFromLegacyOffset(
    BuildContext context, {
    required NovelPaginationResult result,
    required NovelSpreadLayoutSpec? layout,
    required double bookedOffset,
  }) {
    if (bookedOffset <= 0 || result.pages.isEmpty) return null;
    final estimatedHeight = _estimateScrollHeightForContext(
      context,
      contentWidthOverride: layout?.pageContentWidth,
    );
    if (estimatedHeight <= 0) return null;
    final fraction = (bookedOffset / estimatedHeight).clamp(0.0, 1.0);
    final charOffset = (fraction * result.totalBodyChars).round();
    return result.pageIndexForCharOffset(charOffset);
  }

  void _schedulePagedProgressSave(int pageIndex) {
    _progressSaveDebounce?.cancel();
    _progressSaveDebounce = Timer(_progressSaveDelay, () {
      if (!mounted || _settings.readingMode != NovelReadingMode.paged) return;
      if (_latestPagination == null) return;
      NovelReaderProgressStore.save(widget.id, _currentPagedAnchor(pageIndex));
    });
  }

  void _handleFocusedPageChanged(int nextPageIndex) {
    final total = _latestPagination?.pages.length ?? 0;
    final clamped = total > 0 ? nextPageIndex.clamp(0, total - 1) : 0;
    if (clamped == _focusedPageIndex && _scrubberPreviewValue == null) return;
    _lastEndTurnAttemptAt = null;
    _authoritativeAnchor = _currentPagedAnchor(clamped);
    setState(() {
      _focusedPageIndex = clamped;
      _scrubberPreviewValue = null;
    });
    _schedulePagedProgressSave(clamped);
  }

  void _jumpToPage(int targetPageIndex, {bool persistImmediately = true}) {
    final result = _latestPagination;
    if (result == null || result.pages.isEmpty) return;
    final clamped = targetPageIndex.clamp(0, result.pages.length - 1);
    final layout = _latestLayout;
    final normalized = (layout != null && layout.isTwoPageSpread)
        ? layout.alignedLeftIndex(clamped, result.pages.length)
        : clamped;
    _lastEndTurnAttemptAt = null;
    _authoritativeAnchor = _currentPagedAnchor(normalized);
    setState(() {
      _focusedPageIndex = normalized;
      _scrubberPreviewValue = null;
    });
    if (persistImmediately) {
      _progressSaveDebounce?.cancel();
      NovelReaderProgressStore.save(widget.id, _currentPagedAnchor(normalized));
    } else {
      _schedulePagedProgressSave(normalized);
    }
  }

  void _handleReachedEndPastLast(BuildContext context) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final nextNovel =
        _novelStore.novelTextResponse?.seriesNavigation?.nextNovel;
    if (nextNovel == null || !nextNovel.viewable) {
      _lastEndTurnAttemptAt = null;
      AppFeedback.showMessage(
        l10n?.no_more ?? 'No more',
        context: context,
        duration: const Duration(milliseconds: 1200),
      );
      return;
    }
    final now = DateTime.now();
    final last = _lastEndTurnAttemptAt;
    if (last != null &&
        now.difference(last) <= const Duration(milliseconds: 2500)) {
      _lastEndTurnAttemptAt = null;
      _openChapter(context, nextNovel);
      return;
    }
    _lastEndTurnAttemptAt = now;
    final nextTitle = nextNovel.title?.trim();
    final hint = (nextTitle != null && nextTitle.isNotEmpty)
        ? '${l10n?.next ?? 'Next'}: $nextTitle'
        : (l10n?.next ?? 'Next');
    AppFeedback.showMessage(
      hint,
      context: context,
      duration: const Duration(milliseconds: 2000),
    );
  }

  void _handleReachedStartBeforeFirst(BuildContext context) {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final prevNovel =
        _novelStore.novelTextResponse?.seriesNavigation?.prevNovel;
    if (prevNovel == null || !prevNovel.viewable) {
      AppFeedback.showMessage(
        l10n?.no_more ?? 'No more',
        context: context,
        duration: const Duration(milliseconds: 1200),
      );
      return;
    }
    final prevTitle = prevNovel.title?.trim();
    final hint = (prevTitle != null && prevTitle.isNotEmpty)
        ? '${l10n?.pre ?? 'Previous'}: $prevTitle'
        : (l10n?.pre ?? 'Previous');
    AppFeedback.showMessage(
      hint,
      context: context,
      duration: const Duration(milliseconds: 1500),
    );
  }

  void _turnRelative(int deltaSlots, [BuildContext? actionContext]) {
    final result = _latestPagination;
    if (result == null || result.pages.isEmpty) return;
    final step = _latestLayout?.step ?? 1;
    final total = result.pages.length;
    final currentLeft = (_latestLayout != null && _latestLayout!.isTwoPageSpread)
        ? _latestLayout!.alignedLeftIndex(_focusedPageIndex, total)
        : _focusedPageIndex.clamp(0, total - 1);
    final maxLeft = (_latestLayout != null && _latestLayout!.isTwoPageSpread)
        ? ((total - 1) ~/ 2) * 2
        : total - 1;
    final ctx = actionContext ?? context;
    if (deltaSlots > 0 && currentLeft >= maxLeft) {
      _handleReachedEndPastLast(ctx);
      return;
    }
    if (deltaSlots < 0 && currentLeft <= 0) {
      _handleReachedStartBeforeFirst(ctx);
      return;
    }
    final nextIndex = (currentLeft + deltaSlots * step).clamp(0, maxLeft);
    if (nextIndex == currentLeft) return;
    HapticUtil.light();
    _jumpToPage(nextIndex);
  }

  void _jumpRelativeSection(BuildContext context, int direction) {
    final result = _latestPagination;
    if (result == null || result.pages.isEmpty) return;
    final total = result.pages.length;
    final currentLeft = (_latestLayout != null && _latestLayout!.isTwoPageSpread)
        ? _latestLayout!.alignedLeftIndex(_focusedPageIndex, total)
        : _focusedPageIndex.clamp(0, total - 1);
    final stops = <int>{0};
    for (final ch in result.chapters) {
      stops.add(ch.pageIndex.clamp(0, total - 1));
    }
    if (total > 1) {
      stops.add(total - 1);
    }
    final ordered = stops.toList()..sort();

    if (direction < 0) {
      for (var i = ordered.length - 1; i >= 0; i--) {
        if (ordered[i] < currentLeft) {
          HapticUtil.selectionClick();
          _jumpToPage(ordered[i]);
          return;
        }
      }
      final prevNovel =
          _novelStore.novelTextResponse?.seriesNavigation?.prevNovel;
      if (prevNovel != null && prevNovel.viewable) {
        HapticUtil.selectionClick();
        _openChapter(context, prevNovel);
      } else {
        _handleReachedStartBeforeFirst(context);
      }
      return;
    }

    for (var i = 0; i < ordered.length; i++) {
      if (ordered[i] > currentLeft) {
        HapticUtil.selectionClick();
        _jumpToPage(ordered[i]);
        return;
      }
    }
    final nextNovel =
        _novelStore.novelTextResponse?.seriesNavigation?.nextNovel;
    if (nextNovel != null && nextNovel.viewable) {
      HapticUtil.selectionClick();
      _openChapter(context, nextNovel);
    } else {
      _handleReachedEndPastLast(context);
    }
  }

  void _handlePaginationChanged(
    BuildContext context,
    NovelPaginationResult result,
    NovelSpreadLayoutSpec layout,
  ) {
    final prevResult = _latestPagination;
    final prevLayout = _latestLayout;
    int nextFocused = _focusedPageIndex;

    if (_pendingAnchorRestore != null) {
      nextFocused = result.pageIndexForAnchor(_pendingAnchorRestore!);
      _authoritativeAnchor = _pendingAnchorRestore;
      _pendingAnchorRestore = null;
      _hasRestoredPagedInitial = true;
    } else if (!_hasRestoredPagedInitial) {
      _hasRestoredPagedInitial = true;
      final explicitMarkerPage = widget.initialMarkerPage;
      final cloudMarkerPage =
          _novelStore.cloudMarkerPage ??
          parseNovelMarkerPage(_novelStore.novelTextResponse?.marker);
      final saved = NovelReaderProgressStore.get(widget.id);
      if (explicitMarkerPage != null && explicitMarkerPage >= 1) {
        nextFocused = result.pageIndexForPixivPage(explicitMarkerPage);
      } else if (saved != null) {
        nextFocused = result.pageIndexForAnchor(saved);
      } else if (cloudMarkerPage != null && cloudMarkerPage > 1) {
        nextFocused = result.pageIndexForPixivPage(cloudMarkerPage);
      } else if (_novelStore.positionBooked && _novelStore.bookedOffset > 0) {
        nextFocused =
            _restorePageFromLegacyOffset(
              context,
              result: result,
              layout: layout,
              bookedOffset: _novelStore.bookedOffset,
            ) ??
            0;
      } else {
        nextFocused = 0;
      }
      if (result.pages.isNotEmpty) {
        _authoritativeAnchor =
            result.pages[nextFocused.clamp(0, result.pages.length - 1)].anchor;
      }
    } else if ((prevResult != null && !identical(prevResult, result)) ||
        (prevLayout != null &&
            (prevLayout.isTwoPageSpread != layout.isTwoPageSpread ||
                prevLayout.isTabletopMode != layout.isTabletopMode))) {
      final prevAnchor =
          _authoritativeAnchor ??
          (prevResult != null && prevResult.pages.isNotEmpty
              ? prevResult
                    .pages[_focusedPageIndex.clamp(
                      0,
                      prevResult.pages.length - 1,
                    )]
                    .anchor
              : const NovelProgressAnchor(
                  spanIndex: -1,
                  charOffset: 0,
                  fraction: 0.0,
                ));
      _authoritativeAnchor ??= prevAnchor;
      nextFocused = result.pageIndexForAnchor(prevAnchor);
    }

    if (result.pages.isNotEmpty) {
      nextFocused = nextFocused.clamp(0, result.pages.length - 1);
    } else {
      nextFocused = 0;
    }

    final topologyChanged =
        (prevResult != null && !identical(prevResult, result)) ||
        (prevLayout != null &&
            (prevLayout.isTwoPageSpread != layout.isTwoPageSpread ||
                prevLayout.isTabletopMode != layout.isTabletopMode));

    setState(() {
      _latestPagination = result;
      _latestLayout = layout;
      _focusedPageIndex = nextFocused;
      _scrubberPreviewValue = null;
      if (topologyChanged) {
        _paginationRevision++;
      }
    });
  }

  void _applySettings(BuildContext context, NovelReaderSettings next) {
    final prev = _settings;
    if (prev == next) return;

    final bool contentReady =
        _novelStore.novelTextResponse != null && _routeSettled;
    if (!contentReady && prev.readingMode != next.readingMode) {
      setState(() {
        _settings = next;
      });
      return;
    }

    if (prev.readingMode == NovelReadingMode.scroll &&
        next.readingMode == NovelReadingMode.paged) {
      _progressSaveDebounce?.cancel();
      _lastScrollViewportWidth = null;
      _pendingResizeScrollFraction = null;
      _scrubberPreviewValue = null;
      final offset = _controller?.hasClients == true
          ? _controller!.offset
          : _localOffset;
      final maxExtent = _controller?.hasClients == true
          ? _controller!.position.maxScrollExtent
          : 0.0;
      final fraction = maxExtent > 0
          ? (offset / maxExtent).clamp(0.0, 1.0)
          : 0.0;

      if (_latestPagination != null && _latestPagination!.pages.isNotEmpty) {
        final targetPage = fraction <= 0.0
            ? 0
            : _latestPagination!.pageIndexForCharOffset(
                (fraction * _latestPagination!.totalBodyChars).round(),
              );
        final anchor = _latestPagination!.pages[targetPage].anchor;
        _authoritativeAnchor = anchor;
        NovelReaderProgressStore.save(widget.id, anchor);
        setState(() {
          _settings = next;
          _focusedPageIndex = targetPage;
          _hasRestoredPagedInitial = true;
          _pendingAnchorRestore = null;
          _hudVisible = true;
        });
      } else {
        final anchor = fraction <= 0.0
            ? const NovelProgressAnchor(
                spanIndex: -1,
                charOffset: 0,
                fraction: 0.0,
              )
            : NovelProgressAnchor(
                spanIndex: 0,
                charOffset: 0,
                fraction: fraction,
              );
        _authoritativeAnchor = anchor;
        NovelReaderProgressStore.save(widget.id, anchor);
        setState(() {
          _settings = next;
          _pendingAnchorRestore = anchor;
          _hasRestoredPagedInitial = true;
          _hudVisible = true;
        });
      }
      return;
    }

    if (prev.readingMode == NovelReadingMode.paged &&
        next.readingMode == NovelReadingMode.scroll) {
      _progressSaveDebounce?.cancel();
      _scrubberPreviewValue = null;
      _lastScrollViewportWidth = null;
      _pendingResizeScrollFraction = null;
      final anchor = _currentPagedAnchor();
      NovelReaderProgressStore.save(widget.id, anchor);
      final targetFraction = anchor.fraction.clamp(0.0, 1.0);
      _pendingScrollFraction = targetFraction;
      _hasRestoredScrollInitial = true;
      _scrollRestoredFromHigherPriority = true;
      setState(() {
        _settings = next;
      });
      _schedulePendingScrollFractionJump();
      return;
    }

    final affectsPagination =
        next.fontSize != prev.fontSize ||
        next.lineHeight != prev.lineHeight ||
        next.fontPreset != prev.fontPreset ||
        next.spreadLayout != prev.spreadLayout;

    if (next.readingMode == NovelReadingMode.paged && affectsPagination) {
      _pendingAnchorRestore = _currentPagedAnchor();
      _paginationRevision++;
    }

    setState(() {
      _settings = next;
    });
    if (next.isEInkMode != prev.isEInkMode) {
      _syncReaderSystemUi(context);
    }
  }

  void _toggleReadingMode(BuildContext context) {
    if (!_contentReady) return;
    final targetMode = _settings.readingMode == NovelReadingMode.scroll
        ? NovelReadingMode.paged
        : NovelReadingMode.scroll;
    NovelReaderPrefs.saveReadingMode(targetMode);
    _applySettings(context, _settings.copyWith(readingMode: targetMode));
  }

  int _resolveCurrentPixivMarkerPage() {
    if (_settings.readingMode == NovelReadingMode.paged) {
      final result = _latestPagination;
      if (result != null && result.pages.isNotEmpty) {
        final idx = _focusedPageIndex.clamp(0, result.pages.length - 1);
        final page = result.pages[idx];
        if (page.kind == NovelPageKind.body) {
          return page.pixivPage;
        }
        if (page.kind == NovelPageKind.end) {
          for (var i = result.pages.length - 1; i >= 0; i--) {
            if (result.pages[i].kind == NovelPageKind.body) {
              return result.pages[i].pixivPage;
            }
          }
        }
      }
      return 1;
    }

    final rawText = _novelStore.novelTextResponse?.text ?? '';
    if (rawText.isEmpty) return 1;
    final ctrl = _controller;
    if (ctrl == null || !ctrl.hasClients) return 1;
    final maxExtent = ctrl.position.maxScrollExtent;
    if (maxExtent <= 0) return 1;
    final fraction = (ctrl.offset / maxExtent).clamp(0.0, 1.0);
    final approxChar = (fraction * rawText.length).round();
    return pixivMarkerPageForCharOffset(rawText, approxChar);
  }

  Future<void> _toggleBookPosition(BuildContext context) async {
    if (!_contentReady) return;
    final l10n = AppLocalizations.of(context);
    final isMarked =
        _novelStore.positionBooked || _novelStore.cloudMarkerPage != null;
    if (_settings.readingMode == NovelReadingMode.scroll) {
      if (isMarked) {
        await _novelStore.deleteBookPosition();
        await _novelStore.syncCloudMarkerDelete();
        if (context.mounted) {
          AppFeedback.showMessage(
            l10n?.novel_marker_removed ?? 'Bookmark removed',
            context: context,
            duration: const Duration(seconds: 1),
          );
        }
      } else {
        final pixivPage = _resolveCurrentPixivMarkerPage();
        if (_controller?.hasClients == true) {
          await _novelStore.bookPosition(_controller!.offset);
        }
        await _novelStore.syncCloudMarkerAdd(pixivPage);
        if (context.mounted) {
          AppFeedback.showMessage(
            l10n?.novel_marker_added(pixivPage) ??
                'Bookmark saved (Page $pixivPage)',
            context: context,
            duration: const Duration(seconds: 1),
          );
        }
      }
      return;
    }

    if (isMarked) {
      await _novelStore.deleteBookPosition();
      await NovelReaderProgressStore.remove(widget.id);
      await _novelStore.syncCloudMarkerDelete();
      if (context.mounted) {
        AppFeedback.showMessage(
          l10n?.novel_marker_removed ?? 'Bookmark removed',
          context: context,
          duration: const Duration(seconds: 1),
        );
      }
    } else {
      final pixivPage = _resolveCurrentPixivMarkerPage();
      final anchor = _currentPagedAnchor();
      await NovelReaderProgressStore.save(widget.id, anchor);
      if (!context.mounted) return;
      final estimatedHeight = _estimateScrollHeightForContext(context);
      final pixelOffset = estimatedHeight > 0
          ? (anchor.fraction * estimatedHeight).clamp(0.0, estimatedHeight)
          : 0.0;
      await _novelStore.bookPosition(pixelOffset);
      await _novelStore.syncCloudMarkerAdd(pixivPage);
      if (context.mounted) {
        AppFeedback.showMessage(
          l10n?.novel_marker_added(pixivPage) ??
              'Bookmark saved (Page $pixivPage)',
          context: context,
          duration: const Duration(seconds: 1),
        );
      }
    }
  }

  double? _resolveInitialScrollFraction() {
    final rawText = _novelStore.novelTextResponse?.text ?? '';
    final explicitMarkerPage = widget.initialMarkerPage;
    if (explicitMarkerPage != null && explicitMarkerPage >= 1) {
      if (explicitMarkerPage == 1 || rawText.isEmpty) return 0.0;
      final targetChar = charOffsetForPixivMarkerPage(
        rawText,
        explicitMarkerPage,
      );
      return (targetChar / rawText.length).clamp(0.0, 1.0);
    }
    final saved = NovelReaderProgressStore.get(widget.id);
    if (saved != null) {
      return saved.spanIndex < 0 ? 0.0 : saved.fraction.clamp(0.0, 1.0);
    }
    final cloudMarkerPage =
        _novelStore.cloudMarkerPage ??
        parseNovelMarkerPage(_novelStore.novelTextResponse?.marker);
    if (cloudMarkerPage != null && cloudMarkerPage > 1 && rawText.isNotEmpty) {
      final targetChar = charOffsetForPixivMarkerPage(rawText, cloudMarkerPage);
      return (targetChar / rawText.length).clamp(0.0, 1.0);
    }
    return null;
  }

  void _schedulePendingScrollFractionJump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final targetFraction = _pendingScrollFraction;
      if (!mounted ||
          targetFraction == null ||
          _settings.readingMode != NovelReadingMode.scroll) {
        _pendingScrollFraction = null;
        return;
      }
      final controller = _controller;
      if (controller != null &&
          controller.hasClients &&
          controller.position.hasContentDimensions) {
        final maxExtent = controller.position.maxScrollExtent;
        final targetOffset = (targetFraction * maxExtent).clamp(0.0, maxExtent);
        controller.jumpTo(targetOffset);
        _localOffset = targetOffset;
        final shouldShowTitle = targetOffset > _scrollTitleRevealOffset;
        if (shouldShowTitle != _showScrollAppBarTitle) {
          setState(() {
            _showScrollAppBarTitle = shouldShowTitle;
          });
        }
        _pendingScrollFraction = null;
      }
    });
  }

  void _openChapter(BuildContext context, PrevNovel chapter) {
    final nextTitle = chapter.title ?? chapter.contentOrder;
    if (Constants.isFluent) {
      Leader.push(
        context,
        NovelViewerPage(
          id: chapter.id,
          novelStore: NovelStore(chapter.id, null),
          initialTitle: nextTitle,
        ),
        icon: const Icon(Icons.menu_book_outlined),
        title: Text(nextTitle),
      );
      return;
    }
    Navigator.of(context, rootNavigator: true).pushReplacement(
      Md3SharedAxisPageRoute.sharedAxisX(
        builder: (BuildContext context) => NovelViewerPage(
          id: chapter.id,
          novelStore: NovelStore(chapter.id, null),
          initialTitle: nextTitle,
        ),
      ),
    );
  }

  KeyEventResult _handlePagedKeyEvent(
    BuildContext context,
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final kb = HardwareKeyboard.instance;
    if (!isCurrent ||
        kb.isAltPressed ||
        kb.isControlPressed ||
        kb.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.mediaTrackNext ||
        key == LogicalKeyboardKey.audioVolumeDown) {
      _turnRelative(1, context);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.mediaTrackPrevious ||
        key == LogicalKeyboardKey.audioVolumeUp) {
      _turnRelative(-1, context);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleScrollKeyEvent(
    BuildContext context,
    FocusNode node,
    KeyEvent event,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final kb = HardwareKeyboard.instance;
    if (!isCurrent ||
        kb.isAltPressed ||
        kb.isControlPressed ||
        kb.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final int direction;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.mediaTrackNext ||
        key == LogicalKeyboardKey.audioVolumeDown) {
      direction = 1;
    } else if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.mediaTrackPrevious ||
        key == LogicalKeyboardKey.audioVolumeUp) {
      direction = -1;
    } else {
      return KeyEventResult.ignored;
    }

    final controller = _controller;
    if (controller == null ||
        !controller.hasClients ||
        !controller.position.hasViewportDimension) {
      return KeyEventResult.handled;
    }
    final step = controller.position.viewportDimension * 0.88;
    final maxExtent = controller.position.maxScrollExtent;
    final target = (controller.offset + direction * step).clamp(0.0, maxExtent);
    final instant =
        userSetting.isEInkMode ||
        userSetting.disableAnimations ||
        _settings.isEInkMode ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (instant) {
      controller.jumpTo(target);
    } else {
      controller.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return ensureMaterialViewerContext(
      context,
      Builder(
        builder: (materialContext) {
          return Observer(
            builder: (observerContext) {
              final palette = NovelReaderPalette.resolve(
                observerContext,
                _settings.surfacePreset,
              );
              final textStyle = palette.buildBodyTextStyle(
                observerContext,
                fontSize: _settings.fontSize,
                lineHeight: _settings.lineHeight,
                fontPreset: _settings.fontPreset,
              );

              if (_novelStore.errorMessage != null) {
                return _buildErrorContent(observerContext, palette);
              }
              if (_novelStore.novel != null && !_contentReady) {
                // First-frame cover skeleton: identical cover geometry to the
                // final layout so the cover Hero lands with zero jump.
                _shownSkeleton = true;
                if (_settings.readingMode == NovelReadingMode.paged) {
                  return _buildPagedScaffold(
                    observerContext,
                    palette,
                    skeleton: true,
                  );
                }
                return _buildScrollSkeleton(observerContext, palette);
              }
              if (_novelStore.novelTextResponse != null &&
                  _novelStore.novel != null) {
                if (_settings.readingMode == NovelReadingMode.paged) {
                  return _buildPagedScaffold(observerContext, palette);
                }

                if (_controller == null) {
                  if (_shownSkeleton) {
                    _revealScrollBodyOnMount = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      _revealScrollBodyOnMount = false;
                    });
                  }
                  double initialOffset = 0.0;
                  if (_pendingScrollFraction != null) {
                    _hasRestoredScrollInitial = true;
                    _scrollRestoredFromHigherPriority = true;
                  } else if (!_hasRestoredScrollInitial) {
                    _hasRestoredScrollInitial = true;
                    final restoredFraction = _resolveInitialScrollFraction();
                    if (restoredFraction != null) {
                      _scrollRestoredFromHigherPriority = true;
                      if (restoredFraction > 0.0) {
                        _pendingScrollFraction = restoredFraction;
                        _schedulePendingScrollFractionJump();
                      }
                    } else {
                      initialOffset = _novelStore.bookedOffset;
                    }
                  } else {
                    initialOffset = _novelStore.bookedOffset;
                  }
                  LPrinter.d('init Controller $initialOffset');
                  _showScrollAppBarTitle =
                      initialOffset > _scrollTitleRevealOffset;
                  _controller = ScrollController(
                    initialScrollOffset: initialOffset,
                  );
                  _controller?.addListener(() {
                    if (_settings.readingMode == NovelReadingMode.scroll &&
                        _controller?.hasClients == true) {
                      _localOffset = _controller!.offset;
                      final shouldShowTitle =
                          _localOffset > _scrollTitleRevealOffset;
                      if (shouldShowTitle != _showScrollAppBarTitle &&
                          mounted) {
                        setState(() {
                          _showScrollAppBarTitle = shouldShowTitle;
                        });
                      }
                    }
                  });
                }
                final novelTitle =
                    _novelStore.novel?.title ??
                    _novelStore.novelTextResponse?.title ??
                    '';
                final scrollTokens = AppTokens.of(observerContext);
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: palette.systemOverlayStyle,
                  child: Focus(
                    autofocus: true,
                    onKeyEvent: (node, event) =>
                        _handleScrollKeyEvent(observerContext, node, event),
                    child: Scaffold(
                      backgroundColor: palette.background,
                      appBar: _hudVisible
                          ? _buildAppbar(observerContext, palette)
                          : null,
                      extendBodyBehindAppBar: false,
                      body: _hudVisible
                          ? _buildBody(observerContext, palette, textStyle)
                          : Column(
                              children: [
                                SafeArea(
                                  bottom: false,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      setState(() {
                                        _hudVisible = true;
                                      });
                                    },
                                    child: _wrapScrollReadingWidth(
                                      NovelReaderTopStatusBar(
                                        title: novelTitle,
                                        foregroundColor:
                                            palette.mutedForeground,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: scrollTokens.spacingLg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _buildBody(
                                    observerContext,
                                    palette,
                                    textStyle,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                );
              }
              final loadingTitle =
                  _novelStore.novel?.title ??
                  _novelStore.novelTextResponse?.title ??
                  widget.initialTitle;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: palette.systemOverlayStyle,
                child: Scaffold(
                  backgroundColor: palette.background,
                  appBar: AppBar(
                    elevation: 0.0,
                    scrolledUnderElevation: 0.0,
                    surfaceTintColor: Colors.transparent,
                    backgroundColor: palette.background,
                    foregroundColor: palette.foreground,
                    systemOverlayStyle: palette.systemOverlayStyle,
                    title: (loadingTitle != null && loadingTitle.isNotEmpty)
                        ? Text(
                            loadingTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                (Theme.of(
                                          observerContext,
                                        ).textTheme.titleMedium ??
                                        const TextStyle(fontSize: 16))
                                    .copyWith(color: palette.foreground),
                          )
                        : null,
                  ),
                  body: const Center(child: CircularProgressIndicator()),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildScrollSkeleton(
    BuildContext context,
    NovelReaderPalette palette,
  ) {
    final waitingForText = _novelStore.novelTextResponse == null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: _hudVisible ? _buildAppbar(context, palette) : null,
        extendBodyBehindAppBar: false,
        body: ListView(
          key: const ValueKey<String>('novel_scroll_skeleton'),
          padding: EdgeInsets.zero,
          children: [
            _wrapScrollReadingWidth(_buildHeader(context, palette)),
            if (waitingForText)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24.0),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPagedScaffold(
    BuildContext context,
    NovelReaderPalette palette, {
    bool skeleton = false,
  }) {
    final isEInk = _settings.isEInkMode || userSetting.isEInkMode;
    final disableAnimations =
        isEInk ||
        userSetting.disableAnimations ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final l10n = AppLocalizations.of(context);
    final pagination = _latestPagination;
    final layout = _latestLayout;
    final totalPages = pagination?.pages.length ?? 0;
    final isSpread = layout?.isTwoPageSpread ?? false;
    final isTabletop = layout?.isTabletopMode ?? false;
    final step = layout?.step ?? 1;

    final clampedFocused = totalPages > 0
        ? _focusedPageIndex.clamp(0, totalPages - 1)
        : 0;
    final displayLeftIndex = (isSpread && layout != null && totalPages > 0)
        ? layout.alignedLeftIndex(clampedFocused, totalPages)
        : clampedFocused;
    final displayRightIndex = displayLeftIndex + 1;
    final deferScrubCommit =
        _settings.isEInkMode ||
        userSetting.isEInkMode ||
        userSetting.disableAnimations;
    final int hudPreviewLeftIndex =
        (deferScrubCommit && _scrubberPreviewValue != null && totalPages > 0)
        ? (isSpread
              ? (_scrubberPreviewValue!.round() * 2).clamp(0, totalPages - 1)
              : _scrubberPreviewValue!.round().clamp(0, totalPages - 1))
        : displayLeftIndex;
    final int hudPreviewRightIndex = hudPreviewLeftIndex + 1;
    final activeChapterTitle =
        (pagination != null &&
            totalPages > 0 &&
            hudPreviewLeftIndex < totalPages)
        ? (pagination.pages[hudPreviewLeftIndex].activeChapterTitle ??
              (isSpread && hudPreviewRightIndex < totalPages
                  ? pagination.pages[hudPreviewRightIndex].activeChapterTitle
                  : null))
        : null;
    final hudProgressIndex =
        (deferScrubCommit && _scrubberPreviewValue != null && totalPages > 0)
        ? hudPreviewLeftIndex
        : clampedFocused;
    final progressPercent = totalPages > 1
        ? ((hudProgressIndex / (totalPages - 1)) * 100).round().clamp(0, 100)
        : (totalPages == 1 ? 100 : 0);

    final topOverlay = _buildPagedTopOverlay(context, palette, l10n);
    final bottomOverlay = _buildPagedBottomHud(
      context,
      palette: palette,
      totalPages: totalPages,
      isSpread: isSpread,
      step: step,
      displayLeftIndex: displayLeftIndex,
      displayRightIndex: displayRightIndex,
      activeChapterTitle: activeChapterTitle,
      progressPercent: progressPercent,
    );

    Widget wrapOverlay({
      required Key key,
      required Widget child,
      required bool fromTop,
    }) {
      if (disableAnimations) {
        return _hudVisible ? child : const SizedBox.shrink();
      }
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        reverseDuration: const Duration(milliseconds: 160),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (overlayChild, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(0.0, fromTop ? -0.25 : 0.25),
                end: Offset.zero,
              ).animate(animation),
              child: overlayChild,
            ),
          );
        },
        child: _hudVisible
            ? KeyedSubtree(key: key, child: child)
            : const SizedBox.shrink(),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.systemOverlayStyle,
      child: Focus(
        autofocus: true,
        onKeyEvent: (node, event) => _handlePagedKeyEvent(context, node, event),
        child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: palette.background,
        body: Stack(
          children: [
            Positioned.fill(
              child: NovelPagedView(
                novelId: widget.id,
                novelTextResponse: _novelStore.novelTextResponse,
                novel: _novelStore.novel,
                spans: _novelStore.spans,
                settings: _settings,
                palette: palette,
                deferPagination: skeleton,
                coverHeroTag: widget.coverHeroTag,
                focusedPageIndex: clampedFocused,
                paginationRevision: _paginationRevision,
                hudVisible: _hudVisible,
                onFocusedPageChanged: _handleFocusedPageChanged,
                onToggleHud: () {
                  setState(() {
                    _hudVisible = !_hudVisible;
                    _scrubberPreviewValue = null;
                  });
                },
                onOpenChapter: (chapter) => _openChapter(context, chapter),
                onReachedEndPastLast: () => _handleReachedEndPastLast(context),
                onOpenComments: () {
                  Leader.push(
                    context,
                    CommentPage(
                      id: _novelStore.id,
                      type: CommentArtWorkType.NOVEL,
                    ),
                    icon: const Icon(Icons.comment_outlined),
                    title: Text(l10n?.view_comment ?? 'Comments'),
                  );
                },
                onPaginationChanged: (result, resolvedLayout) =>
                    _handlePaginationChanged(context, result, resolvedLayout),
                onSelectionTextChanged: (plainText) {
                  _selectedText = plainText;
                },
                selectionContextMenuBuilder: (ctx, editableTextState) =>
                    _buildSelectionMenu(editableTextState, ctx),
                tabletopBottomBuilder:
                    (deckContext, deckLayout, deckResult, deckFocused) =>
                        _buildTabletopControlDeck(
                          deckContext,
                          palette: palette,
                          layout: deckLayout,
                          pagination: deckResult,
                          focusedPageIndex: deckFocused,
                          l10n: l10n,
                        ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: wrapOverlay(
                key: const ValueKey('paged_top_hud'),
                child: topOverlay,
                fromTop: true,
              ),
            ),
            if (!isTabletop)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: wrapOverlay(
                  key: const ValueKey('paged_bottom_hud'),
                  child: bottomOverlay,
                  fromTop: false,
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildTabletopControlDeck(
    BuildContext context, {
    required NovelReaderPalette palette,
    required NovelSpreadLayoutSpec layout,
    required NovelPaginationResult pagination,
    required int focusedPageIndex,
    required AppLocalizations? l10n,
  }) {
    final tokens = AppTokens.of(context);
    final totalPages = pagination.pages.length;
    final isSpread = layout.isTwoPageSpread;
    final step = layout.step;
    final displayLeftIndex = totalPages > 0
        ? layout.alignedLeftIndex(focusedPageIndex, totalPages)
        : 0;
    final displayRightIndex = displayLeftIndex + 1;
    final activeChapterTitle =
        totalPages > 0 && displayLeftIndex < totalPages
            ? pagination.pages[displayLeftIndex].activeChapterTitle
            : null;
    final labelMedium =
        (Theme.of(context).textTheme.labelMedium ??
                const TextStyle(fontSize: 12))
            .copyWith(color: palette.mutedForeground);

    return Material(
      color: palette.cardSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingSm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (activeChapterTitle != null &&
                    activeChapterTitle.isNotEmpty) ...[
                  Text(
                    activeChapterTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labelMedium.copyWith(color: palette.foreground),
                  ),
                  SizedBox(height: tokens.spacingXs),
                ],
                _buildScrubberRow(
                  context,
                  palette: palette,
                  totalPages: totalPages,
                  isSpread: isSpread,
                  step: step,
                  displayLeftIndex: displayLeftIndex,
                  displayRightIndex: displayRightIndex,
                ),
                SizedBox(height: tokens.spacingXs),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: tokens.spacingSm,
                  runSpacing: tokens.spacingXs,
                  children: [
                    TextButton.icon(
                      onPressed: () => _showChapters(context),
                      icon: Icon(
                        Icons.toc_outlined,
                        size: 18,
                        color: palette.foreground,
                      ),
                      label: Text(
                        l10n?.novel_reader_chapters ?? 'Chapters',
                        style: TextStyle(color: palette.foreground),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _showSettings(context),
                      icon: Icon(
                        Icons.text_fields_rounded,
                        size: 18,
                        color: palette.foreground,
                      ),
                      label: Text(
                        l10n?.setting ?? 'Settings',
                        style: TextStyle(color: palette.foreground),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppBarGroupDivider(NovelReaderPalette palette) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Center(
        child: Container(
          width: 1,
          height: 18,
          color: palette.divider,
        ),
      ),
    );
  }

  Widget _buildPagedTopOverlay(
    BuildContext context,
    NovelReaderPalette palette,
    AppLocalizations? l10n,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final isCompactWidth = MediaQuery.sizeOf(context).width < 480.0;
    final actionDensity = isCompactWidth ? VisualDensity.compact : null;
    final isEInk = _settings.isEInkMode || userSetting.isEInkMode;
    final novelTitle =
        _novelStore.novel?.title ??
        _novelStore.novelTextResponse?.title ??
        '';
    final isMarked =
        _novelStore.positionBooked || _novelStore.cloudMarkerPage != null;
    final bookmarkTooltip = isMarked
        ? (l10n?.novel_reader_remove_bookmark_position ??
              'Remove reading bookmark')
        : (l10n?.novel_reader_bookmark_position ?? 'Bookmark reading position');
    final seriesNav = _novelStore.novelTextResponse?.seriesNavigation;
    final prevChapter = seriesNav?.prevNovel;
    final nextChapter = seriesNav?.nextNovel;

    return Material(
      color: palette.cardSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.divider)),
        ),
        child: SafeArea(
          bottom: false,
          child: AppBar(
            primary: false,
            elevation: 0.0,
            scrolledUnderElevation: 0.0,
            surfaceTintColor: Colors.transparent,
            backgroundColor: palette.cardSurface,
            foregroundColor: palette.foreground,
            systemOverlayStyle: palette.systemOverlayStyle,
            titleSpacing: isCompactWidth ? 0 : null,
            leading: IconButton(
              icon: Icon(Icons.arrow_back, color: palette.foreground),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            title: Text(
              novelTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (textTheme.titleMedium ?? const TextStyle(fontSize: 16))
                  .copyWith(color: palette.foreground),
            ),
            actions: <Widget>[
              // Group 1: Collection (Heart) & Reading Bookmark (Ribbon)
              NovelBookmarkButton(
                novel: _novelStore.novel!,
                animate: !isEInk,
              ),
              IconButton(
                visualDensity: actionDensity,
                tooltip: bookmarkTooltip,
                onPressed: () => _toggleBookPosition(context),
                icon: Icon(
                  isMarked ? Icons.bookmark : Icons.bookmark_border,
                ),
                color: isMarked ? palette.accent : palette.mutedForeground,
              ),
              if (!isCompactWidth) _buildAppBarGroupDivider(palette),
              // Group 2: Series Chapters & In-Novel Sections (TOC)
              if (!isCompactWidth && prevChapter != null)
                IconButton(
                  visualDensity: actionDensity,
                  tooltip: prevChapter.title ?? (l10n?.pre ?? 'Previous'),
                  icon: Icon(
                    Icons.skip_previous_outlined,
                    color: prevChapter.viewable
                        ? palette.foreground
                        : palette.mutedForeground.withValues(alpha: 0.4),
                  ),
                  onPressed: prevChapter.viewable
                      ? () => _openChapter(context, prevChapter)
                      : null,
                ),
              IconButton(
                visualDensity: actionDensity,
                tooltip: l10n?.novel_reader_chapters ?? 'Chapters',
                icon: Icon(Icons.toc_outlined, color: palette.foreground),
                onPressed: _latestPagination == null
                    ? null
                    : () => _showChapters(context),
              ),
              if (!isCompactWidth && nextChapter != null)
                IconButton(
                  visualDensity: actionDensity,
                  tooltip: nextChapter.title ?? (l10n?.next ?? 'Next'),
                  icon: Icon(
                    Icons.skip_next_outlined,
                    color: nextChapter.viewable
                        ? palette.foreground
                        : palette.mutedForeground.withValues(alpha: 0.4),
                  ),
                  onPressed: nextChapter.viewable
                      ? () => _openChapter(context, nextChapter)
                      : null,
                ),
              if (!isCompactWidth) _buildAppBarGroupDivider(palette),
              // Group 3: Reading Mode & Typography/Layout Settings
              if (!isCompactWidth)
                IconButton(
                  visualDensity: actionDensity,
                  tooltip: l10n?.novel_reader_scroll_mode ?? 'Scroll mode',
                  icon: Icon(
                    Icons.view_day_outlined,
                    color: palette.foreground,
                  ),
                  onPressed: () => _toggleReadingMode(context),
                ),
              IconButton(
                visualDensity: actionDensity,
                tooltip: l10n?.setting ?? 'Settings',
                icon: Icon(
                  Icons.text_fields_rounded,
                  color: palette.foreground,
                ),
                onPressed: () => _showSettings(context),
              ),
              IconButton(
                visualDensity: actionDensity,
                icon: Icon(Icons.more_vert, color: palette.foreground),
                onPressed: () => _showMessage(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScrubberRow(
    BuildContext context, {
    required NovelReaderPalette palette,
    required int totalPages,
    required bool isSpread,
    required int step,
    required int displayLeftIndex,
    required int displayRightIndex,
  }) {
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final labelMedium =
        (Theme.of(context).textTheme.labelMedium ??
                const TextStyle(fontSize: 12))
            .copyWith(color: palette.mutedForeground);

    final maxSpread = totalPages > 0 ? max(0, (totalPages - 1) ~/ 2) : 0;
    final currentSpread = totalPages > 0
        ? (displayLeftIndex ~/ 2).clamp(0, maxSpread)
        : 0;
    final maxSingle = max(0, totalPages - 1);

    final canGoPrev = totalPages > 0 && displayLeftIndex > 0;
    final canGoNext = totalPages > 0 && (displayLeftIndex + step) < totalPages;
    final deferCommit =
        _settings.isEInkMode ||
        userSetting.isEInkMode ||
        userSetting.disableAnimations;

    final double sliderMax = isSpread
        ? max(1, maxSpread).toDouble()
        : max(1, maxSingle).toDouble();
    final int? sliderDivisions = isSpread
        ? (maxSpread > 0 ? maxSpread : 1)
        : (maxSingle > 0 ? maxSingle : 1);
    final double baseSliderValue = isSpread
        ? (maxSpread > 0 ? currentSpread.toDouble() : 0.0)
        : (maxSingle > 0 ? displayLeftIndex.toDouble() : 0.0);
    final double effectiveSliderValue =
        (deferCommit && _scrubberPreviewValue != null)
        ? _scrubberPreviewValue!.clamp(0.0, sliderMax)
        : baseSliderValue.clamp(0.0, sliderMax);
    final int previewLeftIndex = (deferCommit && _scrubberPreviewValue != null)
        ? (isSpread
              ? (effectiveSliderValue.round() * 2).clamp(0, maxSingle)
              : effectiveSliderValue.round().clamp(0, maxSingle))
        : displayLeftIndex;
    final int previewRightIndex = previewLeftIndex + 1;

    final String? counterText;
    if (totalPages <= 0) {
      counterText = null;
    } else if (isSpread) {
      counterText = previewRightIndex < totalPages
          ? '${previewLeftIndex + 1}–${previewRightIndex + 1} / $totalPages'
          : '${previewLeftIndex + 1} / $totalPages';
    } else {
      counterText = '${previewLeftIndex + 1} / $totalPages';
    }

    final bool canScrub = isSpread ? maxSpread > 0 : maxSingle > 0;
    final ValueChanged<double>? onSliderChanged = canScrub
        ? (value) {
            if (deferCommit) {
              setState(() {
                _scrubberPreviewValue = value;
              });
            } else {
              final target = isSpread ? value.round() * 2 : value.round();
              _jumpToPage(target, persistImmediately: false);
            }
          }
        : null;
    final ValueChanged<double>? onSliderChangeEnd = canScrub
        ? (value) {
            final target = isSpread ? value.round() * 2 : value.round();
            _scrubberPreviewValue = null;
            _jumpToPage(target, persistImmediately: true);
          }
        : null;

    return Row(
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: l10n?.novel_reader_previous_page ?? 'Previous page',
          onPressed: canGoPrev ? () => _turnRelative(-1, context) : null,
          icon: Icon(
            Icons.chevron_left,
            color: canGoPrev
                ? palette.foreground
                : palette.mutedForeground.withValues(alpha: 0.4),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: palette.accent,
              inactiveTrackColor: palette.divider,
              thumbColor: palette.accent,
              overlayColor: palette.accent.withValues(alpha: 0.14),
              trackHeight: 3.0,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            ),
            child: Slider(
              min: 0.0,
              max: sliderMax,
              divisions: sliderDivisions,
              value: effectiveSliderValue,
              onChanged: onSliderChanged,
              onChangeEnd: onSliderChangeEnd,
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: l10n?.novel_reader_next_page ?? 'Next page',
          onPressed: canGoNext ? () => _turnRelative(1, context) : null,
          icon: Icon(
            Icons.chevron_right,
            color: canGoNext
                ? palette.foreground
                : palette.mutedForeground.withValues(alpha: 0.4),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(right: tokens.spacingSm),
          child: counterText != null
              ? Text(
                  counterText,
                  style: labelMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                )
              : Text(
                  '—',
                  style: labelMedium.copyWith(
                    color: palette.mutedForeground.withValues(alpha: 0.55),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildPagedBottomHud(
    BuildContext context, {
    required NovelReaderPalette palette,
    required int totalPages,
    required bool isSpread,
    required int step,
    required int displayLeftIndex,
    required int displayRightIndex,
    required String? activeChapterTitle,
    required int progressPercent,
  }) {
    final tokens = AppTokens.of(context);
    final isEInk = _settings.isEInkMode || userSetting.isEInkMode;
    final labelMedium =
        (Theme.of(context).textTheme.labelMedium ??
                const TextStyle(fontSize: 12))
            .copyWith(color: palette.mutedForeground);
    final chapterLabel = activeChapterTitle?.trim();
    final fallbackTitle =
        (_novelStore.novel?.title ?? _novelStore.novelTextResponse?.title ?? '')
            .trim();
    final String headerText = (chapterLabel != null && chapterLabel.isNotEmpty)
        ? (totalPages > 0
              ? '$chapterLabel · $progressPercent%'
              : chapterLabel)
        : (fallbackTitle.isNotEmpty
              ? (totalPages > 0
                    ? '$fallbackTitle · $progressPercent%'
                    : fallbackTitle)
              : (totalPages > 0 ? '$progressPercent%' : ''));
    final bool canOpenToc = _latestPagination != null;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          tokens.spacingMd,
          0,
          tokens.spacingMd,
          tokens.spacingSm,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Material(
              color: isEInk
                  ? palette.cardSurface
                  : palette.cardSurface.withValues(alpha: 0.96),
              elevation: isEInk ? 0 : 3,
              shadowColor: palette.shadowColor.withValues(alpha: 0.22),
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusXl),
                side: BorderSide(
                  color: palette.divider,
                  width: isEInk ? 1.2 : 1.0,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spacingSm,
                  tokens.spacingXs + 2,
                  tokens.spacingSm,
                  tokens.spacingXs,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingXs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(
                                tokens.radiusFull,
                              ),
                              onTap: canOpenToc
                                  ? () {
                                      HapticUtil.selectionClick();
                                      _showChapters(context);
                                    }
                                  : null,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: tokens.spacingSm,
                                  vertical: 5.0,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.format_list_bulleted_rounded,
                                      size: 15,
                                      color: palette.accent,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        headerText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: labelMedium.copyWith(
                                          color: palette.foreground,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            borderRadius: BorderRadius.circular(
                              tokens.radiusFull,
                            ),
                            onTap: totalPages > 0
                                ? () => _jumpRelativeSection(context, -1)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(6.0),
                              child: Icon(
                                Icons.keyboard_double_arrow_left_rounded,
                                size: 17,
                                color: palette.mutedForeground,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(
                              tokens.radiusFull,
                            ),
                            onTap: totalPages > 0
                                ? () => _jumpRelativeSection(context, 1)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(6.0),
                              child: Icon(
                                Icons.keyboard_double_arrow_right_rounded,
                                size: 17,
                                color: palette.mutedForeground,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          InkWell(
                            borderRadius: BorderRadius.circular(
                              tokens.radiusFull,
                            ),
                            onTap: () {
                              HapticUtil.selectionClick();
                              _showSettings(context);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: palette.background.withValues(
                                  alpha: isEInk ? 1.0 : 0.72,
                                ),
                                borderRadius: BorderRadius.circular(
                                  tokens.radiusFull,
                                ),
                                border: Border.all(color: palette.divider),
                              ),
                              child: Text(
                                'Aa',
                                style: labelMedium.copyWith(
                                  color: palette.foreground,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildScrubberRow(
                      context,
                      palette: palette,
                      totalPages: totalPages,
                      isSpread: isSpread,
                      step: step,
                      displayLeftIndex: displayLeftIndex,
                      displayRightIndex: displayRightIndex,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorContent(
    BuildContext context,
    NovelReaderPalette palette,
  ) {
    final fallbackTitle =
        _novelStore.novel?.title ??
        _novelStore.novelTextResponse?.title ??
        widget.initialTitle;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          elevation: 0.0,
          scrolledUnderElevation: 0.0,
          surfaceTintColor: Colors.transparent,
          backgroundColor: palette.background,
          foregroundColor: palette.foreground,
          systemOverlayStyle: palette.systemOverlayStyle,
          title: (fallbackTitle != null && fallbackTitle.isNotEmpty)
              ? Text(
                  fallbackTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      (Theme.of(context).textTheme.titleMedium ??
                              const TextStyle(fontSize: 16))
                          .copyWith(color: palette.foreground),
                )
              : null,
        ),
        body: SafeArea(
          child: AppErrorState(
            message: _novelStore.errorMessage,
            onRetry: () => _novelStore.fetch(),
          ),
        ),
      ),
    );
  }

  Widget _wrapScrollReadingWidth(Widget child) {
    return SafeArea(
      top: false,
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }

  List<_ScrollContentBlock> _resolveScrollBlocks(List<NovelSpansData> spans) {
    if (identical(_cachedScrollSpansSource, spans) &&
        _cachedScrollSpansLength == spans.length) {
      return _cachedScrollBlocks;
    }
    final blocks = <_ScrollContentBlock>[];
    final currentLine = <NovelSpansData>[];
    var justEmittedBlock = false;

    void flushLine({required bool emitBlankIfEmpty}) {
      if (currentLine.isNotEmpty) {
        blocks.add(
          _ScrollParagraphBlock(List<NovelSpansData>.unmodifiable(currentLine)),
        );
        currentLine.clear();
        justEmittedBlock = false;
      } else if (emitBlankIfEmpty) {
        if (!justEmittedBlock) {
          blocks.add(const _ScrollBlankLineBlock());
        }
        justEmittedBlock = false;
      }
    }

    for (final span in spans) {
      if (span is JumpPageSpanData) {
        currentLine.add(span);
        justEmittedBlock = false;
        continue;
      }
      switch (span.type) {
        case NovelSpansType.chapter:
          flushLine(emitBlankIfEmpty: false);
          blocks.add(_ScrollChapterBlock(span.text));
          justEmittedBlock = true;
        case NovelSpansType.newPage:
          flushLine(emitBlankIfEmpty: false);
          blocks.add(const _ScrollNewPageBlock());
          justEmittedBlock = true;
        case NovelSpansType.pixivImage:
        case NovelSpansType.uploadedImage:
          flushLine(emitBlankIfEmpty: false);
          blocks.add(_ScrollImageBlock(span));
          justEmittedBlock = true;
        case NovelSpansType.rb:
        case NovelSpansType.jumpUri:
          currentLine.add(span);
          justEmittedBlock = false;
        case NovelSpansType.normal:
          final normalized = span.text.replaceAll('\r\n', '\n');
          final parts = normalized.split('\n');
          for (var p = 0; p < parts.length; p++) {
            final segment = parts[p];
            if (segment.isNotEmpty) {
              currentLine.add(NovelSpansData(NovelSpansType.normal, segment));
              justEmittedBlock = false;
            }
            if (p < parts.length - 1) {
              flushLine(emitBlankIfEmpty: true);
            }
          }
      }
    }
    flushLine(emitBlankIfEmpty: false);

    _cachedScrollSpansSource = spans;
    _cachedScrollSpansLength = spans.length;
    _cachedScrollBlocks = blocks;
    return blocks;
  }

  void _jumpScrollToPixivPage(BuildContext context, int pageNumber) {
    final rawText = _novelStore.novelTextResponse?.text ?? '';
    final controller = _controller;
    if (rawText.isEmpty ||
        controller == null ||
        !controller.hasClients ||
        !controller.position.hasContentDimensions) {
      return;
    }
    final maxExtent = controller.position.maxScrollExtent;
    if (maxExtent <= 0) return;
    final targetChar = charOffsetForPixivMarkerPage(rawText, pageNumber);
    final fraction = (targetChar / rawText.length).clamp(0.0, 1.0);
    final targetOffset = (fraction * maxExtent).clamp(0.0, maxExtent);
    final instant =
        userSetting.isEInkMode ||
        userSetting.disableAnimations ||
        _settings.isEInkMode ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (instant) {
      controller.jumpTo(targetOffset);
    } else {
      controller.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _buildBody(
    BuildContext context,
    NovelReaderPalette palette,
    TextStyle textStyle,
  ) {
    final nav = _novelStore.novelTextResponse?.seriesNavigation;
    final hasSeriesNav = nav?.prevNovel != null || nav?.nextNovel != null;
    final blocks = _resolveScrollBlocks(_novelStore.spans);

    return LayoutBuilder(
      builder: (layoutContext, constraints) {
        final newWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(layoutContext).width;
        if (_lastScrollViewportWidth == null) {
          _lastScrollViewportWidth = newWidth;
        } else if ((newWidth - _lastScrollViewportWidth!).abs() > 24.0) {
          _lastScrollViewportWidth = newWidth;
          final ctrl = _controller;
          if (_pendingScrollFraction == null &&
              ctrl != null &&
              ctrl.hasClients &&
              ctrl.position.hasContentDimensions &&
              ctrl.position.maxScrollExtent > 0) {
            _pendingResizeScrollFraction ??=
                (ctrl.offset / ctrl.position.maxScrollExtent).clamp(0.0, 1.0);
            if (!_scrollResizeRestoreScheduled) {
              _scrollResizeRestoreScheduled = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _scrollResizeRestoreScheduled = false;
                final fraction = _pendingResizeScrollFraction;
                _pendingResizeScrollFraction = null;
                if (!mounted ||
                    fraction == null ||
                    _settings.readingMode != NovelReadingMode.scroll) {
                  return;
                }
                final c = _controller;
                if (c != null &&
                    c.hasClients &&
                    c.position.hasContentDimensions &&
                    c.position.maxScrollExtent > 0) {
                  final targetOffset = (fraction * c.position.maxScrollExtent)
                      .clamp(0.0, c.position.maxScrollExtent);
                  c.jumpTo(targetOffset);
                  _localOffset = targetOffset;
                }
              });
            }
          }
        }

        return SelectionArea(
          onSelectionChanged: (value) {
            _selectedText = value?.plainText ?? '';
          },
          contextMenuBuilder: (selContext, editableTextState) {
            return _buildSelectionMenu(editableTextState, selContext);
          },
          child: ListView.builder(
            padding: EdgeInsets.zero,
            controller: _controller,
            itemCount: 3 + blocks.length + (hasSeriesNav ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _wrapScrollReadingWidth(_buildHeader(context, palette));
              }
              return _ScrollBodyFadeIn(
                animate:
                    _revealScrollBodyOnMount &&
                    !Md3MotionPolicy.isInstant(context) &&
                    !Md3MotionPolicy.isReduced(context),
                child: _buildScrollItem(
                  context,
                  index,
                  blocks,
                  palette,
                  textStyle,
                  hasSeriesNav,
                  nav,
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildScrollItem(
    BuildContext context,
    int index,
    List<_ScrollContentBlock> blocks,
    NovelReaderPalette palette,
    TextStyle textStyle,
    bool hasSeriesNav,
    SeriesNavigation? nav,
  ) {
              final blockEnd = blocks.length;
              if (index <= blockEnd) {
                final block = blocks[index - 1];
                final blockChild = _wrapScrollReadingWidth(
                  _buildScrollBlock(context, block, palette, textStyle),
                );
                if (block is _ScrollImageBlock) {
                  return blockChild;
                }
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) {
                    _hadSelectionAtScrollTapDown = _selectedText.isNotEmpty;
                  },
                  onTap: () {
                    if (_hadSelectionAtScrollTapDown ||
                        _selectedText.isNotEmpty) {
                      _hadSelectionAtScrollTapDown = false;
                      return;
                    }
                    setState(() {
                      _hudVisible = !_hudVisible;
                    });
                  },
                  child: blockChild,
                );
              }
              final footerIndex = index - blockEnd - 1;
              if (hasSeriesNav && footerIndex == 0) {
                return _wrapScrollReadingWidth(
                  _buildSeriesNavigationFooter(context, palette, nav!),
                );
              }
              final commentOffset = hasSeriesNav ? 1 : 0;
              if (footerIndex == commentOffset) {
                return _wrapScrollReadingWidth(_buildCommentButton(context));
              }
              return SizedBox(height: 24 + MediaQuery.of(context).padding.bottom);
  }

  AppBar _buildAppbar(BuildContext context, NovelReaderPalette palette) {
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final isCompactWidth = MediaQuery.sizeOf(context).width < 480.0;
    final actionDensity = isCompactWidth ? VisualDensity.compact : null;
    final novelTitle =
        _novelStore.novel?.title ?? _novelStore.novelTextResponse?.title ?? '';
    final isMarked =
        _novelStore.positionBooked || _novelStore.cloudMarkerPage != null;
    final bookmarkTooltip = isMarked
        ? (l10n?.novel_reader_remove_bookmark_position ??
              'Remove reading bookmark')
        : (l10n?.novel_reader_bookmark_position ?? 'Bookmark reading position');
    final seriesNav = _novelStore.novelTextResponse?.seriesNavigation;
    final prevChapter = seriesNav?.prevNovel;
    final nextChapter = seriesNav?.nextNovel;
    final hasSeriesActions =
        !isCompactWidth && (prevChapter != null || nextChapter != null);
    return AppBar(
      elevation: 0.0,
      scrolledUnderElevation: 0.0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: palette.background,
      foregroundColor: palette.foreground,
      systemOverlayStyle: palette.systemOverlayStyle,
      titleSpacing: isCompactWidth ? 0 : null,
      leading: IconButton(
        icon: Icon(Icons.arrow_back, color: palette.foreground),
        onPressed: () {
          Navigator.of(context).pop();
        },
      ),
      title: _showScrollAppBarTitle
          ? Text(
              novelTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (textTheme.titleMedium ?? const TextStyle(fontSize: 16))
                  .copyWith(color: palette.foreground),
            )
          : null,
      actions: <Widget>[
        // Group 1: Collection (Heart) & Reading Bookmark (Ribbon)
        NovelBookmarkButton(
          novel: _novelStore.novel!,
          animate: !(_settings.isEInkMode || userSetting.isEInkMode),
        ),
        IconButton(
          visualDensity: actionDensity,
          tooltip: bookmarkTooltip,
          onPressed: () => _toggleBookPosition(context),
          icon: Icon(
            isMarked ? Icons.bookmark : Icons.bookmark_border,
          ),
          color: isMarked ? palette.accent : palette.mutedForeground,
        ),
        // Group 2: Series Chapters (when available on wider screens)
        if (hasSeriesActions) ...[
          _buildAppBarGroupDivider(palette),
          if (prevChapter != null)
            IconButton(
              visualDensity: actionDensity,
              tooltip: prevChapter.title ?? (l10n?.pre ?? 'Previous'),
              icon: Icon(
                Icons.skip_previous_outlined,
                color: prevChapter.viewable
                    ? palette.foreground
                    : palette.mutedForeground.withValues(alpha: 0.4),
              ),
              onPressed: prevChapter.viewable
                  ? () => _openChapter(context, prevChapter)
                  : null,
            ),
          if (nextChapter != null)
            IconButton(
              visualDensity: actionDensity,
              tooltip: nextChapter.title ?? (l10n?.next ?? 'Next'),
              icon: Icon(
                Icons.skip_next_outlined,
                color: nextChapter.viewable
                    ? palette.foreground
                    : palette.mutedForeground.withValues(alpha: 0.4),
              ),
              onPressed: nextChapter.viewable
                  ? () => _openChapter(context, nextChapter)
                  : null,
            ),
        ],
        if (!isCompactWidth) _buildAppBarGroupDivider(palette),
        // Group 3: Reading Mode & Typography/Layout Settings
        IconButton(
          visualDensity: actionDensity,
          tooltip: l10n?.novel_reader_paged_mode ?? 'Paged mode',
          icon: Icon(Icons.auto_stories_outlined, color: palette.foreground),
          onPressed: () => _toggleReadingMode(context),
        ),
        IconButton(
          visualDensity: actionDensity,
          tooltip: l10n?.setting ?? 'Settings',
          icon: Icon(Icons.text_fields_rounded, color: palette.foreground),
          onPressed: () => _showSettings(context),
        ),
        Builder(
          builder: (buttonContext) {
            return IconButton(
              visualDensity: actionDensity,
              icon: Icon(Icons.more_vert, color: palette.foreground),
              onPressed: () {
                _showMessage(buttonContext);
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildScrollBlock(
    BuildContext context,
    _ScrollContentBlock block,
    NovelReaderPalette palette,
    TextStyle textStyle,
  ) {
    final tokens = AppTokens.of(context);
    return switch (block) {
      _ScrollBlankLineBlock() => SizedBox(
        height: (textStyle.fontSize ?? 16.0) * (textStyle.height ?? 1.7) * 0.65,
      ),
      _ScrollNewPageBlock() => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spacingLg,
          vertical: tokens.spacingMd,
        ),
        child: Divider(height: 1, color: palette.divider),
      ),
      _ScrollChapterBlock() => () {
        final baseTitle = Theme.of(context).textTheme.titleMedium ?? textStyle;
        final headingSize = max(
          baseTitle.fontSize ?? 16.0,
          (textStyle.fontSize ?? 16.0) * 1.25,
        );
        final chapterStyle = baseTitle.copyWith(
          fontSize: headingSize,
          fontWeight: FontWeight.w700,
          height: 1.35,
          fontFamily: textStyle.fontFamily,
          color: palette.foreground,
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spacingLg,
            tokens.spacingLg,
            tokens.spacingLg,
            tokens.spacingSm,
          ),
          child: Text(
            block.title,
            style: chapterStyle,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToLastDescent: true,
            ),
          ),
        );
      }(),
      _ScrollImageBlock() => Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spacingLg,
          vertical: tokens.spacingSm,
        ),
        child: Center(
          child: Text.rich(
            novelSpansGenerator.novelSpansDatatoInlineSpan(context, block.span),
            style: textStyle,
          ),
        ),
      ),
      _ScrollParagraphBlock() => Padding(
        padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
        child: _ScrollParagraphText(
          spans: block.spans,
          textStyle: textStyle,
          accentColor: palette.accent,
          onJumpToPixivPage: (pageNumber) =>
              _jumpScrollToPixivPage(context, pageNumber),
        ),
      ),
    };
  }

  Widget _buildSeriesNavigationFooter(
    BuildContext context,
    NovelReaderPalette palette,
    SeriesNavigation nav,
  ) {
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final isEInk = _settings.isEInkMode || userSetting.isEInkMode;
    final nextNovel = nav.nextNovel;
    final prevNovel = nav.prevNovel;
    final Color ctaFg = isEInk
        ? palette.background
        : (ThemeData.estimateBrightnessForColor(palette.accent) ==
                  Brightness.dark
              ? Colors.white
              : Colors.black);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingXl,
        tokens.spacingLg,
        tokens.spacingSm,
      ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: palette.cardSurface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: BorderSide(
            color: palette.divider,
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
                        _openChapter(context, nextNovel);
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
                          color: palette.accent,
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
                          color: palette.foreground,
                        ),
                      ),
                      if (nextNovel.viewable) ...[
                        SizedBox(height: tokens.spacingMd),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: ctaFg,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  tokens.radiusFull,
                                ),
                              ),
                            ),
                            onPressed: () {
                              HapticUtil.selectionClick();
                              _openChapter(context, nextNovel);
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
              Divider(height: 1, color: palette.divider),
            if (prevNovel != null)
              _buildChapterTile(
                context,
                label: _readerPrevLabel(l10n),
                chapter: prevNovel,
                icon: Icons.arrow_back_outlined,
                palette: palette,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChapterTile(
    BuildContext context, {
    required String label,
    required PrevNovel chapter,
    required IconData icon,
    required NovelReaderPalette palette,
  }) {
    return ListTile(
      leading: Icon(icon, color: palette.accent),
      title: Text(
        chapter.title ?? chapter.contentOrder,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.foreground),
      ),
      subtitle: Text(label, style: TextStyle(color: palette.mutedForeground)),
      enabled: chapter.viewable,
      onTap: chapter.viewable ? () => _openChapter(context, chapter) : null,
    );
  }

  Widget _buildCommentButton(BuildContext context) {
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: tokens.spacingLg,
        horizontal: tokens.spacingLg,
      ),
      child: Center(
        child: FilledButton.tonalIcon(
          onPressed: () {
            Leader.push(
              context,
              CommentPage(id: _novelStore.id, type: CommentArtWorkType.NOVEL),
              icon: const Icon(Icons.comment_outlined),
              title: Text(l10n?.view_comment ?? 'Comments'),
            );
          },
          icon: const Icon(Icons.comment_outlined, size: 18),
          label: Text(
            '${l10n?.view_comment ?? 'Comments'} (${_novelStore.novel?.totalComments ?? 0})',
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, NovelReaderPalette palette) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final novel = _novelStore.novel!;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingMd,
        tokens.spacingLg,
        tokens.spacingLg,
      ),
      child: Column(
        children: [
          Center(
            child: buildNovelReaderCover(
              context,
              coverUrl: novel.imageUrls.medium,
              height: novelReaderCoverHeight(),
              fade: !(_settings.isEInkMode || userSetting.isEInkMode),
              heroTag: widget.coverHeroTag,
              showFrame: _routeSettled,
            ),
          ),
          SizedBox(height: tokens.spacingMd),
          Text(
            novel.title,
            textAlign: TextAlign.center,
            style:
                (textTheme.titleLarge ??
                        const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ))
                    .copyWith(color: palette.foreground),
          ),
          SizedBox(height: tokens.spacingXs),
          () {
            final String authorHeroTag =
                'user_avatar_reader_scroll_${novel.user.id}_${identityHashCode(this)}';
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
                                .copyWith(color: palette.accent),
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
              backgroundColor: palette.cardSurface,
              side: BorderSide(color: palette.divider),
              avatar: Icon(
                Icons.auto_stories_outlined,
                size: 16,
                color: palette.accent,
              ),
              label: Text(
                novel.series.title ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.foreground),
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
          _buildNumItem(context, novel, palette),
          SizedBox(height: tokens.spacingXs),
          Text(
            _formatLocalNovelDate(novel.createDate),
            style: (textTheme.labelSmall ?? const TextStyle(fontSize: 11))
                .copyWith(color: palette.mutedForeground),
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
                        (textTheme.labelSmall ?? const TextStyle(fontSize: 11))
                            .copyWith(
                              color: userSetting.isEInkMode
                                  ? theme.colorScheme.onSurface
                                  : tokens.aiBadge,
                              fontWeight: FontWeight.w600,
                            ),
                  ),
                ),
              for (final f in novel.tags) buildRow(context, f, palette),
            ],
          ),
          if (novel.caption.trim().isNotEmpty) ...[
            SizedBox(height: tokens.spacingMd),
            Card(
              elevation: 0,
              margin: EdgeInsets.zero,
              color: palette.cardSurface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
                side: (_settings.isEInkMode || userSetting.isEInkMode)
                    ? BorderSide(color: palette.divider)
                    : BorderSide.none,
              ),
              child: Padding(
                padding: EdgeInsets.all(tokens.spacingMd),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: palette.foreground),
                  child: SelectableHtml(data: novel.caption),
                ),
              ),
            ),
          ],
          SizedBox(height: tokens.spacingSm),
          TextButton.icon(
            onPressed: () {
              Leader.push(
                context,
                CommentPage(id: _novelStore.id, type: CommentArtWorkType.NOVEL),
                icon: const Icon(Icons.comment_outlined),
                title: Text(l10n?.view_comment ?? 'Comments'),
              );
            },
            icon: Icon(
              Icons.comment_outlined,
              size: 18,
              color: palette.accent,
            ),
            label: Text(
              '${l10n?.view_comment ?? 'Comments'} (${novel.totalComments})',
              style: TextStyle(color: palette.accent),
            ),
          ),
          Divider(height: tokens.spacingXl, color: palette.divider),
        ],
      ),
    );
  }

  AdaptiveTextSelectionToolbar _buildSelectionMenu(
    SelectableRegionState editableTextState,
    BuildContext context,
  ) {
    final List<ContextMenuButtonItem> buttonItems =
        editableTextState.contextMenuButtonItems;
    final l10n = AppLocalizations.of(context);
    if (supportTranslate) {
      buttonItems.insert(
        buttonItems.length,
        ContextMenuButtonItem(
          label: l10n?.translate ?? 'Translate',
          onPressed: () async {
            final selectionText = _selectedText;
            if (Platform.isIOS) {
              final box = context.findRenderObject() as RenderBox?;
              final pos = box != null
                  ? box.localToGlobal(Offset.zero) & box.size
                  : null;
              SharePlus.instance.share(
                ShareParams(text: selectionText, sharePositionOrigin: pos),
              );
              return;
            }
            await SupportorPlugin.start(selectionText);
            ContextMenuController.removeAny();
          },
        ),
      );
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editableTextState.contextMenuAnchors,
      buttonItems: buttonItems,
    );
  }

  Future<void> _showSettings(BuildContext context) async {
    await showNovelSettingsSheet(
      hostContext: context,
      initialSettings: _settings,
      onSettingsChanged: (next) {
        if (!mounted) return;
        _applySettings(context, next);
      },
    );
  }

  Future<void> _showChapters(BuildContext context) async {
    final pagination = _latestPagination;
    if (pagination == null) return;
    await showNovelChaptersSheet(
      hostContext: context,
      pagination: pagination,
      currentPageIndex: _focusedPageIndex,
      onSelectPage: _jumpToPage,
      seriesNavigation: _novelStore.novelTextResponse?.seriesNavigation,
      onOpenChapter: (chapter) => _openChapter(context, chapter),
      isEInk: _settings.isEInkMode || userSetting.isEInkMode,
    );
  }

  Future<void> _longPressTag(BuildContext hostContext, Tag f) async {
    final l10n = AppLocalizations.of(hostContext);
    final cancelLabel = l10n?.cancel ?? 'Cancel';
    final banLabel = l10n?.ban ?? 'Mute';
    final copyLabel = l10n?.copy ?? 'Copy';
    final copiedLabel = l10n?.copied_to_clipboard ?? 'Copied';

    final navContext = Navigator.of(hostContext).context;
    final navHasMaterialL10n =
        Localizations.of<MaterialLocalizations>(
          navContext,
          MaterialLocalizations,
        ) !=
        null;

    Widget buildChoiceAlertDialog(BuildContext innerContext) {
      final colorScheme = Theme.of(innerContext).colorScheme;
      final tokens = AppTokens.of(innerContext);
      return AlertDialog(
        title: Text(f.name),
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

    final int? chosen;
    if (navHasMaterialL10n) {
      chosen = await showDialog<int>(
        context: hostContext,
        builder: (dialogContext) => ensureMaterialViewerContext(
          dialogContext,
          Builder(builder: buildChoiceAlertDialog),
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
          Center(child: Builder(builder: buildChoiceAlertDialog)),
          hintContext: hostContext,
        ),
      );
    }

    if (!hostContext.mounted) return;
    switch (chosen) {
      case 0:
        await muteStore.insertBanTag(
          BanTagPersist(name: f.name, translateName: f.translatedName ?? ''),
        );
        break;
      case 2:
        await Clipboard.setData(ClipboardData(text: f.name));
        AppFeedback.showMessage(
          copiedLabel,
          context: hostContext.mounted ? hostContext : null,
          duration: const Duration(seconds: 1),
        );
        break;
    }
  }

  Widget buildRow(
    BuildContext context,
    Tag f,
    NovelReaderPalette palette,
  ) {
    final tokens = AppTokens.of(context);
    final labelStyle =
        (Theme.of(context).textTheme.labelSmall ??
                const TextStyle(fontSize: 12))
            .copyWith(color: palette.accent);

    return GestureDetector(
      onLongPress: () => _longPressTag(context, f),
      onTap: () {
        Leader.push(
          context,
          NovelResultPage(
            word: f.name,
            translatedName: f.translatedName ?? '',
          ),
          icon: const Icon(Icons.tag),
          title: Text('#${f.name}'),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.cardSurface,
          borderRadius: BorderRadius.circular(tokens.radiusFull),
          border: Border.all(color: palette.divider),
        ),
        child: RichText(
          text: TextSpan(
            text: '#${f.name}',
            style: labelStyle,
            children: [
              if (f.translatedName != null && f.translatedName!.isNotEmpty)
                TextSpan(
                  text: ' ${f.translatedName}',
                  style: labelStyle.copyWith(color: palette.mutedForeground),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumItem(
    BuildContext context,
    Novel novel,
    NovelReaderPalette palette,
  ) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final labelStyle = (textTheme.bodySmall ?? const TextStyle(fontSize: 12))
        .copyWith(color: palette.mutedForeground);
    final valueStyle = labelStyle.copyWith(
      color: palette.accent,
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
              color: palette.mutedForeground,
            ),
            const SizedBox(width: 4),
            Text('${l10n?.total_bookmark ?? 'Likes'} ', style: labelStyle),
            Text('${novel.totalBookmarks}', style: valueStyle),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.visibility_outlined,
              size: 13,
              color: palette.mutedForeground,
            ),
            const SizedBox(width: 4),
            Text('${l10n?.total_view ?? 'Views'} ', style: labelStyle),
            Text('${novel.totalView}', style: valueStyle),
          ],
        ),
      ],
    );
  }

  Future<void> _showMessage(BuildContext context) async {
    final novel = _novelStore.novel;
    if (novel == null) return;
    await showNovelMoreSheet(
      hostContext: context,
      novelId: widget.id,
      novel: novel,
      seriesNavigation: _novelStore.novelTextResponse?.seriesNavigation,
      positionBooked:
          _novelStore.positionBooked || _novelStore.cloudMarkerPage != null,
      markerPage: _novelStore.cloudMarkerPage,
      onToggleBookPosition: () => _toggleBookPosition(context),
      onOpenSettings: () => _showSettings(context),
      onExport: _export,
      onOpenChapter: (chapter) => _openChapter(context, chapter),
      readingMode: _settings.readingMode,
      onToggleReadingMode: () => _toggleReadingMode(context),
      isEInk: _settings.isEInkMode || userSetting.isEInkMode,
    );
  }

  Future<void> _export() async {
    if (_novelStore.novelTextResponse == null || _novelStore.novel == null) {
      return;
    }
    final l10n = mounted ? AppLocalizations.of(context) : null;
    if (Platform.isAndroid) {
      final data = _novelStore.novelTextResponse!.text;
      final uri = await SAFPlugin.createFile(
        '${_novelStore.novel!.title.trim().toLegal()}.txt',
        'application/txt',
      );
      if (uri == null) return;
      await SAFPlugin.writeUri(uri, utf8.encode(data));
      AppFeedback.showMessage(
        l10n?.novel_export_success ?? 'Export succeeded',
        context: mounted ? context : null,
      );
    } else if (Platform.isIOS) {
      final path = await getApplicationDocumentsDirectory();
      final dirPath = Path.join(path.path, 'novel_export');
      final dir = Directory(dirPath);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final allPath = Path.join(dirPath, 'All');
      final allDir = Directory(allPath);
      if (!allDir.existsSync()) {
        allDir.createSync(recursive: true);
      }
      final novelDirPath = Path.join(
        dirPath,
        _novelStore.novel!.title.trim().toLegal(),
      );
      final novelDir = Directory(novelDirPath);
      if (!novelDir.existsSync()) {
        novelDir.createSync(recursive: true);
      }
      final fileInAllPath = Path.join(
        allPath,
        '${_novelStore.novel!.title.trim().toLegal()}.txt',
      );
      final filePath = Path.join(novelDirPath, '${_novelStore.novel!.id}.txt');
      final resultFile = File(filePath);
      final data = _novelStore.novelTextResponse!.text;
      resultFile.writeAsStringSync(data);
      File(fileInAllPath).writeAsStringSync(data);
      LPrinter.d('path: $filePath');
      AppFeedback.showMessage(
        l10n?.novel_export_saved_to(filePath) ?? 'Exported to $filePath',
        context: mounted ? context : null,
      );
    }
  }
}

/// One-shot fade-in for scroll-mode body items that replace the cover
/// skeleton. The wrapper is always present (invariant tree); [animate] is only
/// read at mount so items built later while scrolling appear instantly.
class _ScrollBodyFadeIn extends StatefulWidget {
  const _ScrollBodyFadeIn({required this.animate, required this.child});

  final bool animate;
  final Widget child;

  @override
  State<_ScrollBodyFadeIn> createState() => _ScrollBodyFadeInState();
}

class _ScrollBodyFadeInState extends State<_ScrollBodyFadeIn>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double> _opacity = kAlwaysCompleteAnimation;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      final controller = AnimationController(
        vsync: this,
        duration: AppMotion.medium1,
      )..forward();
      _controller = controller;
      _opacity = controller.drive(
        CurveTween(curve: AppMotion.emphasizedDecelerate),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}

sealed class _ScrollContentBlock {
  const _ScrollContentBlock();
}

class _ScrollParagraphBlock extends _ScrollContentBlock {
  const _ScrollParagraphBlock(this.spans);

  final List<NovelSpansData> spans;
}

class _ScrollBlankLineBlock extends _ScrollContentBlock {
  const _ScrollBlankLineBlock();
}

class _ScrollChapterBlock extends _ScrollContentBlock {
  const _ScrollChapterBlock(this.title);

  final String title;
}

class _ScrollNewPageBlock extends _ScrollContentBlock {
  const _ScrollNewPageBlock();
}

class _ScrollImageBlock extends _ScrollContentBlock {
  const _ScrollImageBlock(this.span);

  final NovelSpansData span;
}

class _ScrollParagraphText extends StatefulWidget {
  const _ScrollParagraphText({
    required this.spans,
    required this.textStyle,
    required this.accentColor,
    required this.onJumpToPixivPage,
  });

  final List<NovelSpansData> spans;
  final TextStyle textStyle;
  final Color accentColor;
  final ValueChanged<int> onJumpToPixivPage;

  @override
  State<_ScrollParagraphText> createState() => _ScrollParagraphTextState();
}

class _ScrollParagraphTextState extends State<_ScrollParagraphText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    _rebuildRecognizers();
  }

  @override
  void didUpdateWidget(covariant _ScrollParagraphText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.spans, widget.spans)) {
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

  void _rebuildRecognizers() {
    for (final span in widget.spans) {
      if (span.type == NovelSpansType.jumpUri) {
        final targetUrl = span is JumpUriSpanData ? span.url : span.text;
        _recognizers.add(
          TapGestureRecognizer()
            ..onTap = () {
              NovelSpansGenerator.openJumpUriDialog(context, targetUrl);
            },
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasTokens = theme.extension<AppTokens>() != null;
    final colorScheme = theme.colorScheme;
    final children = <InlineSpan>[];
    var recognizerIndex = 0;

    for (final span in widget.spans) {
      if (span is JumpPageSpanData) {
        final chipBg = userSetting.isEInkMode
            ? colorScheme.surfaceContainerLow
            : (hasTokens
                  ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                  : const Color(0xFFEADDFF));
        final chipFg = userSetting.isEInkMode
            ? colorScheme.onSurface
            : widget.accentColor;
        final borderColor = userSetting.isEInkMode
            ? colorScheme.outline
            : chipFg.withValues(alpha: 0.35);
        children.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: GestureDetector(
                onTap: () => widget.onJumpToPixivPage(span.pageNumber),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  child: Text(
                    span.text,
                    style: TextStyle(
                      color: chipFg,
                      fontSize: max(12.0, (widget.textStyle.fontSize ?? 16.0) * 0.82),
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      } else if (span.type == NovelSpansType.jumpUri) {
        final displayText = span is JumpUriSpanData
            ? span.displayText
            : span.text;
        final recognizer = _recognizers[recognizerIndex++];
        children.add(
          TextSpan(
            text: displayText,
            style: TextStyle(
              color: widget.accentColor,
              decoration: TextDecoration.underline,
            ),
            recognizer: recognizer,
          ),
        );
      } else {
        children.add(TextSpan(text: span.text));
      }
    }

    return Text.rich(
      TextSpan(style: widget.textStyle, children: children),
      textHeightBehavior: const TextHeightBehavior(
        applyHeightToLastDescent: true,
      ),
    );
  }
}
