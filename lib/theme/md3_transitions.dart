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

/// Supported Material Design 3 Baseline nonlinear route transition axes.
enum Md3TransitionAxis {
  /// Depth-axis container reveal (used when opening a novel reader):
  /// incoming expands gently from 0.92 -> 1.0 with soft vertical lift and
  /// rounded-corner morph while the underlying feed recedes subtly in Z-space.
  z,

  /// Horizontal shared-axis glide for lateral/hierarchical page pushes.
  x,
}

bool _isPlatformDisableAnimations() {
  try {
    return WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
  } catch (_) {
    return false;
  }
}

bool _shouldSuppressMd3Motion(BuildContext? context) {
  if (userSetting.isEInkMode || userSetting.disableAnimations) {
    return true;
  }
  if (context != null && AppMotion.isReducedMotion(context)) {
    return true;
  }
  return _isPlatformDisableAnimations();
}

/// Material Design 3 Baseline nonlinear route extending [MaterialPageRoute] so
/// iOS swipe-back, Android predictive back, and `isA<MaterialPageRoute>()`
/// contracts remain 100% preserved while upgrading visual motion to MD3
/// Emphasized Decelerate / Accelerate curves.
///
/// Automatically collapses to [Duration.zero] in E-Ink mode or whenever
/// animations are disabled.
class Md3SharedAxisPageRoute<T> extends MaterialPageRoute<T> {
  Md3SharedAxisPageRoute({
    required super.builder,
    this.axis = Md3TransitionAxis.x,
    super.settings,
    super.maintainState = true,
    super.fullscreenDialog = false,
    super.allowSnapshotting = true,
    super.barrierDismissible = false,
  });

  /// MD3 Shared-Axis Z book-opening reveal tailored for opening a novel.
  factory Md3SharedAxisPageRoute.novelReveal({
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    return Md3SharedAxisPageRoute<T>(
      builder: builder,
      axis: Md3TransitionAxis.z,
      settings: settings,
    );
  }

  /// MD3 Shared-Axis X emphasized horizontal glide for standard pushes.
  factory Md3SharedAxisPageRoute.sharedAxisX({
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    return Md3SharedAxisPageRoute<T>(
      builder: builder,
      axis: Md3TransitionAxis.x,
      settings: settings,
    );
  }

  final Md3TransitionAxis axis;

  Animation<double>? _cachedPrimaryAnimation;
  Animation<double>? _cachedSecondaryAnimation;
  Listenable? _cachedCombinedAnimation;

  Listenable _getCombinedAnimation(
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    if (_cachedCombinedAnimation == null ||
        !identical(_cachedPrimaryAnimation, animation) ||
        !identical(_cachedSecondaryAnimation, secondaryAnimation)) {
      _cachedPrimaryAnimation = animation;
      _cachedSecondaryAnimation = secondaryAnimation;
      _cachedCombinedAnimation = Listenable.merge(<Listenable>[
        animation,
        secondaryAnimation,
      ]);
    }
    return _cachedCombinedAnimation!;
  }

  @override
  Duration get transitionDuration => _shouldSuppressMd3Motion(null)
      ? Duration.zero
      : (axis == Md3TransitionAxis.z
            ? AppMotion.medium3
            : const Duration(milliseconds: 320));

  @override
  Duration get reverseTransitionDuration => _shouldSuppressMd3Motion(null)
      ? Duration.zero
      : (axis == Md3TransitionAxis.z
            ? AppMotion.medium1
            : const Duration(milliseconds: 240));

  @override
  bool didPop(T? result) {
    controller?.reverseDuration = reverseTransitionDuration;
    return super.didPop(result);
  }

  @override
  void dispose() {
    _cachedPrimaryAnimation = null;
    _cachedSecondaryAnimation = null;
    _cachedCombinedAnimation = null;
    super.dispose();
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (_shouldSuppressMd3Motion(context)) {
      return child;
    }

    // Preserve native interactive back gestures (Android 14+ predictive back
    // and Apple Cupertino edge swipe-back) without mid-gesture curve jumps.
    final platform = Theme.of(context).platform;
    if ((navigator?.userGestureInProgress ?? false) ||
        platform == TargetPlatform.iOS ||
        platform == TargetPlatform.macOS) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }

    if (axis == Md3TransitionAxis.z) {
      return _buildSharedAxisZ(context, animation, secondaryAnimation, child);
    }
    return _buildSharedAxisX(context, animation, secondaryAnimation, child);
  }

  static const _zEnterProgressTween = _DirectionalCurveTween(
    curve: AppMotion.emphasizedDecelerate,
    reverseCurve: AppMotion.emphasizedAccelerate,
  );
  static const _zEnterOpacityTween = _DirectionalCurveTween(
    curve: Interval(0.0, 0.65, curve: AppMotion.emphasizedDecelerate),
    reverseCurve: Interval(0.0, 0.75, curve: AppMotion.emphasizedAccelerate),
  );
  static const _zExitRecedeTween = _DirectionalCurveTween(
    curve: AppMotion.emphasized,
    reverseCurve: AppMotion.emphasized,
  );

  static const _xEnterCurveTween = _DirectionalCurveTween(
    curve: AppMotion.emphasizedDecelerate,
    reverseCurve: AppMotion.emphasizedAccelerate,
  );
  static const _xEnterOpacityTween = _DirectionalCurveTween(
    curve: Interval(0.0, 0.72, curve: AppMotion.emphasizedDecelerate),
    reverseCurve: Interval(0.0, 0.80, curve: AppMotion.emphasizedAccelerate),
  );
  static const _xExitCurveTween = _DirectionalCurveTween(
    curve: AppMotion.emphasized,
    reverseCurve: AppMotion.emphasized,
  );

  Widget _buildSharedAxisZ(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final enterOpacity = animation.drive(_zEnterOpacityTween);
    final colorScheme = Theme.of(context).colorScheme;
    final scrimColor = colorScheme.scrim;

    return FadeTransition(
      opacity: enterOpacity,
      child: AnimatedBuilder(
        animation: _getCombinedAnimation(animation, secondaryAnimation),
        child: RepaintBoundary(child: child),
        builder: (context, cachedChild) {
          final tIn = _zEnterProgressTween.evaluate(animation);
          final tOut = _zExitRecedeTween.evaluate(secondaryAnimation);
          final double scaleIn = 0.92 + 0.08 * tIn;
          final double scaleOut = 1.0 - 0.035 * tOut;
          final double combinedScale = scaleIn * scaleOut;
          final Offset slideOffset = Offset(0.0, 0.025 * (1.0 - tIn));
          final double cornerRadius = 20.0 * (1.0 - tIn).clamp(0.0, 1.0);
          final bool shouldClip = cornerRadius > 0.5;

          // Keep the child's ancestor tree depth 100% invariant across
          // animating <-> settled states so the destination page State (e.g.
          // NovelViewerPage) is never unmounted when the route finishes.
          return FractionalTranslation(
            translation: slideOffset,
            child: Transform.scale(
              scale: combinedScale,
              alignment: Alignment.center,
              child: ClipRRect(
                clipBehavior: shouldClip ? Clip.hardEdge : Clip.none,
                borderRadius: shouldClip
                    ? BorderRadius.circular(cornerRadius)
                    : BorderRadius.zero,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    cachedChild!,
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ColoredBox(
                          color: tOut > 0.001
                              ? scrimColor.withValues(alpha: 0.10 * tOut)
                              : Colors.transparent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSharedAxisX(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final dir = isRtl ? -1.0 : 1.0;

    final enterOpacity = animation.drive(_xEnterOpacityTween);
    final enterSlide = animation.drive(
      Tween<Offset>(
        begin: Offset(0.06 * dir, 0.0),
        end: Offset.zero,
      ).chain(_xEnterCurveTween),
    );
    final exitSlide = secondaryAnimation.drive(
      Tween<Offset>(
        begin: Offset.zero,
        end: Offset(-0.035 * dir, 0.0),
      ).chain(_xExitCurveTween),
    );

    return SlideTransition(
      position: exitSlide,
      child: SlideTransition(
        position: enterSlide,
        child: FadeTransition(
          opacity: enterOpacity,
          child: child,
        ),
      ),
    );
  }
}

/// Stateless directional [Animatable] that evaluates [curve] on forward motion
/// and `reverseCurve.flipped` on reverse motion without registering any
/// status listener on the parent animation (zero disposal leak risk inside
/// `PageRoute.buildTransitions`).
class _DirectionalCurveTween extends Animatable<double> {
  const _DirectionalCurveTween({
    required this.curve,
    required this.reverseCurve,
  });

  final Curve curve;
  final Curve reverseCurve;

  @override
  double transform(double t) => curve.transform(t);

  @override
  double evaluate(Animation<double> animation) {
    final t = animation.value;
    if (t == 0.0 || t == 1.0) return t;
    final isReverse =
        animation.status == AnimationStatus.reverse ||
        animation.status == AnimationStatus.dismissed;
    return isReverse
        ? 1.0 - reverseCurve.transform(1.0 - t)
        : curve.transform(t);
  }
}

/// State-preserving replacement for [IndexedStack] implementing the official
/// Material Design 3 Baseline **Fade-Through** transition for top-level
/// destinations (bottom `NavigationBar`, `NavigationRail`, and mode switches).
///
/// All children stay mounted at invariant indices inside a [Stack] wrapped with
/// [Offstage] so scroll positions, controllers, and loaded feeds are 100%
/// preserved across tab switches. Automatically collapses to instant swap under
/// E-Ink mode or reduced motion.
class Md3FadeThroughIndexedStack extends StatefulWidget {
  const Md3FadeThroughIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = AppMotion.medium2,
  });

  final int index;
  final List<Widget> children;
  final Duration duration;

  @override
  State<Md3FadeThroughIndexedStack> createState() =>
      _Md3FadeThroughIndexedStackState();
}

class _Md3FadeThroughIndexedStackState extends State<Md3FadeThroughIndexedStack>
    with SingleTickerProviderStateMixin {
  static const Animation<Offset> _kZeroOffsetAnimation =
      AlwaysStoppedAnimation<Offset>(Offset.zero);

  late final AnimationController _controller;
  late final Animation<double> _outgoingOpacity;
  late final Animation<double> _incomingOpacity;
  late final Animation<double> _incomingScale;
  late final Animation<Offset> _incomingSlide;

  int? _outgoingIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _controller.addStatusListener(_handleStatusChanged);

    _outgoingOpacity = _controller.drive(
      Tween<double>(begin: 1.0, end: 0.0).chain(
        CurveTween(
          curve: const Interval(
            0.0,
            0.35,
            curve: AppMotion.emphasizedAccelerate,
          ),
        ),
      ),
    );
    _incomingOpacity = _controller.drive(
      Tween<double>(begin: 0.0, end: 1.0).chain(
        CurveTween(
          curve: const Interval(
            0.30,
            1.0,
            curve: AppMotion.emphasizedDecelerate,
          ),
        ),
      ),
    );
    _incomingScale = _controller.drive(
      Tween<double>(begin: 0.965, end: 1.0).chain(
        CurveTween(
          curve: const Interval(
            0.25,
            1.0,
            curve: AppMotion.emphasizedDecelerate,
          ),
        ),
      ),
    );
    _incomingSlide = _controller.drive(
      Tween<Offset>(begin: const Offset(0.0, 0.014), end: Offset.zero).chain(
        CurveTween(
          curve: const Interval(
            0.25,
            1.0,
            curve: AppMotion.emphasizedDecelerate,
          ),
        ),
      ),
    );
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() {
        _outgoingIndex = null;
      });
    }
  }

  @override
  void didUpdateWidget(covariant Md3FadeThroughIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      final suppress = _shouldSuppressMd3Motion(context);
      final effectiveDuration = suppress ? Duration.zero : widget.duration;
      _controller.duration = effectiveDuration;
      if (effectiveDuration == Duration.zero) {
        _outgoingIndex = null;
        _controller.value = 1.0;
      } else if (_controller.isAnimating &&
          _controller.value < 0.30 &&
          _outgoingIndex != null) {
        // oldWidget.index is still in its zero-opacity incoming window (< 0.30).
        // Never promote it to _outgoingIndex at opacity 1.0 (prevents flash on
        // rapid A -> B -> C or A -> B -> A tab taps within ~90ms).
        if (_outgoingIndex == widget.index) {
          final currentOpacity = _outgoingOpacity.value.clamp(0.0, 1.0);
          _outgoingIndex = null;
          final resumeFrom = (0.30 + 0.30 * currentOpacity).clamp(0.30, 0.70);
          _controller.forward(from: resumeFrom);
        }
        // Otherwise keep the existing _outgoingIndex fading out and let
        // widget.index smoothly fade in once the controller crosses 0.30.
      } else {
        _outgoingIndex = oldWidget.index;
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeIndex = widget.index;
    final outgoingIndex = _outgoingIndex;
    final isTransitioning = _controller.isAnimating;
    final hasOutgoing =
        isTransitioning &&
        outgoingIndex != null &&
        outgoingIndex != activeIndex;

    return Stack(
      fit: StackFit.expand,
      children: List<Widget>.generate(widget.children.length, (int i) {
        final bool isActive = i == activeIndex;
        final bool isOutgoing = hasOutgoing && i == outgoingIndex;
        final bool isVisible = isActive || isOutgoing;

        final Animation<double> opacity = isOutgoing
            ? _outgoingOpacity
            : (isActive && isTransitioning
                  ? _incomingOpacity
                  : kAlwaysCompleteAnimation);
        final Animation<double> scale = (isActive && isTransitioning)
            ? _incomingScale
            : kAlwaysCompleteAnimation;
        final Animation<Offset> slide = (isActive && isTransitioning)
            ? _incomingSlide
            : _kZeroOffsetAnimation;

        // Keep an invariant wrapper tree per slot so tab State and
        // ScrollControllers are never unmounted when transitions settle.
        return Offstage(
          offstage: !isVisible,
          child: TickerMode(
            enabled: isActive,
            child: IgnorePointer(
              ignoring: !isActive,
              child: RepaintBoundary(
                child: FadeTransition(
                  opacity: opacity,
                  child: SlideTransition(
                    position: slide,
                    child: ScaleTransition(
                      scale: scale,
                      child: widget.children[i],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
