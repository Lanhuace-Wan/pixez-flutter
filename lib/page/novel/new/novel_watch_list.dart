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
 */

import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/novel_watch_list_model.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/new/novel_watch_list_notifier.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/md3_container_transform.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelWatchList extends StatefulHookConsumerWidget {
  const NovelWatchList({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<NovelWatchList> {
  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final controller = ref
        .watch(novelWatchListStoreProvider.notifier)
        .controller;
    final series = ref.watch(
      novelWatchListStoreProvider.select((e) => e.series),
    );
    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(novelWatchListStoreProvider.notifier).fetch();
      });
      return null;
    }, []);
    return EasyRefresh.builder(
      controller: controller,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      onRefresh: () async {
        ref.read(novelWatchListStoreProvider.notifier).fetch();
      },
      onLoad: () async {
        ref.read(novelWatchListStoreProvider.notifier).loadMore();
      },
      childBuilder: (context, physics) {
        return CustomScrollView(
          physics: physics,
          slivers: [
            buildResponsiveNovelSliver(
              itemCount: series.length,
              tokens: tokens,
              itemBuilder: (context, index, isGrid) {
                return NovelSeriesItem(
                  data: series[index],
                  margin: isGrid ? EdgeInsets.zero : null,
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class NovelSeriesItem extends StatelessWidget {
  final NovelSeriesModel data;
  final EdgeInsetsGeometry? margin;

  const NovelSeriesItem({super.key, required this.data, this.margin});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final tokens = AppTokens.of(context);

    return Padding(
      padding:
          margin ??
          EdgeInsets.symmetric(
            horizontal: tokens.spacingMd,
            vertical: tokens.spacingXs,
          ),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colorScheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMd),
          side: userSetting.isEInkMode
              ? BorderSide(color: colorScheme.outlineVariant, width: 1)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: () {
            Leader.push(
              context,
              NovelSeriesPage(data.id),
              icon: const Icon(Icons.auto_stories_outlined),
              title: Text(data.title),
            );
          },
          child: Padding(
            padding: EdgeInsets.all(tokens.spacingMd),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 84,
                  child: AspectRatio(
                    aspectRatio: 0.72,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(tokens.radiusSm),
                      child: ColoredBox(
                        color: colorScheme.surfaceContainerHighest,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if ((data.url ?? '').isNotEmpty)
                              PixivImage(data.url!, fit: BoxFit.cover)
                            else
                              Icon(
                                Icons.auto_stories_outlined,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.badgeContainer,
                                  borderRadius: BorderRadius.circular(
                                    tokens.radiusFull,
                                  ),
                                ),
                                child: Text(
                                  '${data.publishedContentCount}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: tokens.badgeOnContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: tokens.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spacingXs),
                      if ((data.user?.name ?? '').isNotEmpty)
                        Text(
                          data.user!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_outlined,
                            size: 13,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              data.lastPublishedContentDatetime.toShortTime(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: tokens.spacingSm),
                      Md3OpenContainer(
                        closedRadius: tokens.radiusFull,
                        closedColor: colorScheme.secondaryContainer,
                        openColor: NovelReaderPalette.resolve(
                          context,
                          NovelReaderPrefs.loadSurfacePreset(),
                        ).background,
                        closedBuilder: (_, open) => FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.symmetric(
                              horizontal: tokens.spacingMd,
                              vertical: tokens.spacingXs,
                            ),
                          ),
                          onPressed: () {
                            HapticUtil.selectionClick();
                            open();
                          },
                          icon: const Icon(
                            Icons.auto_stories_outlined,
                            size: 16,
                          ),
                          label: Text(I18n.of(context).view_latest),
                        ),
                        openBuilder: (_) => NovelViewerPage(
                          id: data.latestContentId,
                          initialTitle: data.title,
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
  }
}
