import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/series/illust_series_notifier.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';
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
  late final LightingStore _cardLightingStore;

  @override
  void initState() {
    super.initState();
    _cardLightingStore = LightingStore(
      ApiSource(futureGet: () => apiClient.illustSeries(widget.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.model),
    );
    final isLoading = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.isLoading),
    );
    final coverImageUrl = model?.illustSeriesDetail?.coverImageUrls?.medium;
    final caption = model?.illustSeriesDetail?.caption;
    final illusts = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.illusts),
    );
    final watchListAdded = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.watchlistAdded),
    );
    final errorMessage = ref.watch(
      illustSeriesStoreProvider(widget.id).select((e) => e.errorMessage),
    );
    final profileUrl =
        model?.illustSeriesDetail?.user?.profileImageUrls?.medium;
    final controller = ref
        .read(illustSeriesStoreProvider(widget.id).notifier)
        .controller;

    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    useEffect(() {
      Future.delayed(Duration.zero, () {
        ref.read(illustSeriesStoreProvider(widget.id).notifier).fetch();
      });
      return null;
    }, const []);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          model?.illustSeriesDetail?.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Builder(
            builder: (context) {
              return IconButton(
                onPressed: () {
                  final userId = model?.illustSeriesDetail?.user?.id;
                  final seriesId = model?.illustSeriesDetail?.id;
                  if (userId != null && seriesId != null) {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    final link =
                        'https://www.pixiv.net/user/$userId/series/$seriesId';
                    SharePlus.instance.share(
                      ShareParams(text: link, sharePositionOrigin: pos),
                    );
                  }
                },
                icon: const Icon(Icons.share_outlined),
              );
            },
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? AppErrorState(
              message: errorMessage,
              retryLabel: l10n.refresh,
              onRetry: () {
                ref.read(illustSeriesStoreProvider(widget.id).notifier).fetch();
              },
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final bool isPortrait =
                    MediaQuery.maybeOrientationOf(context) !=
                    Orientation.landscape;
                final int crossAxisCount =
                    AppFoldableSpec.resolveFeedCrossAxisCount(
                      availableWidth: constraints.maxWidth,
                      adapt: isPortrait
                          ? userSetting.crossAdapt
                          : userSetting.hCrossAdapt,
                      adaptWidth: isPortrait
                          ? userSetting.crossAdapterWidth
                          : userSetting.hCrossAdapterWidth,
                      fixedCount: isPortrait
                          ? userSetting.crossCount
                          : userSetting.hCrossCount,
                    );
                final double viewportHeight =
                    MediaQuery.maybeSizeOf(context)?.height ?? 800;
                final double coverHeight = (viewportHeight * 0.25).clamp(
                  120.0,
                  180.0,
                );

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
                    return CustomScrollView(
                      physics: physics,
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            children: [
                              if (coverImageUrl != null &&
                                  coverImageUrl.isNotEmpty)
                                SizedBox(
                                  height: coverHeight,
                                  width: double.infinity,
                                  child: PixivImage(
                                    coverImageUrl,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                  ),
                                ),
                              AppReadableContainer(
                                maxWidth: 720,
                                padding: EdgeInsets.fromLTRB(
                                  tokens.spacingLg,
                                  tokens.spacingMd,
                                  tokens.spacingLg,
                                  tokens.spacingSm,
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      model?.illustSeriesDetail?.title ?? '',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                    SizedBox(height: tokens.spacingSm),
                                    Builder(
                                      builder: (authorContext) {
                                        final int authorId = model
                                                ?.illustSeriesDetail
                                                ?.user
                                                ?.id ??
                                            0;
                                        final String avatarTag =
                                            'user_avatar_${authorId}_series_${identityHashCode(this)}';
                                        return Material(
                                          color: colorScheme.surfaceContainerLow,
                                          shape: StadiumBorder(
                                            side: userSetting.isEInkMode
                                                ? BorderSide(
                                                    color: colorScheme.outline,
                                                    width: 1,
                                                  )
                                                : BorderSide(
                                                    color: colorScheme
                                                        .outlineVariant
                                                        .withValues(alpha: 0.6),
                                                    width: 1,
                                                  ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            onTap: () {
                                              if (authorId <= 0) return;
                                              HapticUtil.selectionClick();
                                              Leader.pushSharedElement(
                                                authorContext,
                                                UsersPage(
                                                  id: authorId,
                                                  heroTag: avatarTag,
                                                ),
                                              );
                                            },
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: tokens.spacingMd,
                                                vertical: tokens.spacingXs + 2,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Md3SharedElement(
                                                    tag: avatarTag,
                                                    closedRadius: 14.0,
                                                    openRadius: 40.0,
                                                    child: PainterAvatar(
                                                      url: profileUrl ?? '',
                                                      id: authorId,
                                                      size: const Size(28, 28),
                                                      onTap: () {
                                                        if (authorId <= 0) {
                                                          return;
                                                        }
                                                        HapticUtil
                                                            .selectionClick();
                                                        Leader
                                                            .pushSharedElement(
                                                              authorContext,
                                                              UsersPage(
                                                                id: authorId,
                                                                heroTag:
                                                                    avatarTag,
                                                              ),
                                                            );
                                                      },
                                                    ),
                                                  ),
                                                  SizedBox(
                                                    width: tokens.spacingSm,
                                                  ),
                                                  Flexible(
                                                    child: Text(
                                                      model
                                                              ?.illustSeriesDetail
                                                              ?.user
                                                              ?.name ??
                                                          '',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: theme
                                                          .textTheme
                                                          .labelLarge
                                                          ?.copyWith(
                                                            color: colorScheme
                                                                .onSurface,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    SizedBox(height: tokens.spacingMd),
                                    if (watchListAdded)
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          HapticUtil.selectionClick();
                                          ref
                                              .read(
                                                illustSeriesStoreProvider(
                                                  widget.id,
                                                ).notifier,
                                              )
                                              .removeWatchlist();
                                        },
                                        icon: const Icon(Icons.check, size: 18),
                                        label: Text(l10n.watchlist_added),
                                      )
                                    else
                                      FilledButton.icon(
                                        onPressed: () {
                                          HapticUtil.medium();
                                          ref
                                              .read(
                                                illustSeriesStoreProvider(
                                                  widget.id,
                                                ).notifier,
                                              )
                                              .addWatchlist();
                                        },
                                        icon: const Icon(Icons.add, size: 18),
                                        label: Text(l10n.add_to_watchlist),
                                      ),
                                    if (caption != null &&
                                        caption.isNotEmpty) ...[
                                      SizedBox(height: tokens.spacingMd),
                                      Container(
                                        width: double.infinity,
                                        padding: EdgeInsets.all(
                                          tokens.spacingMd,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              colorScheme.surfaceContainerLow,
                                          borderRadius: BorderRadius.circular(
                                            tokens.radiusMd,
                                          ),
                                          border: userSetting.isEInkMode
                                              ? Border.all(
                                                  color: colorScheme
                                                      .outlineVariant,
                                                  width: 1,
                                                )
                                              : null,
                                        ),
                                        child: Text(
                                          caption,
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                color:
                                                    colorScheme.onSurfaceVariant,
                                                height: 1.4,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (illusts.isNotEmpty)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              tokens.spacingSm,
                              tokens.spacingSm,
                              tokens.spacingSm,
                              tokens.spacingLg,
                            ),
                            sliver: SliverWaterfallFlow.count(
                              crossAxisCount: crossAxisCount,
                              mainAxisSpacing: tokens.spacingXs,
                              crossAxisSpacing: tokens.spacingXs,
                              children: [
                                for (final illust in illusts)
                                  _buildItem(illust),
                              ],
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
    return IllustCard(store: illust, lightingStore: _cardLightingStore);
  }
}
