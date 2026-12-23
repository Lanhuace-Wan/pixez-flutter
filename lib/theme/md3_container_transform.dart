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

import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart' show PredictiveBackEvent, SwipeEdge;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_transitions.dart';

/// MD3 container transform source: wraps a closed widget (e.g. a list card)
/// and, on [open], grows it into a full-screen page via
/// [Md3ContainerTransformRoute].
///
/// While the route is alive the in-place closed widget is hidden (layout and
/// state preserved) so it never double-draws with the flying container; it
/// reappears exactly when the reverse animation is dismissed.
///
/// Falls back to [Leader.push] under Fluent, [Md3MotionPolicy.isInstant], or
/// when the closed widget cannot be measured.
class Md3OpenContainer extends StatefulWidget {
  const Md3OpenContainer({
    super.key,
    required this.closedBuilder,
    required this.openBuilder,
    this.closedRadius = 12.0,
    this.closedColor,
    this.openColor,
    this.useRootNavigator = false,
  });

  final Widget Function(BuildContext context, VoidCallback open) closedBuilder;
  final WidgetBuilder openBuilder;
  final double closedRadius;
  final Color? closedColor;
  final Color? openColor;
  final bool useRootNavigator;

  @override
  State<Md3OpenContainer> createState() => _Md3OpenContainerState();
}

class _Md3OpenContainerState extends State<Md3OpenContainer> {
  final GlobalKey _closedKey = GlobalKey(debugLabel: 'md3_open_container');
  bool _hidden = false;
  Animation<double>? _routeAnimation;
  Md3ContainerTransformRoute<dynamic>? _activeRoute;

  static void _noop() {}

  Rect? _measure(NavigatorState navigator) {
    if (!mounted) return null;
    final closedBox = _closedKey.currentContext?.findRenderObject();
    final navBox = navigator.context.findRenderObject();
    if (closedBox is! RenderBox ||
        navBox is! RenderBox ||
        !closedBox.attached ||
        !navBox.attached ||
        !closedBox.hasSize ||
        !navBox.hasSize) {
      return null;
    }
    final origin = closedBox.localToGlobal(Offset.zero, ancestor: navBox);
    final rect = origin & closedBox.size;
    if (rect.isEmpty || !rect.isFinite) return null;
    final bounds = Offset.zero & navBox.size;
    // Fully off-screen (scrolled away / recycled position) => unusable.
    if (!rect.overlaps(bounds)) return null;
    return rect;
  }

  void _handleRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      _detachRoute();
      if (mounted && _hidden) {
        setState(() => _hidden = false);
      }
    }
  }

  void _detachRoute() {
    _routeAnimation?.removeStatusListener(_handleRouteStatus);
    _routeAnimation = null;
  }

  void open() {
    if (_hidden) return;
    final navigator = Navigator.of(
      context,
      rootNavigator: widget.useRootNavigator,
    );
    final bool isFluent = Leader.isFluent;
    final TargetPlatform platform = Theme.of(context).platform;
    final bool isApple =
        platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
    final Rect? sourceRect =
        (isFluent || isApple || Md3MotionPolicy.isInstant(context))
        ? null
        : _measure(navigator);
    if (sourceRect == null) {
      Leader.push(
        context,
        widget.openBuilder(context),
        rootNavigator: widget.useRootNavigator,
      );
      return;
    }
    final colorScheme = Theme.of(context).colorScheme;
    final route = Md3ContainerTransformRoute<dynamic>(
      builder: widget.openBuilder,
      closedBuilder: (ctx) => widget.closedBuilder(ctx, _noop),
      sourceRect: sourceRect,
      sourceRectResolver: () => _measure(navigator),
      closedRadius: widget.closedRadius,
      closedColor: widget.closedColor ?? colorScheme.surfaceContainerLow,
      openColor: widget.openColor ?? colorScheme.surface,
      reducedMotion: Md3MotionPolicy.isReduced(context),
    );
    _activeRoute = route;
    navigator.push(route);
    _detachRoute();
    final animation = route.animation;
    if (animation != null && !animation.isDismissed) {
      _routeAnimation = animation;
      animation.addStatusListener(_handleRouteStatus);
    }
    // Safety net: the route is disposed after it is dismissed / removed.
    route.completed.whenComplete(() {
      if (identical(_activeRoute, route)) {
        _activeRoute = null;
        if (mounted && _hidden) setState(() => _hidden = false);
      }
    });
    setState(() => _hidden = true);
  }

  @override
  void dispose() {
    _detachRoute();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Visibility(
      visible: !_hidden,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: KeyedSubtree(
        key: _closedKey,
        child: widget.closedBuilder(context, open),
      ),
    );
  }
}

/// MD3 container transform page route (closed card -> full-screen page).
///
/// Forward (500ms, emphasized): the container's bounds follow an arc from the
/// source rect to the full screen while its corner radius morphs
/// `closedRadius -> 0` and its color `closedColor -> openColor`; the closed
/// content fades out over 0–35%, the open page (laid out at full size from
/// frame 0, only clipped by the container) fades in over 30–85%, and a scrim
/// deepens behind the container. Reverse (350ms, emphasized accelerate)
/// re-measures the source at pop time and shrinks back into it, or shrinks and
/// fades toward the center when the source is gone.
///
/// Also implements the MD3 predictive back visual (scale to 90%, 28dp corners,
/// edge-following shift) by observing the platform back gesture directly, as
/// the app-wide `FadeForwardsPageTransitionsBuilder` does not forward gesture
/// progress to routes.
/// Exposes whether a subtree is being rendered as the non-interactive fading
/// closed-card copy inside [Md3ContainerTransformRoute], allowing shared
/// elements (such as novel cover thumbnails) to hide their static duplicate
/// while the real Hero cover flies overhead.
class Md3ContainerTransformScope extends InheritedWidget {
  const Md3ContainerTransformScope({
    super.key,
    required this.isFadingClosedCopy,
    required super.child,
  });

  final bool isFadingClosedCopy;

  static bool isFadingClosedCopyOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<Md3ContainerTransformScope>()
            ?.isFadingClosedCopy ??
        false;
  }

  @override
  bool updateShouldNotify(covariant Md3ContainerTransformScope oldWidget) =>
      isFadingClosedCopy != oldWidget.isFadingClosedCopy;
}

class Md3ContainerTransformRoute<T> extends PageRoute<T> {
  Md3ContainerTransformRoute({
    required this.builder,
    required this.closedBuilder,
    required Rect sourceRect,
    this.sourceRectResolver,
    this.closedRadius = 12.0,
    required this.closedColor,
    required this.openColor,
    this.reducedMotion = false,
    super.settings,
  }) : _sourceRect = sourceRect;

  /// Builds the open (destination) page.
  final WidgetBuilder builder;

  /// Builds a non-interactive copy of the closed widget shown inside the
  /// container while it fades out.
  final WidgetBuilder closedBuilder;

  /// Re-measures the source rect (in navigator coordinates) at pop time.
  /// Returns null when the source is unmounted or off-screen.
  final Rect? Function()? sourceRectResolver;

  final double closedRadius;
  final Color closedColor;
  final Color openColor;

  /// OS reduce-motion: collapse to a short opacity-only crossfade.
  final bool reducedMotion;

  /// MD3 predictive back target corner radius.
  static const double predictiveBackRadius = 28.0;

  /// MD3 predictive back minimum scale.
  static const double predictiveBackMinScale = 0.90;

  Rect _sourceRect;
  bool _sourceLost = false;

  /// Current source rect (navigator coordinates) the container grows from /
  /// shrinks into.
  Rect get sourceRect => _sourceRect;

  /// True when the reverse transition fades toward the center because the
  /// source widget is gone or off-screen.
  bool get sourceLost => _sourceLost;

  AnimationController? _backController;
  _Md3BackGestureObserver? _backObserver;
  SwipeEdge _backEdge = SwipeEdge.left;
  Offset? _backStartTouch;
  Offset? _backTouch;
  bool _backGestureActive = false;

  /// Current predictive back progress (0 = idle, 1 = fully dragged).
  double get predictiveBackProgress => _backController?.value ?? 0.0;

  /// Whether a predictive back gesture is currently being tracked.
  bool get predictiveBackActive => _backGestureActive;

  /// Container bounds / corner radius painted by the most recent transition
  /// frame (navigator coordinates). Exposed for geometry tests.
  @visibleForTesting
  Rect? debugContainerRect;

  @visibleForTesting
  double? debugContainerRadius;

  Animation<double>? _cachedAnimation;
  Animation<double>? _openOpacity;
  Animation<double>? _closedOpacity;
  Listenable? _merged;
  Widget? _closedCopy;
  MaterialRectArcTween? _arcTween;

  bool get _instant => Md3MotionPolicy.isInstant();

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get opaque => true;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => _instant
      ? Duration.zero
      : (reducedMotion ? Md3MotionPolicy.reducedFadeDuration : AppMotion.long2);

  @override
  Duration get reverseTransitionDuration => _instant
      ? Duration.zero
      : (reducedMotion
            ? Md3MotionPolicy.reducedFadeDuration
            : AppMotion.medium3);

  /// The page underneath must stay perfectly still (only the scrim deepens).
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  void install() {
    super.install();
    _backController = AnimationController(
      vsync: navigator!,
      duration: AppMotion.short3,
    );
    _backObserver = _Md3BackGestureObserver(this);
    WidgetsBinding.instance.addObserver(_backObserver!);
  }

  @override
  bool didPop(T? result) {
    controller?.reverseDuration = reverseTransitionDuration;
    _remeasureSource();
    // Re-measure again once the underlying route has been laid out onstage
    // (it was offstage while this opaque route was settled).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (animation?.status == AnimationStatus.reverse) {
        _remeasureSource();
      }
    });
    return super.didPop(result);
  }

  void _remeasureSource() {
    final resolver = sourceRectResolver;
    if (resolver == null) return;
    final rect = resolver();
    if (rect == null) {
      _sourceLost = true;
    } else {
      _sourceLost = false;
      _sourceRect = rect;
    }
  }

  @override
  void dispose() {
    final observer = _backObserver;
    if (observer != null) {
      WidgetsBinding.instance.removeObserver(observer);
    }
    _backObserver = null;
    _backController?.dispose();
    _backController = null;
    _cachedAnimation = null;
    _openOpacity = null;
    _closedOpacity = null;
    _merged = null;
    _closedCopy = null;
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Predictive back
  // ---------------------------------------------------------------------------

  bool _canStartBackGesture(PredictiveBackEvent event) {
    if (event.isButtonEvent || reducedMotion || _instant) return false;
    if (_backController == null) return false;
    return isCurrent && popGestureEnabled;
  }

  void _setOverlayOpaque(bool value) {
    if (overlayEntries.isNotEmpty) {
      overlayEntries.first.opaque = value;
    }
  }

  bool _handleBackStart(PredictiveBackEvent event) {
    if (!_canStartBackGesture(event)) return false;
    _backGestureActive = true;
    _backEdge = event.swipeEdge;
    _backStartTouch = event.touchOffset;
    _backTouch = event.touchOffset;
    _backController!.stop();
    _backController!.value = event.progress.clamp(0.0, 1.0);
    // Reveal the route below while the container shrinks.
    _setOverlayOpaque(false);
    return true;
  }

  void _handleBackUpdate(PredictiveBackEvent event) {
    if (!_backGestureActive || _backController == null || !isCurrent) return;
    _backTouch = event.touchOffset ?? _backTouch;
    _backController!.value = event.progress.clamp(0.0, 1.0);
  }

  void _restoreBackState() {
    final controller = _backController;
    if (controller == null) return;
    controller
        .animateBack(0.0, curve: AppMotion.emphasizedDecelerate)
        .whenCompleteOrCancel(() {
          if (!_backGestureActive &&
              isActive &&
              (animation?.isCompleted ?? false) &&
              predictiveBackProgress == 0.0) {
            _setOverlayOpaque(opaque);
          }
        });
  }

  void _handleBackCommit() {
    if (!_backGestureActive) return;
    _backGestureActive = false;
    // Freeze the current predictive progress: the reverse transition shrinks
    // from the scaled/rounded container back into the source card.
    _backController?.stop();
    if (!isCurrent) {
      _backController?.value = 0.0;
      _setOverlayOpaque(opaque);
      return;
    }
    final nav = navigator;
    if (nav == null) {
      _restoreBackState();
      return;
    }
    nav.maybePop().then((bool popped) {
      if (!popped && isActive && !_backGestureActive) {
        _restoreBackState();
      }
    });
  }

  void _handleBackCancel() {
    if (!_backGestureActive) return;
    _backGestureActive = false;
    _restoreBackState();
  }

  Rect _predictiveRect(Rect full, double p) {
    if (p <= 0.0) return full;
    final scale = 1.0 - (1.0 - predictiveBackMinScale) * p;
    final offset = _predictiveOffset(full.size, p);
    return Rect.fromCenter(
      center: full.center + offset,
      width: full.width * scale,
      height: full.height * scale,
    );
  }

  Offset _predictiveOffset(Size size, double p) {
    final xShift = (size.width / 20.0 - 8.0).clamp(0.0, double.infinity);
    final dx = (_backEdge == SwipeEdge.left ? xShift : -xShift) * p;
    double dy = 0.0;
    final start = _backStartTouch;
    final touch = _backTouch;
    if (start != null && touch != null && size.height > 0) {
      final yShift = (size.height / 20.0 - 8.0).clamp(0.0, double.infinity);
      final rel = ((touch.dy - start.dy) / size.height).clamp(-1.0, 1.0);
      dy = rel * yShift * p;
    }
    return Offset(dx, dy);
  }

  Matrix4 _predictiveMatrix(Rect full, double p) {
    if (p <= 0.0) return Matrix4.identity();
    final scale = 1.0 - (1.0 - predictiveBackMinScale) * p;
    final offset = _predictiveOffset(full.size, p);
    final c = full.center;
    return Matrix4.translationValues(c.dx + offset.dx, c.dy + offset.dy, 0.0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1.0))
      ..multiply(Matrix4.translationValues(-c.dx, -c.dy, 0.0));
  }

  // ---------------------------------------------------------------------------
  // Page + transitions
  // ---------------------------------------------------------------------------

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return builder(context);
  }

  void _ensureAnimations(Animation<double> animation) {
    if (identical(_cachedAnimation, animation) && _merged != null) return;
    _cachedAnimation = animation;
    if (reducedMotion) {
      _openOpacity = kAlwaysCompleteAnimation;
      _closedOpacity = kAlwaysDismissedAnimation;
    } else {
      _openOpacity = animation.drive(
        const _ContainerThresholdTween(begin: 0.22, end: 0.82, invert: false),
      );
      _closedOpacity = animation.drive(
        const _ContainerThresholdTween(begin: 0.0, end: 0.30, invert: true),
      );
    }
    _merged = Listenable.merge(<Listenable>[
      animation,
      if (_backController != null) _backController!,
    ]);
  }

  static double _evaluateCurvedProgress(Animation<double> animation) {
    final t = animation.value;
    if (t <= 0.0 || t >= 1.0) return t.clamp(0.0, 1.0);
    final isReverse =
        animation.status == AnimationStatus.reverse ||
        animation.status == AnimationStatus.dismissed;
    // Both forward and reverse persistent container flights use the MD3
    // emphasized ease-in-out curve so returning containers decelerate
    // weightlessly into the source card in exact lockstep with shared-element
    // cover Heroes (zero final-5% pop snap).
    return isReverse
        ? 1.0 - AppMotion.emphasized.transform(1.0 - t)
        : AppMotion.emphasized.transform(t);
  }

  double _curvedProgress(Animation<double> animation) =>
      _evaluateCurvedProgress(animation);

  Rect _arcRect(Rect begin, Rect end, double t) {
    final cached = _arcTween;
    if (cached == null || cached.begin != begin || cached.end != end) {
      _arcTween = MaterialRectArcTween(begin: begin, end: end);
    }
    return _arcTween!.transform(t)!;
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    _ensureAnimations(animation);
    final scrimBase = Theme.of(context).colorScheme.scrim;
    final closedCopy = _closedCopy ??= Md3ContainerTransformScope(
      isFadingClosedCopy: true,
      child: IgnorePointer(
        child: HeroMode(
          enabled: false,
          child: RepaintBoundary(child: Builder(builder: closedBuilder)),
        ),
      ),
    );
    final openChild = RepaintBoundary(
      child: FadeTransition(opacity: _openOpacity!, child: child),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final full = Offset.zero & constraints.biggest;
        return AnimatedBuilder(
          animation: _merged!,
          child: openChild,
          builder: (context, cachedOpenChild) {
            final t = animation.value.clamp(0.0, 1.0);
            final ct = _curvedProgress(animation);
            final p = reducedMotion ? 0.0 : predictiveBackProgress;
            final openRect = _predictiveRect(full, p);
            final openRadius = predictiveBackRadius * p;

            Rect containerRect;
            double radius;
            double groupOpacity = 1.0;
            if (reducedMotion) {
              containerRect = full;
              radius = 0.0;
              groupOpacity = t;
            } else if (_sourceLost) {
              final small = Rect.fromCenter(
                center: openRect.center,
                width: openRect.width * 0.8,
                height: openRect.height * 0.8,
              );
              containerRect = Rect.lerp(small, openRect, ct)!;
              radius = lerpDouble(predictiveBackRadius, openRadius, ct)!;
              groupOpacity = const Interval(0.0, 0.6).transform(t);
            } else {
              containerRect = _arcRect(_sourceRect, openRect, ct);
              radius = lerpDouble(closedRadius, openRadius, ct)!;
            }
            radius = radius.clamp(0.0, double.infinity);
            debugContainerRect = containerRect;
            debugContainerRadius = radius;

            final bool settled =
                t >= 1.0 && p <= 0.0 && !_backGestureActive;
            final bool needsOpenClip =
                radius > 0.5 || containerRect != full;
            final Clip containerClip = radius > 0.5
                ? Clip.antiAlias
                : Clip.hardEdge;
            final double scrimAlpha = reducedMotion ? 0.0 : 0.32 * ct;

            Widget background;
            if (settled) {
              background = const SizedBox.shrink();
            } else {
              background = Stack(
                fit: StackFit.expand,
                children: [
                  IgnorePointer(
                    child: ColoredBox(
                      color: scrimAlpha > 0.001
                          ? scrimBase.withValues(alpha: scrimAlpha)
                          : const Color(0x00000000),
                    ),
                  ),
                  Positioned.fromRect(
                    rect: containerRect,
                    child: ClipRRect(
                      clipBehavior: containerClip,
                      borderRadius: BorderRadius.circular(radius),
                      child: ColoredBox(
                        color: Color.lerp(
                          closedColor,
                          openColor,
                          reducedMotion ? 1.0 : ct,
                        )!,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 0.0,
                              top: 0.0,
                              width: _sourceRect.width,
                              child: Transform.scale(
                                scale: _sourceRect.width > 0.0
                                    ? (containerRect.width / _sourceRect.width)
                                    : 1.0,
                                alignment: Alignment.topLeft,
                                child: FadeTransition(
                                  opacity: _closedOpacity!,
                                  child: closedCopy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }

            // Invariant tree shape: the page child always sits at the same
            // depth so its State is never remounted when the route settles.
            return Opacity(
              opacity: groupOpacity.clamp(0.0, 1.0),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: Offstage(offstage: settled, child: background),
                  ),
                  ClipRRect(
                    clipper: _RRectClipper(
                      RRect.fromRectAndRadius(
                        containerRect,
                        Radius.circular(radius),
                      ),
                    ),
                    clipBehavior: needsOpenClip
                        ? (radius > 0.5 ? Clip.antiAlias : Clip.hardEdge)
                        : Clip.none,
                    child: Transform(
                      transform: _predictiveMatrix(full, p),
                      child: cachedOpenChild,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  String get debugLabel => '${super.debugLabel}(Md3ContainerTransform)';
}

class _RRectClipper extends CustomClipper<RRect> {
  const _RRectClipper(this.rrect);

  final RRect rrect;

  @override
  RRect getClip(Size size) => rrect;

  @override
  bool shouldReclip(covariant _RRectClipper oldClipper) =>
      oldClipper.rrect != rrect;
}

class _Md3BackGestureObserver with WidgetsBindingObserver {
  _Md3BackGestureObserver(this.route);

  final Md3ContainerTransformRoute<dynamic> route;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      route._handleBackStart(backEvent);

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) =>
      route._handleBackUpdate(backEvent);

  @override
  void handleCommitBackGesture() => route._handleBackCommit();

  @override
  void handleCancelBackGesture() => route._handleBackCancel();
}

/// Evaluates fade-through opacity thresholds directly in curved container
/// progress space (`ct`), keeping crossfades symmetric and smooth on both push
/// and pop flights without registering listeners.
class _ContainerThresholdTween extends Animatable<double> {
  const _ContainerThresholdTween({
    required this.begin,
    required this.end,
    required this.invert,
  });

  final double begin;
  final double end;
  final bool invert;

  double _map(double ct) {
    final double span = end - begin;
    final double raw = span <= 0.0
        ? (ct >= end ? 1.0 : 0.0)
        : ((ct - begin) / span).clamp(0.0, 1.0);
    return invert ? 1.0 - raw : raw;
  }

  @override
  double transform(double t) => _map(AppMotion.emphasized.transform(t));

  @override
  double evaluate(Animation<double> animation) =>
      _map(Md3ContainerTransformRoute._evaluateCurvedProgress(animation));
}
