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

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/models/trend_tags.dart';
import 'package:pixez/utils/window_size_class.dart';

/// Shared Material Design 3 adaptive trending tag sliver grid used by both
/// illustration and novel search landing pages.
class SliverSearchTrendingGrid extends StatelessWidget {
  final List<TrendTags> tags;
  final double availableWidth;
  final bool isLoading;
  final Object? error;
  final VoidCallback? onRetry;
  final ValueChanged<TrendTags> onTap;
  final ValueChanged<TrendTags>? onLongPress;

  const SliverSearchTrendingGrid({
    super.key,
    required this.tags,
    required this.availableWidth,
    required this.onTap,
    this.onLongPress,
    this.isLoading = false,
    this.error,
    this.onRetry,
  });

  /// Computes adaptive grid column count from MD3 [WindowSizeClass] breakpoints.
  ///
  /// - Compact (`< 600dp`): 3 columns
  /// - Medium (`600dp - 839dp`): 4 columns
  /// - Expanded (`840dp - 1199dp`): 5 columns
  /// - Large / Extra-large (`>= 1200dp`): `max(6, (width / 200).floor())`
  static int columnCountForWidth(double width) {
    if (width >= 1200.0) {
      return max(6, (width / 200.0).floor());
    }
    return switch (WindowSizeClass.fromWidth(width)) {
      WindowSizeClass.compact => 3,
      WindowSizeClass.medium => 4,
      WindowSizeClass.expanded => 5,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) {
      if (isLoading) {
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 32.0),
            child: AppLoadingView(),
          ),
        );
      }
      if (error != null) {
        return SliverToBoxAdapter(
          child: AppErrorView(
            rawError: error,
            onRetry: onRetry,
          ),
        );
      }
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final crossAxisCount = columnCountForWidth(availableWidth);

    return SliverPadding(
      padding: const EdgeInsets.all(8.0),
      sliver: SliverGrid(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final tag = tags[index];
            return SearchTrendingTagCard(
              tag: tag,
              onTap: () => onTap(tag),
              onLongPress:
                  onLongPress != null ? () => onLongPress!(tag) : null,
            );
          },
          childCount: tags.length,
        ),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 4.0,
          crossAxisSpacing: 4.0,
        ),
      ),
    );
  }
}

/// A clipped Material Design 3 media card displaying a trending tag with a bottom
/// gradient scrim and an inside-card [InkWell] state layer.
class SearchTrendingTagCard extends StatelessWidget {
  final TrendTags tag;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const SearchTrendingTagCard({
    super.key,
    required this.tag,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          PixivImage(
            tag.illust.imageUrls.squareMedium,
            fit: BoxFit.cover,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.35, 1.0],
                colors: [
                  colorScheme.scrim.withValues(alpha: 0.0),
                  colorScheme.scrim.withValues(alpha: 0.72),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(6.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '#${tag.tag}',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: Colors.white, // md3-color-allow: text over dark media scrim
                    ),
                  ),
                  if (tag.translatedName != null &&
                      tag.translatedName!.isNotEmpty)
                    Text(
                      tag.translatedName!,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9), // md3-color-allow: text over dark media scrim
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                onLongPress: onLongPress,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
