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
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';

class NovelUsersPage extends StatefulWidget {
  final int id;
  final UserStore? userStore;
  final String? heroTag;

  const NovelUsersPage({
    super.key,
    required this.id,
    this.userStore,
    this.heroTag,
  });

  @override
  State<NovelUsersPage> createState() => _NovelUsersPageState();
}

class _NovelUsersPageState extends State<NovelUsersPage> {
  @override
  Widget build(BuildContext context) {
    return UsersPage(
      id: widget.id,
      userStore: widget.userStore,
      heroTag: widget.heroTag,
      initialWorkType: 'novel',
    );
  }
}
