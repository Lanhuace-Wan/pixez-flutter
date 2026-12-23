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

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_page.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/theme/app_tokens.dart';

class NewIllustPage extends StatefulWidget {
  final String restrict;

  const NewIllustPage({Key? key, this.restrict = "all"}) : super(key: key);

  @override
  _NewIllustPageState createState() => _NewIllustPageState();
}

class _NewIllustPageState extends State<NewIllustPage> {
  late ApiForceSource futureGet;
  late StreamSubscription<String> subscription;
  late ScrollController _scrollController;
  int _selectedRestrictIndex = 0;

  @override
  void initState() {
    _scrollController = ScrollController();
    _selectedRestrictIndex = switch (widget.restrict) {
      'public' => 1,
      'private' => 2,
      _ => 0,
    };
    futureGet = ApiForceSource(
      futureGet: (e) => apiClient.getFollowIllusts(widget.restrict, force: e),
      glanceKey: "follow_illust",
    );
    super.initState();
    subscription = topStore.topStream.listen((event) {
      if (event == "301" && _scrollController.hasClients) {
        _scrollController.position.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spacingLg + mediaPadding.left,
            tokens.spacingSm,
            tokens.spacingLg + mediaPadding.right,
            tokens.spacingXs,
          ),
          child: Center(
            child: SortGroup(
              initIndex: _selectedRestrictIndex,
              onChange: (index) {
                final String restrict = switch (index) {
                  1 => 'public',
                  2 => 'private',
                  _ => 'all',
                };
                setState(() {
                  _selectedRestrictIndex = index as int;
                  futureGet = ApiForceSource(
                    futureGet: (e) =>
                        apiClient.getFollowIllusts(restrict, force: e),
                    glanceKey: "follow_illust",
                  );
                });
              },
              children: [
                I18n.of(context).all,
                I18n.of(context).public,
                I18n.of(context).private,
              ],
            ),
          ),
        ),
        Expanded(
          child: LightingList(
            source: futureGet,
            scrollController: _scrollController,
            portal: "new",
          ),
        ),
      ],
    );
  }
}
