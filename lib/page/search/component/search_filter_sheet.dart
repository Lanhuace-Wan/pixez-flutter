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

/// Shared Material Design 3 modal bottom sheet frame for search filter sheets.
///
/// Renders a non-interactive plain [Text] title, a primary [FilledButton] apply
/// action, and scrollable [children].
class SearchFilterSheetFrame extends StatelessWidget {
  final String? title;
  final String? applyLabel;
  final VoidCallback onApply;
  final List<Widget> children;

  const SearchFilterSheetFrame({
    super.key,
    this.title,
    this.applyLabel,
    required this.onApply,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = I18n.of(context);

    return SafeArea(
      top: false,
      child: SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      title ?? l10n.filter,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: colorScheme.onSurface,
                      ),
                    ),
                    FilledButton(
                      onPressed: onApply,
                      child: Text(applyLabel ?? l10n.apply),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ...children,
              const SizedBox(height: 16.0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section header inside [SearchFilterSheetFrame].
class SearchFilterSectionHeader extends StatelessWidget {
  final String title;

  const SearchFilterSectionHeader({
    super.key,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 4.0),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Ripple-enabled Material Design 3 radio option row with `secondaryContainer`
/// and `onSecondaryContainer` foreground contrast when selected.
class SearchFilterRadioGroup<T> extends StatelessWidget {
  final T groupValue;
  final List<({T value, String label})> options;
  final ValueChanged<T> onChanged;

  const SearchFilterRadioGroup({
    super.key,
    required this.groupValue,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return RadioGroup<T>(
      groupValue: groupValue,
      onChanged: (value) {
        if (value != null) {
          onChanged(value);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in options)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: RadioListTile<T>(
                  value: option.value,
                  selected: option.value == groupValue,
                  selectedTileColor: colorScheme.secondaryContainer,
                  activeColor: colorScheme.onSecondaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  title: Text(
                    option.label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: option.value == groupValue
                          ? colorScheme.onSecondaryContainer
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
