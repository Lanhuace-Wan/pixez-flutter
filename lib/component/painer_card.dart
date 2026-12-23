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
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:pixez/utils/haptic_util.dart';

class PainterCard extends StatefulWidget {
  final UserPreviews user;
  final bool isNovel;

  const PainterCard({super.key, required this.user, this.isNovel = false});

  @override
  State<PainterCard> createState() => _PainterCardState();
}

class _PainterCardState extends State<PainterCard> {
  static const Duration _kPressScaleDuration = Duration(milliseconds: 120);
  static const double _kPressedScale = 0.975;

  late bool isNovel = widget.isNovel;
  late UserPreviews _user = widget.user;
  late String _avatarHeroTag =
      'user_avatar_${widget.user.user.id}_${identityHashCode(this)}';
  bool _pressed = false;

  @override
  void didUpdateWidget(covariant PainterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    isNovel = widget.isNovel;
    if (_user.user.id != widget.user.user.id) {
      _avatarHeroTag =
          'user_avatar_${widget.user.user.id}_${identityHashCode(this)}';
    }
    _user = widget.user;
  }

  bool get _showNovels =>
      (isNovel && _user.novels.isNotEmpty) ||
      (!isNovel && _user.illusts.isEmpty && _user.novels.isNotEmpty);

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() {
      _pressed = value;
    });
  }

  Future<void> _openUserPage(BuildContext context, bool showNovels) async {
    HapticUtil.selectionClick();
    await Leader.pushSharedElement(
      context,
      UsersPage(
        id: _user.user.id,
        userStore: UserStore(_user.user.id, null, _user.user),
        heroTag: _avatarHeroTag,
        initialWorkType: showNovels ? 'novel' : null,
      ),
      rootNavigator: true,
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final bool showNovels = _showNovels;
    final bool disableScale =
        Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context);

    final Widget card = Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.symmetric(
        horizontal: tokens.spacingSm,
        vertical: tokens.spacingXs,
      ),
      shape: Theme.of(context).cardTheme.shape,
      child: InkWell(
        onTapDown: disableScale ? null : (_) => _setPressed(true),
        onTapUp: disableScale ? null : (_) => _setPressed(false),
        onTapCancel: disableScale ? null : () => _setPressed(false),
        onTap: () => _openUserPage(context, showNovels),
        child: Column(
          children: [
            _buildPreviewSlivers(context, showNovels),
            buildPadding(context, showNovels),
          ],
        ),
      ),
    );

    if (disableScale) {
      return card;
    }

    return AnimatedScale(
      scale: _pressed ? _kPressedScale : 1.0,
      duration: _kPressScaleDuration,
      curve: AppMotion.standardDecelerate,
      child: card,
    );
  }

  Widget _buildPreviewSlivers(BuildContext context, bool showNovels) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double? tileWidth =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? (constraints.maxWidth - 4.0) / 3.0
                : null;
        return showNovels
            ? Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0)
                      ColoredBox(
                        color: colorScheme.surface,
                        child: const SizedBox(width: 2),
                      ),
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
                                              height: 1.25,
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
                ],
              )
            : Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0)
                      ColoredBox(
                        color: colorScheme.surface,
                        child: const SizedBox(width: 2),
                      ),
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
                ],
              );
      },
    );
  }

  Widget buildPadding(BuildContext context, bool showNovels) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final bool showAccountHandle =
        _user.user.account.isNotEmpty && _user.user.account != _user.user.name;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spacingMd,
        vertical: tokens.spacingMd,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          PainterAvatar(
            url: _user.user.profileImageUrls.medium,
            id: _user.user.id,
            size: const Size(48, 48),
            heroTag: _avatarHeroTag,
            onTap: () => _openUserPage(context, showNovels),
          ),
          SizedBox(width: tokens.spacingMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _user.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                if (showAccountHandle) ...[
                  const SizedBox(height: 2),
                  Text(
                    '@${_user.user.account}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.2,
                    ),
                  ),
                ],
              ],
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
