import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_badge.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/series/illust_series_notifier.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/utils/adaptive_grid_helper.dart';
import 'package:share_plus/share_plus.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class IllustSeriesPage extends StatefulHookConsumerWidget {
  final int id;

  const IllustSeriesPage({super.key, required this.id});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() =>
      _IllustSeriesPageState();
}

class _IllustSeriesPageState extends ConsumerState<IllustSeriesPage> {
  late int id = widget.id;
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(illustSeriesStoreProvider(widget.id));
    final model = state.model;
    final isLoading = state.isLoading;
    final coverImageUrl = model?.illustSeriesDetail?.coverImageUrls?.medium;
    final caption = model?.illustSeriesDetail?.caption;
    final seriesTitle = model?.illustSeriesDetail?.title ?? "";
    final illusts = state.illusts;
    final watchListAdded = state.watchlistAdded;
    final watchlistLoading = state.watchlistLoading;
    final errorMessage = state.errorMessage;
    final profileUrl =
        model?.illustSeriesDetail?.user?.profileImageUrls?.medium;
    final controller =
        ref.read(illustSeriesStoreProvider(widget.id).notifier).controller;

    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(illustSeriesStoreProvider(widget.id).notifier).fetch();
      });
      return null;
    }, []);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          seriesTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Builder(builder: (context) {
            return PixEzIconButton(
              semanticLabel: I18n.of(context).share,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () {
                final userId = model?.illustSeriesDetail?.user?.id;
                final seriesId = model?.illustSeriesDetail?.id;
                if (userId != null && seriesId != null) {
                  final box = context.findRenderObject() as RenderBox?;
                  final pos = box != null
                      ? box.localToGlobal(Offset.zero) & box.size
                      : null;
                  final link =
                      "https://www.pixiv.net/user/$userId/series/$seriesId";
                  SharePlus.instance
                      .share(ShareParams(text: link, sharePositionOrigin: pos));
                }
              },
              icon: const Icon(Icons.share),
            );
          })
        ],
      ),
      body: isLoading || (model == null && errorMessage == null)
          ? const AppLoadingView()
          : errorMessage != null
              ? AppErrorView(
                  rawError: errorMessage,
                  onRetry: () {
                    ref
                        .read(illustSeriesStoreProvider(widget.id).notifier)
                        .fetch();
                  },
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    return EasyRefresh.builder(
                      controller: controller,
                      header: PixezDefault.header(context),
                      footer: PixezDefault.footer(context),
                      onRefresh: () async {
                        await ref
                            .read(illustSeriesStoreProvider(widget.id).notifier)
                            .fetch();
                      },
                      onLoad: () async {
                        await ref
                            .read(illustSeriesStoreProvider(widget.id).notifier)
                            .loadMore();
                      },
                      childBuilder: (context, physics) {
                        final l10n = I18n.of(context);
                        final hasCover = coverImageUrl != null &&
                            coverImageUrl.isNotEmpty;
                        return CustomScrollView(
                          physics: physics,
                          slivers: [
                            SliverToBoxAdapter(
                              child: Column(
                                children: [
                                  if (hasCover)
                                    SizedBox(
                                      height: 140,
                                      width: double.infinity,
                                      child: PixivImage(
                                        coverImageUrl,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                      ),
                                    )
                                  else
                                    const SizedBox(height: 12),
                                  Container(
                                    alignment: Alignment.center,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Text(
                                      seriesTitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Material(
                                    type: MaterialType.transparency,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(24),
                                      onTap: () {
                                        Leader.push(
                                          context,
                                          UsersPage(
                                            id: model?.illustSeriesDetail?.user
                                                    ?.id ??
                                                0,
                                          ),
                                        );
                                      },
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minWidth: 48,
                                          minHeight: 48,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              if (profileUrl != null) ...[
                                                ClipOval(
                                                  child: PixivImage(
                                                    profileUrl,
                                                    width: 24,
                                                    height: 24,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              Text(
                                                model?.illustSeriesDetail?.user
                                                        ?.name ??
                                                    "",
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyLarge,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Builder(
                                    builder: (context) {
                                      final colorScheme =
                                          Theme.of(context).colorScheme;
                                      Future<void> onWatchlistPressed() async {
                                        final notifier = ref.read(
                                          illustSeriesStoreProvider(widget.id)
                                              .notifier,
                                        );
                                        final ok = watchListAdded
                                            ? await notifier.removeWatchlist()
                                            : await notifier.addWatchlist();
                                        if (!ok && mounted) {
                                          final err = ref
                                              .read(
                                                illustSeriesStoreProvider(
                                                  widget.id,
                                                ),
                                              )
                                              .watchlistError;
                                          final messenger =
                                              ScaffoldMessenger.maybeOf(
                                            context,
                                          );
                                          messenger
                                            ?..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  AppErrorFormatter
                                                      .formatSummary(
                                                    context,
                                                    err,
                                                  ),
                                                ),
                                              ),
                                            );
                                        }
                                      }

                                      final shape = RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(21),
                                      );
                                      const padding = EdgeInsets.symmetric(
                                        vertical: 8,
                                        horizontal: 12,
                                      );

                                      final Widget labelChild = watchlistLoading
                                          ? Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 16,
                                                  height: 16,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: watchListAdded
                                                        ? colorScheme.onSurface
                                                        : colorScheme.onPrimary,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  watchListAdded
                                                      ? l10n.watchlist_added
                                                      : l10n.add_to_watchlist,
                                                ),
                                              ],
                                            )
                                          : Text(
                                              watchListAdded
                                                  ? l10n.watchlist_added
                                                  : l10n.add_to_watchlist,
                                            );

                                      if (watchListAdded) {
                                        return OutlinedButton(
                                          onPressed: watchlistLoading
                                              ? null
                                              : onWatchlistPressed,
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                colorScheme.onSurface,
                                            side: BorderSide(
                                              color: colorScheme.outline,
                                              width: 1,
                                            ),
                                            padding: padding,
                                            shape: shape,
                                          ),
                                          child: labelChild,
                                        );
                                      }
                                      return FilledButton(
                                        onPressed: watchlistLoading
                                            ? null
                                            : onWatchlistPressed,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: colorScheme.primary,
                                          foregroundColor:
                                              colorScheme.onPrimary,
                                          padding: padding,
                                          shape: shape,
                                        ),
                                        child: labelChild,
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  if (caption != null && caption.isNotEmpty)
                                    Container(
                                      alignment: Alignment.center,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      child: Text(
                                        caption,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge,
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                ],
                              ),
                            ),
                            if (illusts.isEmpty)
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: AppEmptyView(
                                  icon: Icons.collections_outlined,
                                  title: l10n.state_empty_title,
                                  message: l10n.state_empty_message,
                                  actionLabel: l10n.refresh,
                                  actionIcon: Icons.refresh_rounded,
                                  useTonalAction: true,
                                  onAction: () {
                                    ref
                                        .read(
                                          illustSeriesStoreProvider(widget.id)
                                              .notifier,
                                        )
                                        .fetch();
                                  },
                                ),
                              )
                            else
                              SliverPadding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                sliver: SliverWaterfallFlow(
                                  gridDelegate:
                                      AdaptiveGridHelper.buildGridDelegate(
                                    constraints.maxWidth,
                                    crossCount: userSetting.crossCount,
                                    hCrossCount: userSetting.hCrossCount,
                                    crossAdapt: userSetting.crossAdapt,
                                    hCrossAdapt: userSetting.hCrossAdapt,
                                    crossAdapterWidth:
                                        userSetting.crossAdapterWidth,
                                    hCrossAdapterWidth:
                                        userSetting.hCrossAdapterWidth,
                                  ),
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) => Padding(
                                      padding: const EdgeInsets.all(6),
                                      child: _buildItem(illusts[index]),
                                    ),
                                    childCount: illusts.length,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
    );
  }

  Widget _buildItem(IllustStore illust) {
    return IllustSeriesItem(illust: illust);
  }
}

class IllustSeriesItem extends StatefulHookConsumerWidget {
  final IllustStore illust;
  const IllustSeriesItem({super.key, required this.illust});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _State();
}

class _State extends ConsumerState<IllustSeriesItem> {
  late IllustStore illustStore = widget.illust;
  late Illusts illust = illustStore.illusts!;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Leader.push(
            context,
            IllustLightingPage(
              id: illust.id,
              store: IllustStore(illust.id, illust),
              heroString: "illust_series_${illust.id}",
            ),
          );
        },
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                children: [
                  NullHero(
                    tag: "illust_series_${illust.id}",
                    child: PixivImage(
                      illust.imageUrls.large,
                      fit: BoxFit.fitWidth,
                      width: double.infinity,
                    ),
                  ),
                  if (illust.metaPages.isNotEmpty)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Md3Badge(
                        label: illust.metaPages.length.toString(),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Container(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      illust.title,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  Observer(
                    builder: (context) {
                      return StarIcon(
                        state: illustStore.state,
                        tooltip: I18n.of(context).bookmark,
                        onTap: () async {
                          illustStore.star(
                            restrict: userSetting.defaultPrivateLike
                                ? "private"
                                : "public",
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
