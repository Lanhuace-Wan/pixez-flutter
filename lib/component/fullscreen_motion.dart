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
 *
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

/// Shared Material Design 3 motion tokens for fullscreen chrome transitions.
class FullscreenMotionTokens {
  const FullscreenMotionTokens._();

  /// Material 3 decelerate easing for entering elements.
  static const Curve enterCurve = Curves.easeOutCubic;

  /// Material 3 accelerate easing for exiting elements.
  static const Curve exitCurve = Curves.easeInCubic;

  /// Material 3 duration for entering elements.
  static const Duration enterDuration = Duration(milliseconds: 300);

  /// Material 3 duration for exiting elements.
  static const Duration exitDuration = Duration(milliseconds: 250);

  /// Fixed height of the Material 3 bottom NavigationBar.
  static const double navigationBarHeight = 68.0;
}

/// Coordinates pointer blocking, focus exclusion, semantics exclusion, and
/// focus cleanup for chrome that remains mounted during exit/collapse
/// transitions.
class ChromeVisibilityGate extends StatefulWidget {
  final bool hidden;
  final Widget child;

  const ChromeVisibilityGate({
    super.key,
    required this.hidden,
    required this.child,
  });

  @override
  State<ChromeVisibilityGate> createState() => _ChromeVisibilityGateState();
}

class _ChromeVisibilityGateState extends State<ChromeVisibilityGate> {
  @override
  void didUpdateWidget(covariant ChromeVisibilityGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.hidden && widget.hidden) {
      _unfocusDescendantIfNeeded();
    }
  }

  void _unfocusDescendantIfNeeded() {
    if (!mounted) return;
    final primaryFocus = FocusManager.instance.primaryFocus;
    final focusContext = primaryFocus?.context;
    if (primaryFocus == null || focusContext == null) {
      return;
    }

    var isDescendant = identical(focusContext, context);
    if (!isDescendant) {
      focusContext.visitAncestorElements((element) {
        if (identical(element, context)) {
          isDescendant = true;
          return false;
        }
        return true;
      });
    }

    if (isDescendant) {
      primaryFocus.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: widget.hidden,
      child: ExcludeFocus(
        excluding: widget.hidden,
        child: ExcludeSemantics(
          excluding: widget.hidden,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Floating action button for exiting fullscreen mode with Material 3
/// asymmetric slide motion, proper controller disposal, and accessible tooltip.
class AnimatedToggleFullscreenFAB extends StatefulWidget {
  final bool isFullscreen;
  final Function toggleFullscreen;
  final String? tooltip;

  const AnimatedToggleFullscreenFAB({
    Key? key,
    required this.isFullscreen,
    required this.toggleFullscreen,
    this.tooltip,
  }) : super(key: key);

  @override
  _AnimatedToggleFullscreenFABState createState() =>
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
      duration: FullscreenMotionTokens.enterDuration,
      reverseDuration: FullscreenMotionTokens.exitDuration,
      value: widget.isFullscreen ? 1.0 : 0.0,
      vsync: this,
    );
    _offsetAnimation =
        Tween<Offset>(begin: const Offset(0.0, 4.0), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: FullscreenMotionTokens.enterCurve,
            reverseCurve: FullscreenMotionTokens.exitCurve,
          ),
        );
  }

  @override
  void didUpdateWidget(covariant AnimatedToggleFullscreenFAB oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFullscreen != widget.isFullscreen) {
      if (widget.isFullscreen) {
        _controller.forward();
      } else {
        _controller.reverse();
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
    final tooltip =
        widget.tooltip ??
        AppLocalizations.of(context)?.exit_fullscreen ??
        'Exit fullscreen';
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final isDismissed = _controller.isDismissed;
        return IgnorePointer(
          ignoring: !widget.isFullscreen || isDismissed,
          child: Visibility(
            visible: !isDismissed,
            child: SlideTransition(
              position: _offsetAnimation,
              child: child,
            ),
          ),
        );
      },
      child: PixEzFab(
        semanticLabel: tooltip,
        toggled: widget.isFullscreen,
        onPressed: () {
          widget.toggleFullscreen();
        },
        child: const Icon(Icons.close_fullscreen),
      ),
    );
  }
}
