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
/// horizontal-drag gestures without being shadowed by [SelectableRegion].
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

/// Interactive page-turn container supporting realistic geometric page curl,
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

class _NovelPageTurnContainerState extends State<NovelPageTurnContainer>
    with SingleTickerProviderStateMixin {
  static const Duration _curlDuration = Duration(milliseconds: 280);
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
      _cancelSlideBridgeDrag();
    }

    if (widget.transitionMode == NovelPageTransitionMode.slide) {
      final targetSlot = _currentSlot;
      if (_pageController == null || modeChanged || pageTopologyChanged) {
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetSlot);
        _slideTopologyGeneration++;
      } else if (_pageController!.hasClients) {
        final currentControllerPage = _pageController!.page?.round();
        if (currentControllerPage != targetSlot) {
          _syncPageControllerTo(targetSlot);
        }
      } else if (topologyChanged) {
        _pageController?.dispose();
        _pageController = PageController(initialPage: targetSlot);
        _slideTopologyGeneration++;
      }
    } else if (modeChanged && _pageController != null) {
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
          _dragTilt = 0.0;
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
      _resetCurlState();
    }
    final localPos = _toContainerLocal(details.globalPosition);
    _isDraggingCurl = true;
    _curlStartX = localPos.dx;
    _curlStartY = localPos.dy;
    _lastDragDeltaX = 0.0;
    _curlDirection = 0;
    _curlTargetIndex = null;
    _pendingTurnCommit = false;
    _dragTilt = 0.0;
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
    final dragSpan = min(viewportSize.width, 480.0);
    final rawProgress = (dxTotal.abs() / dragSpan).clamp(0.0, 1.0);
    final height = max(1.0, viewportSize.height);
    final dyNorm = ((localPos.dy - _curlStartY) / (height * 0.5))
        .clamp(-1.0, 1.0);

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
          (_lastDragDeltaX < -24.0 || velocity < -300.0)) {
        widget.onReachedEndPastLast?.call();
      }
      _resetCurlState();
      return;
    }

    final progress = _curlController.value;
    final velocityMatchesDirection = _curlDirection == 1
        ? velocity <= 300.0
        : velocity >= -300.0;
    final shouldComplete =
        (progress >= 0.30 && velocityMatchesDirection) ||
        (_curlDirection == 1 && velocity <= -300.0) ||
        (_curlDirection == -1 && velocity >= 300.0);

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
    final velocityBoost = (velocity.abs() / 1600.0).clamp(0.0, 0.55);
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
    if (_eInkDragDeltaX <= -36.0 || velocity <= -250.0) {
      _goNext();
    } else if (_eInkDragDeltaX >= 36.0 || velocity >= 250.0) {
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
        child: PageView.builder(
          key: ValueKey('slide_pv_${_effectiveStep}_$_slideTopologyGeneration'),
          controller: controller,
          physics: widget.canDrag
              ? const PageScrollPhysics()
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
    final isTwoPageSpread = _effectiveStep > 1;

    // Build page panes outside AnimatedBuilder so 60-120Hz curl ticks only
    // update ClipPath & CustomPaint without rebuilding pageBuilder trees.
    final activePane = _wrapPagePane(context, activeIndex);
    final Widget? underPane = hasCurlTarget
        ? (turningNext ? _wrapPagePane(context, targetIndex) : activePane)
        : null;
    final Widget? topPane = hasCurlTarget
        ? (turningNext ? activePane : _wrapPagePane(context, targetIndex))
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: bridge.onTapUp,
      onHorizontalDragStart: bridge.onHorizontalDragStart,
      onHorizontalDragUpdate: bridge.onHorizontalDragUpdate,
      onHorizontalDragEnd: bridge.onHorizontalDragEnd,
      onHorizontalDragCancel: bridge.onHorizontalDragCancel,
      child: AnimatedBuilder(
        animation: _curlController,
        builder: (context, _) {
          final progress = _curlController.value;
          final isCurling = hasCurlTarget && progress > 0.0005;

          if (!isCurling) {
            return SizedBox.expand(child: activePane);
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              underPane!,
              ClipPath(
                clipper: _GeometricCurlClipper(
                  progress: progress,
                  turningNext: turningNext,
                  tilt: _dragTilt,
                ),
                child: topPane!,
              ),
              IgnorePointer(
                child: CustomPaint(
                  size: viewportSize,
                  painter: _GeometricCurlPainter(
                    progress: progress,
                    turningNext: turningNext,
                    tilt: _dragTilt,
                    backfaceColor: widget.backfaceColor,
                    shadowColor: widget.shadowColor,
                    isTwoPageSpread: isTwoPageSpread,
                    isDarkPaper: isDarkPaper,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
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
