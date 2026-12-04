import 'package:material_ui/material_ui.dart';
import 'package:pixez/utils/haptic_util.dart';

class SortGroup extends StatefulWidget {
  final List<String> children;
  final Function onChange;
  final int initIndex;

  const SortGroup({
    super.key,
    required this.children,
    required this.onChange,
    this.initIndex = 0,
  });

  @override
  State<SortGroup> createState() => _SortGroupState();
}

class _SortGroupState extends State<SortGroup> {
  late int index;

  int _clampIndex(int rawIndex) {
    if (widget.children.isEmpty) {
      return 0;
    }
    if (rawIndex < 0 || rawIndex >= widget.children.length) {
      return 0;
    }
    return rawIndex;
  }

  @override
  void initState() {
    super.initState();
    index = _clampIndex(widget.initIndex);
  }

  @override
  void didUpdateWidget(covariant SortGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initIndex != widget.initIndex) {
      index = _clampIndex(widget.initIndex);
    } else if (index >= widget.children.length && widget.children.isNotEmpty) {
      index = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.children.isEmpty) {
      return const SizedBox.shrink();
    }

    final colorScheme = Theme.of(context).colorScheme;

    return SegmentedButton<int>(
      showSelectedIcon: widget.children.length <= 3,
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return null;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.secondaryContainer;
          }
          return colorScheme.surfaceContainerLow;
        }),
        foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return null;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onSecondaryContainer;
          }
          return colorScheme.onSurface;
        }),
        side: WidgetStatePropertyAll<BorderSide>(
          BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      segments: <ButtonSegment<int>>[
        for (final (i, label) in widget.children.indexed)
          ButtonSegment<int>(
            value: i,
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      selected: <int>{index},
      onSelectionChanged: (Set<int> selection) {
        if (selection.isEmpty) {
          return;
        }
        final nextIndex = selection.first;
        HapticUtil.selectionClick();
        widget.onChange(nextIndex);
        if (mounted) {
          setState(() {
            index = nextIndex;
          });
        }
      },
    );
  }
}
