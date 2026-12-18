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
    this.tilt = 0.0,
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
  final double tilt;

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
      tilt: t,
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
    tilt: t,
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
    this.onTapSideBlocked,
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
  final void Function(int pageIndex, {required bool isNext})? onTapSideBlocked;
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
  late final Listenable _curlRepaintListenable;
  PageController? _pageController;
  bool _isSyncingController = false;
  bool _suppressSlidePageChangeForTopology = false;
  int _slideTopologyGeneration = 0;

  // Curl state
  bool _isDraggingCurl = false;
  int _curlDirection = 0; // 1 = next, -1 = prev, 0 = idle
  int? _curlTargetIndex;
  final ValueNotifier<double> _dragTilt = ValueNotifier<double>(0.0); // [-1, 1]
  double _curlStartX = 0.0;
  double _curlStartY = 0.0;
  double _lastDragDeltaX = 0.0;
  bool _pendingTurnCommit = false;

  // Cached gesture bridge to prevent InheritedWidget notification churn.
  NovelPageTurnGestureBridge? _cachedBridge;
  Size? _cachedBridgeViewportSize;
  bool? _cachedBridgeCanDrag;
  NovelPageTransitionMode? _cachedBridgeMode;

  // Slide programmatic animation & bridge drag state
  Drag? _activeSlideDrag;
  bool _notifiedSlideEndOverscroll = false;
  int? _pendingSlideTargetSlot;
  int _slideAnimToken = 0;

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
    _curlRepaintListenable = Listenable.merge(<Listenable>[
      _curlController,
      _dragTilt,
    ]);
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
        _pendingSlideTargetSlot = null;
        _slideAnimToken++;
        _suppressSlidePageChangeForTopology = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _suppressSlidePageChangeForTopology = false;
          }
        });
      }
    }

    if (widget.transitionMode == NovelPageTransitionMode.slide) {
      final targetSlot = _currentSlot;
      if (_pageController == null || modeChanged || pageTopologyChanged) {
        _cancelSlideBridgeDrag();
        _pendingSlideTargetSlot = null;
        _slideAnimToken++;
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetSlot);
        _slideTopologyGeneration++;
      } else if (_pageController!.hasClients) {
        // Never fight an in-flight bridge drag or programmatic tap slide
        // animation with an abrupt jumpToPage.
        if (_activeSlideDrag == null && _pendingSlideTargetSlot == null) {
          final currentControllerPage = _pageController!.page?.round();
          if (currentControllerPage != targetSlot) {
            _syncPageControllerTo(targetSlot);
          }
        }
      } else if (topologyChanged) {
        _cancelSlideBridgeDrag();
        _pendingSlideTargetSlot = null;
        _slideAnimToken++;
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetSlot);
        _slideTopologyGeneration++;
      }
    } else if (modeChanged && _pageController != null) {
      _cancelSlideBridgeDrag();
      _pendingSlideTargetSlot = null;
      _slideAnimToken++;
      _pageController!.dispose();
      _pageController = null;
    }
  }

  @override
  void dispose() {
    _curlController.removeStatusListener(_handleCurlAnimationStatus);
    _curlController.dispose();
    _dragTilt.dispose();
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
    _dragTilt.value = 0.0;
    _pendingTurnCommit = false;
    _lastDragDeltaX = 0.0;
  }

  void _cancelSlideBridgeDrag() {
    _activeSlideDrag?.cancel();
    _activeSlideDrag = null;
  }

  void _handleCurlAnimationStatus(AnimationStatus status) {
    // Never let AnimationController's status callback cancel or reset an active
    // user drag (e.g. when the finger slides all the way to the limit).
    if (_isDraggingCurl) return;

    if (status == AnimationStatus.completed) {
      final target = _curlTargetIndex;
      final shouldCommit = _pendingTurnCommit && target != null;
      if (mounted) {
        setState(() {
          _curlController.value = 0.0;
          _isDraggingCurl = false;
          _curlDirection = 0;
          _curlTargetIndex = null;
          _dragTilt.value = 0.0;
          _pendingTurnCommit = false;
        });
      }
      if (shouldCommit) {
        widget.onPageChanged(target);
      }
    } else if (status == AnimationStatus.dismissed) {
      if (mounted && (_curlDirection != 0 || _curlTargetIndex != null)) {
        setState(() {
          _curlDirection = 0;
          _curlTargetIndex = null;
          _dragTilt.value = 0.0;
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
      } else if (widget.allowTapZoneTurn) {
        widget.onTapSideBlocked?.call(_clampedCurrentIndex, isNext: false);
      }
    } else if (fraction > 0.70) {
      if (_canTurnAtSide(isNext: true)) {
        _goNext();
      } else if (widget.allowTapZoneTurn) {
        final targetCheckIndex = _effectiveStep == 1
            ? _clampedCurrentIndex
            : min(
                max(0, widget.totalCount - 1),
                _clampedCurrentIndex + _effectiveStep - 1,
              );
        widget.onTapSideBlocked?.call(targetCheckIndex, isNext: true);
      }
    } else {
      widget.onCenterTap?.call();
    }
  }

  void _goPrev() {
    if (_slotCount == 0) return;
    final currentSlot = _pendingSlideTargetSlot ?? _currentSlot;
    if (currentSlot <= 0) return;
    final targetSlot = currentSlot - 1;
    final targetIndex = _indexForSlot(targetSlot);
    _turnToSlot(targetSlot: targetSlot, targetIndex: targetIndex, direction: -1);
  }

  void _goNext() {
    if (_slotCount == 0) return;
    final currentSlot = _pendingSlideTargetSlot ?? _currentSlot;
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
          // Defer parent onPageChanged until the slide animation settles so
          // PageView does not trigger a full NovelViewerPage + NovelPagedView
          // rebuild mid-animation when crossing the 50% midpoint.
          _pendingSlideTargetSlot = targetSlot;
          final animToken = ++_slideAnimToken;
          controller
              .animateToPage(
                targetSlot,
                duration: _slideDuration,
                curve: Curves.easeOutCubic,
              )
              .whenComplete(() {
                if (!mounted || animToken != _slideAnimToken) return;
                _pendingSlideTargetSlot = null;
                final settledSlot = controller.hasClients
                    ? (controller.page?.round() ?? targetSlot).clamp(0, _maxSlot)
                    : targetSlot;
                final settledIndex = _indexForSlot(settledSlot);
                if (settledIndex != _clampedCurrentIndex) {
                  widget.onPageChanged(settledIndex);
                }
              });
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
          _dragTilt.value = 0.25;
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
    _dragTilt.value = (((localPos.dy - h * 0.5) / (h * 0.5)) * 0.75).clamp(
      -1.0,
      1.0,
    );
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
    // Clamp slightly below 1.0 during an active drag so AnimationController
    // does not synchronously fire AnimationStatus.completed while the user's
    // finger is still held at the travel limit (which previously reset the
    // turn and snapped back to the previous page).
    final rawProgress = (dxTotal.abs() / dragSpan).clamp(0.0, 0.999);
    final height = max(1.0, viewportSize.height);
    final anchorBias = ((localPos.dy - height * 0.5) / (height * 0.5)) * 0.65;
    final verticalDragBias = ((localPos.dy - _curlStartY) / (height * 0.45)) *
        0.55;
    final dyNorm = (anchorBias + verticalDragBias).clamp(-1.0, 1.0);

    final targetChanged =
        _curlDirection != desiredDir || _curlTargetIndex != targetIndex;
    _curlController.value = rawProgress;
    _dragTilt.value = dyNorm;
    if (targetChanged) {
      setState(() {
        _curlDirection = desiredDir;
        _curlTargetIndex = targetIndex;
      });
    }
  }

  void _commitCurlImmediately(int target) {
    if (mounted) {
      setState(() {
        _resetCurlState();
      });
    } else {
      _resetCurlState();
    }
    widget.onPageChanged(target);
  }

  void _handleCurlDragEnd(DragEndDetails details) {
    if (!_isDraggingCurl) return;
    _isDraggingCurl = false;

    final velocity = details.primaryVelocity ?? 0.0;
    final currentSlot = _currentSlot;
    final target = _curlTargetIndex;
    if (_curlDirection == 0 || target == null) {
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
    // Once dragged past 80% (e.g. held all the way to the end of travel),
    // commit unconditionally even if finger lift introduces tiny jitter.
    final shouldComplete =
        progress >= 0.80 ||
        (progress >= 0.22 && velocityMatchesDirection) ||
        (_curlDirection == 1 && velocity <= -220.0) ||
        (_curlDirection == -1 && velocity >= 220.0);

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _resetCurlState();
      if (shouldComplete) {
        widget.onPageChanged(target);
      }
      return;
    }

    // If the user already dragged essentially all the way to the end, commit
    // right away without stalling on a zero-delta animation to 1.0.
    if (shouldComplete && progress >= 0.985) {
      _commitCurlImmediately(target);
      return;
    }
    if (!shouldComplete && progress <= 0.01) {
      setState(_resetCurlState);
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
    final target = _curlTargetIndex;
    if (_curlDirection == 0 || target == null) {
      _resetCurlState();
      return;
    }
    final progress = _curlController.value;
    // If Android edge touch cancellation occurs after the user dragged most of
    // the way across the page, finish the turn instead of snapping back.
    if (progress >= 0.65) {
      if (progress >= 0.985) {
        _commitCurlImmediately(target);
        return;
      }
      _pendingTurnCommit = true;
      final remaining = (1.0 - progress).clamp(0.20, 1.0);
      final scaledDuration = Duration(
        milliseconds: (_curlDuration.inMilliseconds * remaining)
            .round()
            .clamp(90, _curlDuration.inMilliseconds),
      );
      _curlController.animateTo(
        1.0,
        duration: scaledDuration,
        curve: Curves.easeOutCubic,
      );
      return;
    }
    if (progress <= 0.01) {
      setState(_resetCurlState);
      return;
    }
    _pendingTurnCommit = false;
    final scaledDuration = Duration(
      milliseconds: (_curlDuration.inMilliseconds *
              progress.clamp(0.28, 1.0))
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
    if (_pendingSlideTargetSlot != null) {
      _pendingSlideTargetSlot = null;
      _slideAnimToken++;
    }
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

  NovelPageTurnGestureBridge _getOrBuildBridge(Size viewportSize) {
    final cached = _cachedBridge;
    if (cached != null &&
        _cachedBridgeViewportSize == viewportSize &&
        _cachedBridgeCanDrag == widget.canDrag &&
        _cachedBridgeMode == widget.transitionMode) {
      return cached;
    }
    final next = _buildBridge(viewportSize);
    _cachedBridge = next;
    _cachedBridgeViewportSize = viewportSize;
    _cachedBridgeCanDrag = widget.canDrag;
    _cachedBridgeMode = widget.transitionMode;
    return next;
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
        final bridge = _getOrBuildBridge(viewportSize);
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
          if (notification.dragDetails != null &&
              _pendingSlideTargetSlot != null) {
            // User grabbed the page mid-tap-animation: hand control back.
            _pendingSlideTargetSlot = null;
            _slideAnimToken++;
          }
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
            // Pre-build adjacent prev/next slots (viewport cacheExtent = 1.0)
            // so tap-to-turn slides an already-built, RepaintBoundary-cached
            // page onto screen without a Frame-1 build/layout hitch.
            allowImplicitScrolling: true,
            physics: widget.canDrag
                ? const _FoldablePageScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            itemCount: _slotCount,
            onPageChanged: (slot) {
              if (_isSyncingController ||
                  _pendingSlideTargetSlot != null ||
                  _suppressSlidePageChangeForTopology) {
                return;
              }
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
        animation: _curlRepaintListenable,
        child: activePane,
        builder: (context, cachedActivePane) {
          final progress = _curlController.value;
          final dragTilt = _dragTilt.value;
          final isCurling = hasCurlTarget && progress > 0.0005;

          final SpineBookCurlGeometry? spineGeom =
              (isCurling && useCenterSpine)
              ? computeSpineBookCurlGeometry(
                  viewportSize,
                  spineX: spineX,
                  progress: progress,
                  turningNext: turningNext,
                  tilt: dragTilt,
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
              tilt: dragTilt,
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
              flapArch * 0.85,
            )!;
            // Lightweight GPU-only cylindrical foreshortening + subtle paper
            // lift applied to the already-cached RepaintBoundary leaf texture:
            // compresses text subtly near the 90-degree apex while guaranteeing
            // the scaled leaf always covers the entire clipped flap width.
            final double minCoverScale = (leafWidth > 1.0)
                ? (spineGeom.flapWidth / leafWidth).clamp(0.0, 1.0)
                : 1.0;
            final double foreshortenX = max(
              minCoverScale,
              1.0 - 0.22 * pow(flapArch, 1.35).toDouble(),
            );
            final double liftScaleY = 1.0 + 0.012 * flapArch;
            final Matrix4 leafTransform = Matrix4.identity()
              ..scaleByDouble(foreshortenX, liftScaleY, 1.0, 1.0);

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
                          child: Transform(
                            alignment: spineGeom.turningNext
                                ? Alignment.centerLeft
                                : Alignment.centerRight,
                            transform: leafTransform,
                            child: turningOverlayPane,
                          ),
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
                    tilt: dragTilt,
                  ),
                  child: turningOverlayPane,
                ),
              ),
            );
          }

          Widget slot1bUnderLeafPaint = const SizedBox.shrink();
          Widget slot3Paint = const SizedBox.shrink();
          if (isCurling) {
            if (spineGeom != null) {
              // Paint center-spine valley shadow and under-page cast/drop
              // shadows BELOW the lifted backface leaf (Slot 2) so the arched
              // turning page naturally occludes the spine shadow.
              slot1bUnderLeafPaint = Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey<String>('spine_under_leaf_shadow'),
                    size: viewportSize,
                    painter: _SpineBookCurlPainter(
                      geometry: spineGeom,
                      paperColor: widget.paperColor,
                      backfaceColor: widget.backfaceColor,
                      shadowColor: widget.shadowColor,
                      isDarkPaper: isDarkPaper,
                      layer: _SpinePaintLayer.underLeaf,
                    ),
                  ),
                ),
              );
              slot3Paint = Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    key: const ValueKey<String>('spine_over_leaf_lighting'),
                    size: viewportSize,
                    painter: _SpineBookCurlPainter(
                      geometry: spineGeom,
                      paperColor: widget.paperColor,
                      backfaceColor: widget.backfaceColor,
                      shadowColor: widget.shadowColor,
                      isDarkPaper: isDarkPaper,
                      layer: _SpinePaintLayer.overLeaf,
                    ),
                  ),
                ),
              );
            } else {
              slot3Paint = Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    size: viewportSize,
                    painter: _GeometricCurlPainter(
                      progress: progress,
                      turningNext: turningNext,
                      tilt: dragTilt,
                      backfaceColor: widget.backfaceColor,
                      shadowColor: widget.shadowColor,
                      isTwoPageSpread: _effectiveStep > 1,
                      isDarkPaper: isDarkPaper,
                    ),
                  ),
                ),
              );
            }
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
              // Slot 1b: Spine valley gutter & cast shadows underneath turning leaf.
              slot1bUnderLeafPaint,
              // Slot 2: Flexible curled backface leaf (or incoming prev page).
              slot2Overlay,
              // Slot 3: Turning-leaf surface curvature lighting & paper rim.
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

void _addOrganicSpineCurve(
  Path path, {
  required double startX,
  required double midX,
  required double endX,
  required double height,
  required double tilt,
  required double arch,
  required bool topToBottom,
}) {
  // Asymmetric cubic S-curve bias: the corner closest to the user's thumb
  // flexes slightly ahead while the opposite edge trails softly toward the
  // spine, creating an organic paper-tension silhouette at negligible cost.
  final sBias = tilt * min(10.0, height * 0.015) * arch;
  if (topToBottom) {
    final c1x = (startX * 0.35 + midX * 0.65) + sBias;
    final c2x = (endX * 0.35 + midX * 0.65) - sBias;
    path.cubicTo(c1x, height * 0.32, c2x, height * 0.68, endX, height);
  } else {
    final c1x = (endX * 0.35 + midX * 0.65) - sBias;
    final c2x = (startX * 0.35 + midX * 0.65) + sBias;
    path.cubicTo(c1x, height * 0.68, c2x, height * 0.32, startX, 0);
  }
}

class _SpineActiveSpreadClipper extends CustomClipper<Path> {
  const _SpineActiveSpreadClipper({required this.geometry});

  final SpineBookCurlGeometry geometry;

  @override
  Path getClip(Size size) {
    final g = geometry;
    final h = size.height;
    final arch = sin(g.progress.clamp(0.0, 1.0) * pi);
    if (g.turningNext) {
      // Keep currentLeft [0, spineX] + unpeeled currentRight [spineX, foldCurve].
      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(g.foldTop, 0);
      _addOrganicSpineCurve(
        path,
        startX: g.foldTop,
        midX: g.foldMid,
        endX: g.foldBottom,
        height: h,
        tilt: g.tilt,
        arch: arch,
        topToBottom: true,
      );
      return path
        ..lineTo(0, h)
        ..close();
    }
    // Keep unpeeled currentLeft [foldCurve, spineX] + currentRight [spineX, w].
    final path = Path()
      ..moveTo(g.foldTop, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, h)
      ..lineTo(g.foldBottom, h);
    _addOrganicSpineCurve(
      path,
      startX: g.foldTop,
      midX: g.foldMid,
      endX: g.foldBottom,
      height: h,
      tilt: -g.tilt,
      arch: arch,
      topToBottom: false,
    );
    return path..close();
  }

  @override
  bool shouldReclip(covariant _SpineActiveSpreadClipper oldClipper) {
    final a = oldClipper.geometry;
    final b = geometry;
    return a.progress != b.progress ||
        a.turningNext != b.turningNext ||
        a.tilt != b.tilt ||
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
    final arch = sin(g.progress.clamp(0.0, 1.0) * pi);
    if (g.turningNext) {
      final path = Path()
        ..moveTo(g.tipTop, 0)
        ..lineTo(g.foldTop, 0);
      _addOrganicSpineCurve(
        path,
        startX: g.foldTop,
        midX: g.foldMid,
        endX: g.foldBottom,
        height: h,
        tilt: g.tilt,
        arch: arch,
        topToBottom: true,
      );
      path.lineTo(g.tipBottom, h);
      _addOrganicSpineCurve(
        path,
        startX: g.tipTop,
        midX: g.tipMid,
        endX: g.tipBottom,
        height: h,
        tilt: g.tilt * 1.15,
        arch: arch,
        topToBottom: false,
      );
      return path..close();
    }
    final path = Path()
      ..moveTo(g.foldTop, 0)
      ..lineTo(g.tipTop, 0);
    _addOrganicSpineCurve(
      path,
      startX: g.tipTop,
      midX: g.tipMid,
      endX: g.tipBottom,
      height: h,
      tilt: -g.tilt * 1.15,
      arch: arch,
      topToBottom: true,
    );
    path.lineTo(g.foldBottom, h);
    _addOrganicSpineCurve(
      path,
      startX: g.foldTop,
      midX: g.foldMid,
      endX: g.foldBottom,
      height: h,
      tilt: -g.tilt,
      arch: arch,
      topToBottom: false,
    );
    return path..close();
  }

  @override
  bool shouldReclip(covariant _SpineBackfaceFlapClipper oldClipper) {
    final a = oldClipper.geometry;
    final b = geometry;
    return a.progress != b.progress ||
        a.turningNext != b.turningNext ||
        a.tilt != b.tilt ||
        a.tipTop != b.tipTop ||
        a.tipMid != b.tipMid ||
        a.tipBottom != b.tipBottom ||
        a.foldTop != b.foldTop ||
        a.foldMid != b.foldMid ||
        a.foldBottom != b.foldBottom;
  }
}

enum _SpinePaintLayer { underLeaf, overLeaf }

class _SpineBookCurlPainter extends CustomPainter {
  const _SpineBookCurlPainter({
    required this.geometry,
    required this.paperColor,
    required this.backfaceColor,
    required this.shadowColor,
    required this.isDarkPaper,
    required this.layer,
  });

  final SpineBookCurlGeometry geometry;
  final Color paperColor;
  final Color backfaceColor;
  final Color shadowColor;
  final bool isDarkPaper;
  final _SpinePaintLayer layer;

  Path _buildBandPath({
    required double aTop,
    required double aMid,
    required double aBottom,
    required double bTop,
    required double bMid,
    required double bBottom,
    required double h,
    required double aTilt,
    required double bTilt,
    required double arch,
  }) {
    final path = Path()
      ..moveTo(aTop, 0)
      ..lineTo(bTop, 0);
    _addOrganicSpineCurve(
      path,
      startX: bTop,
      midX: bMid,
      endX: bBottom,
      height: h,
      tilt: bTilt,
      arch: arch,
      topToBottom: true,
    );
    path.lineTo(aBottom, h);
    _addOrganicSpineCurve(
      path,
      startX: aTop,
      midX: aMid,
      endX: aBottom,
      height: h,
      tilt: aTilt,
      arch: arch,
      topToBottom: false,
    );
    return path..close();
  }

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
    final signedTilt = g.turningNext ? g.tilt : -g.tilt;

    if (layer == _SpinePaintLayer.underLeaf) {
      // 1. Physical center-spine valley gutter shadow anchoring the paper root.
      // Painted strictly beneath the lifted turning leaf (Slot 2) so the arched
      // turning page cleanly occludes the spine shadow.
      final spineShadowHalf = min(24.0, w * 0.032);
    final spineRect = Rect.fromLTRB(
      max(0.0, s - spineShadowHalf),
      0,
      min(w, s + spineShadowHalf),
      h,
    );
    if (spineRect.width > 1.0) {
      final spineAlpha = (isDarkPaper ? 0.42 : 0.22) * (0.35 + 0.65 * arch);
      canvas.drawRect(
        spineRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              shadowColor.withValues(alpha: 0.0),
              shadowColor.withValues(alpha: spineAlpha * 0.35),
              shadowColor.withValues(alpha: spineAlpha),
              shadowColor.withValues(alpha: spineAlpha * 0.35),
              shadowColor.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.28, 0.5, 0.72, 1.0],
          ).createShader(spineRect),
      );
    }

    // 2. Two-stage physical cast shadow onto the newly revealed page beyond
    // the fold crest: wide exponential penumbra + tight AO contact shadow.
    final penumbraWidth = min(68.0, w * 0.11) * (0.32 + 0.68 * arch);
    if (penumbraWidth > 0.5) {
      final double bTop = g.turningNext
          ? min(w, g.foldTop + penumbraWidth)
          : max(0.0, g.foldTop - penumbraWidth);
      final double bMid = g.turningNext
          ? min(w, g.foldMid + penumbraWidth)
          : max(0.0, g.foldMid - penumbraWidth);
      final double bBot = g.turningNext
          ? min(w, g.foldBottom + penumbraWidth)
          : max(0.0, g.foldBottom - penumbraWidth);
      final castPath = g.turningNext
          ? _buildBandPath(
              aTop: g.foldTop,
              aMid: g.foldMid,
              aBottom: g.foldBottom,
              bTop: bTop,
              bMid: bMid,
              bBottom: bBot,
              h: h,
              aTilt: signedTilt,
              bTilt: signedTilt,
              arch: arch,
            )
          : _buildBandPath(
              aTop: bTop,
              aMid: bMid,
              aBottom: bBot,
              bTop: g.foldTop,
              bMid: g.foldMid,
              bBottom: g.foldBottom,
              h: h,
              aTilt: signedTilt,
              bTilt: signedTilt,
              arch: arch,
            );
      final castRect = Rect.fromLTRB(
        min(min(g.foldTop, min(g.foldMid, g.foldBottom)), min(bTop, min(bMid, bBot))),
        0,
        max(max(g.foldTop, max(g.foldMid, g.foldBottom)), max(bTop, max(bMid, bBot))),
        h,
      );
      if (castRect.width > 0.5) {
        final baseAlpha = (isDarkPaper ? 0.44 : 0.28) * (0.35 + 0.65 * arch);
        canvas.drawPath(
          castPath,
          Paint()
            ..shader = LinearGradient(
              begin: g.turningNext
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              end: g.turningNext
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              colors: [
                shadowColor.withValues(alpha: baseAlpha),
                shadowColor.withValues(alpha: baseAlpha * 0.46),
                shadowColor.withValues(alpha: baseAlpha * 0.14),
                shadowColor.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.20, 0.54, 1.0],
            ).createShader(castRect),
        );
      }
    }

    // 3. Soft airborne drop shadow under the hovering leading paper edge.
    final tipShadowWidth = min(34.0, w * 0.058) * (0.25 + 0.75 * arch);
    if (tipShadowWidth > 0.5) {
      final double edgeTop = g.turningNext
          ? max(0.0, g.tipTop - tipShadowWidth)
          : min(w, g.tipTop + tipShadowWidth);
      final double edgeMid = g.turningNext
          ? max(0.0, g.tipMid - tipShadowWidth)
          : min(w, g.tipMid + tipShadowWidth);
      final double edgeBot = g.turningNext
          ? max(0.0, g.tipBottom - tipShadowWidth)
          : min(w, g.tipBottom + tipShadowWidth);
      final tipShadowPath = g.turningNext
          ? _buildBandPath(
              aTop: edgeTop,
              aMid: edgeMid,
              aBottom: edgeBot,
              bTop: g.tipTop,
              bMid: g.tipMid,
              bBottom: g.tipBottom,
              h: h,
              aTilt: signedTilt * 1.15,
              bTilt: signedTilt * 1.15,
              arch: arch,
            )
          : _buildBandPath(
              aTop: g.tipTop,
              aMid: g.tipMid,
              aBottom: g.tipBottom,
              bTop: edgeTop,
              bMid: edgeMid,
              bBottom: edgeBot,
              h: h,
              aTilt: signedTilt * 1.15,
              bTilt: signedTilt * 1.15,
              arch: arch,
            );
      final tipShadowRect = Rect.fromLTRB(
        min(min(g.tipTop, min(g.tipMid, g.tipBottom)), min(edgeTop, min(edgeMid, edgeBot))),
        0,
        max(max(g.tipTop, max(g.tipMid, g.tipBottom)), max(edgeTop, max(edgeMid, edgeBot))),
        h,
      );
      if (tipShadowRect.width > 0.5) {
        final tipAlpha = (isDarkPaper ? 0.30 : 0.18) * arch;
        canvas.drawPath(
          tipShadowPath,
          Paint()
            ..shader = LinearGradient(
              begin: g.turningNext
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              end: g.turningNext
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              colors: [
                shadowColor.withValues(alpha: tipAlpha),
                shadowColor.withValues(alpha: tipAlpha * 0.32),
                shadowColor.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.36, 1.0],
            ).createShader(tipShadowRect),
        );
      }
    }
      return;
    }

    // 4. 5-stop cylindrical paper curvature lighting over the real backface
    // leaf (satin roll specular peak + core shadow + tight fold AO crease).
    if (g.flapWidth > 1.0) {
      final flapPath = g.turningNext
          ? _buildBandPath(
              aTop: g.tipTop,
              aMid: g.tipMid,
              aBottom: g.tipBottom,
              bTop: g.foldTop,
              bMid: g.foldMid,
              bBottom: g.foldBottom,
              h: h,
              aTilt: signedTilt * 1.15,
              bTilt: signedTilt,
              arch: arch,
            )
          : _buildBandPath(
              aTop: g.foldTop,
              aMid: g.foldMid,
              aBottom: g.foldBottom,
              bTop: g.tipTop,
              bMid: g.tipMid,
              bBottom: g.tipBottom,
              h: h,
              aTilt: signedTilt,
              bTilt: signedTilt * 1.15,
              arch: arch,
            );

      final flapRect = Rect.fromLTRB(g.flapMinX, 0, g.flapMaxX, h);
      final highlightColor = Colors.white.withValues(
        alpha: (isDarkPaper ? 0.11 : 0.34) * arch,
      );
      final coreShade = shadowColor.withValues(
        alpha: (isDarkPaper ? 0.20 : 0.10) * arch,
      );
      final creaseShade = shadowColor.withValues(
        alpha: (isDarkPaper ? 0.44 : 0.24) * arch,
      );
      final edgeShade = shadowColor.withValues(
        alpha: (isDarkPaper ? 0.18 : 0.08) * arch,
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
              coreShade,
              creaseShade,
            ],
            stops: const [0.0, 0.32, 0.68, 0.88, 1.0],
          ).createShader(flapRect),
      );

      // Tactile paper-edge bevel along the free leading edge & bend crest.
      final tipEdgePath = Path()..moveTo(g.tipTop, 0);
      _addOrganicSpineCurve(
        tipEdgePath,
        startX: g.tipTop,
        midX: g.tipMid,
        endX: g.tipBottom,
        height: h,
        tilt: signedTilt * 1.15,
        arch: arch,
        topToBottom: true,
      );
      canvas.drawPath(
        tipEdgePath,
        Paint()
          ..color = isDarkPaper
              ? Colors.white.withValues(alpha: 0.16 * arch)
              : Colors.white.withValues(alpha: 0.55 * arch)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke,
      );
      canvas.drawPath(
        tipEdgePath,
        Paint()
          ..color = isDarkPaper
              ? Colors.black.withValues(alpha: 0.30 * arch)
              : shadowColor.withValues(alpha: 0.20 * arch)
          ..strokeWidth = 0.8
          ..style = PaintingStyle.stroke,
      );

      final foldCreasePath = Path()..moveTo(g.foldTop, 0);
      _addOrganicSpineCurve(
        foldCreasePath,
        startX: g.foldTop,
        midX: g.foldMid,
        endX: g.foldBottom,
        height: h,
        tilt: signedTilt,
        arch: arch,
        topToBottom: true,
      );
      canvas.drawPath(
        foldCreasePath,
        Paint()
          ..color = isDarkPaper
              ? Colors.white.withValues(alpha: 0.10 * arch)
              : shadowColor.withValues(alpha: 0.18 * arch)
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
        a.tilt != b.tilt ||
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
        oldDelegate.isDarkPaper != isDarkPaper ||
        oldDelegate.layer != layer;
  }
}

class _SinglePageCurlGeometry {
  const _SinglePageCurlGeometry({
    required this.foldTop,
    required this.foldMid,
    required this.foldBottom,
    required this.xFold,
    required this.flapTop,
    required this.flapMid,
    required this.flapBottom,
    required this.arch,
    required this.tilt,
  });

  final double foldTop;
  final double foldMid;
  final double foldBottom;
  final double xFold;
  final double flapTop;
  final double flapMid;
  final double flapBottom;
  final double arch;
  final double tilt;

  double get flapWidth =>
      max(0.0, max(foldTop, max(foldMid, foldBottom)) - min(flapTop, min(flapMid, flapBottom)));
}

_SinglePageCurlGeometry _computeSinglePageCurlGeometry(
  Size size, {
  required double progress,
  required bool turningNext,
  required double tilt,
  required bool isTwoPageSpread,
}) {
  final w = max(1.0, size.width);
  final h = max(1.0, size.height);
  final p = progress.clamp(0.0, 1.0);
  final arch = sin(p * pi);
  final t = tilt.clamp(-1.0, 1.0);
  final xFold = turningNext ? w * (1.0 - p) : w * p;

  // Curved conical fold line: the corner near the user's thumb bends ahead
  // while the center bows softly like supple book paper rather than a ruler.
  final tiltAmount = t * min(46.0, h * 0.09) * arch;
  final belly = min(20.0, w * 0.048) * arch;
  final foldTop = (xFold - tiltAmount).clamp(0.0, w).toDouble();
  final foldBottom = (xFold + tiltAmount).clamp(0.0, w).toDouble();
  final foldMid = ((foldTop + foldBottom) * 0.5 + belly)
      .clamp(0.0, w)
      .toDouble();

  final flapCap = isTwoPageSpread ? min(180.0, w * 0.24) : min(170.0, w * 0.36);
  final maxFlap = turningNext
      ? min(flapCap, (w - xFold) * 0.62)
      : min(flapCap, xFold * 0.62);
  final baseFlap = maxFlap * (0.25 + 0.75 * arch);
  // Subtle conical taper: the grabbed corner rolls slightly wider than the
  // trailing corner, with a fuller curve across the mid-section.
  final topTaper = (1.0 - t * 0.16).clamp(0.76, 1.18);
  final botTaper = (1.0 + t * 0.16).clamp(0.76, 1.18);
  final flapTop = max(0.0, foldTop - baseFlap * topTaper);
  final flapBottom = max(0.0, foldBottom - baseFlap * botTaper);
  final flapMid = max(0.0, foldMid - baseFlap * 1.08);

  return _SinglePageCurlGeometry(
    foldTop: foldTop,
    foldMid: foldMid,
    foldBottom: foldBottom,
    xFold: xFold,
    flapTop: flapTop,
    flapMid: flapMid,
    flapBottom: flapBottom,
    arch: arch,
    tilt: t,
  );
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
    final g = _computeSinglePageCurlGeometry(
      size,
      progress: progress,
      turningNext: turningNext,
      tilt: tilt,
      isTwoPageSpread: false,
    );
    final h = size.height;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(g.foldTop, 0);
    _addOrganicSpineCurve(
      path,
      startX: g.foldTop,
      midX: g.foldMid,
      endX: g.foldBottom,
      height: h,
      tilt: g.tilt,
      arch: g.arch,
      topToBottom: true,
    );
    return path
      ..lineTo(0, h)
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

  Path _buildCurvedStrip({
    required double leftTop,
    required double leftMid,
    required double leftBottom,
    required double rightTop,
    required double rightMid,
    required double rightBottom,
    required double h,
    required double tilt,
    required double arch,
  }) {
    final path = Path()
      ..moveTo(leftTop, 0)
      ..lineTo(rightTop, 0);
    _addOrganicSpineCurve(
      path,
      startX: rightTop,
      midX: rightMid,
      endX: rightBottom,
      height: h,
      tilt: tilt,
      arch: arch,
      topToBottom: true,
    );
    path.lineTo(leftBottom, h);
    _addOrganicSpineCurve(
      path,
      startX: leftTop,
      midX: leftMid,
      endX: leftBottom,
      height: h,
      tilt: tilt,
      arch: arch,
      topToBottom: false,
    );
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final clampedProgress = progress.clamp(0.0, 1.0);
    if (clampedProgress <= 0.0005 || clampedProgress >= 0.9995) return;

    final g = _computeSinglePageCurlGeometry(
      size,
      progress: clampedProgress,
      turningNext: turningNext,
      tilt: tilt,
      isTwoPageSpread: isTwoPageSpread,
    );

    // 1. Two-stage cast shadow onto the revealed underlying page to the right
    // of the curved fold crest (tight contact AO + wide soft penumbra).
    final castWidth =
        min(64.0, w * 0.20) * (0.35 + 0.65 * g.arch);
    if (castWidth > 0.5) {
      final rTop = min(w, g.foldTop + castWidth);
      final rMid = min(w, g.foldMid + castWidth);
      final rBot = min(w, g.foldBottom + castWidth);
      final shadowPath = _buildCurvedStrip(
        leftTop: g.foldTop,
        leftMid: g.foldMid,
        leftBottom: g.foldBottom,
        rightTop: rTop,
        rightMid: rMid,
        rightBottom: rBot,
        h: h,
        tilt: g.tilt,
        arch: g.arch,
      );
      final minX = min(g.foldTop, min(g.foldMid, g.foldBottom));
      final maxX = max(rTop, max(rMid, rBot));
      if (maxX > minX + 0.5) {
        final baseAlpha = (isDarkPaper ? 0.42 : 0.28) * (0.4 + 0.6 * g.arch);
        canvas.drawPath(
          shadowPath,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                shadowColor.withValues(alpha: baseAlpha),
                shadowColor.withValues(alpha: baseAlpha * 0.45),
                shadowColor.withValues(alpha: baseAlpha * 0.14),
                shadowColor.withValues(alpha: 0.0),
              ],
              stops: const [0.0, 0.22, 0.56, 1.0],
            ).createShader(Rect.fromLTRB(minX, 0, maxX, h)),
        );
      }
    }

    // 2. Curled cylindrical backface roll on the left side of the fold crease.
    if (g.flapWidth > 1.0) {
      // Soft ambient drop shadow cast underneath the lifted flap onto the
      // remaining front page.
      final underShadowWidth = min(
        min(g.flapTop, min(g.flapMid, g.flapBottom)),
        26.0 * (0.3 + 0.7 * g.arch),
      );
      if (underShadowWidth > 0.5) {
        final uTop = max(0.0, g.flapTop - underShadowWidth);
        final uMid = max(0.0, g.flapMid - underShadowWidth);
        final uBot = max(0.0, g.flapBottom - underShadowWidth);
        final underShadowPath = _buildCurvedStrip(
          leftTop: uTop,
          leftMid: uMid,
          leftBottom: uBot,
          rightTop: g.flapTop,
          rightMid: g.flapMid,
          rightBottom: g.flapBottom,
          h: h,
          tilt: g.tilt,
          arch: g.arch,
        );
        final underRect = Rect.fromLTRB(
          min(uTop, min(uMid, uBot)),
          0,
          max(g.flapTop, max(g.flapMid, g.flapBottom)),
          h,
        );
        if (underRect.width > 0.5) {
          final underAlpha = (isDarkPaper ? 0.30 : 0.18) * (0.35 + 0.65 * g.arch);
          canvas.drawPath(
            underShadowPath,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [
                  shadowColor.withValues(alpha: underAlpha),
                  shadowColor.withValues(alpha: underAlpha * 0.35),
                  shadowColor.withValues(alpha: 0.0),
                ],
                stops: const [0.0, 0.38, 1.0],
              ).createShader(underRect),
          );
        }
      }

      final flapPath = _buildCurvedStrip(
        leftTop: g.flapTop,
        leftMid: g.flapMid,
        leftBottom: g.flapBottom,
        rightTop: g.foldTop,
        rightMid: g.foldMid,
        rightBottom: g.foldBottom,
        h: h,
        tilt: g.tilt,
        arch: g.arch,
      );

      final flapMinX = min(g.flapTop, min(g.flapMid, g.flapBottom));
      final flapMaxX = max(g.foldTop, max(g.foldMid, g.foldBottom));
      final flapRect = Rect.fromLTRB(flapMinX, 0, flapMaxX, h);
      final outerEdgeShade = Color.lerp(
        backfaceColor,
        shadowColor,
        isDarkPaper ? 0.28 : 0.12,
      )!;
      final midPaper = backfaceColor;
      final rollSpecular = Color.lerp(
        backfaceColor,
        Colors.white,
        isDarkPaper ? 0.10 : 0.36,
      )!;
      final innerCoreShade = Color.lerp(
        backfaceColor,
        shadowColor,
        isDarkPaper ? 0.24 : 0.10,
      )!;
      final innerCreaseShade = Color.lerp(
        backfaceColor,
        shadowColor,
        isDarkPaper ? 0.42 : 0.22,
      )!;

      canvas.drawPath(
        flapPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              outerEdgeShade,
              midPaper,
              rollSpecular,
              innerCoreShade,
              innerCreaseShade,
            ],
            stops: const [0.0, 0.26, 0.62, 0.86, 1.0],
          ).createShader(flapRect),
      );

      // Subtle paper-edge highlight along the free lifted edge of the roll.
      final freeEdgePath = Path()..moveTo(g.flapTop, 0);
      _addOrganicSpineCurve(
        freeEdgePath,
        startX: g.flapTop,
        midX: g.flapMid,
        endX: g.flapBottom,
        height: h,
        tilt: g.tilt,
        arch: g.arch,
        topToBottom: true,
      );
      canvas.drawPath(
        freeEdgePath,
        Paint()
          ..color = isDarkPaper
              ? Colors.white.withValues(alpha: 0.14 * g.arch)
              : Colors.white.withValues(alpha: 0.50 * g.arch)
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
      canvas.drawPath(
        freeEdgePath,
        Paint()
          ..color = isDarkPaper
              ? Colors.black.withValues(alpha: 0.28 * g.arch)
              : shadowColor.withValues(alpha: 0.18 * g.arch)
          ..strokeWidth = 0.8
          ..style = PaintingStyle.stroke,
      );
    }

    // 3. Curved fold crest rim line.
    final creasePath = Path()..moveTo(g.foldTop, 0);
    _addOrganicSpineCurve(
      creasePath,
      startX: g.foldTop,
      midX: g.foldMid,
      endX: g.foldBottom,
      height: h,
      tilt: g.tilt,
      arch: g.arch,
      topToBottom: true,
    );
    canvas.drawPath(
      creasePath,
      Paint()
        ..color = isDarkPaper
            ? Colors.white.withValues(alpha: 0.10)
            : shadowColor.withValues(alpha: 0.18)
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );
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
