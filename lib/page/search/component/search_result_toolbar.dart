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
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';

enum SearchDatePreset {
  none,
  day1,
  week1,
  month1,
  month6,
  year1,
  custom,
}

/// Shared Material Design 3 result filter toolbar with an [Expanded] 48dp query
/// tap target (preventing overflow on 320dp viewports) and trailing 48x48dp
/// filter/sort actions.
class SearchResultToolbar extends StatelessWidget {
  final String query;
  final VoidCallback onQueryTap;
  final List<Widget> actions;

  const SearchResultToolbar({
    super.key,
    required this.query,
    required this.onQueryTap,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: InkWell(
            onTap: onQueryTap,
            child: SizedBox(
              height: 48.0,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16.0, right: 8.0),
                  child: Text(
                    query,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: actions,
          ),
        ),
      ],
    );
  }
}

/// 48x48dp date-range [PopupMenuButton] with localized tooltip and active
/// indicator via [ColorScheme.primary] + [Badge].
class SearchDateRangeMenuButton extends StatelessWidget {
  final bool isActive;
  final ValueChanged<SearchDatePreset> onSelected;

  const SearchDateRangeMenuButton({
    super.key,
    required this.isActive,
    required this.onSelected,
  });

  String _getDatePresetLabel(BuildContext context, SearchDatePreset preset) {
    final l10n = I18n.of(context);
    return switch (preset) {
      SearchDatePreset.none => l10n.date_preset_none,
      SearchDatePreset.day1 => l10n.date_preset_1day,
      SearchDatePreset.week1 => l10n.date_preset_1week,
      SearchDatePreset.month1 => l10n.date_preset_1month,
      SearchDatePreset.month6 => l10n.date_preset_6months,
      SearchDatePreset.year1 => l10n.date_preset_1year,
      SearchDatePreset.custom => l10n.date_preset_custom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return PopupMenuButton<SearchDatePreset>(
      tooltip: I18n.of(context).date_duration,
      icon: Badge(
        isLabelVisible: isActive,
        child: Icon(
          Icons.date_range,
          color: isActive ? colorScheme.primary : null,
        ),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16.0)),
      ),
      onSelected: onSelected,
      itemBuilder: (context) {
        return SearchDatePreset.values.map((preset) {
          return PopupMenuItem<SearchDatePreset>(
            value: preset,
            child: Text(_getDatePresetLabel(context, preset)),
          );
        }).toList();
      },
    );
  }
}

/// 48x48dp `users入り` bookmark threshold [PopupMenuButton] with localized
/// tooltip, localized default label, and active indicator.
class SearchBookmarkThresholdMenuButton extends StatelessWidget {
  final int currentValue;
  final List<int> options;
  final ValueChanged<int> onSelected;

  const SearchBookmarkThresholdMenuButton({
    super.key,
    required this.currentValue,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isActive = currentValue != 0;
    return PopupMenuButton<int>(
      initialValue: currentValue,
      tooltip: I18n.of(context).total_bookmark,
      icon: Badge(
        isLabelVisible: isActive,
        child: Icon(
          Icons.sort,
          color: isActive ? colorScheme.primary : null,
        ),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16.0)),
      ),
      onSelected: onSelected,
      itemBuilder: (context) {
        return options.map((int value) {
          return PopupMenuItem<int>(
            value: value,
            child: Text(
              value > 0 ? '$value users入り' : I18n.of(context).default_title,
            ),
          );
        }).toList();
      },
    );
  }
}

/// 48x48dp premium bookmark range [PopupMenuButton] with localized tooltip and
/// active indicator.
class SearchPremiumBookmarkMenuButton extends StatelessWidget {
  final List<int> currentRange;
  final List<List<int>> options;
  final ValueChanged<List<int>> onSelected;

  const SearchPremiumBookmarkMenuButton({
    super.key,
    required this.currentRange,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isActive = currentRange.isNotEmpty;
    return PopupMenuButton<List<int>>(
      initialValue: currentRange,
      tooltip: I18n.of(context).total_bookmark,
      icon: Badge(
        isLabelVisible: isActive,
        child: Icon(
          Icons.format_list_numbered,
          color: isActive ? colorScheme.primary : null,
        ),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16.0)),
      ),
      onSelected: onSelected,
      itemBuilder: (context) {
        return options.map((List<int> value) {
          if (value.isEmpty) {
            return PopupMenuItem<List<int>>(
              value: value,
              child: Text(I18n.of(context).default_title),
            );
          }
          final minStr = value.elementAtOrNull(1) == null
              ? '>${value.elementAtOrNull(0) ?? ''}'
              : '${value.elementAtOrNull(0) ?? ''}';
          final maxStr = value.elementAtOrNull(1) == null
              ? ''
              : '〜${value.elementAtOrNull(1)}';
          return PopupMenuItem<List<int>>(
            value: value,
            child: Text('$minStr$maxStr'),
          );
        }).toList();
      },
    );
  }
}

/// 48x48dp filter modal trigger [IconButton] with localized tooltip and active
/// indicator via [ColorScheme.primary] + [Badge].
class SearchFilterIconButton extends StatelessWidget {
  final bool isActive;
  final VoidCallback onPressed;

  const SearchFilterIconButton({
    super.key,
    required this.isActive,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return PixEzIconButton(
      semanticLabel: I18n.of(context).filter,
      toggled: isActive,
      icon: Badge(
        isLabelVisible: isActive,
        child: Icon(
          Icons.filter_alt_outlined,
          color: isActive ? colorScheme.primary : null,
        ),
      ),
      onPressed: onPressed,
    );
  }
}
