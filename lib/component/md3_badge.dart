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

/// A Material Design 3 semantic badge styled with tonal surface and outline tokens
/// so it remains legible and visibly bounded across light, dark, AMOLED, and
/// dynamic-color themes.
class Md3Badge extends StatelessWidget {
  final String label;
  final EdgeInsetsGeometry padding;
  final BorderRadiusGeometry borderRadius;
  final TextStyle? textStyle;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;

  const Md3Badge({
    super.key,
    required this.label,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
    this.textStyle,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedStyle = (textStyle ??
            Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 12))
        ?.copyWith(color: foregroundColor ?? colorScheme.onSurface);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? colorScheme.surfaceContainerHigh,
        borderRadius: borderRadius,
        border: Border.all(
          color: borderColor ?? colorScheme.outlineVariant,
          width: 1,
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.start,
        style: resolvedStyle,
      ),
    );
  }
}
