import 'package:fluent_ui/fluent_ui.dart';

class FocusWrap extends StatefulWidget {
  final Widget child;
  final void Function() onInvoke;
  final bool? renderOutside;
  final String? semanticLabel;
  final bool? button;
  final bool? selected;
  final bool? toggled;

  FocusWrap({
    super.key,
    required this.child,
    required this.onInvoke,
    this.renderOutside,
    this.semanticLabel,
    this.button,
    this.selected,
    this.toggled,
  });

  @override
  State<StatefulWidget> createState() => _FocusWrapState();
}

class _FocusWrapState extends State<FocusWrap> {
  bool _shouldShowFocus = false;

  @override
  Widget build(BuildContext context) {
    Widget result = FocusableActionDetector(
      child: FocusBorder(
        child: widget.child,
        focused: _shouldShowFocus,
        renderOutside: widget.renderOutside,
      ),
      onShowFocusHighlight: (v) {
        if (mounted) setState(() => _shouldShowFocus = v);
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (intent) => widget.onInvoke(),
        ),
      },
    );

    if (widget.semanticLabel != null ||
        widget.button != null ||
        widget.selected != null ||
        widget.toggled != null) {
      result = Semantics(
        label: widget.semanticLabel,
        button: widget.button,
        selected: widget.selected,
        toggled: widget.toggled,
        child: result,
      );
    }

    return Padding(
      padding: widget.renderOutside != null
          ? EdgeInsets.zero
          : const EdgeInsets.all(2.0),
      child: result,
    );
  }
}
