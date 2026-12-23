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

/// Shared motion policy for all MD3 continuity transitions (shared element,
/// container transform, shell chrome, staggered entrance).
///
/// - [isInstant]: E-Ink mode or the in-app "no transition animations" switch.
///   Every transition MUST collapse to [Duration.zero] with no Hero / scrim.
/// - [isReduced]: OS-level reduce-motion only (not instant). Transitions MUST
///   degrade to a short (~150ms) opacity-only crossfade without
///   translation / scale / arc motion.
abstract final class Md3MotionPolicy {
  static const Duration reducedFadeDuration = AppMotion.short3;

  static bool isInstant([BuildContext? context]) =>
      userSetting.isEInkMode || userSetting.disableAnimations;

  static bool isReduced([BuildContext? context]) {
    if (isInstant(context)) return false;
    if (context != null &&
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      return true;
    }
    return _isPlatformDisableAnimations();
  }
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

/// Transition style for a single index change of [Md3FadeThroughIndexedStack].
enum Md3IndexedStackTransition {
  /// MD3 Fade-Through for top-level destination changes (bottom
  /// `NavigationBar` / `NavigationRail`): outgoing fades out over the first
  /// 35%, incoming fades in over 30–100% with a subtle top-anchored scale.
  fadeThrough,

  /// MD3 Shared-Axis X toward the end side (sibling content to the right in
  /// LTR, e.g. Illust -> Novel): incoming slides in from +30dp while the
  /// outgoing slides out toward -30dp, both cross-fading.
  sharedAxisXForward,

  /// MD3 Shared-Axis X toward the start side (e.g. Novel -> Illust).
  sharedAxisXBackward,
}

/// Resolves the [Md3IndexedStackTransition] used when switching from index
/// [from] to index [to].
typedef Md3IndexedStackTransitionResolver =
    Md3IndexedStackTransition Function(int from, int to);

/// Wraps a slot of [Md3FadeThroughIndexedStack] OUTSIDE its transition
/// transforms (e.g. constant per-slot insets). Implementations MUST return
/// the same widget types for a given slot on every build so the slot's
/// element ancestry (and therefore its State) is never torn down.
typedef Md3IndexedStackSlotFrameBuilder =
    Widget Function(BuildContext context, int index, Widget child);

/// State-preserving replacement for [IndexedStack] implementing the official
/// Material Design 3 Baseline **Fade-Through** transition for top-level
/// destinations (bottom `NavigationBar`, `NavigationRail`) and an optional
/// direction-aware **Shared-Axis X** transition for sibling content (e.g. the
/// Illust <-> Novel mode switch), selected per switch via [transitionFor].
///
/// All children stay mounted at invariant indices inside a [Stack] wrapped with
/// [Offstage] so scroll positions, controllers, and loaded feeds are 100%
/// preserved across tab switches. Every slot is also wrapped in a [HeroMode]
/// (enabled only for the active slot) so offstage tabs never contribute
/// duplicate Hero tags to route transitions.
///
/// Motion policy: [Md3MotionPolicy.isInstant] collapses to an instant swap;
/// [Md3MotionPolicy.isReduced] degrades to a ~150ms opacity-only crossfade.
class Md3FadeThroughIndexedStack extends StatefulWidget {
  const Md3FadeThroughIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = AppMotion.medium2,
    this.transitionFor,
    this.slotFrameBuilder,
  });

  final int index;
  final List<Widget> children;
  final Duration duration;

  /// Optional per-switch transition resolver. Defaults to
  /// [Md3IndexedStackTransition.fadeThrough] for every switch.
  final Md3IndexedStackTransitionResolver? transitionFor;

  /// Optional frame wrapped around each slot outside the transition
  /// transforms (see [Md3IndexedStackSlotFrameBuilder]).
  final Md3IndexedStackSlotFrameBuilder? slotFrameBuilder;

  @override
  State<Md3FadeThroughIndexedStack> createState() =>
      _Md3FadeThroughIndexedStackState();
}

class _Md3FadeThroughIndexedStackState extends State<Md3FadeThroughIndexedStack>
    with SingleTickerProviderStateMixin {
  /// Shared-Axis X travel distance (logical pixels).
  static const double _kSharedAxisTravel = 30.0;
  static const Animation<double> _kZeroAnimation =
      AlwaysStoppedAnimation<double>(0.0);

  late final AnimationController _controller;

  // Fade-Through.
  late final Animation<double> _outgoingOpacity;
  late final Animation<double> _incomingOpacity;
  late final Animation<double> _incomingScale;

  // Shared-Axis X (distances are unsigned; direction applied per slot).
  late final Animation<double> _incomingTravel;
  late final Animation<double> _outgoingTravel;

  // Reduced-motion crossfade.
  late final Animation<double> _reducedOutgoingOpacity;
  late final Animation<double> _reducedIncomingOpacity;

  int? _outgoingIndex;
  Md3IndexedStackTransition _kind = Md3IndexedStackTransition.fadeThrough;
  bool _reduced = false;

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
      CurveTween(
        curve: const Interval(
          0.30,
          1.0,
          curve: AppMotion.emphasizedDecelerate,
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
    _incomingTravel = _controller.drive(
      Tween<double>(
        begin: _kSharedAxisTravel,
        end: 0.0,
      ).chain(CurveTween(curve: AppMotion.emphasized)),
    );
    _outgoingTravel = _controller.drive(
      Tween<double>(
        begin: 0.0,
        end: -_kSharedAxisTravel,
      ).chain(CurveTween(curve: AppMotion.emphasized)),
    );
    _reducedOutgoingOpacity = _controller.drive(
      Tween<double>(begin: 1.0, end: 0.0),
    );
    _reducedIncomingOpacity = _controller.drive(
      CurveTween(curve: AppMotion.standard),
    );
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() {
        _outgoingIndex = null;
      });
    }
  }

  Md3IndexedStackTransition _resolveKind(int from, int to) {
    return widget.transitionFor?.call(from, to) ??
        Md3IndexedStackTransition.fadeThrough;
  }

  @override
  void didUpdateWidget(covariant Md3FadeThroughIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index == widget.index) return;

    if (Md3MotionPolicy.isInstant(context)) {
      _controller.duration = Duration.zero;
      _outgoingIndex = null;
      _controller.value = 1.0;
      return;
    }

    final bool reduced = Md3MotionPolicy.isReduced(context);
    _controller.duration = reduced
        ? Md3MotionPolicy.reducedFadeDuration
        : widget.duration;

    if (_controller.isAnimating &&
        _controller.value < 0.30 &&
        _outgoingIndex != null) {
      // oldWidget.index is still in its zero-opacity incoming window (< 0.30).
      // Never promote it to _outgoingIndex at opacity 1.0 (prevents flash on
      // rapid A -> B -> C or A -> B -> A tab taps within ~90ms).
      if (_outgoingIndex == widget.index) {
        final Animation<double> outgoing = _reduced
            ? _reducedOutgoingOpacity
            : _outgoingOpacity;
        final double currentOpacity = outgoing.value.clamp(0.0, 1.0);
        _outgoingIndex = null;
        _kind = _resolveKind(oldWidget.index, widget.index);
        _reduced = reduced;
        final double resumeFrom = (0.30 + 0.30 * currentOpacity).clamp(
          0.30,
          0.70,
        );
        _controller.forward(from: resumeFrom);
      }
      // Otherwise keep the existing _outgoingIndex fading out (with its
      // current transition kind) and let widget.index fade in once the
      // controller crosses 0.30.
    } else {
      _outgoingIndex = oldWidget.index;
      _kind = _resolveKind(oldWidget.index, widget.index);
      _reduced = reduced;
      _controller.forward(from: 0.0);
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
    final int activeIndex = widget.index;
    final int? outgoingIndex = _outgoingIndex;
    final bool isTransitioning = _controller.isAnimating;
    final bool hasOutgoing =
        isTransitioning &&
        outgoingIndex != null &&
        outgoingIndex != activeIndex;
    final bool isSharedAxis =
        !_reduced && _kind != Md3IndexedStackTransition.fadeThrough;
    final bool isRtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final double axisSign =
        (_kind == Md3IndexedStackTransition.sharedAxisXBackward ? -1.0 : 1.0) *
        (isRtl ? -1.0 : 1.0);
    final Md3IndexedStackSlotFrameBuilder? frameBuilder =
        widget.slotFrameBuilder;

    return Stack(
      fit: StackFit.expand,
      children: List<Widget>.generate(widget.children.length, (int i) {
        final bool isActive = i == activeIndex;
        final bool isIncoming = isActive && isTransitioning;
        final bool isOutgoing = hasOutgoing && i == outgoingIndex;
        final bool isVisible = isActive || isOutgoing;

        Animation<double> opacity = kAlwaysCompleteAnimation;
        Animation<double> scale = kAlwaysCompleteAnimation;
        Animation<double> translateX = _kZeroAnimation;
        if (isOutgoing) {
          opacity = _reduced ? _reducedOutgoingOpacity : _outgoingOpacity;
          if (isSharedAxis) translateX = _outgoingTravel;
        } else if (isIncoming) {
          if (_reduced) {
            opacity = _reducedIncomingOpacity;
          } else {
            opacity = _incomingOpacity;
            if (isSharedAxis) {
              translateX = _incomingTravel;
            } else {
              scale = _incomingScale;
            }
          }
        }

        // Keep an invariant wrapper tree per slot so tab State and
        // ScrollControllers are never unmounted when transitions settle.
        Widget slot = RepaintBoundary(
          child: FadeTransition(
            opacity: opacity,
            child: _Md3TranslateXTransition(
              offset: translateX,
              sign: axisSign,
              child: ScaleTransition(
                scale: scale,
                // Top-anchored so the slot's content top edge never moves.
                alignment: Alignment.topCenter,
                child: widget.children[i],
              ),
            ),
          ),
        );
        if (frameBuilder != null) {
          slot = frameBuilder(context, i, slot);
        }
        return Offstage(
          offstage: !isVisible,
          child: TickerMode(
            enabled: isActive,
            child: HeroMode(
              enabled: isActive,
              child: IgnorePointer(ignoring: !isActive, child: slot),
            ),
          ),
        );
      }),
    );
  }
}

/// Horizontal translation driven by an [Animation] of logical pixels.
class _Md3TranslateXTransition extends AnimatedWidget {
  const _Md3TranslateXTransition({
    required Animation<double> offset,
    required this.sign,
    required this.child,
  }) : super(listenable: offset);

  final double sign;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double dx = (listenable as Animation<double>).value * sign;
    return Transform.translate(offset: Offset(dx, 0.0), child: child);
  }
}

/// Android 15/16 Material Design 3 `SearchBar -> SearchView` container-reveal
/// route extending [MaterialPageRoute] so Hero / [Md3SharedElement] flights,
/// Cupertino swipe-back, and `isA<MaterialPageRoute>()` checks work seamlessly.
///
/// - Normal motion: 350ms (`AppMotion.medium3`) `emphasizedDecelerate` enter /
///   250ms (`AppMotion.medium1`) `emphasizedAccelerate` exit, keeping the
///   underlying page still under a subtle scrim while the search surface
///   expands from the top search bar region with a 28dp -> 0dp corner morph.
/// - Reduced motion: 150ms opacity-only crossfade (zero scale/translation/scrim).
/// - Instant (E-Ink / disabled animations): [Duration.zero], no scrim.
/// - Invariant child ancestry across animating and settled states so autofocused
///   search [TextField]s never remount or drop IME focus when settling.
class Md3SearchExpandPageRoute<T> extends MaterialPageRoute<T> {
  Md3SearchExpandPageRoute({
    required super.builder,
    super.settings,
    super.maintainState = true,
    super.fullscreenDialog = false,
    super.allowSnapshotting = true,
  });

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

  bool get _isCupertinoRoute {
    final BuildContext? navContext = navigator?.context;
    if (navContext == null) return false;
    final TargetPlatform platform = Theme.of(navContext).platform;
    return platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;
  }

  @override
  Duration get transitionDuration {
    if (Md3MotionPolicy.isInstant()) return Duration.zero;
    if (_reducedFromNavigator) return Md3MotionPolicy.reducedFadeDuration;
    return AppMotion.medium3;
  }

  @override
  Duration get reverseTransitionDuration {
    if (Md3MotionPolicy.isInstant()) return Duration.zero;
    if (_reducedFromNavigator) return Md3MotionPolicy.reducedFadeDuration;
    return AppMotion.medium1;
  }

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

  static const _progressTween = _DirectionalCurveTween(
    curve: AppMotion.emphasizedDecelerate,
    reverseCurve: AppMotion.emphasizedAccelerate,
  );

  static const _opacityTween = _DirectionalCurveTween(
    curve: Interval(0.0, 0.58, curve: AppMotion.emphasizedDecelerate),
    reverseCurve: Interval(0.0, 0.68, curve: AppMotion.emphasizedAccelerate),
  );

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
    final TargetPlatform platform = Theme.of(context).platform;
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
    if (Md3MotionPolicy.isReduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }

    final Animation<double> opacity = animation.drive(_opacityTween);
    final Color scrimColor = Theme.of(context).colorScheme.scrim;

    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: animation,
              builder: (BuildContext context, Widget? _) {
                if (!animation.isAnimating) return const SizedBox.expand();
                final double t = _progressTween.evaluate(animation);
                final double alpha = 0.24 * t.clamp(0.0, 1.0);
                return alpha > 0.001
                    ? ColoredBox(color: scrimColor.withValues(alpha: alpha))
                    : const SizedBox.expand();
              },
            ),
          ),
        ),
        FadeTransition(
          opacity: opacity,
          child: AnimatedBuilder(
            animation: animation,
            child: RepaintBoundary(child: child),
            builder: (BuildContext context, Widget? cachedChild) {
              final double t = _progressTween
                  .evaluate(animation)
                  .clamp(0.0, 1.0);
              final double scale = 0.965 + 0.035 * t;
              final double dy = -12.0 * (1.0 - t);
              final double cornerRadius = 28.0 * (1.0 - t);
              final bool shouldClip = cornerRadius > 0.5;

              return Transform.translate(
                offset: Offset(0.0, dy),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.topCenter,
                  child: ClipRRect(
                    clipBehavior: shouldClip ? Clip.antiAlias : Clip.none,
                    borderRadius: shouldClip
                        ? BorderRadius.circular(cornerRadius)
                        : BorderRadius.zero,
                    child: cachedChild,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
