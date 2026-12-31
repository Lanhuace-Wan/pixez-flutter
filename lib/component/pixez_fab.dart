import 'package:material_ui/material_ui.dart';

/// Shared Material FloatingActionButton wrapper that enforces a non-empty
/// accessible [semanticLabel] at compile time, supports optional [toggled]
/// semantics, and allows disabling visual tooltips via [showTooltip] when
/// wrapped in custom `GestureDetector.onLongPress` handlers.
class PixEzFab extends StatelessWidget {
  final VoidCallback? onPressed;
  final String semanticLabel;
  final String? tooltip;
  final bool showTooltip;
  final bool? toggled;
  final Widget? child;
  final Widget? icon;
  final Widget? label;
  final bool _isExtended;
  final Object? heroTag;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final Color? focusColor;
  final Color? hoverColor;
  final Color? splashColor;
  final double? elevation;
  final double? focusElevation;
  final double? hoverElevation;
  final double? highlightElevation;
  final double? disabledElevation;
  final bool mini;
  final ShapeBorder? shape;
  final Clip clipBehavior;
  final FocusNode? focusNode;
  final bool autofocus;
  final MaterialTapTargetSize? materialTapTargetSize;
  final bool? enableFeedback;
  final double? extendedIconLabelSpacing;
  final EdgeInsetsGeometry? extendedPadding;
  final TextStyle? extendedTextStyle;

  const PixEzFab({
    super.key,
    required this.onPressed,
    required this.semanticLabel,
    this.tooltip,
    this.showTooltip = true,
    this.toggled,
    this.child,
    this.heroTag,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.highlightElevation,
    this.disabledElevation,
    this.mini = false,
    this.shape,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.materialTapTargetSize,
    this.enableFeedback,
  }) : assert(semanticLabel != '', 'semanticLabel must not be empty'),
       icon = null,
       label = null,
       _isExtended = false,
       extendedIconLabelSpacing = null,
       extendedPadding = null,
       extendedTextStyle = null;

  const PixEzFab.extended({
    super.key,
    required this.onPressed,
    required this.semanticLabel,
    required Widget this.label,
    this.icon,
    this.tooltip,
    this.showTooltip = true,
    this.toggled,
    this.heroTag,
    this.foregroundColor,
    this.backgroundColor,
    this.focusColor,
    this.hoverColor,
    this.splashColor,
    this.elevation,
    this.focusElevation,
    this.hoverElevation,
    this.highlightElevation,
    this.disabledElevation,
    this.shape,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.autofocus = false,
    this.materialTapTargetSize,
    this.enableFeedback,
    this.extendedIconLabelSpacing,
    this.extendedPadding,
    this.extendedTextStyle,
  }) : assert(semanticLabel != '', 'semanticLabel must not be empty'),
       child = null,
       mini = false,
       _isExtended = true;

  @override
  Widget build(BuildContext context) {
    assert(
      semanticLabel.trim().isNotEmpty,
      'semanticLabel must not be blank',
    );
    final effectiveTooltip = showTooltip ? (tooltip ?? semanticLabel) : null;

    return _isExtended
        ? FloatingActionButton.extended(
            onPressed: onPressed,
            tooltip: effectiveTooltip,
            heroTag: heroTag,
            foregroundColor: foregroundColor,
            backgroundColor: backgroundColor,
            focusColor: focusColor,
            hoverColor: hoverColor,
            splashColor: splashColor,
            elevation: elevation,
            focusElevation: focusElevation,
            hoverElevation: hoverElevation,
            highlightElevation: highlightElevation,
            disabledElevation: disabledElevation,
            shape: shape,
            clipBehavior: clipBehavior,
            focusNode: focusNode,
            autofocus: autofocus,
            materialTapTargetSize: materialTapTargetSize,
            enableFeedback: enableFeedback,
            extendedIconLabelSpacing: extendedIconLabelSpacing,
            extendedPadding: extendedPadding,
            extendedTextStyle: extendedTextStyle,
            icon: icon != null ? ExcludeSemantics(child: icon!) : null,
            label: Semantics(
              button: true,
              enabled: onPressed != null,
              label: semanticLabel,
              toggled: toggled,
              child: ExcludeSemantics(child: label!),
            ),
          )
        : FloatingActionButton(
            onPressed: onPressed,
            tooltip: effectiveTooltip,
            heroTag: heroTag,
            foregroundColor: foregroundColor,
            backgroundColor: backgroundColor,
            focusColor: focusColor,
            hoverColor: hoverColor,
            splashColor: splashColor,
            elevation: elevation,
            focusElevation: focusElevation,
            hoverElevation: hoverElevation,
            highlightElevation: highlightElevation,
            disabledElevation: disabledElevation,
            mini: mini,
            shape: shape,
            clipBehavior: clipBehavior,
            focusNode: focusNode,
            autofocus: autofocus,
            materialTapTargetSize: materialTapTargetSize,
            enableFeedback: enableFeedback,
            child: Semantics(
              button: true,
              enabled: onPressed != null,
              label: semanticLabel,
              toggled: toggled,
              child: child != null
                  ? ExcludeSemantics(child: child!)
                  : const SizedBox.shrink(),
            ),
          );
  }
}
