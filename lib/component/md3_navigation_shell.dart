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
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/motion_util.dart';
import 'package:pixez/utils/window_size_class.dart';

class Md3NavigationDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const Md3NavigationDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

class Md3NavigationDestinations {
  static List<Md3NavigationDestination> illust(AppLocalizations l10n) {
    return [
      Md3NavigationDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: l10n.home,
      ),
      Md3NavigationDestination(
        icon: Icons.leaderboard_outlined,
        selectedIcon: Icons.leaderboard,
        label: l10n.rank,
      ),
      Md3NavigationDestination(
        icon: Icons.favorite_outline,
        selectedIcon: Icons.favorite,
        label: l10n.quick_view,
      ),
      Md3NavigationDestination(
        icon: Icons.search_outlined,
        selectedIcon: Icons.search,
        label: l10n.search,
      ),
      Md3NavigationDestination(
        icon: Icons.more_horiz_outlined,
        selectedIcon: Icons.more_horiz,
        label: l10n.more,
      ),
    ];
  }

  static List<Md3NavigationDestination> novel(AppLocalizations l10n) {
    return [
      Md3NavigationDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: l10n.home,
      ),
      Md3NavigationDestination(
        icon: Icons.leaderboard_outlined,
        selectedIcon: Icons.leaderboard,
        label: l10n.rank,
      ),
      Md3NavigationDestination(
        icon: Icons.favorite_outline,
        selectedIcon: Icons.favorite,
        label: l10n.news,
      ),
      Md3NavigationDestination(
        icon: Icons.search_outlined,
        selectedIcon: Icons.search,
        label: l10n.search,
      ),
      Md3NavigationDestination(
        icon: Icons.more_horiz_outlined,
        selectedIcon: Icons.more_horiz,
        label: l10n.more,
      ),
    ];
  }
}

class Md3RailAvatarFrame extends StatelessWidget {
  final Widget child;

  const Md3RailAvatarFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Center(
      widthFactor: 1.0,
      heightFactor: 1.0,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Theme.of(context).colorScheme.primary,
            width: 2,
          ),
        ),
        child: SizedBox(width: 40, height: 40, child: child),
      ),
    );
  }
}

class Md3NovelModeSwitchFab extends StatelessWidget {
  final VoidCallback onPressed;
  final String? tooltip;

  const Md3NovelModeSwitchFab({
    super.key,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveTooltip =
        tooltip ?? AppLocalizations.of(context)?.illust_page ?? 'Illust page';
    return PixEzFab(
      semanticLabel: effectiveTooltip,
      onPressed: onPressed,
      child: const Icon(Icons.picture_in_picture),
    );
  }
}

class Md3NavigationShell extends StatelessWidget {
  static const double navigationBarHeight = 80.0;

  final List<Md3NavigationDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget body;
  final bool isFullscreen;
  final bool extendBody;
  final Widget? railTrailing;
  final Widget? floatingActionButton;

  const Md3NavigationShell({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.body,
    this.isFullscreen = false,
    this.extendBody = false,
    this.railTrailing,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final bottomBarSlideOffset =
        MediaQuery.paddingOf(context).bottom + navigationBarHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = WindowSizeClass.fromConstraints(constraints);
        final isCompact = sizeClass.isCompact;
        final isExpanded = sizeClass.isExpanded;
        return Scaffold(
          extendBody: isCompact && extendBody,
          floatingActionButton: floatingActionButton,
          body: Row(
            children: [
              if (!isCompact)
                ChromeVisibilityGate(
                  hidden: isFullscreen,
                  child: ClipRect(
                    child: AnimatedAlign(
                      alignment: AlignmentDirectional.centerEnd,
                      widthFactor: isFullscreen ? 0.0 : 1.0,
                      duration: MotionUtil.resolveDuration(
                        context,
                        isFullscreen
                            ? FullscreenMotionTokens.exitDuration
                            : FullscreenMotionTokens.enterDuration,
                      ),
                      curve: isFullscreen
                          ? FullscreenMotionTokens.exitCurve
                          : FullscreenMotionTokens.enterCurve,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildRail(context, extended: isExpanded),
                          const VerticalDivider(thickness: 1, width: 1),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                key: const ValueKey('adaptive_navigation_shell_body'),
                child: body,
              ),
            ],
          ),
          bottomNavigationBar: isCompact
              ? ChromeVisibilityGate(
                  hidden: isFullscreen,
                  child: AnimatedContainer(
                    duration: isFullscreen
                        ? FullscreenMotionTokens.exitDuration
                        : FullscreenMotionTokens.enterDuration,
                    curve: isFullscreen
                        ? FullscreenMotionTokens.exitCurve
                        : FullscreenMotionTokens.enterCurve,
                    transform: Matrix4.translationValues(
                      0,
                      isFullscreen ? bottomBarSlideOffset : 0,
                      0,
                    ),
                    child: _buildNavigationBar(context),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildNavigationBar(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: [
        for (final destination in destinations)
          NavigationDestination(
            icon: Icon(destination.icon),
            selectedIcon: Icon(destination.selectedIcon),
            label: destination.label,
          ),
      ],
    );
  }

  Widget _buildRail(BuildContext context, {required bool extended}) {
    return LayoutBuilder(
      builder: (context, railConstraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: railConstraints.maxHeight),
            child: IntrinsicHeight(
              child: NavigationRail(
                extended: extended,
                selectedIndex: selectedIndex,
                labelType: extended
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                onDestinationSelected: onDestinationSelected,
                destinations: [
                  for (final destination in destinations)
                    NavigationRailDestination(
                      icon: Icon(destination.icon),
                      selectedIcon: Icon(destination.selectedIcon),
                      label: Text(destination.label),
                    ),
                ],
                trailing: railTrailing == null
                    ? null
                    : Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: SafeArea(
                            top: false,
                            right: false,
                            minimum: const EdgeInsets.only(
                              top: 8.0,
                              bottom: 8.0,
                            ),
                            child: Center(
                              widthFactor: 1.0,
                              heightFactor: 1.0,
                              child: railTrailing!,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}
