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
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/page/novel/component/novel_card.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';

class NovelLightingList extends StatefulWidget {
  final FutureGet futureGet;
  final bool? isNested;

  const NovelLightingList({Key? key, required this.futureGet, this.isNested})
      : super(key: key);

  @override
  _NovelLightingListState createState() => _NovelLightingListState();
}

class _NovelLightingListState extends State<NovelLightingList> {
  late EasyRefreshController _easyRefreshController;
  late NovelLightingStore _store;
  late bool _isNested;

  @override
  void initState() {
    _isNested = widget.isNested ?? false;
    _easyRefreshController = EasyRefreshController(
        controlFinishLoad: true, controlFinishRefresh: true);
    _store = NovelLightingStore(widget.futureGet, _easyRefreshController);
    super.initState();
    if (_isNested) _store.fetch();
  }

  @override
  void didUpdateWidget(NovelLightingList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.futureGet != widget.futureGet) {
      _store.source = widget.futureGet;
      _store.fetch();
    }
  }

  @override
  void dispose() {
    _easyRefreshController.dispose();
    super.dispose();
  }

  Widget _buildSliverBody(BuildContext context) {
    final visibleNovels = _store.novels
        .where((element) =>
            element.novel != null && element.novel!.hateByUser() != true)
        .toList();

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
        (context, index) {
          final novelStore = visibleNovels[index];
          final novel = novelStore.novel!;
          return NovelCard(
            novel: novel,
            novelStore: novelStore,
            showTextLength: true,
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
  Widget build(BuildContext context) {
    return EasyRefresh.builder(
      onLoad: () => _store.next(),
      onRefresh: () => _store.fetch(),
      refreshOnStart: _isNested ? false : true,
      controller: _easyRefreshController,
      header: PixezDefault.header(context),
      childBuilder: (context, physics) {
        return Observer(builder: (context) {
          return CustomScrollView(
            physics: physics,
            slivers: [
              _buildSliverBody(context),
            ],
          );
        });
      },
    );
  }
}
