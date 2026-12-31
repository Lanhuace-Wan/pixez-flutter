import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/media_overlay_badge.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/watchlist_manga_model.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/page/watchlist/watchlist_notifier.dart';

class WatchlistPage extends StatefulHookConsumerWidget {
  const WatchlistPage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<WatchlistPage> {
  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(watchlistStoreProvider.notifier).controller;
    final state = ref.watch(watchlistStoreProvider);
    final mangaSeries = state.mangaSeries;
    final isLoading = state.isLoading;
    final errorMessage = state.errorMessage;
    final model = state.model;
    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(watchlistStoreProvider.notifier).fetch();
      });
      return null;
    }, []);
    return EasyRefresh.builder(
      controller: controller,
      header: PixezDefault.header(context),
      footer: PixezDefault.footer(context),
      onRefresh: () async {
        await ref.read(watchlistStoreProvider.notifier).fetch();
      },
      onLoad: () async {
        await ref.read(watchlistStoreProvider.notifier).loadMore();
      },
      childBuilder: (context, physics) {
        final Widget contentSliver;
        if (mangaSeries.isEmpty) {
          if (errorMessage != null) {
            contentSliver = SliverFillRemaining(
              hasScrollBody: false,
              child: AppErrorView(
                rawError: errorMessage,
                onRetry: () {
                  ref.read(watchlistStoreProvider.notifier).fetch();
                },
              ),
            );
          } else if (isLoading || model == null) {
            contentSliver = const SliverFillRemaining(
              hasScrollBody: false,
              child: AppLoadingView(),
            );
          } else {
            final l10n = I18n.of(context);
            contentSliver = SliverFillRemaining(
              hasScrollBody: false,
              child: AppEmptyView(
                icon: Icons.bookmarks_outlined,
                title: l10n.state_empty_title,
                message: l10n.state_empty_message,
                actionLabel: l10n.refresh,
                actionIcon: Icons.refresh_rounded,
                useTonalAction: true,
                onAction: () {
                  ref.read(watchlistStoreProvider.notifier).fetch();
                },
              ),
            );
          }
        } else {
          contentSliver = SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                return MangaSeriesItem(data: mangaSeries[index]);
              },
              childCount: mangaSeries.length,
            ),
          );
        }

        return CustomScrollView(
          physics: physics,
          slivers: [contentSliver],
        );
      },
    );
  }
}

class MangaSeriesItem extends StatelessWidget {
  final MangaSeriesModel data;
  const MangaSeriesItem({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          Leader.push(context, IllustSeriesPage(id: data.id));
        },
        child: Column(
          children: [
            SizedBox(
              height: 12,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: BoxConstraints(minHeight: 120),
                    child: Stack(
                      children: [
                        PixivImage(
                          data.url ?? '',
                          width: 120,
                          fit: BoxFit.fitWidth,
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: MediaOverlayBadge(
                            label: '${data.publishedContentCount}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              SizedBox(
                width: 12,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              data.user?.name ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        data.lastPublishedContentDatetime?.toShortTime() ?? '',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final colorScheme = Theme.of(context).colorScheme;
                          return FilledButton(
                            onPressed: () {
                              Leader.push(
                                context,
                                IllustLightingPage(id: data.latestContentId),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              foregroundColor: colorScheme.onPrimary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            child: Text(I18n.of(context).view_latest),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
            Divider(),
          ],
        ),
      ),
    );
  }
}
