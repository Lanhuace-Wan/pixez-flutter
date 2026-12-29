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
 *
 */

import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/spotlight_card.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/hello/recom/spotlight_store.dart';
import 'package:pixez/utils/adaptive_grid_helper.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class SpotLightPage extends StatefulWidget {
  final SpotlightStore? store;

  const SpotLightPage({super.key, this.store});

  @override
  State<SpotLightPage> createState() => _SpotLightPageState();
}

class _SpotLightPageState extends State<SpotLightPage> {
  late final ScrollController _controller;
  late final EasyRefreshController _refreshController;
  late final SpotlightStore _spotlightStore;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController();
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _spotlightStore = widget.store ?? SpotlightStore(_refreshController);
    if (!_spotlightStore.hasLoaded &&
        _spotlightStore.articles.isEmpty &&
        !_spotlightStore.isLoading) {
      _spotlightStore.fetch();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _refreshController.dispose();
    super.dispose();
  }

  Widget _buildBody(BuildContext context) {
    if (_spotlightStore.articles.isEmpty) {
      if (_spotlightStore.isLoading) {
        return const AppLoadingView();
      }
      if (_spotlightStore.error != null) {
        return AppErrorView(
          rawError: _spotlightStore.error,
          onRetry: () => _spotlightStore.fetch(),
        );
      }
      if (_spotlightStore.hasLoaded) {
        return AppEmptyView(
          title: I18n.of(context).state_empty_title,
          message: I18n.of(context).state_empty_message,
          actionLabel: I18n.of(context).refresh,
          onAction: () => _spotlightStore.fetch(),
        );
      }
      return const AppLoadingView();
    }

    return LayoutBuilder(
      builder: (context, constraints) => EasyRefresh(
        onLoad: () => _spotlightStore.next(),
        onRefresh: () => _spotlightStore.fetch(),
        header: PixezDefault.header(context),
        refreshOnStart: false,
        controller: _refreshController,
        child: WaterfallFlow.builder(
          gridDelegate: AdaptiveGridHelper.buildGridDelegate(
            constraints.maxWidth,
            crossCount: userSetting.crossCount,
            hCrossCount: userSetting.hCrossCount,
            crossAdapt: userSetting.crossAdapt,
            hCrossAdapt: userSetting.hCrossAdapt,
            crossAdapterWidth: userSetting.crossAdapterWidth,
            hCrossAdapterWidth: userSetting.hCrossAdapterWidth,
          ),
          controller: _controller,
          itemBuilder: (BuildContext context, int index) {
            return SpotlightCard(spotlight: _spotlightStore.articles[index]);
          },
          itemCount: _spotlightStore.articles.length,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Observer(builder: (_) {
      return Scaffold(
        appBar: AppBar(
          title: Text(I18n.of(context).spotlight),
          actions: <Widget>[
            PixEzIconButton(
              icon: const Icon(Icons.arrow_upward),
              semanticLabel: I18n.of(context).view_latest,
              onPressed: () {
                if (_controller.hasClients) {
                  _controller.animateTo(
                    0,
                    duration: const Duration(seconds: 1),
                    curve: Curves.ease,
                  );
                }
              },
            ),
          ],
        ),
        body: _buildBody(context),
      );
    });
  }
}
