import 'package:material_ui/material_ui.dart';

/// Shared Material icon button wrapper that enforces a non-empty accessible
/// [semanticLabel] at compile time, pairs it with an optional visual [Tooltip],
/// and exposes optional [toggled] semantics for stateful controls.
///
/// Set [showTooltip] to `false` on controls wrapped in a custom
/// `GestureDetector.onLongPress` so Flutter's built-in tooltip long-press
/// recognizer does not compete with the secondary long-press action.
class PixEzIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final String? tooltip;
  final bool showTooltip;
  final bool? toggled;
  final bool _filledTonal;
  final double? iconSize;
  final VisualDensity? visualDensity;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry? alignment;
  final double? splashRadius;
  final Color? color;
  final Color? focusColor;
  final Color? hoverColor;
  final Color? highlightColor;
  final Color? splashColor;
  final Color? disabledColor;
  final MouseCursor? mouseCursor;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool? enableFeedback;
  final BoxConstraints? constraints;
  final ButtonStyle? style;
  final bool? isSelected;
  final Widget? selectedIcon;

  const PixEzIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.tooltip,
    this.showTooltip = true,
    this.toggled,
    this.iconSize,
    this.visualDensity,
    this.padding,
    this.alignment,
    this.splashRadius,
    this.color,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
    this.splashColor,
    this.disabledColor,
    this.mouseCursor,
    this.focusNode,
    this.autofocus = false,
    this.enableFeedback,
    this.constraints,
    this.style,
    this.isSelected,
    this.selectedIcon,
  }) : assert(semanticLabel != '', 'semanticLabel must not be empty'),
       _filledTonal = false;

  const PixEzIconButton.filledTonal({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.tooltip,
    this.showTooltip = true,
    this.toggled,
    this.iconSize,
    this.visualDensity,
    this.padding,
    this.alignment,
    this.splashRadius,
    this.color,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
    this.splashColor,
    this.disabledColor,
    this.mouseCursor,
    this.focusNode,
    this.autofocus = false,
    this.enableFeedback,
    this.constraints,
    this.style,
    this.isSelected,
    this.selectedIcon,
  }) : assert(semanticLabel != '', 'semanticLabel must not be empty'),
       _filledTonal = true;

  @override
  Widget build(BuildContext context) {
    assert(
      semanticLabel.trim().isNotEmpty,
      'semanticLabel must not be blank',
    );
    final effectiveTooltip = showTooltip ? (tooltip ?? semanticLabel) : null;
    final labeledIcon = Semantics(
      label: semanticLabel,
      toggled: toggled,
      child: ExcludeSemantics(child: icon),
    );
    final labeledSelectedIcon = selectedIcon != null
        ? Semantics(
            label: semanticLabel,
            toggled: toggled,
            child: ExcludeSemantics(child: selectedIcon!),
          )
        : null;

    return _filledTonal
        ? IconButton.filledTonal(
            icon: labeledIcon,
            onPressed: onPressed,
            tooltip: effectiveTooltip,
            iconSize: iconSize,
            visualDensity: visualDensity,
            padding: padding,
            alignment: alignment,
            splashRadius: splashRadius,
            color: color,
            focusColor: focusColor,
            hoverColor: hoverColor,
            highlightColor: highlightColor,
            splashColor: splashColor,
            disabledColor: disabledColor,
            mouseCursor: mouseCursor,
            focusNode: focusNode,
            autofocus: autofocus,
            enableFeedback: enableFeedback,
            constraints: constraints,
            style: style,
            isSelected: isSelected,
            selectedIcon: labeledSelectedIcon,
          )
        : IconButton(
            icon: labeledIcon,
            onPressed: onPressed,
            tooltip: effectiveTooltip,
            iconSize: iconSize,
            visualDensity: visualDensity,
            padding: padding,
            alignment: alignment,
            splashRadius: splashRadius,
            color: color,
            focusColor: focusColor,
            hoverColor: hoverColor,
            highlightColor: highlightColor,
            splashColor: splashColor,
            disabledColor: disabledColor,
            mouseCursor: mouseCursor,
            focusNode: focusNode,
            autofocus: autofocus,
            enableFeedback: enableFeedback,
            constraints: constraints,
            style: style,
            isSelected: isSelected,
            selectedIcon: labeledSelectedIcon,
          );
  }
}
