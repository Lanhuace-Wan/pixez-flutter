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

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/utils/window_size_class.dart';

class AdaptiveNavigationDestination {
  final Widget icon;
  final Widget? selectedIcon;
  final String label;

  const AdaptiveNavigationDestination({
    required this.icon,
    this.selectedIcon,
    required this.label,
  });
}

/// Reusable Material Design 3 adaptive navigation shell that switches between:
/// - [NavigationBar] on Compact widths (`< 600dp`)
/// - Collapsed [NavigationRail] on Medium widths (`600-839dp`)
/// - Extended [NavigationRail] (`extended: true`) on Expanded widths (`>= 840dp`)
class AdaptiveNavigationShell extends StatelessWidget {
  final List<AdaptiveNavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final Widget? railTrailing;
  final Widget? floatingActionButton;
  final bool extendBody;
  final bool useFrostedNavigationBar;
  final Widget Function(BuildContext context, Widget navigationBar)?
      bottomNavigationBarWrapper;

  const AdaptiveNavigationShell({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.railTrailing,
    this.floatingActionButton,
    this.extendBody = false,
    this.useFrostedNavigationBar = false,
    this.bottomNavigationBarWrapper,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = WindowSizeClass.fromConstraints(constraints);
        final isCompact = sizeClass.isCompact;
        final isExpanded = sizeClass.isExpanded;

        Widget? bottomBar;
        if (isCompact) {
          final navBar = _buildNavigationBar(context);
          bottomBar = bottomNavigationBarWrapper != null
              ? bottomNavigationBarWrapper!(context, navBar)
              : navBar;
        }

        return Scaffold(
          floatingActionButton: floatingActionButton,
          extendBody: isCompact && extendBody,
          bottomNavigationBar: bottomBar,
          body: Row(
            children: [
              if (!isCompact) ...[
                _buildNavigationRail(context, extended: isExpanded),
                const VerticalDivider(thickness: 1, width: 1),
              ],
              Expanded(
                key: const ValueKey('adaptive_navigation_shell_body'),
                child: body,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavigationBar(BuildContext context) {
    final navBar = NavigationBar(
      height: useFrostedNavigationBar ? 68 : null,
      backgroundColor: useFrostedNavigationBar
          ? Theme.of(context).colorScheme.surface.withValues(alpha: 0.9)
          : null,
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: destinations
          .map(
            (destination) => NavigationDestination(
              icon: destination.icon,
              selectedIcon: destination.selectedIcon,
              label: destination.label,
            ),
          )
          .toList(),
    );

    if (!useFrostedNavigationBar) {
      return navBar;
    }

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: navBar,
      ),
    );
  }

  Widget _buildNavigationRail(
    BuildContext context, {
    required bool extended,
  }) {
    return LayoutBuilder(
      builder: (context, railConstraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: railConstraints.maxHeight),
            child: IntrinsicHeight(
              child: NavigationRail(
                extended: extended,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                selectedIndex: selectedIndex,
                onDestinationSelected: onDestinationSelected,
                destinations: destinations
                    .map(
                      (destination) => NavigationRailDestination(
                        icon: destination.icon,
                        selectedIcon: destination.selectedIcon,
                        label: Text(destination.label),
                      ),
                    )
                    .toList(),
                trailing: railTrailing != null
                    ? Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: EdgeInsets.only(
                              bottom:
                                  MediaQuery.paddingOf(context).bottom + 4.0,
                            ),
                            child: railTrailing,
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}
