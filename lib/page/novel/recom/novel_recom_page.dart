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
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/novel/viewer/novel_store.dart';

class NovelRecomPage extends StatefulWidget {
  @override
  _NovelRecomPageState createState() => _NovelRecomPageState();
}

class _NovelRecomPageState extends State<NovelRecomPage>
    with AutomaticKeepAliveClientMixin {
  late NovelLightingStore _store;
  late EasyRefreshController _easyRefreshController;

  @override
  void initState() {
    _easyRefreshController = EasyRefreshController(
        controlFinishLoad: true, controlFinishRefresh: true);
    _store = NovelLightingStore(
        () => apiClient.getNovelRecommended(), _easyRefreshController);
    super.initState();
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    super.dispose();
  }

  Widget _buildFirstRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16.0),
      child: Text(
        I18n.of(context).recommend,
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return EasyRefresh.builder(
      header: PixezDefault.header(context),
      onRefresh: () => _store.fetch(),
      onLoad: () => _store.next(),
      controller: _easyRefreshController,
      callRefreshOverOffset: 10,
      refreshOnStart: true,
      childBuilder: (context, physics) => Observer(builder: (context) {
        final visibleNovels = _store.novels
            .where((element) =>
                element.novel != null && element.novel!.hateByUser() != true)
            .toList();

        return CustomScrollView(
          physics: physics,
          slivers: [
            SliverAppBar(
              titleSpacing: 0.0,
              automaticallyImplyLeading: false,
              title: _buildFirstRow(context),
            ),
            _buildContentSliver(context, visibleNovels),
          ],
        );
      }),
    );
  }

  Widget _buildContentSliver(
    BuildContext context,
    List<NovelStore> visibleNovels,
  ) {
    if (visibleNovels.isEmpty) {
      if (_store.errorMessage != null) {
        return SliverFillRemaining(
          hasScrollBody: false,
          child: AppErrorView(
            rawError: _store.errorMessage,
            onRetry: () => _store.fetch(),
          ),
        );
      }
      if (_store.isLoading || !_store.hasLoaded) {
        return const SliverFillRemaining(
          hasScrollBody: false,
          child: AppLoadingView(),
        );
      }
      final l10n = I18n.of(context);
      return SliverFillRemaining(
        hasScrollBody: false,
        child: AppEmptyView(
          icon: Icons.menu_book_outlined,
          title: l10n.state_empty_title,
          message: l10n.state_empty_message,
          actionLabel: l10n.refresh,
          actionIcon: Icons.refresh_rounded,
          useTonalAction: true,
          onAction: () => _store.fetch(),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (BuildContext context, int index) {
          final novelStore = visibleNovels[index];
          final novel = novelStore.novel!;
          return NovelCard(
            novel: novel,
            novelStore: novelStore,
            showTextLength: true,
            triggerHapticOnTap: true,
            onAuthorTap: () {
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute(
                  builder: (_) => NovelUsersPage(id: novel.user.id),
                ),
              );
            },
          );
        },
        childCount: visibleNovels.length,
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
