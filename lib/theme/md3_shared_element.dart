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
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart' show RenderImage;
import 'package:flutter/services.dart' show PredictiveBackEvent, SwipeEdge;
import 'package:material_ui/material_ui.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_container_transform.dart';
import 'package:pixez/theme/md3_transitions.dart';

/// Fraction of the flight (measured from its landing end) during which the
/// landing-side hero child crossfades over the take-off child.
const double _kCrossfadeWindow = 0.35;

/// MD3 predictive-back spec values.
const double _kPredictiveBackMinScale = 0.90;
const double _kPredictiveBackMaxRadius = 28.0;
const double _kPredictiveBackDivisionFactor = 20.0;
const double _kPredictiveBackMargin = 8.0;

/// Maximum scrim opacity painted over the still background page.
const double _kScrimMaxAlpha = 0.32;

bool _isCupertino(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

/// Routes whose shared elements use the MD3 continuity shuttle + emphasized
/// curve (illust arc flight, novel container transform cover flight, search
/// bar expansion).
bool _isContinuityRoute(ModalRoute<dynamic>? route) =>
    route is Md3SharedElementPageRoute ||
    route is Md3ContainerTransformRoute ||
    route is Md3SearchExpandPageRoute;

Tween<Rect?> _md3ArcRectTween(Rect? begin, Rect? end) =>
    MaterialRectArcTween(begin: begin, end: end);

/// MD3 continuity shared element (arc Hero flight).
///
/// - Flies along a [MaterialRectArcTween] arc.
/// - On push the shuttle renders the SOURCE hero child (already decoded), so
///   the flight is never blank; the destination child crossfades in over the
///   last ~35% of the flight once it has a decoded image.
/// - Corner radius lerps between [closedRadius] (card side) and [openRadius]
///   (detail side); content is cover-fitted so tall/wide art never distorts.
/// - [tag] == null, E-Ink / "no transition animations" (instant) or OS
///   reduce-motion ⇒ plain [child] with no Hero.
///
/// The custom shuttle only engages for flights into / out of an
/// [Md3SharedElementPageRoute] or [Md3ContainerTransformRoute]; every other flight keeps the framework
/// default shuttle so existing Hero pairs (avatars, zoom page) are unchanged.
class Md3SharedElement extends StatelessWidget {
  const Md3SharedElement({
    super.key,
    required this.tag,
    required this.child,
    this.closedRadius = 12.0,
    this.openRadius = 0.0,
    this.shape = BoxShape.rectangle,
    this.fit = BoxFit.cover,
    this.closedAlignment = Alignment.center,
    this.openAlignment,
  });

  /// Circular shared-element preset (e.g. `PainterAvatar` -> `UsersPage`)
  /// preserving a true circle along every frame of the arc flight without
  /// square-corner or squircle clipping artifacts.
  const Md3SharedElement.circle({
    super.key,
    required this.tag,
    required this.child,
    this.fit = BoxFit.cover,
  }) : closedRadius = 999.0,
       openRadius = 999.0,
       shape = BoxShape.circle,
       closedAlignment = Alignment.center,
       openAlignment = Alignment.center;

  final Object? tag;
  final Widget child;
  final double closedRadius;
  final double openRadius;
  final BoxShape shape;
  final BoxFit fit;
  final Alignment closedAlignment;
  final Alignment? openAlignment;

  Alignment get _resolvedOpenAlignment =>
      openAlignment ??
      (shape == BoxShape.circle || fit == BoxFit.contain
          ? Alignment.center
          : Alignment.topCenter);

  @override
  Widget build(BuildContext context) {
    final Object? heroTag = tag;
    if (heroTag == null ||
        Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context)) {
      return child;
    }
    if (Md3ContainerTransformScope.isFadingClosedCopyOf(context)) {
      return Visibility(
        visible: false,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: child,
      );
    }
    final bool inSharedRoute = _isContinuityRoute(ModalRoute.of(context));
    return _Md3Hero(
      tag: heroTag,
      closedRadius: closedRadius,
      openRadius: openRadius,
      shape: shape,
      fit: fit,
      closedAlignment: closedAlignment,
      openAlignment: _resolvedOpenAlignment,
      createRectTween: _md3ArcRectTween,
      flightShuttleBuilder: _md3FlightShuttleBuilder,
      curve: inSharedRoute ? AppMotion.emphasized : Curves.fastOutSlowIn,
      child: child,
    );
  }
}

/// Hero subclass carrying the shared-element geometry so the shuttle builder
/// can read both ends of the flight without ancestor lookups.
class _Md3Hero extends Hero {
  const _Md3Hero({
    required super.tag,
    required super.child,
    required this.closedRadius,
    required this.openRadius,
    required this.shape,
    required this.fit,
    required this.closedAlignment,
    required this.openAlignment,
    super.createRectTween,
    super.flightShuttleBuilder,
    super.curve,
  });

  final double closedRadius;
  final double openRadius;
  final BoxShape shape;
  final BoxFit fit;
  final Alignment closedAlignment;
  final Alignment openAlignment;
}

Size? _laidOutSize(BuildContext context) {
  final RenderObject? box = context.findRenderObject();
  if (box is RenderBox && box.hasSize && box.size.isFinite) {
    return box.size;
  }
  return null;
}

Widget _md3FlightShuttleBuilder(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final Hero fromHero = fromHeroContext.widget as Hero;
  final Hero toHero = toHeroContext.widget as Hero;
  final bool isPush = flightDirection == HeroFlightDirection.push;
  final ModalRoute<dynamic>? sharedSide = ModalRoute.of(
    isPush ? toHeroContext : fromHeroContext,
  );
  if (fromHero is! _Md3Hero ||
      toHero is! _Md3Hero ||
      !_isContinuityRoute(sharedSide)) {
    return _defaultShuttle(
      animation,
      flightDirection,
      fromHeroContext,
      toHeroContext,
      toHero,
    );
  }
  final _Md3Hero cardHero = isPush ? fromHero : toHero;
  final _Md3Hero detailHero = isPush ? toHero : fromHero;
  final Size? fromSize = _laidOutSize(fromHeroContext);
  final Size? toSize = _laidOutSize(toHeroContext);
  return _Md3SharedElementShuttle(
    animation: animation,
    isPush: isPush,
    fromChild: fromHero.child,
    toChild: toHero.child,
    fromSize: fromSize,
    toSize: toSize,
    cardSize: isPush ? fromSize : toSize,
    detailSize: isPush ? toSize : fromSize,
    fromFit: fromHero.fit,
    toFit: toHero.fit,
    cardRadius: cardHero.closedRadius,
    detailRadius: detailHero.openRadius,
    cardShape: cardHero.shape,
    detailShape: detailHero.shape,
    closedAlignment: cardHero.closedAlignment,
    openAlignment: detailHero.openAlignment,
  );
}

/// Mirrors the framework's default shuttle (destination child + padding lerp).
Widget _defaultShuttle(
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
  Hero toHero,
) {
  final MediaQueryData? toMediaQueryData = MediaQuery.maybeOf(toHeroContext);
  final MediaQueryData? fromMediaQueryData = MediaQuery.maybeOf(
    fromHeroContext,
  );
  if (toMediaQueryData == null || fromMediaQueryData == null) {
    return toHero.child;
  }
  final EdgeInsets fromHeroPadding = fromMediaQueryData.padding;
  final EdgeInsets toHeroPadding = toMediaQueryData.padding;
  return AnimatedBuilder(
    animation: animation,
    builder: (BuildContext context, Widget? child) {
      return MediaQuery(
        data: toMediaQueryData.copyWith(
          padding: (flightDirection == HeroFlightDirection.push)
              ? EdgeInsetsTween(
                  begin: fromHeroPadding,
                  end: toHeroPadding,
                ).evaluate(animation)
              : EdgeInsetsTween(
                  begin: toHeroPadding,
                  end: fromHeroPadding,
                ).evaluate(animation),
        ),
        child: toHero.child,
      );
    },
  );
}

bool _subtreeHasDecodedImage(RenderObject root) {
  bool found = false;
  void visit(RenderObject node) {
    if (found) return;
    if (node is RenderImage && node.image != null) {
      found = true;
      return;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return found;
}

/// In-flight widget: take-off child at the bottom, landing child crossfading
/// on top (only once it has a decoded image), cover-fitted and clipped with a
/// lerped corner radius.
class _Md3SharedElementShuttle extends StatefulWidget {
  const _Md3SharedElementShuttle({
    required this.animation,
    required this.isPush,
    required this.fromChild,
    required this.toChild,
    required this.fromSize,
    required this.toSize,
    required this.cardSize,
    required this.detailSize,
    required this.fromFit,
    required this.toFit,
    required this.cardRadius,
    required this.detailRadius,
    required this.cardShape,
    required this.detailShape,
    required this.closedAlignment,
    required this.openAlignment,
  });

  /// 0.0 = card (closed) end, 1.0 = detail (open) end, in both directions.
  final Animation<double> animation;
  final bool isPush;
  final Widget fromChild;
  final Widget toChild;
  final Size? fromSize;
  final Size? toSize;
  final Size? cardSize;
  final Size? detailSize;
  final BoxFit fromFit;
  final BoxFit toFit;
  final double cardRadius;
  final double detailRadius;
  final BoxShape cardShape;
  final BoxShape detailShape;
  final Alignment closedAlignment;
  final Alignment openAlignment;

  @override
  State<_Md3SharedElementShuttle> createState() =>
      _Md3SharedElementShuttleState();
}

class _Md3SharedElementShuttleState extends State<_Md3SharedElementShuttle> {
  final GlobalKey _toKey = GlobalKey(debugLabel: 'md3_shared_element_to');
  late Widget _fromLayer;
  late Widget _toLayer;
  bool _toReady = false;
  double? _readyAt;

  double get _flightProgress => widget.isPush
      ? widget.animation.value
      : 1.0 - widget.animation.value;

  @override
  void initState() {
    super.initState();
    _buildLayers();
    widget.animation.addListener(_probeLandingChild);
  }

  @override
  void didUpdateWidget(covariant _Md3SharedElementShuttle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeListener(_probeLandingChild);
      widget.animation.addListener(_probeLandingChild);
    }
    _buildLayers();
  }

  @override
  void dispose() {
    widget.animation.removeListener(_probeLandingChild);
    super.dispose();
  }

  void _buildLayers() {
    _fromLayer = RepaintBoundary(
      child: _sized(widget.fromSize, widget.fromChild),
    );
    _toLayer = KeyedSubtree(
      key: _toKey,
      child: RepaintBoundary(child: _sized(widget.toSize, widget.toChild)),
    );
  }

  static Widget _sized(Size? size, Widget child) =>
      size == null ? child : SizedBox.fromSize(size: size, child: child);

  // Runs before the AnimatedBuilder below on every tick (registered first).
  void _probeLandingChild() {
    if (_toReady || !mounted) return;
    final RenderObject? node = _toKey.currentContext?.findRenderObject();
    if (node != null && _subtreeHasDecodedImage(node)) {
      _toReady = true;
      _readyAt = _flightProgress;
    }
  }

  double _landingOpacity() {
    if (!_toReady) return 0.0;
    final double start = math.max(1.0 - _kCrossfadeWindow, _readyAt ?? 1.0);
    if (start >= 0.999) return 0.0;
    return ((_flightProgress - start) / (1.0 - start)).clamp(0.0, 1.0);
  }

  bool _isFullRoundEnd(BoxShape shape, double radius, Size? endSize) {
    if (shape == BoxShape.circle || radius >= 999.0) return true;
    if (endSize != null && endSize.shortestSide > 0) {
      return radius >= endSize.shortestSide * 0.48;
    }
    return false;
  }

  Widget _fitted(
    Size? size,
    BoxFit fit,
    Alignment alignment,
    Clip clipBehavior,
    Widget layer,
  ) {
    if (size == null) return layer;
    return FittedBox(
      fit: fit,
      alignment: alignment,
      clipBehavior: clipBehavior,
      child: layer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool closedRound = _isFullRoundEnd(
      widget.cardShape,
      widget.cardRadius,
      widget.cardSize,
    );
    final bool openRound = _isFullRoundEnd(
      widget.detailShape,
      widget.detailRadius,
      widget.detailSize,
    );
    final Alignment targetOpenAlignment = (closedRound && openRound)
        ? Alignment.center
        : widget.openAlignment;

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final Size boxSize = constraints.biggest;
          final double halfShortest =
              (boxSize.isFinite && boxSize.shortestSide > 0)
              ? boxSize.shortestSide * 0.5
              : math.max(widget.cardRadius, widget.detailRadius);
          final double effectiveCardRadius = closedRound
              ? halfShortest
              : math.min(widget.cardRadius, halfShortest);
          final double effectiveDetailRadius = openRound
              ? halfShortest
              : math.min(widget.detailRadius, halfShortest);

          return AnimatedBuilder(
            animation: widget.animation,
            builder: (BuildContext context, Widget? _) {
              final double open = widget.animation.value.clamp(0.0, 1.0);
              final double radius = math.max(
                0.0,
                lerpDouble(effectiveCardRadius, effectiveDetailRadius, open)!,
              );
              final Alignment alignment = Alignment.lerp(
                widget.closedAlignment,
                targetOpenAlignment,
                open,
              )!;
              final bool shouldClip = radius > 0.5;
              final Clip innerClip = shouldClip ? Clip.none : Clip.hardEdge;
              return ClipRRect(
                borderRadius: shouldClip
                    ? BorderRadius.circular(radius)
                    : BorderRadius.zero,
                clipBehavior: shouldClip ? Clip.antiAlias : Clip.none,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    _fitted(
                      widget.fromSize,
                      widget.fromFit,
                      alignment,
                      innerClip,
                      _fromLayer,
                    ),
                    Opacity(
                      opacity: _landingOpacity(),
                      child: _fitted(
                        widget.toSize,
                        widget.toFit,
                        alignment,
                        innerClip,
                        _toLayer,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Stateless direction-aware page opacity: fades in over Interval(0, 0.4)
/// emphasizedDecelerate on push, fades out over the first 40% of the pop with
/// emphasizedAccelerate.
class _PageFadeTween extends Animatable<double> {
  const _PageFadeTween();

  static const Curve _forward = Interval(
    0.0,
    0.4,
    curve: AppMotion.emphasizedDecelerate,
  );

  @override
  double transform(double t) => _forward.transform(t);

  @override
  double evaluate(Animation<double> animation) {
    final double t = animation.value;
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;
    if (animation.status == AnimationStatus.reverse) {
      final double r = ((1.0 - t) / 0.4).clamp(0.0, 1.0);
      return 1.0 - AppMotion.emphasizedAccelerate.transform(r);
    }
    return _forward.transform(t);
  }
}

/// MD3 shared-element page route.
///
/// - 450ms enter / 350ms exit; the background page stays perfectly still
///   (no secondary slide) under a scrim deepening 0 → 0.32, painted only
///   while animating or during a predictive back gesture.
/// - Destination page fades in over Interval(0, 0.4) emphasizedDecelerate.
/// - Instant ⇒ zero duration, no transition; reduced ⇒ 150ms fade only.
/// - iOS/macOS ⇒ Cupertino transition (swipe-back preserved).
/// - Android predictive back: the framework only forwards back-gesture
///   progress to routes through `PredictiveBackPageTransitionsBuilder`, which
///   this app does not use (theme locks `FadeForwardsPageTransitionsBuilder`).
///   This route therefore registers its own [WidgetsBindingObserver] that
///   claims the gesture while it is the current route and renders the MD3
///   predictive-back visual (scale 1→0.90, radius 0→28dp, edge shift). The
///   route controller is NOT touched during the gesture, so on commit a
///   normal (non-gesture) pop runs and the Hero flies back to its card; on
///   cancel the visual animates back to identity. When predictive back is
///   unavailable the system back simply pops with the normal reverse.
class Md3SharedElementPageRoute<T> extends MaterialPageRoute<T> {
  Md3SharedElementPageRoute({required super.builder, super.settings});

  bool get _reducedFromNavigator {
    final BuildContext? navContext = navigator?.context;
    final bool mediaDisable =
        navContext
            ?.getInheritedWidgetOfExactType<MediaQuery>()
            ?.data
            .disableAnimations ??
        false;
    return mediaDisable || Md3MotionPolicy.isReduced();
  }

  @override
  Duration get transitionDuration {
    if (Md3MotionPolicy.isInstant()) return Duration.zero;
    if (_reducedFromNavigator) return Md3MotionPolicy.reducedFadeDuration;
    return AppMotion.long1;
  }

  @override
  Duration get reverseTransitionDuration {
    if (Md3MotionPolicy.isInstant()) return Duration.zero;
    if (_reducedFromNavigator) return Md3MotionPolicy.reducedFadeDuration;
    return AppMotion.medium3;
  }

  bool get _isCupertinoRoute {
    final BuildContext? navContext = navigator?.context;
    if (navContext == null) return false;
    return _isCupertino(Theme.of(navContext).platform);
  }

  /// Keeps the page underneath perfectly still (no secondary animation), except
  /// on Cupertino where the native parallax is preserved.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) {
    if (_isCupertinoRoute) return super.canTransitionFrom(previousRoute);
    return false;
  }

  @override
  bool didPop(T? result) {
    controller?.reverseDuration = reverseTransitionDuration;
    return super.didPop(result);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (Md3MotionPolicy.isInstant(context)) {
      return child;
    }
    if (_isCupertino(Theme.of(context).platform)) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    if (Md3MotionPolicy.isReduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return _Md3SharedElementTransition(
      route: this,
      animation: animation,
      child: child,
    );
  }
}

class _Md3SharedElementTransition extends StatefulWidget {
  const _Md3SharedElementTransition({
    required this.route,
    required this.animation,
    required this.child,
  });

  final Md3SharedElementPageRoute<dynamic> route;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_Md3SharedElementTransition> createState() =>
      _Md3SharedElementTransitionState();
}

class _Md3SharedElementTransitionState
    extends State<_Md3SharedElementTransition>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: AppMotion.short4,
  );
  late Animation<double> _pageOpacity;
  late Listenable _merged;

  bool _gestureActive = false;
  bool _committed = false;
  bool _revealedBelow = false;
  SwipeEdge _swipeEdge = SwipeEdge.left;
  double _startTouchY = 0.0;
  double _currentTouchY = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bindAnimation();
  }

  @override
  void didUpdateWidget(covariant _Md3SharedElementTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _bindAnimation();
    }
  }

  void _bindAnimation() {
    _pageOpacity = widget.animation.drive(const _PageFadeTween());
    _merged = Listenable.merge(<Listenable>[widget.animation, _back]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _back.dispose();
    super.dispose();
  }

  bool get _canHandleGesture {
    final Md3SharedElementPageRoute<dynamic> route = widget.route;
    if (!mounted || !route.isActive || !route.isCurrent) return false;
    if (!route.popGestureEnabled) return false;
    if (Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context)) {
      return false;
    }
    return !_isCupertino(Theme.of(context).platform);
  }

  void _setBelowVisible(bool visible) {
    final List<OverlayEntry> entries = widget.route.overlayEntries;
    if (entries.isEmpty) return;
    if (visible) {
      if (entries.first.opaque) {
        entries.first.opaque = false;
        _revealedBelow = true;
      }
    } else if (_revealedBelow) {
      _revealedBelow = false;
      if (widget.route.animation?.isCompleted ?? false) {
        entries.first.opaque = widget.route.opaque;
      }
    }
  }

  // Begin WidgetsBindingObserver (Android predictive back).

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_canHandleGesture) {
      return false;
    }
    _gestureActive = true;
    _committed = false;
    _swipeEdge = backEvent.swipeEdge;
    _startTouchY = _currentTouchY = backEvent.touchOffset?.dy ?? 0.0;
    _back.stop();
    _setBelowVisible(true);
    _back.value = backEvent.progress.clamp(0.0, 1.0);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (!_gestureActive || !mounted || !widget.route.isCurrent) return;
    _currentTouchY = backEvent.touchOffset?.dy ?? _currentTouchY;
    _back.value = backEvent.progress.clamp(0.0, 1.0);
  }

  @override
  void handleCancelBackGesture() {
    if (!_gestureActive) return;
    _gestureActive = false;
    if (!mounted) return;
    _back
        .animateBack(0.0, curve: AppMotion.emphasizedDecelerate)
        .whenCompleteOrCancel(() {
          if (mounted && !_gestureActive && !_committed) {
            _setBelowVisible(false);
          }
        });
  }

  @override
  void handleCommitBackGesture() {
    if (!_gestureActive) return;
    _gestureActive = false;
    if (!mounted) return;
    final Md3SharedElementPageRoute<dynamic> route = widget.route;
    if (!route.isCurrent) {
      _back.value = 0.0;
      _setBelowVisible(false);
      return;
    }
    // Freeze the shrunken page; a regular (non user-gesture) maybePop lets the
    // HeroController fly the shared element back to its card while still
    // respecting PopScope / LocalHistoryEntry.
    _committed = true;
    final NavigatorState? nav = route.navigator;
    if (nav == null) {
      _committed = false;
      _back.value = 0.0;
      _setBelowVisible(false);
      return;
    }
    nav.maybePop().then((bool popped) {
      if (!popped && mounted && !_gestureActive) {
        _committed = false;
        _back
            .animateBack(0.0, curve: AppMotion.emphasizedDecelerate)
            .whenCompleteOrCancel(() {
              if (mounted && !_gestureActive && !_committed) {
                _setBelowVisible(false);
              }
            });
      }
    });
  }

  // End WidgetsBindingObserver.

  double _yShift(double screenHeight) {
    final double maxShift =
        (screenHeight / _kPredictiveBackDivisionFactor) -
        _kPredictiveBackMargin;
    if (maxShift <= 0 || screenHeight <= 0) return 0.0;
    final double raw = _currentTouchY - _startTouchY;
    final double eased =
        Curves.easeOut.transform((raw.abs() / screenHeight).clamp(0.0, 1.0)) *
        raw.sign *
        maxShift;
    return eased.clamp(-maxShift, maxShift);
  }

  double _scrimAlpha() {
    final Animation<double> animation = widget.animation;
    final bool backVisual = _gestureActive || _committed || _back.value > 0.0;
    if (!animation.isAnimating && !backVisual) return 0.0;
    final double raw = animation.value.clamp(0.0, 1.0);
    final bool isReverse =
        animation.status == AnimationStatus.reverse ||
        animation.status == AnimationStatus.dismissed;
    final double curved = isReverse
        ? 1.0 - AppMotion.emphasized.transform(1.0 - raw)
        : AppMotion.emphasizedDecelerate.transform(raw);
    return _kScrimMaxAlpha * curved * (1.0 - _back.value);
  }

  @override
  Widget build(BuildContext context) {
    final Color scrim = Theme.of(context).colorScheme.scrim;
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _merged,
              builder: (BuildContext context, Widget? _) {
                final double alpha = _scrimAlpha();
                return alpha > 0.001
                    ? ColoredBox(color: scrim.withValues(alpha: alpha))
                    : const SizedBox.expand();
              },
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _back,
          child: FadeTransition(
            opacity: _pageOpacity,
            child: RepaintBoundary(child: widget.child),
          ),
          builder: (BuildContext context, Widget? child) {
            final double p = _back.value;
            final Size size = MediaQuery.sizeOf(context);
            final double xShift = math.max(
              0.0,
              (size.width / _kPredictiveBackDivisionFactor) -
                  _kPredictiveBackMargin,
            );
            final double edgeSign = switch (_swipeEdge) {
              SwipeEdge.left => 1.0,
              SwipeEdge.right => -1.0,
            };
            final Offset shift = p > 0.0
                ? Offset(
                    edgeSign * xShift * p,
                    _yShift(size.height) * p,
                  )
                : Offset.zero;
            final double scale = 1.0 - (1.0 - _kPredictiveBackMinScale) * p;
            final double radius = _kPredictiveBackMaxRadius * p;
            final bool shouldClip = radius > 0.5;
            return Transform.translate(
              offset: shift,
              child: Transform.scale(
                scale: scale,
                child: ClipRRect(
                  borderRadius: shouldClip
                      ? BorderRadius.circular(radius)
                      : BorderRadius.zero,
                  clipBehavior: shouldClip ? Clip.antiAlias : Clip.none,
                  child: child,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Slides the content below a shared element up by [offsetY] and fades it in
/// over `Interval(begin, 1.0, emphasizedDecelerate)` of the enclosing route
/// animation, so details appear after the image lands.
///
/// Identity when there is no route animation or under instant motion; fade
/// only (no translation) under reduced motion.
class Md3SharedElementContentReveal extends StatelessWidget {
  const Md3SharedElementContentReveal({
    super.key,
    required this.child,
    this.begin = 0.35,
    this.offsetY = 24.0,
  });

  final Widget child;
  final double begin;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    if (Md3MotionPolicy.isInstant(context)) return child;
    final Animation<double>? animation = ModalRoute.of(context)?.animation;
    if (animation == null) return child;
    final Curve curve = Interval(
      begin.clamp(0.0, 0.999),
      1.0,
      curve: AppMotion.emphasizedDecelerate,
    );
    final Animation<double> progress = animation.drive(CurveTween(curve: curve));
    if (Md3MotionPolicy.isReduced(context)) {
      return FadeTransition(opacity: progress, child: child);
    }
    return AnimatedBuilder(
      animation: progress,
      child: FadeTransition(opacity: progress, child: child),
      builder: (BuildContext context, Widget? child) {
        return Transform.translate(
          offset: Offset(0.0, offsetY * (1.0 - progress.value)),
          child: child,
        );
      },
    );
  }
}
