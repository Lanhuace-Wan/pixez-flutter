import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class OpenContextMenuIntent extends Intent {
  const OpenContextMenuIntent();
}

class ContextMenu extends StatefulWidget {
  final Widget child;
  final List<MenuFlyoutItemBase> items;

  ContextMenu({super.key, required this.child, required this.items});

  @override
  State<StatefulWidget> createState() => _ContextMenuState();
}

class _ContextMenuState extends State<ContextMenu> {
  static const Map<ShortcutActivator, Intent> _shortcuts = {
    SingleActivator(LogicalKeyboardKey.f10, shift: true):
        OpenContextMenuIntent(),
    SingleActivator(LogicalKeyboardKey.contextMenu): OpenContextMenuIntent(),
  };

  final _key = GlobalKey();
  final _controller = FlyoutController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showMenuAt({Offset? localPosition}) {
    if (!mounted) return;
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final targetLocalPosition =
        localPosition ?? renderObject.size.center(Offset.zero);
    _controller.showFlyout(
      position: _getPosition(context, targetLocalPosition),
      builder: (context) => MenuFlyout(items: widget.items),
    );
  }

  @override
  Widget build(BuildContext context) {
    final menuActionLabel = AppLocalizations.of(context)?.more ?? 'More';
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: menuActionLabel): () {
          _showMenuAt();
        },
      },
      child: Shortcuts(
        shortcuts: _shortcuts,
        child: Actions(
          actions: {
            OpenContextMenuIntent: CallbackAction<OpenContextMenuIntent>(
              onInvoke: (_) {
                _showMenuAt();
                return null;
              },
            ),
          },
          child: FlyoutTarget(
            key: _key,
            controller: _controller,
            child: GestureDetector(
              child: widget.child,
              onSecondaryTapUp: (details) {
                _showMenuAt(localPosition: details.localPosition);
              },
            ),
          ),
        ),
      ),
    );
  }

  Offset? _getPosition(
    BuildContext context,
    Offset localPosition,
  ) {
    // This calculates the position of the flyout according to the parent navigator
    final box = context.findRenderObject() as RenderBox;
    return box.localToGlobal(
      localPosition,
      ancestor: Navigator.maybeOf(context)?.context.findRenderObject(),
    );
  }
}
