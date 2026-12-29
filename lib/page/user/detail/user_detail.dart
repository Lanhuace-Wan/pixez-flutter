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

import 'dart:io';

import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/er/external_url_launcher.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:share_plus/share_plus.dart';

class UserDetailPage extends StatefulWidget {
  final UserDetail? userDetail;
  final bool isNewNested;
  final bool? isNovel;

  UserDetailPage(
      {Key? key,
      required this.userDetail,
      this.isNewNested = false,
      this.isNovel})
      : super(key: key);

  @override
  _UserDetailPageState createState() => _UserDetailPageState();
}

class _UserDetailPageState extends State<UserDetailPage> {
  bool _isNovel = false;
  bool _isNewNested = false;

  @override
  void initState() {
    _isNewNested = widget.isNewNested;
    _isNovel = widget.isNovel ?? false;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    var detail = widget.userDetail;
    var profile = widget.userDetail?.profile;
    var public = widget.userDetail?.profile_publicity;
    if (_isNewNested)
      return SafeArea(
        top: false,
        bottom: false,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Builder(builder: (context) {
            return _buildScrollView(context, detail, profile, public);
          }),
        ),
      );
    return _buildScrollView(context, detail, profile, public);
  }

  CustomScrollView _buildScrollView(BuildContext context, UserDetail? detail,
      Profile? profile, Profile_publicity? public) {
    return CustomScrollView(
      key: PageStorageKey<String>("user_detail"),
      slivers: [
        if (_isNewNested)
          SliverOverlapInjector(
            handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Card(
              child: SelectionArea(
                child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: widget.userDetail?.user.comment != null &&
                            widget.userDetail?.user.comment!.isNotEmpty == true
                        ? SelectableHtml(data: widget.userDetail!.user.comment!)
                        : SelectableHtml(
                            data: '~',
                          )),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(I18n.of(context).nickname),
                    subtitle: Text(detail?.user.name ?? ''),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(I18n.of(context).painter_id),
                    subtitle: Text(detail?.user.id.toString() ?? ''),
                    trailing: const Icon(Icons.copy_outlined),
                    onTap: detail == null
                        ? null
                        : () {
                            try {
                              Clipboard.setData(
                                ClipboardData(text: detail.user.id.toString()),
                              );
                              Toaster.showText(
                                I18n.of(context).copied_to_clipboard,
                              );
                            } catch (e) {}
                          },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(I18n.of(context).total_follow_users),
                    subtitle: Text(
                      detail?.profile.total_follow_users.toString() ?? '',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (BuildContext context) {
                            return Scaffold(
                              appBar: AppBar(
                                title: Text(I18n.of(context).followed),
                              ),
                              body: detail == null
                                  ? Container()
                                  : FollowList(
                                      id: detail.user.id,
                                      isNovel: _isNovel,
                                    ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(I18n.of(context).total_mypixiv_users),
                    subtitle: Text(
                      detail?.profile.total_mypixiv_users.toString() ?? '',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (BuildContext context) {
                            return Scaffold(
                              appBar: AppBar(
                                title: Text(
                                  I18n.of(context).total_mypixiv_users,
                                ),
                              ),
                              body: detail == null
                                  ? Container()
                                  : FollowList(
                                      id: detail.user.id,
                                      isFollowMe: true,
                                    ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(I18n.of(context).twitter_account),
                    subtitle: Text(profile?.twitter_account ?? ''),
                    trailing: profile?.twitter_url != null
                        ? const Icon(Icons.open_in_new)
                        : null,
                    onTap: profile?.twitter_url == null
                        ? null
                        : () async {
                            final uri = parseExternalUrl(profile!.twitter_url);
                            if (uri == null) return;
                            try {
                              await launchExternalUri(
                                uri,
                                mode: Platform.isIOS
                                    ? LaunchMode.externalApplication
                                    : LaunchMode.platformDefault,
                              );
                            } catch (e) {
                              SharePlus.instance.share(
                                ShareParams(text: uri.toString()),
                              );
                            }
                          },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(I18n.of(context).gender),
                    subtitle: Text(detail?.profile.gender ?? ''),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: Text(I18n.of(context).job),
                    subtitle: Text(detail?.profile.job ?? ''),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Pawoo'),
                    subtitle: Text(
                      public?.pawoo == true ? I18n.of(context).link : 'none',
                    ),
                    trailing:
                        public?.pawoo == true &&
                            detail?.profile.pawoo_url != null
                        ? const Icon(Icons.open_in_new)
                        : null,
                    onTap:
                        public?.pawoo != true ||
                            detail?.profile.pawoo_url == null
                        ? null
                        : () async {
                            final url = detail!.profile.pawoo_url!;
                            try {
                              await launchExternalUrl(url);
                            } catch (e) {}
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            height: 200,
          ),
        )
      ],
    );
  }
}
