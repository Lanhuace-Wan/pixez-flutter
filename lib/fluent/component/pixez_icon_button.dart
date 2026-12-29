import 'package:fluent_ui/fluent_ui.dart';

/// Shared Fluent icon action wrapper that enforces a non-empty accessible
/// [semanticLabel] at compile time, pairs [Semantics] with Fluent [Tooltip],
/// and exposes optional [toggled] semantics for stateful controls.
class PixEzFluentIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final String semanticLabel;
  final String? tooltip;
  final bool showTooltip;
  final bool? toggled;
  final ButtonStyle? style;
  final FocusNode? focusNode;
  final bool autofocus;
  final IconButtonMode? iconButtonMode;

  const PixEzFluentIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.onLongPress,
    this.tooltip,
    this.showTooltip = true,
    this.toggled,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.iconButtonMode,
  }) : assert(semanticLabel != '', 'semanticLabel must not be empty');

  @override
  Widget build(BuildContext context) {
    assert(
      semanticLabel.trim().isNotEmpty,
      'semanticLabel must not be blank',
    );
    Widget widget = IconButton(
      icon: Semantics(
        button: true,
        enabled: onPressed != null,
        label: semanticLabel,
        toggled: toggled,
        child: ExcludeSemantics(child: icon),
      ),
      onPressed: onPressed,
      onLongPress: onLongPress,
      style: style,
      focusNode: focusNode,
      autofocus: autofocus,
      iconButtonMode: iconButtonMode,
    );

    if (showTooltip) {
      widget = Tooltip(
        message: tooltip ?? semanticLabel,
        excludeFromSemantics: true,
        child: widget,
      );
    }

    return widget;
  }
}
