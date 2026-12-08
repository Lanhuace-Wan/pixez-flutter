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

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';

/// Callbacks exposed by [NovelPageTurnContainer] to descendant page panes so
/// inner wrappers (such as [SelectionArea] children) can forward tap-zone and
/// horizontal-drag gestures without being shadowed by [SelectableRegion]'s
/// eager touch horizontal-drag recognizer on Android.
class NovelPageTurnGestureBridge {
  const NovelPageTurnGestureBridge({
    required this.onTapUp,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
    this.onHorizontalDragCancel,
  });

  final GestureTapUpCallback onTapUp;
  final GestureDragStartCallback? onHorizontalDragStart;
  final GestureDragUpdateCallback? onHorizontalDragUpdate;
  final GestureDragEndCallback? onHorizontalDragEnd;
  final GestureDragCancelCallback? onHorizontalDragCancel;
}

class _NovelPageTurnScope extends InheritedWidget {
  const _NovelPageTurnScope({
    required this.bridge,
    required super.child,
  });

  final NovelPageTurnGestureBridge bridge;

  static NovelPageTurnGestureBridge? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_NovelPageTurnScope>()
        ?.bridge;
  }

  @override
  bool updateShouldNotify(_NovelPageTurnScope oldWidget) {
    return oldWidget.bridge.onTapUp != bridge.onTapUp ||
        oldWidget.bridge.onHorizontalDragStart != bridge.onHorizontalDragStart ||
        oldWidget.bridge.onHorizontalDragUpdate !=
            bridge.onHorizontalDragUpdate ||
        oldWidget.bridge.onHorizontalDragEnd != bridge.onHorizontalDragEnd ||
        oldWidget.bridge.onHorizontalDragCancel !=
            bridge.onHorizontalDragCancel;
  }
}

/// Pure geometric snapshot of a flexible paper sheet anchored at the center
/// book spine (`spineX`) during a two-page spread page turn.
class SpineBookCurlGeometry {
  const SpineBookCurlGeometry({
    required this.spineX,
    required this.tipCenter,
    required this.foldCenter,
    required this.tipTop,
    required this.tipMid,
    required this.tipBottom,
    required this.foldTop,
    required this.foldMid,
    required this.foldBottom,
    required this.turningNext,
    required this.progress,
  });

  final double spineX;
  final double tipCenter;
  final double foldCenter;
  final double tipTop;
  final double tipMid;
  final double tipBottom;
  final double foldTop;
  final double foldMid;
  final double foldBottom;
  final bool turningNext;
  final double progress;

  double get flapMinX => turningNext
      ? min(tipTop, min(tipMid, tipBottom))
      : min(foldTop, min(foldMid, foldBottom));

  double get flapMaxX => turningNext
      ? max(foldTop, max(foldMid, foldBottom))
      : max(tipTop, max(tipMid, tipBottom));

  double get flapWidth => max(0.0, flapMaxX - flapMinX);
}

/// Computes flexible-paper curl coordinates anchored at [spineX] for a
/// two-page open book spread.
///
/// - When [turningNext] is `true`, the right leaf `[spineX, w]` peels from the
///   right outer edge (`w`) across the center spine (`spineX`) and settles flat
///   onto the left half `[0, spineX]`, revealing `nextRight` underneath and
///   showing `nextLeft` on the flexible curled backface.
/// - When [turningNext] is `false`, the left leaf `[0, spineX]` mirrors the
///   exact motion from `0` across `spineX` onto `[spineX, w]`.
SpineBookCurlGeometry computeSpineBookCurlGeometry(
  Size size, {
  required double spineX,
  required double progress,
  required bool turningNext,
  required double tilt,
}) {
  final w = max(2.0, size.width);
  final h = max(1.0, size.height);
  final s = spineX.clamp(1.0, w - 1.0);
  final leftW = s;
  final rightW = w - s;
  final p = progress.clamp(0.0, 1.0);
  final arch = sin(p * pi);
  final t = tilt.clamp(-1.0, 1.0);
  final tipSkew = t * min(44.0, h * 0.08) * arch;
  final foldSkew = t * min(20.0, h * 0.04) * arch;

  if (turningNext) {
    final tipCenter = w * (1.0 - p);
    final rawFold = s + rightW * pow(1.0 - p, 1.35).toDouble();
    final foldCenter = max(tipCenter, rawFold).clamp(s, w);
    final belly = min(18.0, rightW * 0.045) * arch;

    final tipTop = (tipCenter + tipSkew).clamp(0.0, foldCenter).toDouble();
    final tipBottom = (tipCenter - tipSkew).clamp(0.0, foldCenter).toDouble();
    final foldTop = (foldCenter + foldSkew).clamp(max(s, tipTop), w).toDouble();
    final foldBottom = (foldCenter - foldSkew)
        .clamp(max(s, tipBottom), w)
        .toDouble();
    final tipMid = ((tipTop + tipBottom) * 0.5 + belly * 0.6)
        .clamp(0.0, foldCenter)
        .toDouble();
    final foldMid = ((foldTop + foldBottom) * 0.5 + belly)
        .clamp(max(s, tipMid), w)
        .toDouble();

    return SpineBookCurlGeometry(
      spineX: s,
      tipCenter: tipCenter,
      foldCenter: foldCenter,
      tipTop: tipTop,
      tipMid: tipMid,
      tipBottom: tipBottom,
      foldTop: foldTop,
      foldMid: foldMid,
      foldBottom: foldBottom,
      turningNext: true,
      progress: p,
    );
  }

  final tipCenter = w * p;
  final rawFold = s - leftW * pow(1.0 - p, 1.35).toDouble();
  final foldCenter = min(tipCenter, rawFold).clamp(0.0, s);
  final belly = min(18.0, leftW * 0.045) * arch;

  final tipTop = (tipCenter - tipSkew).clamp(foldCenter, w).toDouble();
  final tipBottom = (tipCenter + tipSkew).clamp(foldCenter, w).toDouble();
  final foldTop = (foldCenter - foldSkew).clamp(0.0, min(s, tipTop)).toDouble();
  final foldBottom = (foldCenter + foldSkew)
      .clamp(0.0, min(s, tipBottom))
      .toDouble();
  final tipMid = ((tipTop + tipBottom) * 0.5 - belly * 0.6)
      .clamp(foldCenter, w)
      .toDouble();
  final foldMid = ((foldTop + foldBottom) * 0.5 - belly)
      .clamp(0.0, min(s, tipMid))
      .toDouble();

  return SpineBookCurlGeometry(
    spineX: s,
    tipCenter: tipCenter,
    foldCenter: foldCenter,
    tipTop: tipTop,
    tipMid: tipMid,
    tipBottom: tipBottom,
    foldTop: foldTop,
    foldMid: foldMid,
    foldBottom: foldBottom,
    turningNext: false,
    progress: p,
  );
}

/// Interactive page-turn container supporting realistic flexible-paper curl
/// (including center-spine physical-book curl on two-page foldable spreads),
/// horizontal slide (`PageView`), and zero-duration e-ink instant swap.
class NovelPageTurnContainer extends StatefulWidget {
  const NovelPageTurnContainer({
    super.key,
    required this.currentIndex,
    required this.totalCount,
    required this.step,
    required this.transitionMode,
    required this.paperColor,
    required this.backfaceColor,
    required this.shadowColor,
    required this.pageBuilder,
    required this.onPageChanged,
    this.spreadLeafBuilder,
    this.spineOffsetX,
    this.onCenterTap,
    this.onReachedEndPastLast,
    this.canDrag = true,
    this.allowTapZoneTurn = true,
    this.canTapTurnPage,
    this.canTapTurnSide,
    this.paginationRevision = 0,
  });

  final int currentIndex;
  final int totalCount;
  final int step;
  final NovelPageTransitionMode transitionMode;
  final Color paperColor;
  final Color backfaceColor;
  final Color shadowColor;
  final Widget Function(BuildContext context, int pageIndex) pageBuilder;
  final Widget Function(
    BuildContext context,
    int pageIndex, {
    required bool isLeftLeaf,
  })?
  spreadLeafBuilder;
  final double? spineOffsetX;
  final ValueChanged<int> onPageChanged;
  final VoidCallback? onCenterTap;
  final VoidCallback? onReachedEndPastLast;
  final bool canDrag;
  final bool allowTapZoneTurn;
  final bool Function(int pageIndex)? canTapTurnPage;
  final bool Function(int pageIndex, {required bool isNext})? canTapTurnSide;
  final int paginationRevision;

  static NovelPageTurnGestureBridge? gestureBridgeOf(BuildContext context) {
    return _NovelPageTurnScope.maybeOf(context);
  }

  @override
  State<NovelPageTurnContainer> createState() => _NovelPageTurnContainerState();
}

class _FoldablePageScrollPhysics extends PageScrollPhysics {
  const _FoldablePageScrollPhysics({super.parent});

  @override
  _FoldablePageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _FoldablePageScrollPhysics(parent: buildParent(ancestor));
  }

  // Lower fling velocity makes one-handed thumb flicks on wide unfolded
  // foldables commit reliably without requiring a 400dp+ drag across the screen.
  @override
  double get minFlingVelocity => 180.0;
}

class _NovelPageTurnContainerState extends State<NovelPageTurnContainer>
    with SingleTickerProviderStateMixin {
  static const Duration _curlDuration = Duration(milliseconds: 300);
  static const Duration _slideDuration = Duration(milliseconds: 240);

  late final AnimationController _curlController;
  PageController? _pageController;
  bool _isSyncingController = false;
  int _slideTopologyGeneration = 0;

  // Curl state
  bool _isDraggingCurl = false;
  int _curlDirection = 0; // 1 = next, -1 = prev, 0 = idle
  int? _curlTargetIndex;
  double _dragTilt = 0.0; // [-1.0, 1.0]
  double _curlStartX = 0.0;
  double _curlStartY = 0.0;
  double _lastDragDeltaX = 0.0;
  bool _pendingTurnCommit = false;

  // Slide bridge drag state
  Drag? _activeSlideDrag;
  bool _notifiedSlideEndOverscroll = false;

  // E-Ink drag tracking
  double _eInkDragDeltaX = 0.0;

  int get _effectiveStep => widget.step < 1 ? 1 : widget.step;

  int get _slotCount {
    if (widget.totalCount <= 0) return 0;
    return (widget.totalCount + _effectiveStep - 1) ~/ _effectiveStep;
  }

  int get _maxSlot => max(0, _slotCount - 1);

  int _slotForIndex(int index) {
    if (_slotCount == 0) return 0;
    return (index ~/ _effectiveStep).clamp(0, _maxSlot);
  }

  int _indexForSlot(int slot) {
    if (_slotCount == 0) return 0;
    return (slot.clamp(0, _maxSlot)) * _effectiveStep;
  }

  int get _currentSlot => _slotForIndex(widget.currentIndex);

  int get _clampedCurrentIndex => _indexForSlot(_currentSlot);

  bool get _usesCenterSpineCurl =>
      _effectiveStep > 1 && widget.spreadLeafBuilder != null;

  double _resolvedSpineX(Size viewportSize) {
    final custom = widget.spineOffsetX;
    if (custom != null && custom > 1.0 && custom < viewportSize.width - 1.0) {
      return custom;
    }
    return viewportSize.width * 0.5;
  }

  @override
  void initState() {
    super.initState();
    _curlController = AnimationController(
      vsync: this,
      duration: _curlDuration,
    );
    _curlController.addStatusListener(_handleCurlAnimationStatus);
    if (widget.transitionMode == NovelPageTransitionMode.slide) {
      _pageController = PageController(initialPage: _currentSlot);
    }
  }

  @override
  void didUpdateWidget(covariant NovelPageTurnContainer oldWidget) {
    super.didUpdateWidget(oldWidget);

    final modeChanged = oldWidget.transitionMode != widget.transitionMode;
    final pageTopologyChanged =
        oldWidget.totalCount != widget.totalCount ||
        oldWidget.step != widget.step ||
        oldWidget.paginationRevision != widget.paginationRevision;
    final topologyChanged =
        pageTopologyChanged ||
        oldWidget.currentIndex != widget.currentIndex ||
        modeChanged;

    if (topologyChanged) {
      _resetCurlState();
      if (pageTopologyChanged || modeChanged) {
        _cancelSlideBridgeDrag();
      }
    }

    if (widget.transitionMode == NovelPageTransitionMode.slide) {
      final targetSlot = _currentSlot;
      if (_pageController == null || modeChanged || pageTopologyChanged) {
        _cancelSlideBridgeDrag();
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetSlot);
        _slideTopologyGeneration++;
      } else if (_pageController!.hasClients) {
        // Never fight an in-flight bridge drag when PageView fires
        // onPageChanged mid-drag as the user crosses the 50% midpoint.
        if (_activeSlideDrag == null) {
          final currentControllerPage = _pageController!.page?.round();
          if (currentControllerPage != targetSlot) {
            _syncPageControllerTo(targetSlot);
          }
        }
      } else if (topologyChanged) {
        _cancelSlideBridgeDrag();
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetSlot);
        _slideTopologyGeneration++;
      }
    } else if (modeChanged && _pageController != null) {
      _cancelSlideBridgeDrag();
      _pageController!.dispose();
      _pageController = null;
    }
  }

  @override
  void dispose() {
    _curlController.removeStatusListener(_handleCurlAnimationStatus);
    _curlController.dispose();
    _cancelSlideBridgeDrag();
    _pageController?.dispose();
    super.dispose();
  }

  void _syncPageControllerTo(int targetSlot) {
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    _isSyncingController = true;
    try {
      controller.jumpToPage(targetSlot);
    } finally {
      _isSyncingController = false;
    }
  }

  void _resetCurlState() {
    if (_curlController.isAnimating) {
      _curlController.stop();
    }
    _curlController.value = 0.0;
    _isDraggingCurl = false;
    _curlDirection = 0;
    _curlTargetIndex = null;
    _dragTilt = 0.0;
    _pendingTurnCommit = false;
    _lastDragDeltaX = 0.0;
  }

  void _cancelSlideBridgeDrag() {
    _activeSlideDrag?.cancel();
    _activeSlideDrag = null;
  }

  void _handleCurlAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      final target = _curlTargetIndex;
      final shouldCommit = _pendingTurnCommit && target != null;
      if (mounted) {
        setState(() {
          _curlController.value = 0.0;
          _isDraggingCurl = false;
          _curlDirection = 0;
          _curlTargetIndex = null;
          _dragTilt = 0.0;
          _pendingTurnCommit = false;
        });
      }
      if (shouldCommit) {
        widget.onPageChanged(target);
      }
    } else if (status == AnimationStatus.dismissed && !_isDraggingCurl) {
      if (mounted && (_curlDirection != 0 || _curlTargetIndex != null)) {
        setState(() {
          _curlDirection = 0;
          _curlTargetIndex = null;
          _dragTilt = 0.0;
          _pendingTurnCommit = false;
        });
      }
    }
  }

  bool _canTurnAtSide({required bool isNext}) {
    if (!widget.allowTapZoneTurn) return false;
    final sideFn = widget.canTapTurnSide;
    final fn = widget.canTapTurnPage;
    if (sideFn == null && fn == null) return true;
    final targetCheckIndex = (_effectiveStep == 1 || !isNext)
        ? _clampedCurrentIndex
        : min(
            max(0, widget.totalCount - 1),
            _clampedCurrentIndex + _effectiveStep - 1,
          );
    if (sideFn != null) {
      return sideFn(targetCheckIndex, isNext: isNext);
    }
    return fn!(targetCheckIndex);
  }

  Offset _toContainerLocal(Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return globalPosition;
    return box.globalToLocal(globalPosition);
  }

  void _handleTapUp(TapUpDetails details, double viewportWidth) {
    if (viewportWidth <= 0 || widget.totalCount <= 0) return;
    final localDx = _toContainerLocal(details.globalPosition).dx;
    final fraction = (localDx / viewportWidth).clamp(0.0, 1.0);
    if (fraction < 0.30) {
      if (_canTurnAtSide(isNext: false)) {
        _goPrev();
      }
    } else if (fraction > 0.70) {
      if (_canTurnAtSide(isNext: true)) {
        _goNext();
      }
    } else {
      widget.onCenterTap?.call();
    }
  }

  void _goPrev() {
    if (_slotCount == 0) return;
    final currentSlot = _currentSlot;
    if (currentSlot <= 0) return;
    final targetSlot = currentSlot - 1;
    final targetIndex = _indexForSlot(targetSlot);
    _turnToSlot(targetSlot: targetSlot, targetIndex: targetIndex, direction: -1);
  }

  void _goNext() {
    if (_slotCount == 0) return;
    final currentSlot = _currentSlot;
    if (currentSlot >= _maxSlot) {
      widget.onReachedEndPastLast?.call();
      return;
    }
    final targetSlot = currentSlot + 1;
    final targetIndex = _indexForSlot(targetSlot);
    _turnToSlot(targetSlot: targetSlot, targetIndex: targetIndex, direction: 1);
  }

  void _turnToSlot({
    required int targetSlot,
    required int targetIndex,
    required int direction,
  }) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.transitionMode == NovelPageTransitionMode.eInk ||
        disableAnimations) {
      widget.onPageChanged(targetIndex);
      return;
    }

    switch (widget.transitionMode) {
      case NovelPageTransitionMode.eInk:
        widget.onPageChanged(targetIndex);
      case NovelPageTransitionMode.slide:
        final controller = _pageController;
        if (controller != null && controller.hasClients) {
          controller.animateToPage(
            targetSlot,
            duration: _slideDuration,
            curve: Curves.easeOutCubic,
          );
        } else {
          widget.onPageChanged(targetIndex);
        }
      case NovelPageTransitionMode.curl:
        if (_curlController.isAnimating) {
          final activeTarget = _pendingTurnCommit ? _curlTargetIndex : null;
          _resetCurlState();
          if (activeTarget != null && activeTarget != _clampedCurrentIndex) {
            widget.onPageChanged(activeTarget);
            return;
          }
        }
        setState(() {
          _isDraggingCurl = false;
          _curlDirection = direction;
          _curlTargetIndex = targetIndex;
          // Gentle natural corner lead when turning via tap or keyboard.
          _dragTilt = 0.25;
          _pendingTurnCommit = true;
        });
        _curlController.value = 0.0;
        _curlController.animateTo(
          1.0,
          duration: _curlDuration,
          curve: Curves.easeOutCubic,
        );
    }
  }

  void _handleCurlDragStart(DragStartDetails details, Size viewportSize) {
    if (!widget.canDrag || widget.totalCount <= 0) return;
    if (_curlController.isAnimating) {
      final activeTarget = _pendingTurnCommit ? _curlTargetIndex : null;
      _resetCurlState();
      if (activeTarget != null && activeTarget != _clampedCurrentIndex) {
        // Commit the in-flight turn cleanly before accepting a new drag so
        // the parent's `currentIndex` rebuild won't cancel the new gesture.
        widget.onPageChanged(activeTarget);
        return;
      }
    }
    final localPos = _toContainerLocal(details.globalPosition);
    final h = max(1.0, viewportSize.height);
    _isDraggingCurl = true;
    _curlStartX = localPos.dx;
    _curlStartY = localPos.dy;
    _lastDragDeltaX = 0.0;
    _curlDirection = 0;
    _curlTargetIndex = null;
    _pendingTurnCommit = false;
    // Seed paper bend from where the user's thumb grabs vertically (top vs
    // bottom corner) so the nearest corner flexes ahead naturally.
    _dragTilt = (((localPos.dy - h * 0.5) / (h * 0.5)) * 0.75).clamp(-1.0, 1.0);
  }

  void _handleCurlDragUpdate(DragUpdateDetails details, Size viewportSize) {
    if (!widget.canDrag || !_isDraggingCurl || viewportSize.width <= 0) return;

    final localPos = _toContainerLocal(details.globalPosition);
    final dxTotal = localPos.dx - _curlStartX;
    _lastDragDeltaX = dxTotal;

    final currentSlot = _currentSlot;
    int desiredDir = 0;
    if (dxTotal < -2.0) {
      desiredDir = 1;
    } else if (dxTotal > 2.0) {
      desiredDir = -1;
    } else {
      desiredDir = _curlDirection;
    }

    if (desiredDir == 0) return;

    if (desiredDir == 1 && currentSlot >= _maxSlot) {
      if (_curlDirection != 0) {
        setState(() {
          _curlDirection = 0;
          _curlTargetIndex = null;
          _curlController.value = 0.0;
        });
      }
      return;
    }
    if (desiredDir == -1 && currentSlot <= 0) {
      if (_curlDirection != 0) {
        setState(() {
          _curlDirection = 0;
          _curlTargetIndex = null;
          _curlController.value = 0.0;
        });
      }
      return;
    }

    final targetSlot = currentSlot + desiredDir;
    final targetIndex = _indexForSlot(targetSlot);
    final spineX = _resolvedSpineX(viewportSize);
    final leafWidth = _usesCenterSpineCurl
        ? (desiredDir == 1 ? (viewportSize.width - spineX) : spineX)
        : viewportSize.width;
    // Tuned for comfortable one-handed thumb travel on both narrow cover
    // screens and wide unfolded foldables (works equally from left/right half).
    final dragSpan = _usesCenterSpineCurl
        ? min(max(120.0, leafWidth * 0.85), 320.0)
        : min(max(140.0, viewportSize.width * 0.78), 340.0);
    final rawProgress = (dxTotal.abs() / dragSpan).clamp(0.0, 1.0);
    final height = max(1.0, viewportSize.height);
    final anchorBias = ((localPos.dy - height * 0.5) / (height * 0.5)) * 0.65;
    final verticalDragBias = ((localPos.dy - _curlStartY) / (height * 0.45)) *
        0.55;
    final dyNorm = (anchorBias + verticalDragBias).clamp(-1.0, 1.0);

    setState(() {
      _curlDirection = desiredDir;
      _curlTargetIndex = targetIndex;
      _curlController.value = rawProgress;
      _dragTilt = dyNorm;
    });
  }

  void _handleCurlDragEnd(DragEndDetails details) {
    if (!_isDraggingCurl) return;
    _isDraggingCurl = false;

    final velocity = details.primaryVelocity ?? 0.0;
    final currentSlot = _currentSlot;
    if (_curlDirection == 0 || _curlTargetIndex == null) {
      if (currentSlot >= _maxSlot &&
          (_lastDragDeltaX < -24.0 || velocity < -220.0)) {
        widget.onReachedEndPastLast?.call();
      }
      _resetCurlState();
      return;
    }

    final progress = _curlController.value;
    final velocityMatchesDirection = _curlDirection == 1
        ? velocity <= 220.0
        : velocity >= -220.0;
    final shouldComplete =
        (progress >= 0.22 && velocityMatchesDirection) ||
        (_curlDirection == 1 && velocity <= -220.0) ||
        (_curlDirection == -1 && velocity >= 220.0);

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      final target = _curlTargetIndex;
      _resetCurlState();
      if (shouldComplete && target != null) {
        widget.onPageChanged(target);
      }
      return;
    }

    final remaining = shouldComplete ? (1.0 - progress) : progress;
    final velocityBoost = (velocity.abs() / 1500.0).clamp(0.0, 0.55);
    final scaledDuration = Duration(
      milliseconds: (_curlDuration.inMilliseconds *
              remaining.clamp(0.28, 1.0) *
              (1.0 - velocityBoost))
          .round()
          .clamp(90, _curlDuration.inMilliseconds),
    );

    if (shouldComplete) {
      _pendingTurnCommit = true;
      _curlController.animateTo(
        1.0,
        duration: scaledDuration,
        curve: Curves.easeOutCubic,
      );
    } else {
      _pendingTurnCommit = false;
      _curlController.animateTo(
        0.0,
        duration: scaledDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _handleCurlDragCancel() {
    if (!_isDraggingCurl) return;
    _isDraggingCurl = false;
    if (_curlDirection == 0 || _curlTargetIndex == null) {
      _resetCurlState();
      return;
    }
    _pendingTurnCommit = false;
    final scaledDuration = Duration(
      milliseconds: (_curlDuration.inMilliseconds *
              _curlController.value.clamp(0.28, 1.0))
          .round()
          .clamp(90, _curlDuration.inMilliseconds),
    );
    _curlController.animateTo(
      0.0,
      duration: scaledDuration,
      curve: Curves.easeOutCubic,
    );
  }

  void _handleEInkDragStart(DragStartDetails details) {
    _eInkDragDeltaX = 0.0;
  }

  void _handleEInkDragUpdate(DragUpdateDetails details) {
    _eInkDragDeltaX += details.delta.dx;
  }

  void _handleEInkDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    if (_eInkDragDeltaX <= -28.0 || velocity <= -200.0) {
      _goNext();
    } else if (_eInkDragDeltaX >= 28.0 || velocity >= 200.0) {
      _goPrev();
    }
    _eInkDragDeltaX = 0.0;
  }

  void _handleEInkDragCancel() {
    _eInkDragDeltaX = 0.0;
  }

  void _handleSlideBridgeDragStart(DragStartDetails details) {
    if (!widget.canDrag) return;
    final controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    _cancelSlideBridgeDrag();
    _activeSlideDrag = controller.position.drag(details, () {
      _activeSlideDrag = null;
    });
  }

  void _handleSlideBridgeDragUpdate(DragUpdateDetails details) {
    _activeSlideDrag?.update(details);
  }

  void _handleSlideBridgeDragEnd(DragEndDetails details) {
    _activeSlideDrag?.end(details);
    _activeSlideDrag = null;
  }

  void _handleSlideBridgeDragCancel() {
    _activeSlideDrag?.cancel();
    _activeSlideDrag = null;
  }

  Widget _wrapPagePane(BuildContext context, int pageIndex) {
    return RepaintBoundary(
      key: ValueKey('page_${pageIndex}_rev_${widget.paginationRevision}'),
      child: ColoredBox(
        color: widget.paperColor,
        child: Builder(
          builder: (paneContext) => widget.pageBuilder(paneContext, pageIndex),
        ),
      ),
    );
  }

  Widget _wrapSpreadLeaf(
    BuildContext context,
    int pageIndex, {
    required bool isLeftLeaf,
    required Color backgroundColor,
    required String role,
  }) {
    return RepaintBoundary(
      key: ValueKey(
        'leaf_${role}_${pageIndex}_${isLeftLeaf ? 'L' : 'R'}_rev_${widget.paginationRevision}',
      ),
      child: ColoredBox(
        color: backgroundColor,
        child: Builder(
          builder: (leafContext) => widget.spreadLeafBuilder!(
            leafContext,
            pageIndex,
            isLeftLeaf: isLeftLeaf,
          ),
        ),
      ),
    );
  }

  NovelPageTurnGestureBridge _buildBridge(Size viewportSize) {
    final tapHandler = (TapUpDetails d) =>
        _handleTapUp(d, viewportSize.width);
    if (!widget.canDrag) {
      return NovelPageTurnGestureBridge(onTapUp: tapHandler);
    }
    return switch (widget.transitionMode) {
      NovelPageTransitionMode.curl => NovelPageTurnGestureBridge(
        onTapUp: tapHandler,
        onHorizontalDragStart: (d) => _handleCurlDragStart(d, viewportSize),
        onHorizontalDragUpdate: (d) => _handleCurlDragUpdate(d, viewportSize),
        onHorizontalDragEnd: _handleCurlDragEnd,
        onHorizontalDragCancel: _handleCurlDragCancel,
      ),
      NovelPageTransitionMode.slide => NovelPageTurnGestureBridge(
        onTapUp: tapHandler,
        onHorizontalDragStart: _handleSlideBridgeDragStart,
        onHorizontalDragUpdate: _handleSlideBridgeDragUpdate,
        onHorizontalDragEnd: _handleSlideBridgeDragEnd,
        onHorizontalDragCancel: _handleSlideBridgeDragCancel,
      ),
      NovelPageTransitionMode.eInk => NovelPageTurnGestureBridge(
        onTapUp: tapHandler,
        onHorizontalDragStart: _handleEInkDragStart,
        onHorizontalDragUpdate: _handleEInkDragUpdate,
        onHorizontalDragEnd: _handleEInkDragEnd,
        onHorizontalDragCancel: _handleEInkDragCancel,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (widget.totalCount <= 0) {
      return ColoredBox(color: widget.paperColor);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportSize = Size(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : MediaQuery.sizeOf(context).height,
        );
        final bridge = _buildBridge(viewportSize);
        final child = switch (widget.transitionMode) {
          NovelPageTransitionMode.eInk => _buildEInkView(
            context,
            viewportSize,
            bridge,
          ),
          NovelPageTransitionMode.slide => _buildSlideView(
            context,
            viewportSize,
            bridge,
          ),
          NovelPageTransitionMode.curl => _buildCurlView(
            context,
            viewportSize,
            bridge,
          ),
        };

        return _NovelPageTurnScope(bridge: bridge, child: child);
      },
    );
  }

  Widget _buildEInkView(
    BuildContext context,
    Size viewportSize,
    NovelPageTurnGestureBridge bridge,
  ) {
    final activeIndex = _clampedCurrentIndex;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: bridge.onTapUp,
      onHorizontalDragStart: bridge.onHorizontalDragStart,
      onHorizontalDragUpdate: bridge.onHorizontalDragUpdate,
      onHorizontalDragEnd: bridge.onHorizontalDragEnd,
      onHorizontalDragCancel: bridge.onHorizontalDragCancel,
      child: SizedBox.expand(child: _wrapPagePane(context, activeIndex)),
    );
  }

  Widget _buildSlideView(
    BuildContext context,
    Size viewportSize,
    NovelPageTurnGestureBridge bridge,
  ) {
    final controller = _pageController!;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          _notifiedSlideEndOverscroll = false;
        } else if (notification is OverscrollNotification &&
            _currentSlot >= _maxSlot &&
            notification.overscroll > 24.0 &&
            !_notifiedSlideEndOverscroll) {
          _notifiedSlideEndOverscroll = true;
          widget.onReachedEndPastLast?.call();
        }
        return false;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: bridge.onTapUp,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
              PointerDeviceKind.stylus,
              PointerDeviceKind.invertedStylus,
              PointerDeviceKind.trackpad,
            },
          ),
          child: PageView.builder(
            key: ValueKey('slide_pv_${_effectiveStep}_$_slideTopologyGeneration'),
            controller: controller,
            physics: widget.canDrag
                ? const _FoldablePageScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            itemCount: _slotCount,
            onPageChanged: (slot) {
              if (_isSyncingController) return;
              widget.onPageChanged(_indexForSlot(slot));
            },
            itemBuilder: (context, slot) {
              return _wrapPagePane(context, _indexForSlot(slot));
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCurlView(
    BuildContext context,
    Size viewportSize,
    NovelPageTurnGestureBridge bridge,
  ) {
    final activeIndex = _clampedCurrentIndex;
    final targetIndex = _curlTargetIndex;
    final hasCurlTarget = _curlDirection != 0 && targetIndex != null;
    final turningNext = _curlDirection == 1;
    final isDarkPaper = widget.paperColor.computeLuminance() < 0.2;
    final useCenterSpine = _usesCenterSpineCurl;
    final spineX = _resolvedSpineX(viewportSize);

    // IMPORTANT INVARIANT: `activePane` MUST remain mounted at the exact same
    // Stack slot (Slot 1 inside `ClipPath`) across idle -> dragging -> settled
    // in BOTH forward and backward directions. Otherwise, switching from
    // `SizedBox.expand` to `Stack`/`ClipPath` unmounts the inner pane's
    // `GestureDetector` (which won the arena against `SelectableRegion` on
    // Android touchscreens) and immediately fires `onHorizontalDragCancel`.
    final activePane = _wrapPagePane(context, activeIndex);

    // Pre-build secondary curl panes OUTSIDE AnimatedBuilder so 60-120Hz curl
    // frames only update ClipPath, Transform, and CustomPaint with zero
    // subtree rebuilds.
    final Widget? underLeafOrPane;
    final Widget? turningOverlayPane;
    if (!hasCurlTarget) {
      underLeafOrPane = null;
      turningOverlayPane = null;
    } else if (useCenterSpine) {
      // Center-spine physical book spread:
      // - NEXT: under layer reveals `nextRight` (targetIndex + 1) on the right
      //   half; turning backface leaf carries `nextLeft` (targetIndex) across
      //   the center spine onto the left half.
      // - PREV: under layer reveals `prevLeft` (targetIndex) on the left half;
      //   turning backface leaf carries `prevRight` (targetIndex + 1) across
      //   the center spine onto the right half.
      if (turningNext) {
        underLeafOrPane = Positioned(
          left: spineX,
          top: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            child: _wrapSpreadLeaf(
              context,
              targetIndex + 1,
              isLeftLeaf: false,
              backgroundColor: widget.paperColor,
              role: 'under',
            ),
          ),
        );
        turningOverlayPane = _wrapSpreadLeaf(
          context,
          targetIndex,
          isLeftLeaf: true,
          backgroundColor: Colors.transparent,
          role: 'backface',
        );
      } else {
        underLeafOrPane = Positioned(
          left: 0,
          top: 0,
          width: spineX,
          bottom: 0,
          child: IgnorePointer(
            child: _wrapSpreadLeaf(
              context,
              targetIndex,
              isLeftLeaf: true,
              backgroundColor: widget.paperColor,
              role: 'under',
            ),
          ),
        );
        turningOverlayPane = _wrapSpreadLeaf(
          context,
          targetIndex + 1,
          isLeftLeaf: false,
          backgroundColor: Colors.transparent,
          role: 'backface',
        );
      }
    } else {
      // Single-page curl:
      // - NEXT: `activePane` stays in Slot 1 clipped to `[0 .. foldX]` while
      //   `nextPage` sits underneath in Slot 0.
      // - PREV: `activePane` stays in Slot 1 unclipped while `prevPage` curls
      //   in over it from the left edge inside Slot 2 (`IgnorePointer`).
      if (turningNext) {
        underLeafOrPane = Positioned.fill(
          child: IgnorePointer(child: _wrapPagePane(context, targetIndex)),
        );
        turningOverlayPane = null;
      } else {
        underLeafOrPane = null;
        turningOverlayPane = _wrapPagePane(context, targetIndex);
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: bridge.onTapUp,
      onHorizontalDragStart: bridge.onHorizontalDragStart,
      onHorizontalDragUpdate: bridge.onHorizontalDragUpdate,
      onHorizontalDragEnd: bridge.onHorizontalDragEnd,
      onHorizontalDragCancel: bridge.onHorizontalDragCancel,
      child: AnimatedBuilder(
        animation: _curlController,
        child: activePane,
        builder: (context, cachedActivePane) {
          final progress = _curlController.value;
          final isCurling = hasCurlTarget && progress > 0.0005;

          final SpineBookCurlGeometry? spineGeom =
              (isCurling && useCenterSpine)
              ? computeSpineBookCurlGeometry(
                  viewportSize,
                  spineX: spineX,
                  progress: progress,
                  turningNext: turningNext,
                  tilt: _dragTilt,
                )
              : null;

          final CustomClipper<Path> activeClipper;
          if (!isCurling) {
            activeClipper = const _FullRectClipper();
          } else if (spineGeom != null) {
            activeClipper = _SpineActiveSpreadClipper(geometry: spineGeom);
          } else if (turningNext) {
            activeClipper = _GeometricCurlClipper(
              progress: progress,
              turningNext: true,
              tilt: _dragTilt,
            );
          } else {
            // Single-page PREV: keep activePane intact at Slot 1 while
            // incoming prevPage curls over it in Slot 2.
            activeClipper = const _FullRectClipper();
          }

          Widget slot2Overlay = const SizedBox.shrink();
          if (isCurling && spineGeom != null && turningOverlayPane != null) {
            final double leftLeafWidth = spineGeom.spineX;
            final double rightLeafWidth =
                viewportSize.width - spineGeom.spineX;
            final double translateX = spineGeom.turningNext
                ? min(spineGeom.tipTop, min(spineGeom.tipMid, spineGeom.tipBottom))
                : max(
                        spineGeom.tipTop,
                        max(spineGeom.tipMid, spineGeom.tipBottom),
                      ) -
                      rightLeafWidth;
            final double leafWidth = spineGeom.turningNext
                ? leftLeafWidth
                : rightLeafWidth;

            final double flapArch = sin(spineGeom.progress.clamp(0.0, 1.0) * pi);
            final Color blendedBackfaceColor = Color.lerp(
              widget.paperColor,
              widget.backfaceColor,
              flapArch,
            )!;

            slot2Overlay = Positioned.fill(
              child: IgnorePointer(
                child: ClipPath(
                  clipper: _SpineBackfaceFlapClipper(geometry: spineGeom),
                  child: ColoredBox(
                    color: blendedBackfaceColor,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          left: translateX,
                          top: 0,
                          width: leafWidth,
                          bottom: 0,
                          child: turningOverlayPane,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          } else if (isCurling &&
              !useCenterSpine &&
              !turningNext &&
              turningOverlayPane != null) {
            slot2Overlay = Positioned.fill(
              child: IgnorePointer(
                child: ClipPath(
                  clipper: _GeometricCurlClipper(
                    progress: progress,
                    turningNext: false,
                    tilt: _dragTilt,
                  ),
                  child: turningOverlayPane,
                ),
              ),
            );
          }

          Widget slot3Paint = const SizedBox.shrink();
          if (isCurling) {
            slot3Paint = Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  size: viewportSize,
                  painter: spineGeom != null
                      ? _SpineBookCurlPainter(
                          geometry: spineGeom,
                          paperColor: widget.paperColor,
                          backfaceColor: widget.backfaceColor,
                          shadowColor: widget.shadowColor,
                          isDarkPaper: isDarkPaper,
                        )
                      : _GeometricCurlPainter(
                          progress: progress,
                          turningNext: turningNext,
                          tilt: _dragTilt,
                          backfaceColor: widget.backfaceColor,
                          shadowColor: widget.shadowColor,
                          isTwoPageSpread: _effectiveStep > 1,
                          isDarkPaper: isDarkPaper,
                        ),
                ),
              ),
            );
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              // Slot 0: Underlay revealed behind the peeling leaf.
              if (isCurling && underLeafOrPane != null)
                underLeafOrPane
              else
                const SizedBox.shrink(),
              // Slot 1: Active spread/page (INVARIANT mount position!).
              Positioned.fill(
                key: const ValueKey<String>('curl_active_slot'),
                child: ClipPath(
                  clipper: activeClipper,
                  child: cachedActivePane!,
                ),
              ),
              // Slot 2: Flexible curled backface leaf (or incoming prev page).
              slot2Overlay,
              // Slot 3: Dynamic book-spine shadow, paper curvature lighting & rim.
              slot3Paint,
            ],
          );
        },
      ),
    );
  }
}

class _FullRectClipper extends CustomClipper<Path> {
  const _FullRectClipper();

  @override
  Path getClip(Size size) {
    return Path()..addRect(Offset.zero & size);
  }

  @override
  bool shouldReclip(covariant _FullRectClipper oldClipper) => false;
}

class _SpineActiveSpreadClipper extends CustomClipper<Path> {
  const _SpineActiveSpreadClipper({required this.geometry});

  final SpineBookCurlGeometry geometry;

  @override
  Path getClip(Size size) {
    final g = geometry;
    final h = size.height;
    if (g.turningNext) {
      // Keep currentLeft [0, spineX] + unpeeled currentRight [spineX, foldCurve].
      return Path()
        ..moveTo(0, 0)
        ..lineTo(g.foldTop, 0)
        ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldBottom, h)
        ..lineTo(0, h)
        ..close();
    }
    // Keep unpeeled currentLeft [foldCurve, spineX] + currentRight [spineX, w].
    return Path()
      ..moveTo(g.foldTop, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, h)
      ..lineTo(g.foldBottom, h)
      ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldTop, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _SpineActiveSpreadClipper oldClipper) {
    final a = oldClipper.geometry;
    final b = geometry;
    return a.progress != b.progress ||
        a.turningNext != b.turningNext ||
        a.foldTop != b.foldTop ||
        a.foldMid != b.foldMid ||
        a.foldBottom != b.foldBottom;
  }
}

class _SpineBackfaceFlapClipper extends CustomClipper<Path> {
  const _SpineBackfaceFlapClipper({required this.geometry});

  final SpineBookCurlGeometry geometry;

  @override
  Path getClip(Size size) {
    final g = geometry;
    final h = size.height;
    if (g.turningNext) {
      return Path()
        ..moveTo(g.tipTop, 0)
        ..lineTo(g.foldTop, 0)
        ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldBottom, h)
        ..lineTo(g.tipBottom, h)
        ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipTop, 0)
        ..close();
    }
    return Path()
      ..moveTo(g.foldTop, 0)
      ..lineTo(g.tipTop, 0)
      ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipBottom, h)
      ..lineTo(g.foldBottom, h)
      ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldTop, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _SpineBackfaceFlapClipper oldClipper) {
    final a = oldClipper.geometry;
    final b = geometry;
    return a.progress != b.progress ||
        a.turningNext != b.turningNext ||
        a.tipTop != b.tipTop ||
        a.tipMid != b.tipMid ||
        a.tipBottom != b.tipBottom ||
        a.foldTop != b.foldTop ||
        a.foldMid != b.foldMid ||
        a.foldBottom != b.foldBottom;
  }
}

class _SpineBookCurlPainter extends CustomPainter {
  const _SpineBookCurlPainter({
    required this.geometry,
    required this.paperColor,
    required this.backfaceColor,
    required this.shadowColor,
    required this.isDarkPaper,
  });

  final SpineBookCurlGeometry geometry;
  final Color paperColor;
  final Color backfaceColor;
  final Color shadowColor;
  final bool isDarkPaper;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final g = geometry;
    final p = g.progress.clamp(0.0, 1.0);
    if (p <= 0.0005 || p >= 0.9995) return;

    final arch = sin(p * pi);
    final s = g.spineX;

    // 1. Physical center-spine valley shadow anchoring the paper root at `s`.
    final spineShadowHalf = min(18.0, w * 0.025);
    final spineRect = Rect.fromLTRB(
      max(0.0, s - spineShadowHalf),
      0,
      min(w, s + spineShadowHalf),
      h,
    );
    if (spineRect.width > 1.0) {
      final spineAlpha = (isDarkPaper ? 0.34 : 0.16) * arch;
      canvas.drawRect(
        spineRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              shadowColor.withValues(alpha: 0.0),
              shadowColor.withValues(alpha: spineAlpha),
              shadowColor.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(spineRect),
      );
    }

    // 2. Cast shadow onto the newly revealed page beyond the fold curve.
    final castWidth = min(56.0, w * 0.09) * (0.35 + 0.65 * arch);
    if (castWidth > 0.5) {
      final Path castPath;
      final Rect castRect;
      final Alignment beginAlign;
      final Alignment endAlign;

      if (g.turningNext) {
        final rTop = min(w, g.foldTop + castWidth);
        final rMid = min(w, g.foldMid + castWidth);
        final rBot = min(w, g.foldBottom + castWidth);
        castPath = Path()
          ..moveTo(g.foldTop, 0)
          ..lineTo(rTop, 0)
          ..quadraticBezierTo(rMid, h * 0.5, rBot, h)
          ..lineTo(g.foldBottom, h)
          ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldTop, 0)
          ..close();
        castRect = Rect.fromLTRB(
          min(g.foldTop, min(g.foldMid, g.foldBottom)),
          0,
          max(rTop, max(rMid, rBot)),
          h,
        );
        beginAlign = Alignment.centerLeft;
        endAlign = Alignment.centerRight;
      } else {
        final lTop = max(0.0, g.foldTop - castWidth);
        final lMid = max(0.0, g.foldMid - castWidth);
        final lBot = max(0.0, g.foldBottom - castWidth);
        castPath = Path()
          ..moveTo(lTop, 0)
          ..lineTo(g.foldTop, 0)
          ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldBottom, h)
          ..lineTo(lBot, h)
          ..quadraticBezierTo(lMid, h * 0.5, lTop, 0)
          ..close();
        castRect = Rect.fromLTRB(
          min(lTop, min(lMid, lBot)),
          0,
          max(g.foldTop, max(g.foldMid, g.foldBottom)),
          h,
        );
        beginAlign = Alignment.centerRight;
        endAlign = Alignment.centerLeft;
      }

      if (castRect.width > 0.5) {
        canvas.drawPath(
          castPath,
          Paint()
            ..shader = LinearGradient(
              begin: beginAlign,
              end: endAlign,
              colors: [
                shadowColor.withValues(
                  alpha: (isDarkPaper ? 0.38 : 0.24) * arch,
                ),
                shadowColor.withValues(alpha: 0.0),
              ],
            ).createShader(castRect),
        );
      }
    }

    // 3. Soft ambient drop shadow cast under the hovering leading paper edge.
    final tipShadowWidth = min(28.0, w * 0.05) * arch;
    if (tipShadowWidth > 0.5) {
      final Path tipShadowPath;
      final Rect tipShadowRect;
      final Alignment beginAlign;
      final Alignment endAlign;

      if (g.turningNext) {
        final lTop = max(0.0, g.tipTop - tipShadowWidth);
        final lMid = max(0.0, g.tipMid - tipShadowWidth);
        final lBot = max(0.0, g.tipBottom - tipShadowWidth);
        tipShadowPath = Path()
          ..moveTo(lTop, 0)
          ..lineTo(g.tipTop, 0)
          ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipBottom, h)
          ..lineTo(lBot, h)
          ..quadraticBezierTo(lMid, h * 0.5, lTop, 0)
          ..close();
        tipShadowRect = Rect.fromLTRB(
          min(lTop, min(lMid, lBot)),
          0,
          max(g.tipTop, max(g.tipMid, g.tipBottom)),
          h,
        );
        beginAlign = Alignment.centerRight;
        endAlign = Alignment.centerLeft;
      } else {
        final rTop = min(w, g.tipTop + tipShadowWidth);
        final rMid = min(w, g.tipMid + tipShadowWidth);
        final rBot = min(w, g.tipBottom + tipShadowWidth);
        tipShadowPath = Path()
          ..moveTo(g.tipTop, 0)
          ..lineTo(rTop, 0)
          ..quadraticBezierTo(rMid, h * 0.5, rBot, h)
          ..lineTo(g.tipBottom, h)
          ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipTop, 0)
          ..close();
        tipShadowRect = Rect.fromLTRB(
          min(g.tipTop, min(g.tipMid, g.tipBottom)),
          0,
          max(rTop, max(rMid, rBot)),
          h,
        );
        beginAlign = Alignment.centerLeft;
        endAlign = Alignment.centerRight;
      }

      if (tipShadowRect.width > 0.5) {
        canvas.drawPath(
          tipShadowPath,
          Paint()
            ..shader = LinearGradient(
              begin: beginAlign,
              end: endAlign,
              colors: [
                shadowColor.withValues(alpha: isDarkPaper ? 0.28 : 0.16),
                shadowColor.withValues(alpha: 0.0),
              ],
            ).createShader(tipShadowRect),
        );
      }
    }

    // 4. Translucent cylindrical paper curvature lighting over the real
    // backface leaf so the text visibly bends around the spine curl.
    if (g.flapWidth > 1.0) {
      final flapPath = g.turningNext
          ? (Path()
              ..moveTo(g.tipTop, 0)
              ..lineTo(g.foldTop, 0)
              ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldBottom, h)
              ..lineTo(g.tipBottom, h)
              ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipTop, 0)
              ..close())
          : (Path()
              ..moveTo(g.foldTop, 0)
              ..lineTo(g.tipTop, 0)
              ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipBottom, h)
              ..lineTo(g.foldBottom, h)
              ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldTop, 0)
              ..close());

      final flapRect = Rect.fromLTRB(g.flapMinX, 0, g.flapMaxX, h);
      final highlightColor = Colors.white.withValues(
        alpha: (isDarkPaper ? 0.08 : 0.26) * arch,
      );
      final creaseShade = shadowColor.withValues(
        alpha: (isDarkPaper ? 0.36 : 0.18) * arch,
      );
      final edgeShade = shadowColor.withValues(
        alpha: (isDarkPaper ? 0.16 : 0.07) * arch,
      );

      canvas.drawPath(
        flapPath,
        Paint()
          ..shader = LinearGradient(
            begin: g.turningNext
                ? Alignment.centerLeft
                : Alignment.centerRight,
            end: g.turningNext
                ? Alignment.centerRight
                : Alignment.centerLeft,
            colors: [
              edgeShade,
              Colors.transparent,
              highlightColor,
              creaseShade,
            ],
            stops: const [0.0, 0.45, 0.78, 1.0],
          ).createShader(flapRect),
      );

      // Crisp paper edge rim along the free leading edge & soft bend crease.
      final rimPaint = Paint()
        ..color = isDarkPaper
            ? Colors.white.withValues(alpha: 0.12 * arch)
            : shadowColor.withValues(alpha: 0.18 * arch)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke;

      final tipEdgePath = Path()
        ..moveTo(g.tipTop, 0)
        ..quadraticBezierTo(g.tipMid, h * 0.5, g.tipBottom, h);
      canvas.drawPath(tipEdgePath, rimPaint);

      final foldCreasePath = Path()
        ..moveTo(g.foldTop, 0)
        ..quadraticBezierTo(g.foldMid, h * 0.5, g.foldBottom, h);
      canvas.drawPath(
        foldCreasePath,
        Paint()
          ..color = isDarkPaper
              ? Colors.white.withValues(alpha: 0.09 * arch)
              : shadowColor.withValues(alpha: 0.16 * arch)
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpineBookCurlPainter oldDelegate) {
    final a = oldDelegate.geometry;
    final b = geometry;
    return a.progress != b.progress ||
        a.turningNext != b.turningNext ||
        a.spineX != b.spineX ||
        a.tipTop != b.tipTop ||
        a.tipMid != b.tipMid ||
        a.tipBottom != b.tipBottom ||
        a.foldTop != b.foldTop ||
        a.foldMid != b.foldMid ||
        a.foldBottom != b.foldBottom ||
        oldDelegate.paperColor != paperColor ||
        oldDelegate.backfaceColor != backfaceColor ||
        oldDelegate.shadowColor != shadowColor ||
        oldDelegate.isDarkPaper != isDarkPaper;
  }
}

({double xTop, double xBottom, double xFold}) _computeCurlFoldGeometry(
  Size size, {
  required double progress,
  required bool turningNext,
  required double tilt,
}) {
  final w = size.width;
  final h = size.height;
  final clampedProgress = progress.clamp(0.0, 1.0);
  final xFold = turningNext
      ? w * (1.0 - clampedProgress)
      : w * clampedProgress;
  final tiltAmount = tilt * min(40.0, h * 0.08) * sin(clampedProgress * pi);
  final xTop = (xFold - tiltAmount).clamp(0.0, w);
  final xBottom = (xFold + tiltAmount).clamp(0.0, w);
  return (xTop: xTop, xBottom: xBottom, xFold: xFold);
}

class _GeometricCurlClipper extends CustomClipper<Path> {
  const _GeometricCurlClipper({
    required this.progress,
    required this.turningNext,
    required this.tilt,
  });

  final double progress;
  final bool turningNext;
  final double tilt;

  @override
  Path getClip(Size size) {
    final g = _computeCurlFoldGeometry(
      size,
      progress: progress,
      turningNext: turningNext,
      tilt: tilt,
    );
    return Path()
      ..moveTo(0, 0)
      ..lineTo(g.xTop, 0)
      ..lineTo(g.xBottom, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant _GeometricCurlClipper oldClipper) {
    return oldClipper.progress != progress ||
        oldClipper.turningNext != turningNext ||
        oldClipper.tilt != tilt;
  }
}

class _GeometricCurlPainter extends CustomPainter {
  const _GeometricCurlPainter({
    required this.progress,
    required this.turningNext,
    required this.tilt,
    required this.backfaceColor,
    required this.shadowColor,
    required this.isTwoPageSpread,
    required this.isDarkPaper,
  });

  final double progress;
  final bool turningNext;
  final double tilt;
  final Color backfaceColor;
  final Color shadowColor;
  final bool isTwoPageSpread;
  final bool isDarkPaper;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final clampedProgress = progress.clamp(0.0, 1.0);
    if (clampedProgress <= 0.0005 || clampedProgress >= 0.9995) return;

    final g = _computeCurlFoldGeometry(
      size,
      progress: clampedProgress,
      turningNext: turningNext,
      tilt: tilt,
    );

    // 1. Cast drop shadow onto the revealed page on the right side of the fold.
    final castWidth =
        min(48.0, w * 0.16) * (1.0 - clampedProgress * 0.45);
    final castTopRight = min(w, g.xTop + castWidth);
    final castBottomRight = min(w, g.xBottom + castWidth);
    if (castWidth > 0.5) {
      final shadowPath = Path()
        ..moveTo(g.xTop, 0)
        ..lineTo(castTopRight, 0)
        ..lineTo(castBottomRight, h)
        ..lineTo(g.xBottom, h)
        ..close();

      final minX = min(g.xTop, g.xBottom);
      final maxX = max(castTopRight, castBottomRight);
      if (maxX > minX) {
        final shadowPaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              shadowColor.withValues(alpha: isDarkPaper ? 0.32 : 0.22),
              shadowColor.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTRB(minX, 0, maxX, h));
        canvas.drawPath(shadowPath, shadowPaint);
      }
    }

    // 2. Curled backface flap on the left side of the fold crease.
    final availableLeft = min(g.xTop, g.xBottom);
    final flapWidthCap = isTwoPageSpread ? min(180.0, w * 0.24) : w * 0.34;
    final maxFlap = turningNext
        ? min(flapWidthCap, (w - g.xFold) * 0.55)
        : min(flapWidthCap, g.xFold * 0.55);
    final flapWidth = min(availableLeft, maxFlap * sin(clampedProgress * pi));

    if (flapWidth > 1.0) {
      final flapLeftTop = max(0.0, g.xTop - flapWidth);
      final flapLeftBottom = max(0.0, g.xBottom - flapWidth);

      // Soft ambient shadow under the lifted flap.
      final underShadowWidth = min(flapLeftTop, 16.0);
      if (underShadowWidth > 0.5) {
        final underShadowPath = Path()
          ..moveTo(max(0.0, flapLeftTop - underShadowWidth), 0)
          ..lineTo(flapLeftTop, 0)
          ..lineTo(flapLeftBottom, h)
          ..lineTo(max(0.0, flapLeftBottom - underShadowWidth), h)
          ..close();
        final underRect = Rect.fromLTRB(
          max(0.0, min(flapLeftTop, flapLeftBottom) - underShadowWidth),
          0,
          max(flapLeftTop, flapLeftBottom),
          h,
        );
        if (underRect.width > 0.5) {
          canvas.drawPath(
            underShadowPath,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [
                  shadowColor.withValues(alpha: isDarkPaper ? 0.24 : 0.14),
                  shadowColor.withValues(alpha: 0.0),
                ],
              ).createShader(underRect),
          );
        }
      }

      final flapPath = Path()
        ..moveTo(flapLeftTop, 0)
        ..lineTo(g.xTop, 0)
        ..lineTo(g.xBottom, h)
        ..lineTo(flapLeftBottom, h)
        ..close();

      final flapMinX = min(flapLeftTop, flapLeftBottom);
      final flapMaxX = max(g.xTop, g.xBottom);
      final flapRect = Rect.fromLTRB(flapMinX, 0, flapMaxX, h);
      final darkenedBack = Color.lerp(
        backfaceColor,
        shadowColor,
        isDarkPaper ? 0.22 : 0.08,
      )!;
      final highlightedBack = Color.lerp(
        backfaceColor,
        Colors.white,
        isDarkPaper ? 0.04 : 0.10,
      )!;

      canvas.drawPath(
        flapPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [darkenedBack, highlightedBack, backfaceColor],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(flapRect),
      );
    }

    // 3. Crisp fold crease line (adds subtle rim on dark/AMOLED surfaces).
    final creasePaint = Paint()
      ..color = isDarkPaper
          ? Colors.white.withValues(alpha: 0.08)
          : shadowColor.withValues(alpha: 0.16)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(g.xTop, 0), Offset(g.xBottom, h), creasePaint);
  }

  @override
  bool shouldRepaint(covariant _GeometricCurlPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.turningNext != turningNext ||
        oldDelegate.tilt != tilt ||
        oldDelegate.backfaceColor != backfaceColor ||
        oldDelegate.shadowColor != shadowColor ||
        oldDelegate.isTwoPageSpread != isTwoPageSpread ||
        oldDelegate.isDarkPaper != isDarkPaper;
  }
}
