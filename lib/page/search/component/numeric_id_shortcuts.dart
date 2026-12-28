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

/// A single numeric ID shortcut action rendered in [SliverNumericIdShortcuts].
class NumericIdShortcutItem {
  final IconData icon;
  final String idText;
  final String label;
  final VoidCallback onTap;

  const NumericIdShortcutItem({
    required this.icon,
    required this.idText,
    required this.label,
    required this.onTap,
  });
}

/// Shared Material Design 3 [ListTile]-based numeric ID shortcut sliver list.
///
/// Renders only the provided [items] with leading icons and localized labels,
/// never emitting empty placeholder tiles.
class SliverNumericIdShortcuts extends StatelessWidget {
  final List<NumericIdShortcutItem> items;

  const SliverNumericIdShortcuts({
    super.key,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final colorScheme = Theme.of(context).colorScheme;

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = items[index];
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  item.icon,
                  color: colorScheme.onSurfaceVariant,
                ),
                title: Text(item.idText),
                subtitle: Text(item.label),
                onTap: item.onTap,
              ),
              if (index < items.length - 1) const Divider(height: 1),
            ],
          );
        },
        childCount: items.length,
      ),
    );
  }
}
