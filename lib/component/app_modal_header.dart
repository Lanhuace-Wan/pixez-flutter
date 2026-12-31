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
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/semantic_heading.dart';
import 'package:pixez/i18n.dart';

/// Shared Material Design 3 modal sheet header that renders a [SemanticHeading]
/// title with optional trailing actions (such as Apply) or a labeled Close button.
class AppModalHeader extends StatelessWidget {
  final String title;
  final TextStyle? titleStyle;
  final Widget? trailing;
  final VoidCallback? onClose;
  final String? closeTooltip;
  final EdgeInsetsGeometry padding;
  final bool showDivider;

  const AppModalHeader({
    super.key,
    required this.title,
    this.titleStyle,
    this.trailing,
    this.onClose,
    this.closeTooltip,
    this.padding = const EdgeInsets.fromLTRB(16.0, 8.0, 8.0, 8.0),
    this.showDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final resolvedStyle = titleStyle ??
        theme.textTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
        );

    final closeButton = onClose != null
        ? PixEzIconButton(
            semanticLabel: closeTooltip ?? I18n.of(context).close,
            icon: const Icon(Icons.close),
            onPressed: onClose,
          )
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: padding,
          child: Row(
            children: [
              Expanded(
                child: SemanticHeading(
                  title,
                  style: resolvedStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailing != null) trailing!,
              if (trailing != null && closeButton != null)
                const SizedBox(width: 4),
              if (closeButton != null) closeButton,
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}
