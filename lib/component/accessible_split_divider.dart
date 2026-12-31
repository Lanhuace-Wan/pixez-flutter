import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/viewer_shortcuts.dart';
import 'package:pixez/utils/illust_pane_layout.dart';

class _ResizePaneLeftIntent extends Intent {
  const _ResizePaneLeftIntent();
}

class _ResizePaneRightIntent extends Intent {
  const _ResizePaneRightIntent();
}

/// Accessible split-pane divider for desktop/tablet two-pane views such as
/// `IllustRowPage`.
///
/// Preserves horizontal drag resizing while adding:
/// - Single-pointer Narrow / Widen step buttons (WCAG 2.2 SC 2.5.7 G219)
/// - Focused Left / Right arrow key resizing (WCAG 2.2 SC 2.1.1 G202)
/// - [Semantics] width announcements and adjustable increase/decrease actions
/// - Clamping to [IllustPaneLayout.minArtworkPaneWidth] and
///   [IllustPaneLayout.minDetailPaneWidth] (`atLeastWidth = 320.0`)
class AccessibleSplitDivider extends StatefulWidget {
  final double totalWidth;
  final double currentArtworkWidth;
  final double currentDragOffset;
  final double dividerWidth;
  final double step;
  final ValueChanged<double> onDragOffsetChanged;
  final ValueChanged<double> onDragOffsetCommitted;

  const AccessibleSplitDivider({
    super.key,
    required this.totalWidth,
    required this.currentArtworkWidth,
    required this.currentDragOffset,
    required this.onDragOffsetChanged,
    required this.onDragOffsetCommitted,
    this.dividerWidth = 28.0,
    this.step = 40.0,
  });

  @override
  State<AccessibleSplitDivider> createState() => _AccessibleSplitDividerState();
}

class _AccessibleSplitDividerState extends State<AccessibleSplitDivider> {
  final FocusNode _handleFocusNode = FocusNode(
    debugLabel: 'AccessibleSplitDivider',
  );
  bool _focused = false;

  @override
  void dispose() {
    _handleFocusNode.dispose();
    super.dispose();
  }

  double get _minArtworkWidth => IllustPaneLayout.minArtworkPaneWidth;
  double get _maxArtworkWidth =>
      widget.totalWidth - IllustPaneLayout.minDetailPaneWidth;

  bool get _canNarrow => widget.currentArtworkWidth > _minArtworkWidth + 0.5;
  bool get _canWiden => widget.currentArtworkWidth < _maxArtworkWidth - 0.5;

  void _stepWidth(double delta) {
    if (_maxArtworkWidth < _minArtworkWidth) return;
    final clampedWidth = (widget.currentArtworkWidth + delta)
        .clamp(_minArtworkWidth, _maxArtworkWidth)
        .toDouble();
    final nextDragOffset = clampedWidth - (widget.totalWidth * 0.7);
    widget.onDragOffsetChanged(nextDragOffset);
    widget.onDragOffsetCommitted(nextDragOffset);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final widthPx = widget.currentArtworkWidth.round();
    final percent = widget.totalWidth > 0
        ? ((widget.currentArtworkWidth / widget.totalWidth) * 100).round()
        : 70;

    return Semantics(
      label: 'Split pane divider',
      value: '$percent% ($widthPx px)',
      increasedValue: _canWiden
          ? '${(widget.currentArtworkWidth + widget.step).clamp(_minArtworkWidth, _maxArtworkWidth).round()} px'
          : null,
      decreasedValue: _canNarrow
          ? '${(widget.currentArtworkWidth - widget.step).clamp(_minArtworkWidth, _maxArtworkWidth).round()} px'
          : null,
      onIncrease: _canWiden ? () => _stepWidth(widget.step) : null,
      onDecrease: _canNarrow ? () => _stepWidth(-widget.step) : null,
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.arrowLeft):
              _ResizePaneLeftIntent(),
          SingleActivator(LogicalKeyboardKey.arrowRight):
              _ResizePaneRightIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _ResizePaneLeftIntent: GuardedCallbackAction<_ResizePaneLeftIntent>(
              isEnabledCheck: (_) => _canNarrow,
              onInvoke: (_) {
                _stepWidth(-widget.step);
                return null;
              },
            ),
            _ResizePaneRightIntent:
                GuardedCallbackAction<_ResizePaneRightIntent>(
                  isEnabledCheck: (_) => _canWiden,
                  onInvoke: (_) {
                    _stepWidth(widget.step);
                    return null;
                  },
                ),
          },
          child: Focus(
            focusNode: _handleFocusNode,
            onFocusChange: (focused) {
              if (_focused != focused) {
                setState(() => _focused = focused);
              }
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                onTap: () => _handleFocusNode.requestFocus(),
                onHorizontalDragUpdate: (details) {
                  widget.onDragOffsetChanged(details.localPosition.dx);
                },
                onHorizontalDragEnd: (_) {
                  widget.onDragOffsetCommitted(widget.currentDragOffset);
                },
                onHorizontalDragCancel: () {
                  widget.onDragOffsetCommitted(widget.currentDragOffset);
                },
                behavior: HitTestBehavior.translucent,
                child: SizedBox(
                  width: widget.dividerWidth,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: _focused
                            ? colorScheme.primaryContainer
                            : colorScheme.surfaceContainerHigh.withValues(
                                alpha: 0.9,
                              ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _focused
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                          width: _focused ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PixEzIconButton(
                            icon: const Icon(Icons.chevron_left, size: 18),
                            color: colorScheme.onSurface,
                            disabledColor: colorScheme.onSurface.withValues(
                              alpha: 0.38,
                            ),
                            semanticLabel: 'Narrow artwork pane',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 36,
                            ),
                            onPressed: _canNarrow
                                ? () => _stepWidth(-widget.step)
                                : null,
                          ),
                          Container(
                            width: 14,
                            height: 2,
                            color: colorScheme.outlineVariant,
                          ),
                          PixEzIconButton(
                            icon: const Icon(Icons.chevron_right, size: 18),
                            color: colorScheme.onSurface,
                            disabledColor: colorScheme.onSurface.withValues(
                              alpha: 0.38,
                            ),
                            semanticLabel: 'Widen artwork pane',
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 26,
                              minHeight: 36,
                            ),
                            onPressed: _canWiden
                                ? () => _stepWidth(widget.step)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
