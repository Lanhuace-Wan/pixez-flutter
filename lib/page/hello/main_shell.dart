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
import 'dart:io';
import 'dart:math' as math;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/Init/guide_page.dart';
import 'package:pixez/page/hello/new/new_page.dart';
import 'package:pixez/page/hello/ranking/rank_page.dart';
import 'package:pixez/page/hello/recom/recom_spotlight_page.dart';
import 'package:pixez/page/hello/setting/setting_page.dart';
import 'package:pixez/page/login/login_page.dart';
import 'package:pixez/page/novel/new/novel_new_page.dart';
import 'package:pixez/page/novel/rank/novel_rank_page.dart';
import 'package:pixez/page/novel/recom/novel_recom_page.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/page/preview/preview_page.dart';
import 'package:pixez/page/saucenao/saucenao_page.dart';
import 'package:pixez/page/search/search_page.dart';
import 'package:pixez/page/search/suggest/search_suggestion_page.dart';
import 'package:pixez/page/webview/saucenao_webview_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez_deep_link/pixez_deep_link.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

/// Top-level content mode for [MainShell] (Illust vs Novel).
enum ContentMode {
  illust,
  novel;

  /// Numeric code persisted in [UserSetting.contentMode] and mirrored in
  /// [Constants.type] (`0 = illust`, `1 = novel`).
  int get typeCode => this == ContentMode.novel ? 1 : 0;

  static ContentMode fromCode(int code) {
    return code == 1 ? ContentMode.novel : ContentMode.illust;
  }
}

/// Shared controller synchronizing [ContentMode], [Constants.type], and
/// [UserSetting.contentMode].
class ContentModeController extends ValueNotifier<ContentMode> {
  ContentModeController([super.value = ContentMode.illust]);

  /// Switches the active content mode and keeps [Constants.type] and persisted
  /// [UserSetting.contentMode] in sync.
  void setMode(ContentMode mode, {bool persist = true}) {
    final int code = mode.typeCode;
    Constants.type = code;
    if (value != mode) {
      value = mode;
    }
    if (persist) {
      _persistMode(code);
    }
  }

  /// Synchronizes the controller from [userSetting.contentMode] on shell mount.
  void syncFromSettings() {
    final mode = ContentMode.fromCode(userSetting.contentMode);
    Constants.type = mode.typeCode;
    if (value != mode) {
      value = mode;
    }
  }

  Future<void> _persistMode(int code) async {
    try {
      await userSetting.setContentMode(code);
    } catch (_) {
      // Fallback for isolated tests where SharedPreferences has not been
      // initialized on userSetting yet.
      userSetting.contentMode = code;
      Constants.type = code;
    }
  }
}

/// Global shared [ContentModeController] used by [MainShell] and embedded
/// [ContentModeSwitcher] instances.
final ContentModeController contentModeController = ContentModeController();

/// MD3 Window Size Class breakpoints.
enum AppWindowSizeClass { compact, medium, expanded }

/// Resolves the canonical Material Design 3 Window Size Class from [width]:
/// - `< 600dp`: [AppWindowSizeClass.compact]
/// - `600dp .. < 840dp`: [AppWindowSizeClass.medium]
/// - `>= 840dp`: [AppWindowSizeClass.expanded]
AppWindowSizeClass windowSizeClassForWidth(double width) {
  if (width >= 840) return AppWindowSizeClass.expanded;
  if (width >= 600) return AppWindowSizeClass.medium;
  return AppWindowSizeClass.compact;
}

/// Inherited shell layout contract shared by [MainShell] with its child tabs.
///
/// Stably mounted above the tab [IndexedStack] so descendant tabs stay in sync
/// with [MainShell]'s actual [LayoutBuilder] constraints (even in split-screen
/// or multi-window) without ever unmounting on breakpoint or tab transitions.
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.sizeClass,
    required this.foldableSpec,
    required this.chromeShowsModeSwitcher,
    this.contentStartOffset = 0.0,
    required super.child,
  });

  final AppWindowSizeClass sizeClass;
  final AppFoldableSpec foldableSpec;

  /// Whether [MainShell]'s own chrome (either the [NavigationRail] or the
  /// compact top bar) already surfaces [ContentModeSwitcher].
  final bool chromeShowsModeSwitcher;

  /// Horizontal X offset (in logical pixels) of the tab content pane from the
  /// window's physical left edge (e.g. `81.0` for compact rail + 1dp divider,
  /// `221.0` for extended rail + 1dp divider, plus any start safe-area inset in
  /// LTR; `0.0` when the rail is hidden or placed on the right in RTL).
  final double contentStartOffset;

  /// Fluent- and standalone-safe lookup for the enclosing [MainShellScope].
  static MainShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellScope>();
  }

  /// Convenience accessor returning whether the enclosing [MainShell] chrome
  /// surfaces [ContentModeSwitcher], or `null` when rendered standalone.
  static bool? maybeChromeShowsModeSwitcher(BuildContext context) {
    return maybeOf(context)?.chromeShowsModeSwitcher;
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) {
    return sizeClass != oldWidget.sizeClass ||
        foldableSpec != oldWidget.foldableSpec ||
        chromeShowsModeSwitcher != oldWidget.chromeShowsModeSwitcher ||
        contentStartOffset != oldWidget.contentStartOffset;
  }
}

/// Visual density variant for [ContentModeSwitcher].
enum ContentModeSwitcherLayout {
  /// Compact horizontal segmented control suitable for AppBars and compact
  /// top headers (`< 600dp`).
  compact,

  /// Icon-only segmented control sized to fit inside a collapsed MD3
  /// `NavigationRail` (`600–839dp`).
  iconOnly,

  /// Full-width segmented control for an extended `NavigationRail` (`>= 840dp`).
  expanded,
}

/// MD3-expressive "sliding pill" toggle for first-class switching between
/// [ContentMode.illust] and [ContentMode.novel].
///
/// - Full-radius `surfaceContainerHigh` track with a `secondaryContainer`
///   indicator pill that glides between segments; its leading edge runs ahead
///   of its trailing edge so the pill stretches slightly while moving.
/// - Icons morph outlined -> filled with a small scale pop; label colors
///   crossfade.
/// - Tap anywhere on a segment, or drag across the control, to toggle (with
///   a selection-click haptic).
/// - Each segment is exposed as a selected/unselected button inside a
///   mutually exclusive group; keyboard focus shows a focus ring and
///   Enter/Space activates.
/// - [Md3MotionPolicy.isInstant] (E-Ink / animations off): no motion and a
///   high-contrast monochrome look with a 1dp outline.
class ContentModeSwitcher extends StatefulWidget {
  const ContentModeSwitcher({
    super.key,
    this.controller,
    this.layout = ContentModeSwitcherLayout.compact,
    this.onChanged,
  });

  final ContentModeController? controller;
  final ContentModeSwitcherLayout layout;
  final ValueChanged<ContentMode>? onChanged;

  @override
  State<ContentModeSwitcher> createState() => _ContentModeSwitcherState();
}

class _ContentModeSwitcherState extends State<ContentModeSwitcher>
    with SingleTickerProviderStateMixin {
  static const double _kTouchExtent = 48.0;
  static const double _kTrackThickness = 40.0;
  static const double _kTrackInset = 4.0;
  static const double _kCompactWidth = 224.0;
  static const double _kExpandedFallbackWidth = 196.0;
  static const double _kIconOnlyWidth = 56.0;
  static const double _kDragToggleDistance = 16.0;

  // Leading edge sprints ahead, trailing edge follows: transient stretch.
  static const Curve _leadCurve = Interval(
    0.0,
    0.72,
    curve: AppMotion.emphasizedDecelerate,
  );
  static const Curve _trailCurve = Interval(
    0.18,
    1.0,
    curve: AppMotion.emphasized,
  );

  late final AnimationController _motion;
  late ContentMode _mode;

  // Indicator edges in segment-index space (0 = first, 1 = second segment).
  double _fromStart = 0.0;
  double _fromEnd = 0.0;
  int _target = 0;

  double _dragAccum = 0.0;
  bool _dragHandled = false;

  ContentModeController get _controller =>
      widget.controller ?? contentModeController;

  bool get _isVertical => widget.layout == ContentModeSwitcherLayout.iconOnly;

  @override
  void initState() {
    super.initState();
    _mode = _controller.value;
    _target = _mode.index;
    _fromStart = _fromEnd = _target.toDouble();
    _motion = AnimationController(
      vsync: this,
      duration: AppMotion.medium3,
      value: 1.0,
    );
    _controller.addListener(_handleModeChanged);
  }

  @override
  void didUpdateWidget(covariant ContentModeSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ContentModeController oldController =
        oldWidget.controller ?? contentModeController;
    if (!identical(oldController, _controller)) {
      oldController.removeListener(_handleModeChanged);
      _controller.addListener(_handleModeChanged);
      _mode = _controller.value;
      _target = _mode.index;
      _fromStart = _fromEnd = _target.toDouble();
      _motion.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleModeChanged);
    _motion.dispose();
    super.dispose();
  }

  void _handleModeChanged() {
    final ContentMode next = _controller.value;
    if (!mounted || next == _mode) return;
    setState(() {
      _mode = next;
      _animateIndicatorTo(next.index);
    });
  }

  void _animateIndicatorTo(int target) {
    final (double start, double end) = _edgesAt(_motion.value);
    _fromStart = start;
    _fromEnd = end;
    _target = target;
    if (Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context)) {
      _motion.value = 1.0;
      return;
    }
    _motion.duration = AppMotion.medium3;
    _motion.forward(from: 0.0);
  }

  /// Indicator (start, end) edges in segment-index space at progress [t].
  (double, double) _edgesAt(double t) {
    final double k = _target.toDouble();
    final bool forward = k >= (_fromStart + _fromEnd) / 2.0;
    final double startT = (forward ? _trailCurve : _leadCurve).transform(t);
    final double endT = (forward ? _leadCurve : _trailCurve).transform(t);
    final double start = _fromStart + (k - _fromStart) * startT;
    final double end = _fromEnd + (k - _fromEnd) * endT;
    return start <= end ? (start, end) : (end, start);
  }

  void _select(ContentMode next) {
    if (next == _controller.value) return;
    HapticUtil.selectionClick();
    _controller.setMode(next);
    widget.onChanged?.call(next);
  }

  void _handleDragStart(DragStartDetails details) {
    _dragAccum = 0.0;
    _dragHandled = false;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_dragHandled) return;
    final bool isRtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final double delta = _isVertical
        ? details.delta.dy
        : (isRtl ? -details.delta.dx : details.delta.dx);
    _dragAccum += delta;
    final ContentMode current = _controller.value;
    if (_dragAccum > _kDragToggleDistance && current == ContentMode.illust) {
      _dragHandled = true;
      _select(ContentMode.novel);
    } else if (_dragAccum < -_kDragToggleDistance &&
        current == ContentMode.novel) {
      _dragHandled = true;
      _select(ContentMode.illust);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isEInk = userSetting.isEInkMode;
    final bool instant = Md3MotionPolicy.isInstant(context);
    final bool reduced = !instant && Md3MotionPolicy.isReduced(context);
    final bool isRtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final bool showLabels = !_isVertical;

    final Color trackColor = isEInk
        ? colorScheme.surface
        : colorScheme.surfaceContainerHigh;
    final Color indicatorColor = isEInk
        ? colorScheme.onSurface
        : colorScheme.secondaryContainer;
    final Color selectedContent = isEInk
        ? colorScheme.surface
        : colorScheme.onSecondaryContainer;
    final Color unselectedContent = isEInk
        ? colorScheme.onSurface
        : colorScheme.onSurfaceVariant;
    final Duration contentDuration = instant
        ? Duration.zero
        : (reduced ? Md3MotionPolicy.reducedFadeDuration : AppMotion.short4);

    Widget segment(ContentMode value) {
      final bool isIllust = value == ContentMode.illust;
      return _ContentModeSegment(
        selected: _mode == value,
        label: isIllust ? l10n.illust : l10n.novel,
        icon: isIllust ? Icons.brush_outlined : Icons.menu_book_outlined,
        selectedIcon: isIllust ? Icons.brush : Icons.menu_book,
        showLabel: showLabels,
        vertical: _isVertical,
        selectedColor: selectedContent,
        unselectedColor: unselectedContent,
        focusRingColor: isEInk ? colorScheme.onSurface : colorScheme.secondary,
        stateLayerColor: colorScheme.onSurface,
        enableStateLayer: !isEInk,
        duration: contentDuration,
        animateIcon: !instant && !reduced,
        onTap: () => _select(value),
      );
    }

    final List<Widget> segments = <Widget>[
      Expanded(child: segment(ContentMode.illust)),
      Expanded(child: segment(ContentMode.novel)),
    ];

    final _ContentModeTrackPainter painter = _ContentModeTrackPainter(
      repaint: _motion,
      edges: () => _edgesAt(_motion.value),
      vertical: _isVertical,
      isRtl: isRtl,
      trackColor: trackColor,
      indicatorColor: indicatorColor,
      outlineColor: isEInk ? colorScheme.onSurface : null,
      trackThickness: _kTrackThickness,
      trackInset: _kTrackInset,
    );

    final Widget control;
    if (_isVertical) {
      control = SizedBox(
        width: _kIconOnlyWidth,
        height: _kTouchExtent * 2 + _kTrackInset * 2,
        child: CustomPaint(
          painter: painter,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: (_kIconOnlyWidth - _kTouchExtent) / 2 + _kTrackInset,
              vertical: _kTrackInset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: segments,
            ),
          ),
        ),
      );
    } else {
      final Widget track = CustomPaint(
        painter: painter,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _kTrackInset),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: segments,
          ),
        ),
      );
      control = widget.layout == ContentModeSwitcherLayout.expanded
          ? LimitedBox(
              maxWidth: _kExpandedFallbackWidth,
              child: SizedBox(
                width: double.infinity,
                height: _kTouchExtent,
                child: track,
              ),
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _kCompactWidth),
              child: SizedBox(height: _kTouchExtent, child: track),
            );
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: GestureDetector(
        excludeFromSemantics: true,
        onHorizontalDragStart: _isVertical ? null : _handleDragStart,
        onHorizontalDragUpdate: _isVertical ? null : _handleDragUpdate,
        onVerticalDragStart: _isVertical ? _handleDragStart : null,
        onVerticalDragUpdate: _isVertical ? _handleDragUpdate : null,
        child: control,
      ),
    );
  }
}

/// One tappable segment of [ContentModeSwitcher] (full 48dp touch target).
class _ContentModeSegment extends StatefulWidget {
  const _ContentModeSegment({
    required this.selected,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.showLabel,
    required this.vertical,
    required this.selectedColor,
    required this.unselectedColor,
    required this.focusRingColor,
    required this.stateLayerColor,
    required this.enableStateLayer,
    required this.duration,
    required this.animateIcon,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool showLabel;
  final bool vertical;
  final Color selectedColor;
  final Color unselectedColor;
  final Color focusRingColor;
  final Color stateLayerColor;
  final bool enableStateLayer;
  final Duration duration;
  final bool animateIcon;
  final VoidCallback onTap;

  @override
  State<_ContentModeSegment> createState() => _ContentModeSegmentState();
}

class _ContentModeSegmentState extends State<_ContentModeSegment> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  Widget _buildContent(BuildContext context, double t) {
    final Color color = Color.lerp(
      widget.unselectedColor,
      widget.selectedColor,
      t,
    )!;
    final double iconSize = widget.vertical ? 22.0 : 18.0;
    final Widget icon = AnimatedSwitcher(
      duration: widget.animateIcon ? AppMotion.short4 : Duration.zero,
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: AppMotion.emphasizedAccelerate,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.6, end: 1.0).animate(animation),
            child: child,
          ),
        );
      },
      child: Icon(
        widget.selected ? widget.selectedIcon : widget.icon,
        key: ValueKey<bool>(widget.selected),
        size: iconSize,
        color: color,
      ),
    );
    if (!widget.showLabel) return Center(child: icon);
    final TextStyle base =
        Theme.of(context).textTheme.labelLarge ?? const TextStyle(fontSize: 14);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          icon,
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: base.copyWith(
                color: color,
                fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double stateOpacity = !widget.enableStateLayer
        ? 0.0
        : (_pressed ? 0.10 : (_hovered ? 0.08 : 0.0));
    final Widget visual = DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: _focused
              ? BorderSide(color: widget.focusRingColor, width: 2.0)
              : BorderSide.none,
        ),
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          color: widget.stateLayerColor.withValues(alpha: stateOpacity),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: widget.selected ? 1.0 : 0.0),
          duration: widget.duration,
          curve: AppMotion.standard,
          builder: (BuildContext context, double t, _) =>
              _buildContent(context, t),
        ),
      ),
    );

    Widget result = Semantics(
      container: true,
      button: true,
      inMutuallyExclusiveGroup: true,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (bool value) {
          if (_focused != value) setState(() => _focused = value);
        },
        onShowHoverHighlight: (bool value) {
          if (_hovered != value) setState(() => _hovered = value);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: ExcludeSemantics(
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Padding(
                // Visual pill sits inside the full 48dp touch target.
                padding: widget.vertical
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(vertical: 8.0),
                child: visual,
              ),
            ),
          ),
        ),
      ),
    );
    if (!widget.showLabel) {
      result = Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: result,
      );
    }
    return result;
  }
}

/// Paints the full-radius track and the sliding (stretching) indicator pill of
/// [ContentModeSwitcher]. Repaints from the indicator controller only.
class _ContentModeTrackPainter extends CustomPainter {
  _ContentModeTrackPainter({
    required Listenable repaint,
    required this.edges,
    required this.vertical,
    required this.isRtl,
    required this.trackColor,
    required this.indicatorColor,
    required this.outlineColor,
    required this.trackThickness,
    required this.trackInset,
  }) : super(repaint: repaint);

  final (double, double) Function() edges;
  final bool vertical;
  final bool isRtl;
  final Color trackColor;
  final Color indicatorColor;
  final Color? outlineColor;
  final double trackThickness;
  final double trackInset;

  Rect trackRect(Size size) {
    return vertical
        ? Rect.fromLTWH(
            (size.width - (trackThickness + 2 * trackInset)) / 2,
            0.0,
            trackThickness + 2 * trackInset,
            size.height,
          )
        : Rect.fromLTWH(
            0.0,
            (size.height - trackThickness) / 2,
            size.width,
            trackThickness,
          );
  }

  /// Current indicator rect (public for tests via dynamic access).
  Rect indicatorRect(Size size) {
    final (double start, double end) = edges();
    if (vertical) {
      final Rect inner = trackRect(size).deflate(trackInset);
      final double segment = inner.height / 2;
      return Rect.fromLTRB(
        inner.left,
        inner.top + start * segment,
        inner.right,
        inner.top + (end + 1.0) * segment,
      );
    }
    final double left = trackInset;
    final double right = size.width - trackInset;
    final double segment = (right - left) / 2;
    final double pillThickness = trackThickness - 2 * trackInset;
    final double top = (size.height - pillThickness) / 2;
    if (isRtl) {
      return Rect.fromLTRB(
        right - (end + 1.0) * segment,
        top,
        right - start * segment,
        top + pillThickness,
      );
    }
    return Rect.fromLTRB(
      left + start * segment,
      top,
      left + (end + 1.0) * segment,
      top + pillThickness,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Rect track = trackRect(size);
    final RRect trackShape = RRect.fromRectAndRadius(
      track,
      Radius.circular(math.min(track.width, track.height) / 2),
    );
    canvas.drawRRect(trackShape, Paint()..color = trackColor);
    if (outlineColor != null) {
      canvas.drawRRect(
        trackShape.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = outlineColor!,
      );
    }
    final Rect indicator = indicatorRect(size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        indicator,
        Radius.circular(math.min(indicator.width, indicator.height) / 2),
      ),
      Paint()..color = indicatorColor,
    );
  }

  @override
  bool shouldRepaint(covariant _ContentModeTrackPainter oldDelegate) {
    return vertical != oldDelegate.vertical ||
        isRtl != oldDelegate.isRtl ||
        trackColor != oldDelegate.trackColor ||
        indicatorColor != oldDelegate.indicatorColor ||
        outlineColor != oldDelegate.outlineColor ||
        trackThickness != oldDelegate.trackThickness ||
        trackInset != oldDelegate.trackInset;
  }
}

/// Platform behavior delegate isolating Android vs iOS/macOS/OHOS shell rules
/// (auth gating, onboarding keys, deep links, sharing intents, permissions, and
/// double-back-to-exit).
class PlatformShellDelegate {
  const PlatformShellDelegate({
    required this.isAndroid,
    required this.isApple,
    this.enablePlatformChannels = true,
  });

  factory PlatformShellDelegate.currentPlatform() {
    return PlatformShellDelegate(
      isAndroid: Platform.isAndroid,
      isApple: Platform.isIOS || Platform.isMacOS,
      enablePlatformChannels: true,
    );
  }

  /// Deterministic delegate for widget tests (disables native platform plugins).
  const PlatformShellDelegate.test({
    this.isAndroid = false,
    this.isApple = true,
    this.enablePlatformChannels = false,
  });

  final bool isAndroid;
  final bool isApple;
  final bool enablePlatformChannels;

  /// Android requires login before entering the main shell; iOS/macOS allow
  /// guest browsing via [PreviewPage] for App Store compliance.
  bool get requiresAuthGate => isAndroid;

  /// Android double-back-to-exit guard via [PopScope].
  bool get enableDoubleBackToExit => isAndroid;

  /// Android checks `Prefer.getBool('guide_enable') == null`; iOS/macOS check
  /// `Prefer.getInt('language_num') == null`.
  bool get useAndroidOnboardingKey => isAndroid;

  /// Android initializes deep links with [DeepLinkPlugin.getLatestLink];
  /// iOS/macOS use [DeepLinkPlugin.getInitialUri].
  bool get useAndroidDeepLinkApi => isAndroid;

  bool get enableSharingIntent => isAndroid && enablePlatformChannels;

  bool get enableStoragePermissionCheck => isAndroid && enablePlatformChannels;
}

/// Unified adaptive MD3 Baseline shell replacing `AndroidHelloPage`,
/// `HelloPage`, and standalone `NovelRail`.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialIndex,
    this.initialContentMode,
    this.contentModeController,
    this.platformDelegate,
    this.showCompactTopSwitcher = true,
    this.illustTabBuilders,
    this.novelTabBuilders,
    this.settingsTabBuilder,
    this.unauthenticatedBuilder,
  });

  final int? initialIndex;
  final ContentMode? initialContentMode;
  final ContentModeController? contentModeController;
  final PlatformShellDelegate? platformDelegate;

  /// Whether Compact (`< 600dp`) displays the slim top [ContentModeSwitcher]
  /// bar above Tabs 0–3.
  final bool showCompactTopSwitcher;

  /// Optional test/override builders for the 4 Illust tabs (Home, Rank,
  /// Dynamic/QuickView, Search).
  final List<WidgetBuilder>? illustTabBuilders;

  /// Optional test/override builders for the 4 Novel tabs (Recom, Rank,
  /// Dynamic, Search).
  final List<WidgetBuilder>? novelTabBuilders;

  /// Optional test/override builder for the shared Tab 4 (More / Me / Settings).
  final WidgetBuilder? settingsTabBuilder;

  /// Optional test/override builder for the unauthenticated Android gate.
  final WidgetBuilder? unauthenticatedBuilder;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const int _tabCount = 5;
  static const int _settingsSlot = 8;
  static const int _totalSlots = 9;

  late final PlatformShellDelegate _delegate;
  late final ContentModeController _modeController;
  late int _selectedIndex;

  /// Lazy-initialized page slots:
  /// - 0..3: Illust Home / Rank / Dynamic / Search
  /// - 4..7: Novel Recom / Rank / Dynamic / Search
  /// - 8: Shared SettingPage (Tab 4)
  final List<Widget?> _builtSlots = List<Widget?>.filled(_totalSlots, null);

  StreamSubscription<dynamic>? _saveSubscription;
  StreamSubscription<List<SharedMediaFile>>? _intentDataStreamSubscription;
  StreamSubscription<Uri?>? _deepLinkSubscription;

  DateTime? _lastBackPressedAt;
  Timer? _backPressResetTimer;

  /// Last selected Tab 0–3, used so the compact mode bar keeps its divider
  /// configuration while it fades out toward Tab 4.
  int _lastModeBarTab = 0;

  @override
  void initState() {
    super.initState();
    _delegate =
        widget.platformDelegate ?? PlatformShellDelegate.currentPlatform();
    _modeController = widget.contentModeController ?? contentModeController;

    if (widget.initialContentMode != null) {
      _modeController.setMode(widget.initialContentMode!, persist: false);
    } else {
      _modeController.syncFromSettings();
    }
    _modeController.addListener(_onContentModeChanged);

    final int defaultIndex =
        widget.initialIndex ?? userSetting.materialWelcomePageIndex;
    _selectedIndex = defaultIndex.clamp(0, _tabCount - 1);
    if (_selectedIndex < 4) _lastModeBarTab = _selectedIndex;

    if (_delegate.enablePlatformChannels) {
      fetcher.context = context;
      saveStore.ctx = context;
      _saveSubscription = saveStore.saveStream.listen(
        saveStore.listenBehavior,
      );
      _initPlatformState();
      _initDeepLinks();
      if (_delegate.enableSharingIntent) {
        _initSharingIntent();
      }
    }
  }

  @override
  void dispose() {
    _modeController.removeListener(_onContentModeChanged);
    _saveSubscription?.cancel();
    _intentDataStreamSubscription?.cancel();
    _deepLinkSubscription?.cancel();
    _backPressResetTimer?.cancel();
    super.dispose();
  }

  void _onContentModeChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  int _slotIndexFor(ContentMode mode, int tabIndex) {
    if (tabIndex == 4) return _settingsSlot;
    return mode == ContentMode.novel ? 4 + tabIndex : tabIndex;
  }

  Widget _createSlotWidget(BuildContext context, int slot) {
    if (slot == _settingsSlot) {
      if (widget.settingsTabBuilder != null) {
        return widget.settingsTabBuilder!(context);
      }
      return const SettingPage();
    }

    if (slot < 4) {
      if (widget.illustTabBuilders != null &&
          slot < widget.illustTabBuilders!.length) {
        return widget.illustTabBuilders![slot](context);
      }
      return _createDefaultIllustTab(slot);
    }

    final int novelTabIndex = slot - 4;
    if (widget.novelTabBuilders != null &&
        novelTabIndex < widget.novelTabBuilders!.length) {
      return widget.novelTabBuilders![novelTabIndex](context);
    }
    return _createDefaultNovelTab(novelTabIndex);
  }

  Widget _createDefaultIllustTab(int tabIndex) {
    switch (tabIndex) {
      case 0:
        if (!_delegate.requiresAuthGate) {
          return Observer(
            builder: (context) {
              return accountStore.now != null
                  ? RecomSpolightPage()
                  : PreviewPage();
            },
          );
        }
        return RecomSpolightPage();
      case 1:
        if (!_delegate.requiresAuthGate) {
          return Observer(
            builder: (context) {
              if (accountStore.now != null) {
                return RankPage();
              }
              return Column(
                children: [
                  AppBar(
                    automaticallyImplyLeading: false,
                    title: Text(I18n.of(context).rank),
                  ),
                  Expanded(child: PreviewPage()),
                ],
              );
            },
          );
        }
        return RankPage();
      case 2:
        return const NewPage();
      case 3:
      default:
        return const SearchPage();
    }
  }

  Widget _createDefaultNovelTab(int tabIndex) {
    switch (tabIndex) {
      case 0:
        return NovelRecomPage();
      case 1:
        return NovelRankPage();
      case 2:
        return NovelNewPage();
      case 3:
      default:
        return const NovelSearchPage();
    }
  }

  void _onDestinationSelected(int index) {
    HapticUtil.selectionClick();
    if (_selectedIndex == index) {
      topStore.setTop('${index + 1}00');
      return;
    }
    setState(() {
      _selectedIndex = index;
      if (index < 4) _lastModeBarTab = index;
    });
  }

  void _toggleFullscreen() {
    fullScreenStore.toggle();
  }

  Future<void> _initPlatformState() async {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_delegate.useAndroidOnboardingKey) {
        if (Prefer.getBool('guide_enable') == null) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => GuidePage()),
            (route) => false,
          );
          return;
        }
      } else {
        if (Prefer.getInt('language_num') == null) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (context) => GuidePage()),
          );
          return;
        }
      }
    });

    if (_delegate.enableStoragePermissionCheck) {
      await _initPermission();
    }
  }

  Future<void> _initDeepLinks() async {
    try {
      Uri? initialLink;
      if (_delegate.useAndroidDeepLinkApi) {
        final String? latestLink = await DeepLinkPlugin.getLatestLink();
        initialLink = latestLink != null ? Uri.tryParse(latestLink) : null;
      } else {
        initialLink = await DeepLinkPlugin.getInitialUri();
      }
      if (initialLink != null && mounted) {
        Leader.pushWithUri(context, initialLink);
      }
      if (!mounted) return;
      _deepLinkSubscription = DeepLinkPlugin.uriLinkStream.listen((Uri? link) {
        if (link != null && mounted) {
          Leader.pushWithUri(context, link);
        }
      });
    } catch (e) {
      debugPrint('MainShell deep link init error: $e');
    }
  }

  void _initSharingIntent() {
    _intentDataStreamSubscription = ReceiveSharingIntent.instance
        .getMediaStream()
        .listen(
          _handleSharedMediaFiles,
          onError: (Object err) {
            debugPrint('getIntentDataStream error: $err');
          },
        );
    ReceiveSharingIntent.instance.getInitialMedia().then(
      _handleSharedMediaFiles,
      onError: (Object err) {
        debugPrint('getInitialMedia error: $err');
      },
    );
  }

  void _handleSharedMediaFiles(List<SharedMediaFile> files) {
    if (!mounted) return;
    for (final item in files) {
      if (item.type == SharedMediaType.text) {
        _showSharedLink(item.path);
        continue;
      }
      if (item.type == SharedMediaType.image) {
        if (userSetting.useSaunceNaoWebview) {
          Leader.push(context, SauncenaoWebview(path: item.path));
        } else {
          Leader.push(context, SauceNaoPage(path: item.path));
        }
      }
    }
  }

  void _showSharedLink(String link) {
    if (!mounted) return;
    final int? numId = int.tryParse(link);
    if (numId != null) {
      Leader.push(context, SearchSuggestionPage(preword: link));
      return;
    }
    final Uri? uri = Uri.tryParse(link);
    if (uri == null) return;
    if (uri.scheme == 'pixiv' && uri.host.contains('account')) {
      return;
    }
    AppFeedback.showMessage(
      link,
      context: context,
      actionLabel: I18n.of(context).ok,
      duration: const Duration(seconds: 5),
      onAction: () {
        if (!mounted) return;
        Leader.pushWithUri(context, uri);
      },
    );
  }

  Future<void> _initPermission() async {
    try {
      if (Platform.isAndroid && userSetting.saveMode != 1) {
        final info = await DeviceInfoPlugin().androidInfo;
        if (Constants.isGooglePlay && info.version.sdkInt >= 33) {
          return;
        }
        final Permission permission = info.version.sdkInt >= 33
            ? Permission.photos
            : Permission.storage;
        final status = await permission.status;
        if (!status.isGranted) {
          final result = await permission.request();
          if (!result.isGranted && mounted) {
            _showPermissionDenied();
          }
        }
      }
    } catch (_) {}
  }

  void _showPermissionDenied() {
    if (Prefer.getBool('storage_permission_denied') == true || !mounted) {
      return;
    }
    AppFeedback.showMessage(
      I18n.of(context).storage_permission_denied,
      context: context,
      actionLabel: I18n.of(context).dont_show_again,
      onAction: () {
        Prefer.setBool('storage_permission_denied', true);
      },
    );
  }

  bool get _canPopNow {
    if (!userSetting.isReturnAgainToExit) return true;
    final last = _lastBackPressedAt;
    if (last == null) return false;
    return DateTime.now().difference(last) <= const Duration(seconds: 2);
  }

  void _handlePopInvoked(bool didPop, Object? result) {
    userSetting.setAnimContainer(!userSetting.animContainer);
    if (didPop || !userSetting.isReturnAgainToExit) return;

    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _backPressResetTimer?.cancel();
      setState(() {
        _lastBackPressedAt = now;
      });
      _backPressResetTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _lastBackPressedAt = null;
          });
        }
      });
      AppFeedback.showMessage(
        I18n.of(context).return_again_to_exit,
        context: context,
        duration: const Duration(seconds: 1),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_delegate.requiresAuthGate) {
      return Observer(
        builder: (context) {
          if (accountStore.now != null) {
            return _buildAdaptiveShell(context);
          }
          if (accountStore.feching) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return widget.unauthenticatedBuilder?.call(context) ?? LoginPage();
        },
      );
    }
    return _buildAdaptiveShell(context);
  }

  Widget _buildAdaptiveShell(BuildContext context) {
    final Widget shellBody = LayoutBuilder(
      builder: (context, constraints) {
        final MediaQueryData? mq = MediaQuery.maybeOf(context);
        final Size layoutSize = Size(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : (mq?.size.width ?? AppFoldableSpec.fallback.viewportSize.width),
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : (mq?.size.height ??
                    AppFoldableSpec.fallback.viewportSize.height),
        );
        final AppWindowSizeClass sizeClass = windowSizeClassForWidth(
          layoutSize.width,
        );
        final AppFoldableSpec foldableSpec = AppFoldableSpec.resolve(
          layoutSize,
          mq?.displayFeatures ?? const [],
          mq?.padding ?? EdgeInsets.zero,
          Directionality.maybeOf(context) ?? TextDirection.ltr,
        );
        final bool isCompact = sizeClass == AppWindowSizeClass.compact;
        final bool isExtendedRail =
            sizeClass == AppWindowSizeClass.expanded &&
            foldableSpec.allowExtendedRail;
        final bool chromeShowsModeSwitcher =
            !isCompact || widget.showCompactTopSwitcher;

        return Observer(
          builder: (context) {
            final bool isFullscreen = fullScreenStore.fullscreen;
            final bool showRail = !isCompact && !isFullscreen;
            final bool showNavBar = isCompact && !isFullscreen;
            // Compact Tabs 0–3 lay out below a fixed-height overlay mode bar.
            // Each slot owns a CONSTANT inset frame (see _buildSlotFrame), so
            // switching to/from Tab 4 never changes any slot's layout.
            final bool modeBarLayout =
                isCompact && !isFullscreen && widget.showCompactTopSwitcher;
            final bool showTopModeBar = modeBarLayout && _selectedIndex < 4;
            final bool isRtl =
                Directionality.maybeOf(context) == TextDirection.rtl;
            final EdgeInsets outerPadding =
                MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
            final double outerBottom = outerPadding.bottom;
            final double contentStartOffset = (showRail && !isRtl)
                ? outerPadding.left + (isExtendedRail ? 221.0 : 81.0)
                : 0.0;
            final ContentMode mode = _modeController.value;
            final Widget indexedContent = _buildLazyIndexedStack(
              context,
              mode,
              modeBarLayout: modeBarLayout,
              statusBarTop: outerPadding.top,
            );

            return MainShellScope(
              sizeClass: sizeClass,
              foldableSpec: foldableSpec,
              chromeShowsModeSwitcher: chromeShowsModeSwitcher,
              contentStartOffset: contentStartOffset,
              child: Scaffold(
                // Invariant element ancestry: Observer -> MainShellScope ->
                // Scaffold -> Row -> Expanded -> Stack -> MediaQuery ->
                // Stack -> Md3FadeThroughIndexedStack (+ sibling overlay bar)
                // NEVER changes depth across breakpoints, tabs, or fullscreen,
                // eliminating live fold/unfold state loss & reparenting crashes.
                body: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _AnimatedChromeReveal(
                      visible: showRail,
                      axis: Axis.horizontal,
                      alignment: AlignmentDirectional.centerStart,
                      builder: (railContext) {
                        final MediaQueryData? railMq =
                            MediaQuery.maybeOf(railContext);
                        final Widget railRow = Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _buildNavigationRail(
                            railContext,
                            extended: isExtendedRail,
                          ),
                        );
                        if (railMq == null) {
                          return railRow;
                        }
                        return MediaQuery(
                          data: railMq.copyWith(
                            padding: railMq.padding.copyWith(
                              bottom: outerBottom,
                            ),
                          ),
                          child: railRow,
                        );
                      },
                    ),
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          MediaQuery.removePadding(
                            context: context,
                            removeBottom: showNavBar,
                            removeLeft: showRail && !isRtl,
                            removeRight: showRail && isRtl,
                            child: Stack(
                              children: <Widget>[
                                indexedContent,
                                Positioned(
                                  bottom: outerBottom + 16,
                                  right: outerPadding.right + 16,
                                  child: AnimatedToggleFullscreenFAB(
                                    isFullscreen: isFullscreen,
                                    toggleFullscreen: _toggleFullscreen,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            child: _CompactModeBarOverlay(
                              visible: showTopModeBar,
                              controller: _modeController,
                              padding: EdgeInsets.only(
                                top: outerPadding.top,
                                left: outerPadding.left,
                                right: outerPadding.right,
                              ),
                              showDivider: _tabShowsModeBarDivider(
                                _lastModeBarTab,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                bottomNavigationBar: _AnimatedChromeReveal(
                  visible: showNavBar,
                  axis: Axis.vertical,
                  alignment: Alignment.topCenter,
                  builder: (barContext) => _buildNavigationBar(barContext),
                ),
              ),
            );
          },
        );
      },
    );

    if (_delegate.enableDoubleBackToExit) {
      return Observer(
        builder: (context) {
          return PopScope(
            canPop: _canPopNow,
            onPopInvokedWithResult: _handlePopInvoked,
            child: shellBody,
          );
        },
      );
    }

    return shellBody;
  }

  Widget _buildLazyIndexedStack(
    BuildContext context,
    ContentMode mode, {
    required bool modeBarLayout,
    required double statusBarTop,
  }) {
    final int activeSlot = _slotIndexFor(mode, _selectedIndex);
    _builtSlots[activeSlot] ??= _createSlotWidget(context, activeSlot);

    return Md3FadeThroughIndexedStack(
      index: activeSlot,
      transitionFor: _slotTransitionFor,
      slotFrameBuilder: (BuildContext slotContext, int slot, Widget child) =>
          _buildSlotFrame(
            slotContext,
            slot,
            child,
            modeBarLayout: modeBarLayout,
            statusBarTop: statusBarTop,
          ),
      children: List<Widget>.generate(
        _totalSlots,
        (int i) => _builtSlots[i] ?? const SizedBox.shrink(),
      ),
    );
  }

  /// Standard OLED/LCD layouts omit the hard divider below the floating mode
  /// pill for clean MD3 tonal separation; E-Ink mode retains a crisp 1dp
  /// hairline on Tabs 0 and 3 (Tabs 1 and 2 already render their own TabBar).
  static bool _tabShowsModeBarDivider(int tabIndex) =>
      userSetting.isEInkMode && tabIndex != 1 && tabIndex != 2;

  /// Illust <-> Novel within the same tab is a sibling (lateral) change:
  /// direction-aware Shared-Axis X (Illust = start side, Novel = end side).
  /// Every other change is a top-level destination change: Fade-Through.
  Md3IndexedStackTransition _slotTransitionFor(int from, int to) {
    if (from == _settingsSlot || to == _settingsSlot) {
      return Md3IndexedStackTransition.fadeThrough;
    }
    final bool fromNovel = from >= 4;
    final bool toNovel = to >= 4;
    if (fromNovel != toNovel && from % 4 == to % 4) {
      return toNovel
          ? Md3IndexedStackTransition.sharedAxisXForward
          : Md3IndexedStackTransition.sharedAxisXBackward;
    }
    return Md3IndexedStackTransition.fadeThrough;
  }

  /// Constant per-slot inset frame (invariant widget types for every slot):
  /// - Compact Tabs 0–3 (mode bar layout): top offset = status bar + mode bar
  ///   (+ hairline) with the top system padding removed.
  /// - Tab 4 and every rail/fullscreen layout: untouched system top padding.
  Widget _buildSlotFrame(
    BuildContext context,
    int slot,
    Widget child, {
    required bool modeBarLayout,
    required double statusBarTop,
  }) {
    final bool underModeBar = modeBarLayout && slot != _settingsSlot;
    final double top = underModeBar
        ? statusBarTop +
              _CompactModeBarOverlay.barHeight +
              (_tabShowsModeBarDivider(slot % 4) ? 1.0 : 0.0)
        : 0.0;
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: MediaQuery.removePadding(
        context: context,
        removeTop: underModeBar,
        child: child,
      ),
    );
  }

  Widget _buildNavigationBar(BuildContext context) {
    final l10n = I18n.of(context);
    return NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onDestinationSelected,
      destinations: <NavigationDestination>[
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.home,
        ),
        NavigationDestination(
          icon: const Icon(Icons.leaderboard_outlined),
          selectedIcon: const Icon(Icons.leaderboard),
          label: l10n.rank,
        ),
        NavigationDestination(
          icon: const Icon(Icons.favorite_outline),
          selectedIcon: const Icon(Icons.favorite),
          label: l10n.quick_view,
        ),
        NavigationDestination(
          icon: const Icon(Icons.search_outlined),
          selectedIcon: const Icon(Icons.search),
          label: l10n.search,
        ),
        NavigationDestination(
          icon: const Icon(Icons.person_outline),
          selectedIcon: const Icon(Icons.person),
          label: l10n.more,
        ),
      ],
    );
  }

  List<Widget> _buildNavigationRail(
    BuildContext context, {
    required bool extended,
  }) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);

    return <Widget>[
      NavigationRail(
        extended: extended,
        minWidth: 80,
        minExtendedWidth: 220,
        // NavigationRail asserts labelType must be none when extended is true,
        // overriding navigationRailTheme.labelType cleanly.
        labelType: extended
            ? NavigationRailLabelType.none
            : NavigationRailLabelType.all,
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,
        leading: Padding(
          padding: EdgeInsets.fromLTRB(
            extended ? tokens.spacingMd : tokens.spacingXs,
            tokens.spacingMd,
            extended ? tokens.spacingMd : tokens.spacingXs,
            tokens.spacingLg,
          ),
          child: AnimatedSwitcher(
            duration: AppMotion.resolve(context, AppMotion.short4),
            switchInCurve: AppMotion.emphasizedDecelerate,
            switchOutCurve: AppMotion.emphasizedAccelerate,
            child: extended
                ? SizedBox(
                    key: const ValueKey<String>('rail-mode-expanded'),
                    width: 196,
                    child: ContentModeSwitcher(
                      controller: _modeController,
                      layout: ContentModeSwitcherLayout.expanded,
                    ),
                  )
                : ContentModeSwitcher(
                    key: const ValueKey<String>('rail-mode-icon'),
                    controller: _modeController,
                    layout: ContentModeSwitcherLayout.iconOnly,
                  ),
          ),
        ),
        trailing: Expanded(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(
                top: tokens.spacingMd,
                bottom: tokens.spacingMd,
              ),
              child: _buildRailAvatar(context),
            ),
          ),
        ),
        destinations: <NavigationRailDestination>[
          NavigationRailDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: Text(l10n.home),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.leaderboard_outlined),
            selectedIcon: const Icon(Icons.leaderboard),
            label: Text(l10n.rank),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.favorite_outline),
            selectedIcon: const Icon(Icons.favorite),
            label: Text(l10n.quick_view),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.search_outlined),
            selectedIcon: const Icon(Icons.search),
            label: Text(l10n.search),
          ),
          NavigationRailDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: Text(l10n.more),
          ),
        ],
      ),
      const VerticalDivider(thickness: 1, width: 1),
    ];
  }

  Widget _buildRailAvatar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Observer(
      builder: (context) {
        final account = accountStore.now;
        if (account == null) {
          return const SizedBox.shrink();
        }
        return Tooltip(
          message: account.name,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.primary, width: 2),
                ),
                child: PainterAvatar(
                  url: account.userImage,
                  id: int.tryParse(account.userId) ?? 0,
                  size: const Size(36, 36),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Smoothly reveals/collapses shell navigation chrome (`NavigationRail`,
/// `NavigationBar`) with MD3 Baseline motion while unmounting inactive chrome
/// once dismissed.
class _AnimatedChromeReveal extends StatefulWidget {
  const _AnimatedChromeReveal({
    required this.visible,
    required this.axis,
    required this.alignment,
    required this.builder,
  });

  final bool visible;
  final Axis axis;
  final AlignmentGeometry alignment;
  final WidgetBuilder builder;

  @override
  State<_AnimatedChromeReveal> createState() => _AnimatedChromeRevealState();
}

class _AnimatedChromeRevealState extends State<_AnimatedChromeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppMotion.medium1,
      reverseDuration: AppMotion.short4,
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
    _controller.addStatusListener(_handleStatusChanged);
    _curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.emphasizedDecelerate,
      reverseCurve: AppMotion.emphasizedAccelerate,
    );
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !widget.visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.visible || !_controller.isDismissed) {
          return;
        }
        setState(() {});
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = AppMotion.resolve(context, AppMotion.medium1);
    _controller.reverseDuration = AppMotion.resolve(context, AppMotion.short4);
    if (!widget.visible &&
        _controller.reverseDuration == Duration.zero &&
        !_controller.isDismissed) {
      _controller.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedChromeReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      if (widget.visible) {
        if (_controller.duration == Duration.zero) {
          _controller.value = 1.0;
        } else {
          _controller.forward();
        }
      } else {
        if (_controller.reverseDuration == Duration.zero ||
            _controller.isDismissed) {
          _controller.value = 0.0;
        } else {
          _controller.reverse();
        }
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
    final bool shouldMount = widget.visible || !_controller.isDismissed;
    final Widget? builtChild = shouldMount ? widget.builder(context) : null;
    return AnimatedBuilder(
      animation: _controller,
      child: builtChild,
      builder: (context, cachedChild) {
        if ((!widget.visible && _controller.isDismissed) ||
            cachedChild == null) {
          return const SizedBox.shrink();
        }
        final double factor = _curved.value.clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: widget.alignment,
            widthFactor: widget.axis == Axis.horizontal ? factor : null,
            heightFactor: widget.axis == Axis.vertical ? factor : null,
            child: Opacity(
              opacity: factor,
              child: IgnorePointer(
                ignoring: !widget.visible,
                child: cachedChild,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Slim MD3 top bar displaying [ContentModeSwitcher] in Compact (`< 600dp`)
/// mode on Tabs 0–3, rendered as a fixed-height OVERLAY that never takes part
/// in layout. Its exit/enter is synchronized with the shell's Fade-Through
/// timeline: exit fades + lifts 8dp over the first 35% (emphasized
/// accelerate); enter fades + settles over 30–100% (emphasized decelerate).
class _CompactModeBarOverlay extends StatefulWidget {
  const _CompactModeBarOverlay({
    required this.visible,
    required this.controller,
    required this.padding,
    required this.showDivider,
  });

  /// Height of the switcher row (excluding the status bar inset and the
  /// E-Ink-only 1dp hairline). 56dp gives the 32dp sliding pill generous 12dp
  /// top and bottom breathing room.
  static const double barHeight = 56.0;

  final bool visible;
  final ContentModeController controller;
  final EdgeInsets padding;
  final bool showDivider;

  @override
  State<_CompactModeBarOverlay> createState() => _CompactModeBarOverlayState();
}

class _CompactModeBarOverlayState extends State<_CompactModeBarOverlay>
    with SingleTickerProviderStateMixin {
  static const double _kTravel = 8.0;
  static const Curve _exitCurve = Interval(
    0.0,
    0.35,
    curve: AppMotion.emphasizedAccelerate,
  );
  static const Curve _enterCurve = Interval(
    0.30,
    1.0,
    curve: AppMotion.emphasizedDecelerate,
  );

  /// Same 0..1 timeline (and duration) as the shell's Fade-Through stack.
  late final AnimationController _timeline;
  late final Animation<double> _opacity;
  late final Animation<double> _offsetY;
  bool _entering = true;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _entering = widget.visible;
    _timeline = AnimationController(
      vsync: this,
      duration: AppMotion.medium2,
      value: 1.0,
    )..addStatusListener(_handleStatusChanged);
    _opacity = _timeline.drive(_FunctionTween(_visibilityAt));
    _offsetY = _timeline.drive(
      _FunctionTween(
        (double t) => _reduced ? 0.0 : -_kTravel * (1.0 - _visibilityAt(t)),
      ),
    );
  }

  double _visibilityAt(double t) {
    if (_reduced) return _entering ? t : 1.0 - t;
    return _entering
        ? _enterCurve.transform(t)
        : 1.0 - _exitCurve.transform(t);
  }

  /// Finds the timeline position whose visibility equals [visibility] in the
  /// current phase so interrupted transitions resume without a visual jump.
  double _timelineFor(double visibility) {
    double lo = 0.0;
    double hi = 1.0;
    for (int i = 0; i < 24; i++) {
      final double mid = (lo + hi) / 2;
      final double v = _visibilityAt(mid);
      final bool beforeTarget = _entering ? v < visibility : v > visibility;
      if (beforeTarget) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return hi;
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_entering && mounted) {
      // Unmount the bar once fully hidden.
      setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant _CompactModeBarOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible == widget.visible) return;
    final double current = _visibilityAt(_timeline.value).clamp(0.0, 1.0);
    _entering = widget.visible;
    if (Md3MotionPolicy.isInstant(context)) {
      _reduced = false;
      _timeline.stop();
      _timeline.value = 1.0;
      return;
    }
    _reduced = Md3MotionPolicy.isReduced(context);
    _timeline.duration = _reduced
        ? Md3MotionPolicy.reducedFadeDuration
        : AppMotion.medium2;
    _timeline.forward(from: _timelineFor(current));
  }

  @override
  void dispose() {
    _timeline.removeStatusListener(_handleStatusChanged);
    _timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.visible && !_timeline.isAnimating) {
      return const SizedBox.shrink();
    }
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final Widget bar = Material(
      color: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      child: Padding(
        padding: widget.padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: _CompactModeBarOverlay.barHeight,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
                child: Center(
                  child: ContentModeSwitcher(
                    controller: widget.controller,
                    layout: ContentModeSwitcherLayout.compact,
                  ),
                ),
              ),
            ),
            if (widget.showDivider)
              Divider(
                height: 1,
                thickness: 1,
                color: colorScheme.outlineVariant,
              ),
          ],
        ),
      ),
    );
    return IgnorePointer(
      ignoring: !widget.visible,
      child: ExcludeSemantics(
        excluding: !widget.visible,
        child: _TranslateYTransition(
          offset: _offsetY,
          child: FadeTransition(
            opacity: _opacity,
            child: RepaintBoundary(child: bar),
          ),
        ),
      ),
    );
  }
}

/// Stateless [Animatable] mapping the timeline through [fn].
class _FunctionTween extends Animatable<double> {
  const _FunctionTween(this.fn);

  final double Function(double t) fn;

  @override
  double transform(double t) => fn(t);
}

/// Vertical translation driven by an [Animation] of logical pixels.
class _TranslateYTransition extends AnimatedWidget {
  const _TranslateYTransition({
    required Animation<double> offset,
    required this.child,
  }) : super(listenable: offset);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: Offset(0.0, (listenable as Animation<double>).value),
      child: child,
    );
  }
}

/// Floating action button that slides in during fullscreen mode to allow
/// exiting fullscreen cleanly on all platforms.
class AnimatedToggleFullscreenFAB extends StatefulWidget {
  const AnimatedToggleFullscreenFAB({
    super.key,
    required this.isFullscreen,
    required this.toggleFullscreen,
  });

  final bool isFullscreen;
  final VoidCallback toggleFullscreen;

  @override
  State<AnimatedToggleFullscreenFAB> createState() =>
      _AnimatedToggleFullscreenFABState();
}

class _AnimatedToggleFullscreenFABState
    extends State<AnimatedToggleFullscreenFAB>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppMotion.medium2,
      reverseDuration: AppMotion.short4,
      vsync: this,
      value: widget.isFullscreen ? 1.0 : 0.0,
    );
    _offsetAnimation = Tween<Offset>(
      begin: const Offset(0.0, 2.0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: AppMotion.emphasizedDecelerate,
        reverseCurve: AppMotion.emphasizedAccelerate,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = AppMotion.resolve(context, AppMotion.medium2);
    _controller.reverseDuration = AppMotion.resolve(context, AppMotion.short4);
  }

  @override
  void didUpdateWidget(covariant AnimatedToggleFullscreenFAB oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFullscreen != widget.isFullscreen) {
      if (widget.isFullscreen) {
        if (_controller.duration == Duration.zero) {
          _controller.value = 1.0;
        } else {
          _controller.forward();
        }
      } else {
        if (_controller.reverseDuration == Duration.zero) {
          _controller.value = 0.0;
        } else {
          _controller.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final bool isEInk = userSetting.isEInkMode;
    final String exitLabel = MaterialLocalizations.of(
      context,
    ).closeButtonTooltip;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (!widget.isFullscreen && _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        return FadeTransition(
          opacity: _controller,
          child: SlideTransition(position: _offsetAnimation, child: child),
        );
      },
      child: SizedBox(
        width: 48,
        height: 48,
        child: FloatingActionButton(
          heroTag: null,
          tooltip: exitLabel,
          elevation: isEInk ? 0 : 2,
          highlightElevation: isEInk ? 0 : 4,
          backgroundColor: isEInk
              ? colorScheme.surface
              : colorScheme.secondaryContainer,
          foregroundColor: isEInk
              ? colorScheme.onSurface
              : colorScheme.onSecondaryContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.radiusLg),
            side: isEInk
                ? BorderSide(color: colorScheme.outline, width: 1)
                : BorderSide.none,
          ),
          onPressed: () {
            HapticUtil.light();
            widget.toggleFullscreen();
          },
          child: const Icon(Icons.close_fullscreen, size: 22),
        ),
      ),
    );
  }
}
