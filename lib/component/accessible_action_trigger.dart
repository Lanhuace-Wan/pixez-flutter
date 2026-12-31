import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/viewer_shortcuts.dart';

/// Shared secondary-action trigger that eliminates long-press-only gating by
/// pairing:
/// - Existing `onLongPress` (preserved for touch users when [enableLongPress] is true)
/// - Right-click / secondary tap (`onSecondaryTap`) for desktop pointer users
/// - Keyboard `Shift+F10` and `ContextMenu` activation (ignoring [EditableText])
/// - [Semantics] custom action (`CustomSemanticsAction`) for assistive tech
/// - Optional explicit single-pointer overflow/options button ([showActionButton])
class AccessibleActionTrigger extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTrigger;
  final String actionLabel;
  final bool enableLongPress;
  final bool showActionButton;
  final IconData actionIcon;
  final double actionIconSize;
  final Color? actionIconColor;
  final BoxConstraints? actionButtonConstraints;
  final VisualDensity? actionButtonDensity;
  final EdgeInsetsGeometry? actionButtonPadding;
  final bool filledTonalButton;
  final Axis buttonAxis;
  final bool buttonBeforeChild;
  final double buttonSpacing;

  const AccessibleActionTrigger({
    super.key,
    required this.child,
    required this.onTrigger,
    required this.actionLabel,
    this.enableLongPress = true,
    this.showActionButton = false,
    this.actionIcon = Icons.more_vert,
    this.actionIconSize = 20,
    this.actionIconColor,
    this.actionButtonConstraints,
    this.actionButtonDensity,
    this.actionButtonPadding,
    this.filledTonalButton = false,
    this.buttonAxis = Axis.horizontal,
    this.buttonBeforeChild = false,
    this.buttonSpacing = 0,
  }) : assert(actionLabel != '', 'actionLabel must not be empty');

  Widget _buildActionButton(BuildContext context) {
    final icon = Icon(actionIcon, size: actionIconSize);
    if (filledTonalButton) {
      return PixEzIconButton.filledTonal(
        icon: icon,
        color: actionIconColor,
        semanticLabel: actionLabel,
        constraints: actionButtonConstraints,
        visualDensity: actionButtonDensity,
        padding: actionButtonPadding,
        onPressed: onTrigger,
      );
    }
    return PixEzIconButton(
      icon: icon,
      color: actionIconColor,
      semanticLabel: actionLabel,
      constraints: actionButtonConstraints,
      visualDensity: actionButtonDensity,
      padding: actionButtonPadding,
      onPressed: onTrigger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final trigger = onTrigger;
    Widget wrapped = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: enableLongPress ? trigger : null,
      onSecondaryTap: trigger,
      child: child,
    );

    if (trigger != null) {
      wrapped = Semantics(
        customSemanticsActions: <CustomSemanticsAction, VoidCallback>{
          CustomSemanticsAction(label: actionLabel): trigger,
        },
        child: Shortcuts(
          shortcuts: buildActionMenuShortcuts(),
          child: Actions(
            actions: <Type, Action<Intent>>{
              ViewerOpenActionMenuIntent:
                  GuardedCallbackAction<ViewerOpenActionMenuIntent>(
                    onInvoke: (_) {
                      trigger();
                      return null;
                    },
                  ),
            },
            child: wrapped,
          ),
        ),
      );
    }

    if (!showActionButton || trigger == null) {
      return wrapped;
    }

    final button = _buildActionButton(context);
    final Widget primaryChild = buttonAxis == Axis.horizontal
        ? Flexible(fit: FlexFit.loose, child: wrapped)
        : wrapped;
    final children = buttonBeforeChild
        ? <Widget>[
            button,
            if (buttonSpacing > 0)
              buttonAxis == Axis.horizontal
                  ? SizedBox(width: buttonSpacing)
                  : SizedBox(height: buttonSpacing),
            primaryChild,
          ]
        : <Widget>[
            primaryChild,
            if (buttonSpacing > 0)
              buttonAxis == Axis.horizontal
                  ? SizedBox(width: buttonSpacing)
                  : SizedBox(height: buttonSpacing),
            button,
          ];

    if (buttonAxis == Axis.vertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
  }
}
