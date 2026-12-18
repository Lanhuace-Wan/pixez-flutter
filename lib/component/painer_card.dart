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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_tokens.dart';

class PainterCard extends StatefulWidget {
  final UserPreviews user;
  final bool isNovel;

  const PainterCard({super.key, required this.user, this.isNovel = false});

  @override
  State<PainterCard> createState() => _PainterCardState();
}

class _PainterCardState extends State<PainterCard> {
  late bool isNovel = widget.isNovel;
  late UserPreviews _user = widget.user;

  @override
  void didUpdateWidget(covariant PainterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    isNovel = widget.isNovel;
    _user = widget.user;
  }

  bool get _showNovels =>
      (isNovel && _user.novels.isNotEmpty) ||
      (!isNovel && _user.illusts.isEmpty && _user.novels.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final bool showNovels = _showNovels;

    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.symmetric(
        horizontal: tokens.spacingSm,
        vertical: tokens.spacingXs,
      ),
      shape: Theme.of(context).cardTheme.shape,
      child: InkWell(
        onTap: () async {
          await Leader.push(
            context,
            UsersPage(
              id: _user.user.id,
              userStore: UserStore(_user.user.id, null, _user.user),
              initialWorkType: showNovels ? 'novel' : null,
            ),
            rootNavigator: true,
          );
          if (mounted) {
            setState(() {});
          }
        },
        child: Column(
          children: [
            _buildPreviewSlivers(context, showNovels),
            buildPadding(context, showNovels),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewSlivers(BuildContext context, bool showNovels) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double? tileWidth =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth / 3.0
                : null;
        return showNovels
            ? Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: i < _user.novels.length
                          ? AspectRatio(
                              aspectRatio: 1.0,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  PixivImage(
                                    _user.novels[i].imageUrls.squareMedium,
                                    fit: BoxFit.cover,
                                    cacheWidth: tileWidth,
                                  ),
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          tokens.scrimDark,
                                        ],
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.bottomLeft,
                                    child: Padding(
                                      padding: EdgeInsets.all(tokens.spacingSm),
                                      child: Text(
                                        _user.novels[i].title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: tokens.badgeOnContainer,
                                              fontWeight: FontWeight.w600,
                                            ),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: 1.0,
                              child: ColoredBox(
                                color: colorScheme.surfaceContainer,
                              ),
                            ),
                    ),
                ],
              )
            : Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Expanded(
                      child: i < _user.illusts.length
                          ? AspectRatio(
                              aspectRatio: 1.0,
                              child: Observer(
                                builder: (_) {
                                  final illust = _user.illusts[i];
                                  if (illust.hIsNotAllow()) {
                                    return Image.asset(
                                      Constants.no_h,
                                      fit: BoxFit.cover,
                                    );
                                  }
                                  return PixivImage(
                                    illust.imageUrls.squareMedium,
                                    fit: BoxFit.cover,
                                    cacheWidth: tileWidth,
                                  );
                                },
                              ),
                            )
                          : AspectRatio(
                              aspectRatio: 1.0,
                              child: ColoredBox(
                                color: colorScheme.surfaceContainer,
                              ),
                            ),
                    ),
                ],
              );
      },
    );
  }

  Widget buildPadding(BuildContext context, bool showNovels) {
    final theme = Theme.of(context);
    final tokens = AppTokens.of(context);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spacingMd,
        vertical: tokens.spacingSm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Hero(
            tag: _user.user.profileImageUrls.medium + hashCode.toString(),
            child: PainterAvatar(
              url: _user.user.profileImageUrls.medium,
              id: _user.user.id,
              onTap: () {
                Leader.push(
                  context,
                  UsersPage(
                    id: _user.user.id,
                    userStore: UserStore(_user.user.id, null, _user.user),
                    heroTag: hashCode.toString(),
                    initialWorkType: showNovels ? 'novel' : null,
                  ),
                  rootNavigator: true,
                );
              },
            ),
          ),
          SizedBox(width: tokens.spacingMd),
          Expanded(
            child: Text(
              _user.user.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (_user.user.isFollowed != null) ...[
            SizedBox(width: tokens.spacingSm),
            UserFollowButton(
              id: _user.user.id,
              followed: _user.user.isFollowed!,
              onPressed: () async {
                try {
                  if (_user.user.isFollowed!) {
                    await apiClient.postUnFollowUser(_user.user.id);
                    if (mounted) {
                      setState(() {
                        _user.user.isFollowed = false;
                      });
                    }
                  } else {
                    await apiClient.postFollowUser(_user.user.id, 'public');
                    if (mounted) {
                      setState(() {
                        _user.user.isFollowed = true;
                      });
                    }
                  }
                } catch (_) {}
              },
              onConfirm: (follow, restrict) async {
                try {
                  if (follow) {
                    await apiClient.postFollowUser(_user.user.id, restrict);
                  } else {
                    await apiClient.postUnFollowUser(_user.user.id);
                  }
                  if (mounted) {
                    setState(() {
                      _user.user.isFollowed = follow;
                    });
                  }
                } catch (e) {
                  debugPrint('$e');
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
