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
import 'package:pixez/component/padded_text_link.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/page/novel/component/novel_bookmark_button.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez/utils/window_size_class.dart';

/// Shared Material Design 3 card widget for novel list items across all novel
/// screens. Clips touch ripples inside 12dp rounded corners and pairs an
/// [Expanded] content column with an intrinsic-width (>=48dp) trailing
/// [NovelBookmarkButton] column.
class NovelCard extends StatelessWidget {
  final Novel novel;
  final NovelStore? novelStore;
  final String? titlePrefix;
  final bool showTextLength;
  final VoidCallback? onTap;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onReturnFromViewer;
  final bool triggerHapticOnTap;

  const NovelCard({
    super.key,
    required this.novel,
    this.novelStore,
    this.titlePrefix,
    this.showTextLength = false,
    this.onTap,
    this.onAuthorTap,
    this.onReturnFromViewer,
    this.triggerHapticOnTap = false,
  });

  Future<void> _handleTap(BuildContext context) async {
    if (onTap != null) {
      onTap!();
      return;
    }
    if (triggerHapticOnTap) {
      HapticUtil.selectionClick();
    }
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (BuildContext context) => NovelViewerPage(
          id: novel.id,
          novelStore: novelStore,
        ),
      ),
    );
    onReturnFromViewer?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = constraints.hasBoundedWidth
            ? WindowSizeClass.fromConstraints(constraints)
            : WindowSizeClass.of(context);

        final horizontalMargin = sizeClass.isCompact ? 8.0 : 16.0;
        final contentPadding = sizeClass.isCompact ? 8.0 : 12.0;
        final contentGap = sizeClass.isCompact ? 10.0 : 14.0;
        final coverWidth = sizeClass.isCompact ? 80.0 : 88.0;

        final displayTitle = titlePrefix != null && titlePrefix!.isNotEmpty
            ? '$titlePrefix ${novel.title}'
            : novel.title;

        final authorWidget = Text(
          novel.user.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodySmall?.copyWith(color: colorScheme.secondary),
        );

        Widget card = Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalMargin,
            vertical: 4.0,
          ),
          child: Card(
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: InkWell(
              onTap: () => _handleTap(context),
              child: Padding(
                padding: EdgeInsets.all(contentPadding),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8.0),
                            child: PixivImage(
                              novel.imageUrls.medium,
                              width: coverWidth,
                            ),
                          ),
                          SizedBox(width: contentGap),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayTitle,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodyLarge,
                                  maxLines: 3,
                                ),
                                const SizedBox(height: 4.0),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: onAuthorTap != null
                                          ? PaddedTextLink(
                                              text: novel.user.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              alignment: Alignment.centerLeft,
                                              padding: EdgeInsets.zero,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    color:
                                                        colorScheme.secondary,
                                                  ),
                                              onPressed: onAuthorTap,
                                            )
                                          : authorWidget,
                                    ),
                                    if (showTextLength) ...[
                                      const SizedBox(width: 8.0),
                                      Icon(
                                        Icons.article,
                                        size: 12.0,
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 2.0),
                                      Text(
                                        '${novel.textLength}',
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (novel.tags.isNotEmpty) ...[
                                  const SizedBox(height: 4.0),
                                  Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 4.0,
                                    runSpacing: 2.0,
                                    children: [
                                      for (final tag in novel.tags)
                                        Text(
                                          tag.name,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4.0),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 48.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          NovelBookmarkButton(novel: novel),
                          Text(
                            '${novel.totalBookmarks}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        if (sizeClass.isExpanded) {
          card = Align(
            alignment: Alignment.topCenter,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840.0),
              child: card,
            ),
          );
        }

        return card;
      },
    );
  }
}
