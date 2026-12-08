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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/user_detail.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

class UserDetailPage extends StatefulWidget {
  final UserDetail? userDetail;
  final bool isNewNested;
  final bool? isNovel;

  UserDetailPage({
    Key? key,
    required this.userDetail,
    this.isNewNested = false,
    this.isNovel,
  }) : super(key: key);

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
  void didUpdateWidget(covariant UserDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _isNewNested = widget.isNewNested;
    _isNovel = widget.isNovel ?? false;
  }

  Future<void> _copyText(BuildContext context, String value) async {
    if (value.isEmpty) return;
    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (context.mounted) {
        AppFeedback.showMessage(
          I18n.of(context).copied_to_clipboard,
          context: context,
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    var detail = widget.userDetail;
    var profile = widget.userDetail?.profile;
    var public = widget.userDetail?.profile_publicity;
    if (_isNewNested) {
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
    }
    return _buildScrollView(context, detail, profile, public);
  }

  Widget _buildInfoTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onTap,
    VoidCallback? onLongPress,
    Widget? trailing,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      leading: Icon(icon, color: colorScheme.onSurfaceVariant, size: 22),
      title: Text(
        label,
        style: textTheme.labelMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      subtitle: Text(
        value.isEmpty ? '-' : value,
        style: textTheme.bodyLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
      ),
      trailing: trailing,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }

  CustomScrollView _buildScrollView(
    BuildContext context,
    UserDetail? detail,
    Profile? profile,
    Profile_publicity? public,
  ) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    final nickname = detail?.user.name ?? '';
    final painterId = detail?.user.id.toString() ?? '';
    final totalFollows = detail?.profile.total_follow_users.toString() ?? '';
    final totalMyPixiv = detail?.profile.total_mypixiv_users.toString() ?? '';
    final twitterAccount = profile?.twitter_account ?? '';
    final gender = detail?.profile.gender ?? '';
    final job = detail?.profile.job ?? '';
    final hasPawoo = public?.pawoo == true;

    final infoTiles = <Widget>[
      _buildInfoTile(
        context,
        icon: Icons.badge_outlined,
        label: I18n.of(context).nickname,
        value: nickname,
        onTap: nickname.isNotEmpty ? () => _copyText(context, nickname) : null,
        onLongPress:
            nickname.isNotEmpty ? () => _copyText(context, nickname) : null,
        trailing: nickname.isNotEmpty
            ? Icon(
                Icons.copy_outlined,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      _buildInfoTile(
        context,
        icon: Icons.tag,
        label: I18n.of(context).painter_id,
        value: painterId,
        onTap:
            painterId.isNotEmpty ? () => _copyText(context, painterId) : null,
        onLongPress:
            painterId.isNotEmpty ? () => _copyText(context, painterId) : null,
        trailing: painterId.isNotEmpty
            ? Icon(
                Icons.copy_outlined,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      _buildInfoTile(
        context,
        icon: Icons.people_outline,
        label: I18n.of(context).total_follow_users,
        value: totalFollows,
        trailing: Icon(
          Icons.chevron_right,
          color: colorScheme.onSurfaceVariant,
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (BuildContext context) {
                return Scaffold(
                  appBar: AppBar(title: Text(I18n.of(context).followed)),
                  body: detail == null
                      ? const SizedBox.shrink()
                      : FollowList(id: detail.user.id, isNovel: _isNovel),
                );
              },
            ),
          );
        },
      ),
      _buildInfoTile(
        context,
        icon: Icons.group_outlined,
        label: I18n.of(context).total_mypixiv_users,
        value: totalMyPixiv,
        trailing: Icon(
          Icons.chevron_right,
          color: colorScheme.onSurfaceVariant,
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (BuildContext context) {
                return Scaffold(
                  appBar: AppBar(),
                  body: detail == null
                      ? const SizedBox.shrink()
                      : FollowList(
                          id: detail.user.id,
                          isFollowMe: true,
                          isNovel: _isNovel,
                        ),
                );
              },
            ),
          );
        },
      ),
      if (detail != null) ...[
        _buildInfoTile(
          context,
          icon: Icons.image_outlined,
          label: I18n.of(context).illust,
          value: detail.profile.total_illusts.toString(),
        ),
        _buildInfoTile(
          context,
          icon: Icons.auto_stories_outlined,
          label: I18n.of(context).manga,
          value: detail.profile.total_manga.toString(),
        ),
        _buildInfoTile(
          context,
          icon: Icons.menu_book_outlined,
          label: I18n.of(context).novel,
          value: detail.profile.total_novels.toString(),
        ),
      ],
      _buildInfoTile(
        context,
        icon: Icons.alternate_email,
        label: I18n.of(context).twitter_account,
        value: twitterAccount,
        trailing: profile?.twitter_url != null
            ? Icon(
                Icons.open_in_new,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              )
            : null,
        onLongPress: twitterAccount.isNotEmpty
            ? () => _copyText(context, twitterAccount)
            : null,
        onTap: () async {
          final url = profile?.twitter_url;
          if (url != null) {
            try {
              if (Platform.isIOS) {
                await launchUrlString(
                  url,
                  mode: LaunchMode.externalApplication,
                );
              } else {
                await launchUrlString(url);
              }
            } catch (e) {
              SharePlus.instance.share(ShareParams(text: url));
            }
          }
        },
      ),
      _buildInfoTile(
        context,
        icon: Icons.person_outline,
        label: I18n.of(context).gender,
        value: gender,
        onLongPress:
            gender.isNotEmpty ? () => _copyText(context, gender) : null,
      ),
      _buildInfoTile(
        context,
        icon: Icons.work_outline,
        label: I18n.of(context).job,
        value: job,
        onLongPress: job.isNotEmpty ? () => _copyText(context, job) : null,
      ),
      _buildInfoTile(
        context,
        icon: Icons.link,
        label: 'Pawoo',
        value: public?.pawoo != null ? 'Link' : 'none',
        trailing: hasPawoo
            ? Icon(
                Icons.open_in_new,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              )
            : null,
        onTap: () async {
          if (public?.pawoo == null || !public!.pawoo) return;
          var url = detail?.profile.pawoo_url;
          if (url == null) return;
          try {
            await launchUrlString(url);
          } catch (_) {}
        },
      ),
    ];

    return CustomScrollView(
      key: const PageStorageKey<String>("user_detail"),
      slivers: [
        if (_isNewNested)
          SliverOverlapInjector(
            handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
          ),
        SliverToBoxAdapter(
          child: AppReadableContainer(
            maxWidth: 720.0,
            padding: EdgeInsets.fromLTRB(
              tokens.spacingLg,
              tokens.spacingMd,
              tokens.spacingLg,
              tokens.spacingSm,
            ),
            child: Card(
              elevation: 0,
              color: colorScheme.surfaceContainerLow,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: SelectionArea(
                child: Padding(
                  padding: EdgeInsets.all(tokens.spacingMd),
                  child: widget.userDetail?.user.comment != null &&
                          widget.userDetail?.user.comment!.isNotEmpty == true
                      ? SelectableHtml(data: widget.userDetail!.user.comment!)
                      : SelectableHtml(data: '~'),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: AppReadableContainer(
            maxWidth: 720.0,
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingSm,
            ),
            child: Card(
              elevation: 0,
              color: colorScheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < infoTiles.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 56,
                        color: colorScheme.outlineVariant,
                      ),
                    infoTiles[i],
                  ],
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ],
    );
  }
}
