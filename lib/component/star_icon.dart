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
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class StarIcon extends StatefulWidget {
  final int state;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;

  const StarIcon({
    Key? key,
    required this.state,
    this.onTap,
    this.onLongPress,
    this.tooltip,
  }) : super(key: key);

  @override
  _StarIconState createState() => _StarIconState();
}

class _StarIconState extends State<StarIcon> {
  late int state;

  @override
  void initState() {
    state = widget.state;
    super.initState();
  }

  @override
  void didUpdateWidget(covariant StarIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      setState(() {
        state = widget.state;
      });
    }
  }

  String _resolveLabel(BuildContext context, int state) {
    final customTooltip = widget.tooltip;
    if (customTooltip != null && customTooltip.trim().isNotEmpty) {
      return customTooltip;
    }
    final l10n = AppLocalizations.of(context);
    switch (state) {
      case 1:
        return l10n?.bookmarking ?? 'Bookmarking...';
      case 2:
        return l10n?.bookmarked ?? 'Bookmarked';
      default:
        return l10n?.bookmark ?? 'Bookmark';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPending = state == 1;
    final isBookmarked = state == 2;
    final isInteractive = widget.onTap != null;
    final resolvedTooltip = _resolveLabel(context, state);
    final semantics = Semantics(
      button: isInteractive ? true : null,
      toggled: isBookmarked,
      enabled: !isPending,
      label: resolvedTooltip,
      child: Tooltip(
        message: resolvedTooltip,
        excludeFromSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkResponse(
            onTap: isPending ? null : widget.onTap,
            onLongPress: isPending ? null : widget.onLongPress,
            customBorder: const CircleBorder(),
            radius: 24,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: _buildData(context, state),
              ),
            ),
          ),
        ),
      ),
    );
    return isInteractive ? MergeSemantics(child: semantics) : semantics;
  }

  Widget _buildData(BuildContext context, int state) {
    final colorScheme = Theme.of(context).colorScheme;
    switch (state) {
      case 0:
        return Icon(
          Icons.favorite_border,
          color: colorScheme.onSurfaceVariant,
        );
      case 1:
        if (MediaQuery.disableAnimationsOf(context)) {
          return Icon(
            Icons.hourglass_top,
            size: 18,
            color: colorScheme.onSurfaceVariant,
          );
        }
        return SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: colorScheme.onSurfaceVariant,
          ),
        );
      default:
        return Icon(
          Icons.favorite,
          color: colorScheme.error,
        );
    }
  }
}
