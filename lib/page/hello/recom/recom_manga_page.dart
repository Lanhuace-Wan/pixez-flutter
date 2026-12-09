import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class RecomMangaPage extends StatefulWidget {
  const RecomMangaPage({Key? key}) : super(key: key);

  @override
  State<RecomMangaPage> createState() => _RecomMangaPageState();
}

class _RecomMangaPageState extends State<RecomMangaPage> {
  final EasyRefreshController controller = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );
  late LightingStore _store;

  @override
  void initState() {
    _store = LightingStore(
      ApiSource(
        futureGet: () => apiClient.getMangaRecommend(),
      ),
    )..easyRefreshController = controller;
    _store.fetch();
    super.initState();
  }

  @override
  void dispose() {
    controller.dispose();
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).manga),
      ),
      body: Observer(builder: (_) {
        if (_store.errorMessage?.isNotEmpty == true && _store.iStores.isEmpty) {
          return AppErrorState(
            message: _store.errorMessage,
            onRetry: () => _store.fetch(force: true),
          );
        }

        Widget buildMangaCard(int index) {
          final illust = _store.iStores[index].illusts;
          if (illust == null) return const SizedBox.shrink();
          return Card(
            elevation: 0,
            color: colorScheme.surfaceContainerLow,
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(tokens.radiusMd),
              side: userSetting.isEInkMode
                  ? BorderSide(
                      color: colorScheme.outlineVariant,
                      width: 1,
                    )
                  : BorderSide.none,
            ),
            child: InkWell(
              onTap: () {
                Leader.push(
                  context,
                  IllustLightingPage(id: illust.id),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: PixivImage(
                      illust.imageUrls.medium,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(tokens.spacingSm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          illust.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                        SizedBox(height: tokens.spacingXs),
                        Text(
                          illust.user.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
          );
        }

        if (userSetting.eInkPagedBrowsing && _store.iStores.isNotEmpty) {
          return EInkPagedFeedView(
            itemCount: _store.iStores.length,
            crossAxisCountBuilder: (w) =>
                AppFoldableSpec.waterfallCrossAxisCount(w, minColumns: 2),
            hasMore: () => _store.nextUrl != null && _store.nextUrl!.isNotEmpty,
            onLoadMore: () => _store.fetchNext(),
            onRefresh: () => _store.fetch(force: true),
            itemBuilder: (context, index, _) => buildMangaCard(index),
          );
        }

        return EasyRefresh(
          controller: controller,
          header: PixezDefault.header(context),
          footer: PixezDefault.footer(context),
          onLoad: () async {
            await _store.fetchNext();
          },
          onRefresh: () async {
            await _store.fetch(force: true);
          },
          child: _store.iStores.isEmpty
              ? Center(
                  child: _store.refreshing
                      ? const CircularProgressIndicator()
                      : AppEmptyState(
                          icon: Icons.auto_stories_outlined,
                          title: I18n.of(context).no_result,
                        ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final int crossAxisCount =
                        AppFoldableSpec.waterfallCrossAxisCount(
                      constraints.maxWidth,
                      minColumns: 2,
                    );
                    return WaterfallFlow.builder(
                      padding: EdgeInsets.all(tokens.spacingMd),
                      itemCount: _store.iStores.length,
                      gridDelegate:
                          SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        mainAxisSpacing: tokens.spacingMd,
                        crossAxisSpacing: tokens.spacingMd,
                      ),
                      itemBuilder: (context, index) {
                        final illust = _store.iStores[index].illusts;
                        if (illust == null) return const SizedBox.shrink();
                        return Card(
                          elevation: 0,
                          color: colorScheme.surfaceContainerLow,
                          clipBehavior: Clip.antiAlias,
                          margin: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(tokens.radiusMd),
                            side: userSetting.isEInkMode
                                ? BorderSide(
                                    color: colorScheme.outlineVariant,
                                    width: 1,
                                  )
                                : BorderSide.none,
                          ),
                          child: InkWell(
                            onTap: () {
                              Leader.push(
                                context,
                                IllustLightingPage(id: illust.id),
                              );
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PixivImage(
                                  illust.imageUrls.medium,
                                  fit: BoxFit.cover,
                                ),
                                Padding(
                                  padding: EdgeInsets.all(tokens.spacingMd),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        illust.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.titleSmall,
                                      ),
                                      SizedBox(height: tokens.spacingXs),
                                      Text(
                                        illust.user.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
                        );
                      },
                    );
                  },
                ),
        );
      }),
    );
  }
}
