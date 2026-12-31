import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/illust_card.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/utils/adaptive_grid_helper.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class RecomMangaPage extends StatefulWidget {
  const RecomMangaPage({Key? key}) : super(key: key);

  @override
  State<RecomMangaPage> createState() => _RecomMangaPageState();
}

class _RecomMangaPageState extends State<RecomMangaPage> {
  late EasyRefreshController controller;
  late LightingStore _store;

  @override
  void initState() {
    controller = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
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
    _store.easyRefreshController = null;
    controller.dispose();
    super.dispose();
  }

  Widget _buildBody(BuildContext context) {
    if (_store.iStores.isEmpty) {
      if (_store.errorMessage?.isNotEmpty == true) {
        return AppErrorView(
          rawError: _store.errorMessage,
          technicalDetails: AppErrorFormatter.formatTechnicalDetails(
            context,
            _store.errorMessage,
          ),
          onRetry: () => _store.fetch(force: true),
        );
      }
      if (_store.refreshing) {
        return const AppLoadingView();
      }
      return AppEmptyView(
        title: I18n.of(context).state_empty_title,
        message: I18n.of(context).state_empty_message,
        actionLabel: I18n.of(context).refresh,
        actionIcon: Icons.refresh_rounded,
        useTonalAction: true,
        onAction: () => _store.fetch(force: true),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) => EasyRefresh(
        controller: controller,
        header: PixezDefault.header(context),
        footer: PixezDefault.footer(context),
        onLoad: () => _store.fetchNext(),
        onRefresh: () => _store.fetch(force: true),
        child: WaterfallFlow.builder(
          padding: const EdgeInsets.all(5.0),
          gridDelegate: AdaptiveGridHelper.buildGridDelegate(
            constraints.maxWidth,
            crossCount: userSetting.crossCount,
            hCrossCount: userSetting.hCrossCount,
            crossAdapt: userSetting.crossAdapt,
            hCrossAdapt: userSetting.hCrossAdapt,
            crossAdapterWidth: userSetting.crossAdapterWidth,
            hCrossAdapterWidth: userSetting.hCrossAdapterWidth,
          ),
          itemBuilder: (context, index) {
            return IllustCard(
              lightingStore: _store,
              store: _store.iStores[index],
              iStores: _store.iStores,
            );
          },
          itemCount: _store.iStores.length,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).manga),
      ),
      body: Observer(builder: (context) => _buildBody(context)),
    );
  }
}
