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

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/padded_text_link.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class UserProfileHeaderSliver extends StatelessWidget {
  final int userId;
  final UserStore userStore;
  final TabController tabController;
  final ScrollController scrollController;
  final bool innerBoxIsScrolled;
  final String? heroTag;
  final bool isNovel;
  final Widget popupMenu;
  final Future<void> Function(String url) onSaveBackground;
  final Future<void> Function() onSaveAvatar;
  final Future<void> Function() onFollowPressed;
  final void Function(bool follow, String restrict) onFollowConfirm;

  const UserProfileHeaderSliver({
    super.key,
    required this.userId,
    required this.userStore,
    required this.tabController,
    required this.scrollController,
    required this.innerBoxIsScrolled,
    required this.popupMenu,
    required this.onSaveBackground,
    required this.onSaveAvatar,
    required this.onFollowPressed,
    required this.onFollowConfirm,
    this.heroTag,
    this.isNovel = false,
  });

  static double _collapseProgress(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    if (settings == null) {
      return 1.0;
    }
    final delta = settings.maxExtent - settings.minExtent;
    if (delta <= 0) {
      return 1.0;
    }
    return ((settings.maxExtent - settings.currentExtent) / delta).clamp(
      0.0,
      1.0,
    );
  }

  static double _titleOpacity(BuildContext context) {
    final progress = _collapseProgress(context);
    return ((progress - 0.65) / 0.35).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final surfaceColor = colorScheme.surface;
    final hasBackground =
        userStore.userDetail?.profile.background_image_url != null;
    final expandedHeight = hasBackground
        ? MediaQuery.of(context).size.width / 2 +
              237 -
              MediaQuery.of(context).padding.top
        : 332.0;

    return SliverOverlapAbsorber(
      handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
      sliver: SliverAppBar(
        pinned: true,
        backgroundColor: surfaceColor,
        surfaceTintColor: colorScheme.surfaceTint,
        forceElevated: innerBoxIsScrolled,
        expandedHeight: expandedHeight,
        leading: _AdaptiveTopBarIconTheme(child: const CommonBackArea()),
        title: _CollapsedProfileTitle(title: userStore.user?.name ?? ''),
        actions: <Widget>[
          _AdaptiveTopBarIconTheme(
            child: Builder(
              builder: (context) {
                return PixEzIconButton(
                  semanticLabel: I18n.of(context).share,
                  icon: const Icon(Icons.share),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    final link = "https://www.pixiv.net/users/$userId";
                    SharePlus.instance.share(
                      ShareParams(text: link, sharePositionOrigin: pos),
                    );
                  },
                );
              },
            ),
          ),
          _AdaptiveTopBarIconTheme(child: popupMenu),
        ],
        flexibleSpace: FlexibleSpaceBar(
          collapseMode: CollapseMode.pin,
          background: Container(
            color: surfaceColor,
            child: Stack(
              children: <Widget>[
                _buildBackground(context),
                _buildTopScrim(context),
                _buildFakeBg(context, surfaceColor),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _buildHeader(context, surfaceColor),
                      Container(
                        color: surfaceColor,
                        child: Column(
                          children: <Widget>[
                            _buildNameFollow(context, surfaceColor),
                            _buildComment(context, surfaceColor),
                            const SizedBox(height: kTextTabBarHeight),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottom: ColoredTabBar(
          surfaceColor,
          TabBar(
            controller: tabController,
            indicatorSize: TabBarIndicatorSize.label,
            onTap: (index) {
              HapticUtil.selectionClick();
              if (tabController.index == index && scrollController.hasClients) {
                scrollController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOut,
                );
              }
            },
            tabs: [
              Tab(text: I18n.of(context).works),
              Tab(text: I18n.of(context).bookmark),
              Tab(text: I18n.of(context).user_page_info_title),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopScrim(BuildContext context) {
    final scrimColor = Theme.of(context).colorScheme.scrim;
    final topPadding = MediaQuery.of(context).padding.top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Container(
          key: const Key('profile_header_top_scrim'),
          height: topPadding + kToolbarHeight + 24,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                scrimColor.withValues(alpha: 0.6),
                scrimColor.withValues(alpha: 0.25),
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFakeBg(BuildContext context, Color surfaceColor) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(height: 55, color: surfaceColor),
          Container(
            color: surfaceColor,
            child: Column(
              children: <Widget>[
                _buildFakeNameFollow(context),
                const SizedBox(height: 60),
                const SizedBox(height: kTextTabBarHeight),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackground(BuildContext context) {
    final backgroundUrl = userStore.userDetail?.profile.background_image_url;
    return SizedBox(
      width: MediaQuery.of(context).size.width,
      height: backgroundUrl != null
          ? MediaQuery.of(context).size.width / 2
          : MediaQuery.of(context).padding.top + 160,
      child: userStore.userDetail != null
          ? backgroundUrl != null
                ? InkWell(
                    onLongPress: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return AlertDialog(
                            title: Text(I18n.of(context).save),
                            content: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: backgroundUrl,
                                fit: BoxFit.cover,
                                cacheManager: pixivCacheManager,
                                httpHeaders: Hoster.header(url: backgroundUrl),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                },
                                child: Text(I18n.of(context).cancel),
                              ),
                              TextButton(
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                  await onSaveBackground(backgroundUrl);
                                },
                                child: Text(I18n.of(context).ok),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    child: CachedNetworkImage(
                      imageUrl: backgroundUrl,
                      fit: BoxFit.fitWidth,
                      cacheManager: pixivCacheManager,
                      httpHeaders: Hoster.header(url: backgroundUrl),
                    ),
                  )
                : Container(color: Theme.of(context).colorScheme.secondary)
          : Container(),
    );
  }

  Widget _buildFakeNameFollow(BuildContext context) {
    return SizedBox(
      width: MediaQuery.of(context).size.width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              userStore.user?.name ?? "",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  userStore.userDetail == null
                      ? ""
                      : '${userStore.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNameFollow(BuildContext context, Color surfaceColor) {
    return Container(
      color: surfaceColor,
      width: MediaQuery.of(context).size.width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            NullHero(
              tag: userStore.user?.name ?? "" + heroTag.toString(),
              child: Text(
                userStore.user?.name ?? "",
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            PaddedTextLink(
              text: userStore.userDetail == null
                  ? ""
                  : '${userStore.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
              style: Theme.of(context).textTheme.bodySmall,
              alignment: Alignment.centerLeft,
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (BuildContext context) {
                      return Scaffold(
                        appBar: AppBar(title: Text(I18n.of(context).followed)),
                        body: FollowList(id: userId, isNovel: isNovel),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComment(BuildContext context, Color surfaceColor) {
    return Container(
      color: surfaceColor,
      width: MediaQuery.of(context).size.width,
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 16.0),
        child: SelectionArea(
          child: SingleChildScrollView(
            child: Text(
              userStore.userDetail == null
                  ? ""
                  : '${userStore.userDetail!.user.comment}',
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color surfaceColor) {
    return Stack(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.only(top: 25),
          alignment: Alignment.bottomCenter,
          child: SizedBox(height: 55.0, child: Container(color: surfaceColor)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: _buildAvatarFollow(context),
        ),
      ],
    );
  }

  Widget _buildAvatarFollow(BuildContext context) {
    return Observer(
      builder: (_) => Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 0.0,
            ),
            child: userStore.user != null
                ? NullHero(
                    tag:
                        userStore.user!.profileImageUrls.medium +
                        heroTag.toString(),
                    child: PainterAvatar(
                      url: userStore.user!.profileImageUrls.medium,
                      size: const Size(80, 80),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) {
                            return AlertDialog(
                              title: Text(I18n.of(context).save_painter_avatar),
                              content: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: CachedNetworkImage(
                                  imageUrl:
                                      userStore.user!.profileImageUrls.medium,
                                  fit: BoxFit.cover,
                                  cacheManager: pixivCacheManager,
                                  httpHeaders: Hoster.header(
                                    url:
                                        userStore.user!.profileImageUrls.medium,
                                  ),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.of(context).pop();
                                  },
                                  child: Text(I18n.of(context).cancel),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    Navigator.of(context).pop();
                                    await onSaveAvatar();
                                  },
                                  child: Text(I18n.of(context).ok),
                                ),
                              ],
                            );
                          },
                        );
                      },
                      id: userStore.user!.id,
                    ),
                  )
                : const SizedBox(width: 80, height: 80),
          ),
          Container(
            child: userStore.userDetail == null
                ? const Padding(
                    padding: EdgeInsets.only(right: 16.0, bottom: 4.0),
                    child: CircularProgressIndicator(),
                  )
                : Padding(
                    padding: const EdgeInsets.only(right: 16.0, bottom: 4.0),
                    child: UserFollowButton(
                      id: userId,
                      followed: userStore.isFollow,
                      onPressed: onFollowPressed,
                      onConfirm: onFollowConfirm,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CollapsedProfileTitle extends StatelessWidget {
  final String title;

  const _CollapsedProfileTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    final opacity = UserProfileHeaderSliver._titleOpacity(context);
    return ChromeVisibilityGate(
      hidden: opacity < 0.5,
      child: Opacity(
        opacity: opacity,
        child: Text(
          title,
          key: const Key('profile_header_collapsed_title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _AdaptiveTopBarIconTheme extends StatelessWidget {
  final Widget child;

  const _AdaptiveTopBarIconTheme({required this.child});

  @override
  Widget build(BuildContext context) {
    final opacity = UserProfileHeaderSliver._titleOpacity(context);
    final colorScheme = Theme.of(context).colorScheme;
    final expandedColor =
        Colors.white; // md3-color-allow: legible icon foreground over top cover scrim
    final iconColor = Color.lerp(expandedColor, colorScheme.onSurface, opacity);
    return IconTheme.merge(
      data: IconThemeData(color: iconColor),
      child: child,
    );
  }
}

class ColoredTabBar extends Container implements PreferredSizeWidget {
  ColoredTabBar(this.color, this.tabBar, {super.key});

  final Color color;
  final TabBar tabBar;

  @override
  Size get preferredSize => tabBar.preferredSize;

  @override
  Widget build(BuildContext context) => Container(color: color, child: tabBar);
}

Future<bool> showBlockUserConfirmDialog(BuildContext context) {
  return showMd3DestructiveConfirmDialog(
    context: context,
    title: '${I18n.of(context).block_user}?',
    confirmLabel: I18n.of(context).ban,
  );
}
