import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/models/novel_series_detail.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/new/novel_watch_list_notifier.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';
import 'package:pixez/page/novel/viewer/novel_viewer.dart';
import 'package:share_plus/share_plus.dart';

final novelSeriesProvider =
    NotifierProvider<NovelSeriesNotifier, NovelSeriesState?>(() {
  return NovelSeriesNotifier();
});

class NovelSeriesState {
  final NovelSeriesDetail? _novelSeriesDetail;
  final List<Novel> novels;
  final List<NovelStore> novelStores;
  final String? nextUrl;
  final bool isLoading;
  final String? errorMessage;

  NovelSeriesDetail get novelSeriesDetail => _novelSeriesDetail!;
  bool get hasDetail => _novelSeriesDetail != null;

  NovelSeriesState(
    NovelSeriesDetail? novelSeriesDetail,
    this.novels,
    this.novelStores,
    this.nextUrl, {
    this.isLoading = false,
    this.errorMessage,
  }) : _novelSeriesDetail = novelSeriesDetail;

  const NovelSeriesState.loading()
      : _novelSeriesDetail = null,
        novels = const [],
        novelStores = const [],
        nextUrl = null,
        isLoading = true,
        errorMessage = null;

  const NovelSeriesState.error(String this.errorMessage)
      : _novelSeriesDetail = null,
        novels = const [],
        novelStores = const [],
        nextUrl = null,
        isLoading = false;
}

class NovelSeriesNotifier extends Notifier<NovelSeriesState?> {
  final EasyRefreshController refreshController = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );

  Future<void> fetch(int id) async {
    final current = state;
    if (current != null && current.hasDetail) {
      state = NovelSeriesState(
        current.novelSeriesDetail,
        current.novels,
        current.novelStores,
        current.nextUrl,
        isLoading: true,
        errorMessage: null,
      );
    } else {
      state = const NovelSeriesState.loading();
    }
    try {
      final response = await apiClient.novelSeries(id);
      final detail = NovelSeriesResponse.fromJson(response.data);
      final list = detail.novels.map((e) => NovelStore(e.id, e)).toList();
      final result = NovelSeriesState(
        detail.novelSeriesDetail,
        detail.novels,
        list,
        detail.nextUrl,
        isLoading: false,
        errorMessage: null,
      );
      state = result;
      refreshController.finishRefresh();
    } catch (e) {
      print(e);
      final latest = state;
      if (latest != null && latest.hasDetail) {
        state = NovelSeriesState(
          latest.novelSeriesDetail,
          latest.novels,
          latest.novelStores,
          latest.nextUrl,
          isLoading: false,
          errorMessage: e.toString(),
        );
      } else {
        state = NovelSeriesState.error(e.toString());
      }
      refreshController.finishRefresh(IndicatorResult.fail);
    }
  }

  Future<void> onLoadNext() async {
    if (state?.nextUrl != null) {
      try {
        final response = await apiClient.getNext(state!.nextUrl!);
        final detail = NovelSeriesResponse.fromJson(response.data);
        final list = detail.novels.map((e) => NovelStore(e.id, e)).toList();
        final result = NovelSeriesState(
            detail.novelSeriesDetail,
            state!.novels + detail.novels,
            state!.novelStores + list,
            detail.nextUrl);
        state = result;
        refreshController.finishLoad(
            IndicatorResult.success, detail.nextUrl == null);
      } catch (e) {
        print(e);
        refreshController.finishLoad(IndicatorResult.fail);
      }
    } else {
      refreshController.finishLoad(IndicatorResult.success, true);
    }
  }

  Future<void> addWatchlist() async {
    if (state == null || !state!.hasDetail) return;
    try {
      await apiClient.watchListNovelAdd(state!.novelSeriesDetail.id.toString());
      final updatedDetail = state!.novelSeriesDetail;
      updatedDetail.watchlistAdded = true;
      final result = NovelSeriesState(
          updatedDetail, state!.novels, state!.novelStores, state!.nextUrl);
      state = result;
    } catch (e) {
      print(e);
    }
  }

  Future<void> removeWatchlist() async {
    if (state == null || !state!.hasDetail) return;
    try {
      await apiClient
          .watchListNovelDelete(state!.novelSeriesDetail.id.toString());
      final updatedDetail = state!.novelSeriesDetail;
      updatedDetail.watchlistAdded = false;
      final result = NovelSeriesState(
          updatedDetail, state!.novels, state!.novelStores, state!.nextUrl);
      state = result;
    } catch (e) {
      print(e);
    }
  }

  @override
  NovelSeriesState? build() {
    return null;
  }
}

class NovelSeriesPage extends HookConsumerWidget {
  final int id;
  const NovelSeriesPage(this.id, {Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(novelSeriesProvider);
    final refreshState = useState(0);
    final hasDetail = data != null && data.hasDetail;
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          if (hasDetail) ...[
            PainterAvatar(
              url: data.novelSeriesDetail.user.profileImageUrls.medium,
              id: data.novelSeriesDetail.user.id,
              size: const Size(30, 30),
              semanticLabel: data.novelSeriesDetail.user.name,
              onTap: () {
                Leader.push(context,
                    NovelUsersPage(id: data.novelSeriesDetail.user.id));
              },
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 4.0),
                child: Text(
                  "${data.novelSeriesDetail.user.name}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            )
          ]
        ]),
        actions: [
          Builder(builder: (context) {
            return PixEzIconButton(
                semanticLabel: I18n.of(context).share,
                onPressed: () {
                  final box = context.findRenderObject() as RenderBox?;
                  final pos = box != null
                      ? box.localToGlobal(Offset.zero) & box.size
                      : null;
                  final link = "https://www.pixiv.net/novel/series/$id";
                  SharePlus.instance
                      .share(ShareParams(text: link, sharePositionOrigin: pos));
                },
                icon: Icon(Icons.share));
          })
        ],
      ),
      body: EasyRefresh.builder(
        refreshOnStart: true,
        controller: ref.read(novelSeriesProvider.notifier).refreshController,
        onLoad: () async {
          await ref.read(novelSeriesProvider.notifier).onLoadNext();
        },
        onRefresh: () async {
          await ref.read(novelSeriesProvider.notifier).fetch(id);
        },
        childBuilder: (context, physics) {
          if (hasDetail) {
            return CustomScrollView(
              physics: physics,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      Container(
                        height: 60,
                      ),
                      SelectionArea(
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.0),
                          child: Text(
                            "${data.novelSeriesDetail.title}",
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                      SelectionArea(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            "${data.novelSeriesDetail.caption ?? ""}",
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                      SizedBox(height: 12),
                      Builder(
                        builder: (context) {
                          final colorScheme = Theme.of(context).colorScheme;
                          final watchlistAdded =
                              data.novelSeriesDetail.watchlistAdded == true;
                          void onWatchlistPressed() {
                            if (watchlistAdded) {
                              ref
                                  .read(novelSeriesProvider.notifier)
                                  .removeWatchlist();
                              ref
                                  .read(novelWatchListStoreProvider.notifier)
                                  .fetch();
                            } else {
                              ref
                                  .read(novelSeriesProvider.notifier)
                                  .addWatchlist();
                              ref
                                  .read(novelWatchListStoreProvider.notifier)
                                  .fetch();
                            }
                          }

                          final shape = RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(21),
                          );
                          const padding = EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 12,
                          );

                          if (watchlistAdded) {
                            return OutlinedButton(
                              onPressed: onWatchlistPressed,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colorScheme.onSurface,
                                side: BorderSide(
                                  color: colorScheme.outline,
                                  width: 1,
                                ),
                                padding: padding,
                                shape: shape,
                              ),
                              child: Text(
                                I18n.of(context).watchlist_added,
                              ),
                            );
                          }
                          return FilledButton(
                            onPressed: onWatchlistPressed,
                            style: FilledButton.styleFrom(
                              backgroundColor: colorScheme.primary,
                              foregroundColor: colorScheme.onPrimary,
                              padding: padding,
                              shape: shape,
                            ),
                            child: Text(
                              I18n.of(context).add_to_watchlist,
                            ),
                          );
                        },
                      ),
                      SizedBox(height: 12),
                    ],
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                ),
                if (data.novels.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16.0),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonal(
                              onPressed: () {
                                Leader.push(context,
                                    NovelViewerPage(id: data.novels.last.id));
                              },
                              child: Text(I18n.of(context).view_the_latest)),
                        ),
                      ),
                      Divider()
                    ]),
                  ),
                if (data.novels.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: AppEmptyView(
                      icon: Icons.menu_book_outlined,
                      title: I18n.of(context).state_empty_title,
                      message: I18n.of(context).state_empty_message,
                      actionLabel: I18n.of(context).refresh,
                      actionIcon: Icons.refresh_rounded,
                      useTonalAction: true,
                      onAction: () {
                        ref.read(novelSeriesProvider.notifier).fetch(id);
                      },
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final novel = data.novels[index];
                      return NovelCard(
                        novel: novel,
                        novelStore: data.novelStores[index],
                        titlePrefix: '#${index + 1}',
                        onReturnFromViewer: () {
                          refreshState.value = refreshState.value + 1;
                        },
                      );
                    }, childCount: data.novels.length),
                  ),
              ],
            );
          }

          if (data?.errorMessage != null) {
            return CustomScrollView(
              physics: physics,
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppErrorView(
                    rawError: data!.errorMessage,
                    onRetry: () {
                      ref.read(novelSeriesProvider.notifier).fetch(id);
                    },
                  ),
                ),
              ],
            );
          }

          return CustomScrollView(
            physics: physics,
            slivers: const [
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppLoadingView(),
              ),
            ],
          );
        },
      ),
    );
  }
}
