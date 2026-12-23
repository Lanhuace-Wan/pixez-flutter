import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/eink_paged_grid.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/network/api_client.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class RecomMangaPage extends StatefulWidget {
  const RecomMangaPage({super.key});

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
    final mediaPadding = MediaQuery.paddingOf(context);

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

        if (userSetting.eInkPagedBrowsing && _store.iStores.isNotEmpty) {
          return EInkPagedFeedView(
            itemCount: _store.iStores.length,
            crossAxisCountBuilder: (w) =>
                AppFoldableSpec.waterfallCrossAxisCount(w, minColumns: 2),
            hasMore: () =>
                _store.nextUrl != null && _store.nextUrl!.isNotEmpty,
            onLoadMore: () => _store.fetchNext(),
            onRefresh: () => _store.fetch(force: true),
            itemBuilder: (context, index, _) => IllustCard(
              store: _store.iStores[index],
              lightingStore: _store,
              iStores: _store.iStores,
            ),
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
                    final double contentWidth =
                        (constraints.maxWidth - mediaPadding.horizontal).clamp(
                          0.0,
                          double.infinity,
                        );
                    final int crossAxisCount =
                        AppFoldableSpec.waterfallCrossAxisCount(
                          contentWidth,
                          minColumns: 2,
                        );
                    return WaterfallFlow.builder(
                      padding: EdgeInsets.fromLTRB(
                        tokens.spacingXs + mediaPadding.left,
                        tokens.spacingXs,
                        tokens.spacingXs + mediaPadding.right,
                        tokens.spacingLg + mediaPadding.bottom,
                      ),
                      itemCount: _store.iStores.length,
                      gridDelegate:
                          SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
                          ),
                      itemBuilder: (context, index) {
                        return IllustCard(
                          store: _store.iStores[index],
                          lightingStore: _store,
                          iStores: _store.iStores,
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
