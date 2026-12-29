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

  @override
  Widget build(BuildContext context) {
    final resolvedTooltip =
        widget.tooltip ?? AppLocalizations.of(context)?.bookmark ?? 'Bookmark';
    return MergeSemantics(
      child: Semantics(
        button: true,
        toggled: state > 0,
        label: resolvedTooltip,
        child: Tooltip(
          message: resolvedTooltip,
          excludeFromSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkResponse(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              customBorder: const CircleBorder(),
              radius: 24,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: _buildData(state),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildData(int state) {
    final colorScheme = Theme.of(context).colorScheme;
    switch (state) {
      case 0:
        return Icon(
          Icons.favorite_border,
          color: colorScheme.onSurfaceVariant,
        );
      case 1:
        return Icon(
          Icons.favorite,
          color: colorScheme.onSurfaceVariant,
        );
      default:
        return Icon(
          Icons.favorite,
          color: colorScheme.error,
        );
    }
  }
}
