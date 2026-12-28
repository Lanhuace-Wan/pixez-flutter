import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/novel_watch_list_model.dart';
import 'package:pixez/page/novel/new/novel_watch_list_notifier.dart';
import 'package:pixez/page/novel/series/novel_series_page.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';

class NovelWatchList extends StatefulHookConsumerWidget {
  const NovelWatchList({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<NovelWatchList> {
  @override
  Widget build(BuildContext context) {
    final controller = ref
        .watch(novelWatchListStoreProvider.notifier)
        .controller;
    final state = ref.watch(novelWatchListStoreProvider);
    final series = state.series;
    final isLoading = state.isLoading;
    final errorMessage = state.errorMessage;
    final model = state.model;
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
        await ref.read(novelWatchListStoreProvider.notifier).fetch();
      },
      onLoad: () async {
        await ref.read(novelWatchListStoreProvider.notifier).loadMore();
      },
      childBuilder: (context, physics) {
        final Widget contentSliver;
        if (series.isEmpty) {
          if (errorMessage != null) {
            contentSliver = SliverFillRemaining(
              hasScrollBody: false,
              child: AppErrorView(
                rawError: errorMessage,
                onRetry: () {
                  ref.read(novelWatchListStoreProvider.notifier).fetch();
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
                  ref.read(novelWatchListStoreProvider.notifier).fetch();
                },
              ),
            );
          }
        } else {
          contentSliver = SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              return NovelSeriesItem(data: series[index]);
            }, childCount: series.length),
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

class NovelSeriesItem extends StatelessWidget {
  final NovelSeriesModel data;
  const NovelSeriesItem({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Leader.push(context, NovelSeriesPage(data.id));
      },
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          SizedBox(height: 12),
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
                        top: 0,
                        right: 0,
                        child: Container(
                          margin: EdgeInsets.only(top: 4, right: 4),
                          padding: EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                          ),
                          child: Text(
                            '${data.publishedContentCount}',
                            style: Theme.of(context).textTheme.bodySmall!
                                .copyWith(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Row(
                      children: [
                        Text(
                          data.user?.name ?? '',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    Text(
                      data.lastPublishedContentDatetime.toShortTime(),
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
                              NovelViewerPage(id: data.latestContentId),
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
            ],
          ),
          Divider(),
        ],
      ),
    );
  }
}
