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

/// Shared Material Design 3 compact text link that enforces a minimum
/// 48x48 dp touch target (exceeding WCAG 2.2 SC 2.5.8 & SC 2.5.5) while
/// keeping text visually tight via [visualDensity] and [padding].
class PaddedTextLink extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry alignment;
  final VisualDensity visualDensity;
  final BorderRadius? borderRadius;
  final Color? foregroundColor;

  const PaddedTextLink({
    super.key,
    required this.text,
    required this.onPressed,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.padding = EdgeInsets.zero,
    this.alignment = Alignment.centerLeft,
    this.visualDensity = VisualDensity.compact,
    this.borderRadius,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final densityAdjustment = visualDensity.baseSizeAdjustment;
    final minWidth =
        densityAdjustment.dx < 0 ? 48.0 - densityAdjustment.dx : 48.0;
    final minHeight =
        densityAdjustment.dy < 0 ? 48.0 - densityAdjustment.dy : 48.0;

    return TextButton(
      style: TextButton.styleFrom(
        alignment: alignment,
        padding: padding,
        minimumSize: Size(minWidth, minHeight),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: visualDensity,
        foregroundColor: foregroundColor,
        shape: borderRadius != null
            ? RoundedRectangleBorder(borderRadius: borderRadius!)
            : null,
      ),
      onPressed: onPressed,
      child: Text(
        text,
        maxLines: maxLines,
        overflow: overflow,
        textAlign: textAlign,
        style: style,
      ),
    );
  }
}
