/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez/utils/motion_util.dart';

/// Shared Material Design 3 search history section with [InputChip] items,
/// a text-labeled expand/collapse [ActionChip], and a 48dp [TextButton.icon]
/// clear-history action guarded by a destructive confirmation [AlertDialog].
class SearchHistorySection extends StatefulWidget {
  final List<TagsPersist> tags;
  final ValueChanged<TagsPersist> onTagTap;
  final Future<void> Function(TagsPersist tag) onTagDelete;
  final Future<void> Function() onClearAll;
  final bool showHeader;
  final int collapseThreshold;
  final int collapsedCount;

  const SearchHistorySection({
    super.key,
    required this.tags,
    required this.onTagTap,
    required this.onTagDelete,
    required this.onClearAll,
    this.showHeader = true,
    this.collapseThreshold = 20,
    this.collapsedCount = 12,
  });

  @override
  State<SearchHistorySection> createState() => _SearchHistorySectionState();
}

class _SearchHistorySectionState extends State<SearchHistorySection> {
  bool _expanded = false;

  Future<void> _confirmDeleteTag(BuildContext context, TagsPersist tag) async {
    HapticUtil.heavy();
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: '${I18n.of(context).delete}?',
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      await widget.onTagDelete(tag);
    }
  }

  Future<void> _confirmClearAll(BuildContext context) async {
    HapticUtil.heavy();
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: I18n.of(context).clean_history,
      confirmLabel: I18n.of(context).clear,
    );
    if (confirmed) {
      await widget.onClearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tags.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = I18n.of(context);
    final shouldCollapse = widget.tags.length > widget.collapseThreshold;
    final visibleTags = shouldCollapse && !_expanded
        ? widget.tags.sublist(0, widget.collapsedCount)
        : widget.tags;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showHeader)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text(
              l10n.history,
              style: theme.textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13.0, vertical: 4.0),
          child: Wrap(
            spacing: 8.0,
            runSpacing: 4.0,
            children: [
              for (final tag in visibleTags)
                GestureDetector(
                  onLongPress: () => _confirmDeleteTag(context, tag),
                  child: InputChip(
                    label: Text(tag.name),
                    onPressed: () => widget.onTagTap(tag),
                  ),
                ),
              if (shouldCollapse)
                ActionChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: MotionUtil.resolveDuration(
                          context,
                          const Duration(milliseconds: 300),
                        ),
                        transitionBuilder: (child, anim) {
                          if (MotionUtil.reduceMotion(context)) {
                            return child;
                          }
                          return ScaleTransition(
                            scale: anim,
                            child: child,
                          );
                        },
                        child: Icon(
                          !_expanded ? Icons.expand_more : Icons.expand_less,
                          key: ValueKey<bool>(_expanded),
                          size: 18.0,
                        ),
                      ),
                      const SizedBox(width: 4.0),
                      Text(!_expanded ? l10n.show_more : l10n.show_less),
                    ],
                  ),
                  onPressed: () {
                    setState(() {
                      _expanded = !_expanded;
                    });
                  },
                ),
            ],
          ),
        ),
        Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(48.0, 48.0),
              foregroundColor: colorScheme.onSurfaceVariant,
            ),
            onPressed: () => _confirmClearAll(context),
            icon: const Icon(Icons.delete_outline, size: 18.0),
            label: Text(l10n.clear_search_tag_history),
          ),
        ),
      ],
    );
  }
}
