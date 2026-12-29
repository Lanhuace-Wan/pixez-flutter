import 'package:fluent_ui/fluent_ui.dart';

class PixEzButton extends StatelessWidget {
  final Widget child;
  final void Function() onPressed;
  final String semanticLabel;
  final bool noPadding;
  final bool showTooltip;
  final bool? toggled;
  final String? toolTips;
  final InlineSpan? richToolTips;

  const PixEzButton({
    super.key,
    required this.child,
    required this.onPressed,
    required this.semanticLabel,
    this.noPadding = false,
    this.showTooltip = true,
    this.toggled,
    this.toolTips,
    this.richToolTips,
  }) : assert(semanticLabel != '', 'semanticLabel must not be empty');

  @override
  Widget build(BuildContext context) {
    assert(
      semanticLabel.trim().isNotEmpty,
      'semanticLabel must not be blank',
    );
    Widget widget = Semantics(
      button: true,
      enabled: true,
      label: semanticLabel,
      toggled: toggled,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(4.0)),
          child: child,
        ),
      ),
    );
    widget = IconButton(icon: widget, onPressed: onPressed);
    widget = ButtonTheme(
      data: ButtonThemeData(
        iconButtonStyle: ButtonStyle(
          padding: WidgetStateProperty.all(EdgeInsets.zero),
        ),
      ),
      child: widget,
    );
    if (richToolTips != null) {
      widget = Tooltip(
        richMessage: richToolTips,
        excludeFromSemantics: true,
        child: widget,
      );
    } else if (showTooltip) {
      final effectiveTooltip =
          (toolTips != null && toolTips!.trim().isNotEmpty)
              ? toolTips!
              : semanticLabel;
      widget = Tooltip(
        message: effectiveTooltip,
        excludeFromSemantics: true,
        child: widget,
      );
    }

    return Padding(
      padding: noPadding ? EdgeInsets.zero : const EdgeInsets.all(4.0),
      child: widget,
    );
  }
}
