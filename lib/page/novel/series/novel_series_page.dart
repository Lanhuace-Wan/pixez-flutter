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
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_series_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/new/novel_watch_list_notifier.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_container_transform.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

final novelSeriesProvider = NotifierProvider.autoDispose
    .family<NovelSeriesNotifier, NovelSeriesState?, int>(
      NovelSeriesNotifier.new,
    );

class NovelSeriesState {
  final NovelSeriesDetail novelSeriesDetail;
  final List<Novel> novels;
  final List<NovelStore> novelStores;
  final String? nextUrl;

  NovelSeriesState(
    this.novelSeriesDetail,
    this.novels,
    this.novelStores,
    this.nextUrl,
  );
}

class NovelSeriesNotifier extends Notifier<NovelSeriesState?> {
  NovelSeriesNotifier(this.seriesId);

  final int seriesId;
  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );

  Future<void> fetch([int? id]) async {
    final targetId = id ?? seriesId;
    try {
      final response = await apiClient.novelSeries(targetId);
      if (!ref.mounted) return;
      final detail = NovelSeriesResponse.fromJson(response.data);
      final list = detail.novels.map((e) => NovelStore(e.id, e)).toList();
      final result = NovelSeriesState(
        detail.novelSeriesDetail,
        detail.novels,
        list,
        detail.nextUrl,
      );
      state = result;
      refreshController.finishRefresh();
    } catch (e) {
      LPrinter.d(e);
      if (ref.mounted) {
        refreshController.finishRefresh(IndicatorResult.fail);
      }
    }
  }

  Future<void> onLoadNext() async {
    final current = state;
    if (current?.nextUrl != null) {
      try {
        final response = await apiClient.getNext(current!.nextUrl!);
        if (!ref.mounted) return;
        final detail = NovelSeriesResponse.fromJson(response.data);
        final list = detail.novels.map((e) => NovelStore(e.id, e)).toList();
        final latest = state ?? current;
        final result = NovelSeriesState(
          detail.novelSeriesDetail,
          latest.novels + detail.novels,
          latest.novelStores + list,
          detail.nextUrl,
        );
        state = result;
        refreshController.finishLoad(
          IndicatorResult.success,
          detail.nextUrl == null,
        );
      } catch (e) {
        LPrinter.d(e);
        if (ref.mounted) {
          refreshController.finishLoad(IndicatorResult.fail);
        }
      }
    } else if (ref.mounted) {
      refreshController.finishLoad(IndicatorResult.success, true);
    }
  }

  Future<void> addWatchlist() async {
    final current = state;
    if (current == null) return;
    try {
      await apiClient.watchListNovelAdd(
        current.novelSeriesDetail.id.toString(),
      );
      if (!ref.mounted) return;
      final latest = state ?? current;
      final updatedDetail = latest.novelSeriesDetail;
      updatedDetail.watchlistAdded = true;
      final result = NovelSeriesState(
        updatedDetail,
        latest.novels,
        latest.novelStores,
        latest.nextUrl,
      );
      state = result;
    } catch (e) {
      LPrinter.d(e);
    }
  }

  Future<void> removeWatchlist() async {
    final current = state;
    if (current == null) return;
    try {
      await apiClient.watchListNovelDelete(
        current.novelSeriesDetail.id.toString(),
      );
      if (!ref.mounted) return;
      final latest = state ?? current;
      final updatedDetail = latest.novelSeriesDetail;
      updatedDetail.watchlistAdded = false;
      final result = NovelSeriesState(
        updatedDetail,
        latest.novels,
        latest.novelStores,
        latest.nextUrl,
      );
      state = result;
    } catch (e) {
      LPrinter.d(e);
    }
  }

  @override
  NovelSeriesState? build() {
    ref.onDispose(refreshController.dispose);
    return null;
  }
}

class NovelSeriesPage extends HookConsumerWidget {
  final int id;

  const NovelSeriesPage(this.id, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);
    final safePadding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
    final provider = novelSeriesProvider(id);
    final data = ref.watch(provider);
    final String authorHeroTag = 'user_avatar_series_${id}_${identityHashCode(context)}';

    return Scaffold(
      appBar: AppBar(
        title: data != null
            ? InkWell(
                borderRadius: BorderRadius.circular(tokens.radiusFull),
                onTap: () {
                  HapticUtil.selectionClick();
                  Leader.pushSharedElement(
                    context,
                    NovelUsersPage(
                      id: data.novelSeriesDetail.user.id,
                      heroTag: authorHeroTag,
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Md3SharedElement(
                        tag: authorHeroTag,
                        closedRadius: 15.0,
                        openRadius: 40.0,
                        child: PainterAvatar(
                          url: data.novelSeriesDetail.user.profileImageUrls.medium,
                          id: data.novelSeriesDetail.user.id,
                          size: const Size(30, 30),
                          onTap: () {
                            HapticUtil.selectionClick();
                            Leader.pushSharedElement(
                              context,
                              NovelUsersPage(
                                id: data.novelSeriesDetail.user.id,
                                heroTag: authorHeroTag,
                              ),
                            );
                          },
                        ),
                      ),
                      SizedBox(width: tokens.spacingSm),
                      Flexible(
                        child: Text(
                          data.novelSeriesDetail.user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
        actions: [
          Builder(
            builder: (btnContext) {
              return IconButton(
                onPressed: () {
                  final box = btnContext.findRenderObject() as RenderBox?;
                  final pos = box != null
                      ? box.localToGlobal(Offset.zero) & box.size
                      : null;
                  final link = 'https://www.pixiv.net/novel/series/$id';
                  SharePlus.instance.share(
                    ShareParams(text: link, sharePositionOrigin: pos),
                  );
                },
                icon: const Icon(Icons.share_outlined),
              );
            },
          ),
        ],
      ),
      body: EasyRefresh(
        refreshOnStart: true,
        header: PixezDefault.header(context),
        footer: PixezDefault.footer(context),
        controller: ref.read(provider.notifier).refreshController,
        onRefresh: () async {
          await ref.read(provider.notifier).fetch(id);
        },
        onLoad: () async {
          await ref.read(provider.notifier).onLoadNext();
        },
        child: Builder(
          builder: (context) {
            if (data == null) {
              return const CustomScrollView(slivers: []);
            }
            final detail = data.novelSeriesDetail;
            final isAdded = detail.watchlistAdded == true;

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: AppReadableContainer(
                    maxWidth: 720,
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg + safePadding.left,
                      tokens.spacingLg,
                      tokens.spacingLg + safePadding.right,
                      tokens.spacingMd,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SelectionArea(
                          child: Text(
                            detail.title,
                            textAlign: TextAlign.center,
                            style: textTheme.titleLarge,
                          ),
                        ),
                        if ((detail.caption ?? '').trim().isNotEmpty) ...[
                          SizedBox(height: tokens.spacingMd),
                          SelectionArea(
                            child: Text(
                              detail.caption!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                        SizedBox(height: tokens.spacingLg),
                        Wrap(
                          spacing: tokens.spacingSm,
                          runSpacing: tokens.spacingSm,
                          alignment: WrapAlignment.center,
                          children: [
                            if (isAdded)
                              OutlinedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(provider.notifier)
                                      .removeWatchlist();
                                  ref
                                      .read(novelWatchListStoreProvider.notifier)
                                      .fetch();
                                },
                                icon: const Icon(Icons.check, size: 18),
                                label: Text(l10n.watchlist_added),
                              )
                            else
                              FilledButton.icon(
                                onPressed: () {
                                  ref
                                      .read(provider.notifier)
                                      .addWatchlist();
                                  ref
                                      .read(novelWatchListStoreProvider.notifier)
                                      .fetch();
                                },
                                icon: const Icon(Icons.add, size: 18),
                                label: Text(l10n.add_to_watchlist),
                              ),
                            if (data.novels.isNotEmpty)
                              Md3OpenContainer(
                                closedRadius: tokens.radiusFull,
                                closedColor: colorScheme.secondaryContainer,
                                openColor: NovelReaderPalette.resolve(
                                  context,
                                  NovelReaderPrefs.loadSurfacePreset(),
                                ).background,
                                closedBuilder: (_, open) =>
                                    FilledButton.tonalIcon(
                                      onPressed: () {
                                        HapticUtil.selectionClick();
                                        open();
                                      },
                                      icon: const Icon(
                                        Icons.auto_stories_outlined,
                                        size: 18,
                                      ),
                                      label: Text(l10n.view_the_latest),
                                    ),
                                openBuilder: (_) => NovelViewerPage(
                                  id: data.novels.last.id,
                                  novelStore: data.novelStores.last,
                                  initialTitle: data.novels.last.title,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Divider(
                    height: 1,
                    color: colorScheme.outlineVariant,
                  ),
                ),
                buildResponsiveNovelSliver(
                  itemCount: data.novels.length,
                  tokens: tokens,
                  itemBuilder: (context, index, isGrid) {
                    final novel = data.novels[index];
                    final novelStore = data.novelStores[index];
                    return NovelCard(
                      id: novel.id,
                      novel: novel,
                      novelStore: novelStore,
                      titlePrefix: '#${index + 1} ',
                      margin: isGrid ? EdgeInsets.zero : null,
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
