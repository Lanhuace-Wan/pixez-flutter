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
import 'package:pixez/theme/app_tokens.dart';

class StarIcon extends StatefulWidget {
  final int state;

  const StarIcon({super.key, required this.state});

  @override
  State<StarIcon> createState() => _StarIconState();
}

class _StarIconState extends State<StarIcon> {
  late int state;

  @override
  void initState() {
    super.initState();
    state = widget.state;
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
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      color: Colors.transparent,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: Tween<double>(begin: 0.78, end: 1.0).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: _buildData(context, state),
      ),
    );
  }

  Color _resolveInactiveColor(BuildContext context) {
    final theme = context.findAncestorWidgetOfExactType<Theme>() != null
        ? Theme.of(context)
        : null;
    if (theme != null) {
      return theme.colorScheme.onSurfaceVariant;
    }
    // Fluent-safe fallback when mounted inside FluentApp without a Material Theme.
    final ambientIconColor = IconTheme.of(context).color;
    if (ambientIconColor != null) {
      return ambientIconColor.withValues(alpha: 0.72);
    }
    final brightness =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    return brightness == Brightness.dark
        ? const Color(0xFFCAC4D0)
        : const Color(0xFF49454F);
  }

  Widget _buildData(BuildContext context, int state) {
    final tokens = AppTokens.of(context);
    switch (state) {
      case 0:
        return Icon(
          Icons.favorite_border,
          key: const ValueKey<int>(0),
          color: _resolveInactiveColor(context),
        );
      case 1:
        return Icon(
          Icons.favorite,
          key: const ValueKey<int>(1),
          color: _resolveInactiveColor(context),
        );
      default:
        return Icon(
          Icons.favorite,
          key: const ValueKey<int>(2),
          color: tokens.favoriteActive,
        );
    }
  }
}
