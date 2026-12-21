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

import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_transitions.dart';

/// Per-list coordinator for the opt-in MD3 staggered entrance.
///
/// One [AnimationController] per list (not per item). A new "generation" only
/// starts when the owner [arm]s it before a fresh fetch / pull-to-refresh and
/// the list later builds with a different first item. Paging (fetchNext),
/// rebuilds, tab switches and route returns never start a generation, and once
/// the controller has completed every item renders at its resting state.
class Md3StaggerController {
  Md3StaggerController({required TickerProvider vsync})
    : _controller = AnimationController(
        vsync: vsync,
        duration: totalDuration,
        value: 1.0,
      );

  static const int maxAnimatedItems = 8;
  static const Duration itemDuration = AppMotion.medium3; // 350ms
  static const Duration staggerStep = Duration(milliseconds: 30);
  static const double offsetY = 16.0;
  static const Duration totalDuration = Duration(
    milliseconds: 350 + 30 * (maxAnimatedItems - 1),
  );

  final AnimationController _controller;
  int _generation = 0;
  bool _pendingStart = false;
  bool _armed = false;
  Object? _armedAgainst;
  Object? _lastFirst;
  bool _disposed = false;

  /// Bumped every time a staggered entrance starts. 0 = never animated.
  int get generation => _generation;

  /// Whether a generation is currently running (or about to start this frame).
  bool get isActive => _pendingStart || _controller.isAnimating;

  Animation<double> get animation => _controller;

  /// Whether the staggered entrance may run for the current context.
  static bool isEnabled(BuildContext context) {
    if (!userSetting.staggeredListEntrance) return false;
    if (Md3MotionPolicy.isInstant(context)) return false;
    if (Md3MotionPolicy.isReduced(context)) return false;
    return true;
  }

  /// Call right before starting a fresh fetch / refresh (never for paging).
  void arm() {
    _armed = true;
    _armedAgainst = _lastFirst;
  }

  /// Cancel a pending arm (e.g. the fetch failed).
  void disarm() {
    _armed = false;
    _armedAgainst = null;
  }

  /// Call from the list build with the identity of the first visible item.
  /// Starts a new generation when armed and the data set was replaced.
  void sync(BuildContext context, Object? firstItem) {
    _lastFirst = firstItem;
    if (!_armed || firstItem == null || identical(firstItem, _armedAgainst)) {
      return;
    }
    disarm();
    if (!isEnabled(context)) return;
    _generation++;
    _pendingStart = true;
    final int generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || generation != _generation) return;
      _pendingStart = false;
      _controller.forward(from: 0.0);
    });
  }

  /// Whether the item at [index] should run the entrance for the current
  /// generation.
  bool shouldAnimate(int index) =>
      _generation > 0 && index >= 0 && index < maxAnimatedItems && isActive;

  /// Eased 0→1 progress for the item at [index].
  double progressFor(int index) {
    final double t = _pendingStart ? 0.0 : _controller.value;
    final double totalMs = totalDuration.inMilliseconds.toDouble();
    final double start = (staggerStep.inMilliseconds * index) / totalMs;
    final double end =
        (staggerStep.inMilliseconds * index + itemDuration.inMilliseconds) /
        totalMs;
    return Interval(
      start,
      end.clamp(0.0, 1.0),
      curve: AppMotion.emphasizedDecelerate,
    ).transform(t);
  }

  void dispose() {
    _disposed = true;
    _controller.dispose();
  }
}

class _StaggerItemAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _StaggerItemAnimation(this.controller, this.index);

  final Md3StaggerController controller;
  final int index;

  @override
  Animation<double> get parent => controller.animation;

  @override
  double get value => controller.progressFor(index);
}

/// Wraps one feed item. Fades in and rises [Md3StaggerController.offsetY]→0.
///
/// Until the owning list has run its first entrance (generation 0, e.g. the
/// setting is off) this returns [child] unchanged, so default users pay
/// nothing. Afterwards the wrapper depth stays invariant so item state is
/// never rebuilt by animation start/stop.
class Md3StaggeredEntrance extends StatefulWidget {
  const Md3StaggeredEntrance({
    super.key,
    required this.index,
    required this.controller,
    required this.child,
  });

  final int index;
  final Md3StaggerController? controller;
  final Widget child;

  @override
  State<Md3StaggeredEntrance> createState() => _Md3StaggeredEntranceState();
}

class _Md3StaggeredEntranceState extends State<Md3StaggeredEntrance> {
  int _generation = -1;
  int _index = -1;
  Animation<double> _progress = kAlwaysCompleteAnimation;

  @override
  Widget build(BuildContext context) {
    final Md3StaggerController? controller = widget.controller;
    if (controller == null || controller.generation == 0) {
      return widget.child;
    }
    if (_generation != controller.generation || _index != widget.index) {
      _generation = controller.generation;
      _index = widget.index;
      _progress = controller.shouldAnimate(widget.index)
          ? _StaggerItemAnimation(controller, widget.index)
          : kAlwaysCompleteAnimation;
    }
    final Animation<double> progress = _progress;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: progress,
        child: AnimatedBuilder(
          animation: progress,
          child: widget.child,
          builder: (context, child) => Transform.translate(
            offset: Offset(
              0.0,
              (1.0 - progress.value) * Md3StaggerController.offsetY,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
