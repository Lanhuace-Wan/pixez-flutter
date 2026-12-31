import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Returns `true` when an [EditableText] widget currently holds primary focus
/// so viewer keyboard shortcuts do not hijack typing in comment or search boxes.
bool isEditableTextFocused() {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) return false;
  if (focusContext.widget is EditableText) return true;
  return focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
}

class ViewerZoomInIntent extends Intent {
  const ViewerZoomInIntent();
}

class ViewerZoomOutIntent extends Intent {
  const ViewerZoomOutIntent();
}

class ViewerZoomResetIntent extends Intent {
  const ViewerZoomResetIntent();
}

class ViewerPanIntent extends Intent {
  final Offset delta;
  const ViewerPanIntent(this.delta);
}

class ViewerPreviousPageIntent extends Intent {
  const ViewerPreviousPageIntent();
}

class ViewerNextPageIntent extends Intent {
  const ViewerNextPageIntent();
}

class ViewerOpenActionMenuIntent extends Intent {
  const ViewerOpenActionMenuIntent();
}

/// CallbackAction that automatically disables itself when an [EditableText]
/// holds primary focus so key events pass through to text inputs normally.
class GuardedCallbackAction<T extends Intent> extends CallbackAction<T> {
  GuardedCallbackAction({
    required super.onInvoke,
    bool Function(T intent)? isEnabledCheck,
  }) : _isEnabledCheck = isEnabledCheck;

  final bool Function(T intent)? _isEnabledCheck;

  @override
  bool isEnabled(T intent) {
    if (isEditableTextFocused()) return false;
    if (_isEnabledCheck != null && !_isEnabledCheck(intent)) return false;
    return super.isEnabled(intent);
  }
}

/// Standard zoom keyboard bindings (`+`, `=`, Numpad `+`, `-`, Numpad `-`,
/// `0`, Numpad `0`).
Map<ShortcutActivator, Intent> buildZoomShortcuts() {
  return const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.add): ViewerZoomInIntent(),
    SingleActivator(LogicalKeyboardKey.equal): ViewerZoomInIntent(),
    SingleActivator(LogicalKeyboardKey.equal, shift: true):
        ViewerZoomInIntent(),
    SingleActivator(LogicalKeyboardKey.numpadAdd): ViewerZoomInIntent(),
    SingleActivator(LogicalKeyboardKey.minus): ViewerZoomOutIntent(),
    SingleActivator(LogicalKeyboardKey.numpadSubtract): ViewerZoomOutIntent(),
    SingleActivator(LogicalKeyboardKey.digit0): ViewerZoomResetIntent(),
    SingleActivator(LogicalKeyboardKey.numpad0): ViewerZoomResetIntent(),
  };
}

/// Standard paging keyboard bindings (`ArrowLeft`, `ArrowRight`, `PageUp`,
/// `PageDown`).
Map<ShortcutActivator, Intent> buildPagingShortcuts({
  bool includePageKeys = true,
}) {
  return <ShortcutActivator, Intent>{
    const SingleActivator(LogicalKeyboardKey.arrowLeft):
        const ViewerPreviousPageIntent(),
    const SingleActivator(LogicalKeyboardKey.arrowRight):
        const ViewerNextPageIntent(),
    if (includePageKeys)
      const SingleActivator(LogicalKeyboardKey.pageUp):
          const ViewerPreviousPageIntent(),
    if (includePageKeys)
      const SingleActivator(LogicalKeyboardKey.pageDown):
          const ViewerNextPageIntent(),
  };
}

/// Standard directional pan keyboard bindings (`ArrowLeft`, `ArrowRight`,
/// `ArrowUp`, `ArrowDown`).
Map<ShortcutActivator, Intent> buildPanShortcuts({double step = 60.0}) {
  return <ShortcutActivator, Intent>{
    const SingleActivator(LogicalKeyboardKey.arrowLeft):
        ViewerPanIntent(Offset(step, 0)),
    const SingleActivator(LogicalKeyboardKey.arrowRight):
        ViewerPanIntent(Offset(-step, 0)),
    const SingleActivator(LogicalKeyboardKey.arrowUp):
        ViewerPanIntent(Offset(0, step)),
    const SingleActivator(LogicalKeyboardKey.arrowDown):
        ViewerPanIntent(Offset(0, -step)),
  };
}

/// Standard context-menu keyboard bindings (`Shift+F10` and `ContextMenu`).
Map<ShortcutActivator, Intent> buildActionMenuShortcuts() {
  return const <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.f10, shift: true):
        ViewerOpenActionMenuIntent(),
    SingleActivator(LogicalKeyboardKey.contextMenu):
        ViewerOpenActionMenuIntent(),
  };
}
