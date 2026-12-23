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
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/painter/painter_list.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/works/works_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

/*
🎵 Lyn-The Whims of Fate🎵
flutter目前3.x以上是支持处理多tab的nestedscrollview的，不需要extended lib，当然extended lib确实比较方便，但是6.0。0存在手势打断的问题
如果正在求证是否内置的NestedScrollView就能够满足User profile布局，答案是可以的
可以参见flutter create --sample=widgets.NestedScrollView.1 mysample，你需要把多个tab的列表状态提升到这个User Page上，然后用PageStoreKey记住位置
*/
class UsersPage extends StatefulWidget {
  final int id;
  final UserStore? userStore;
  final String? heroTag;
  final String? initialWorkType;

  const UsersPage({
    Key? key,
    required this.id,
    this.userStore,
    this.heroTag,
    this.initialWorkType,
  }) : super(key: key);

  @override
  _UsersPageState createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> with TickerProviderStateMixin {
  late UserStore userStore;
  late TabController _tabController;
  late ScrollController _scrollController;
  bool backToTopVisible = false;

  late LightingStore _workStore;
  late LightingStore _bookmarkStore;
  late NovelLightingStore _novelWorkStore;
  late NovelLightingStore _novelBookmarkStore;

  String _userWorkType = 'illust';
  bool _hasAutoPickedWorkType = false;

  String restrict = 'public';

  @override
  void initState() {
    _userWorkType = widget.initialWorkType ?? 'illust';
    if (widget.initialWorkType != null) {
      _hasAutoPickedWorkType = true;
    }
    userStore = widget.userStore ?? UserStore(widget.id, null, null);
    if (!_hasAutoPickedWorkType && userStore.userDetail != null) {
      _hasAutoPickedWorkType = true;
      final profile = userStore.userDetail!.profile;
      if (profile.total_illusts == 0 &&
          profile.total_manga == 0 &&
          profile.total_novels > 0) {
        _userWorkType = 'novel';
      } else if (profile.total_illusts == 0 && profile.total_manga > 0) {
        _userWorkType = 'manga';
      }
    }
    _workStore = LightingStore(
      ApiForceSource(
        futureGet: (bool e) => apiClient.getUserIllusts(
          widget.id,
          _userWorkType == 'manga' ? 'manga' : 'illust',
        ),
      ),
    );
    _bookmarkStore = LightingStore(
      ApiForceSource(
        futureGet: (e) =>
            apiClient.getBookmarksIllust(widget.id, restrict, null),
      ),
    );
    _novelWorkStore = NovelLightingStore(
      () => apiClient.getUserNovels(widget.id),
      EasyRefreshController(
        controlFinishLoad: true,
        controlFinishRefresh: true,
      ),
    );
    _novelBookmarkStore = NovelLightingStore(
      () => apiClient.getUserBookmarkNovel(widget.id, 'public'),
      EasyRefreshController(
        controlFinishLoad: true,
        controlFinishRefresh: true,
      ),
    );
    _tabController = TabController(length: 3, vsync: this);
    _scrollController = ScrollController();
    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        if (_scrollController.offset > 100) {
          if (!backToTopVisible) {
            setState(() {
              backToTopVisible = true;
            });
          }
        } else {
          if (backToTopVisible) {
            setState(() {
              backToTopVisible = false;
            });
          }
        }
      }
    });
    super.initState();
    userStore.firstFetch();
    _fetchBanUserIds();
  }

  Future<void> _fetchBanUserIds() async {
    try {
      await muteStore.fetchBanUserIds();
    } catch (_) {}
  }

  @override
  void dispose() {
    _novelWorkStore.controller.dispose();
    _novelBookmarkStore.controller.dispose();
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        if (muteStore.banUserIds.isNotEmpty) {
          if (muteStore.banUserIds
              .map((element) => int.tryParse(element.userId ?? ''))
              .contains(widget.id)) {
            return Scaffold(
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0.0,
              ),
              extendBodyBehindAppBar: true,
              extendBody: true,
              body: SafeArea(
                top: false,
                child: AppEmptyState(
                  icon: Icons.block_outlined,
                  title: I18n.of(context).block_user,
                  subtitle: '${widget.id}',
                  action: FilledButton.tonal(
                    onPressed: () {
                      Leader.push(context, ShieldPage());
                    },
                    child: Text(I18n.of(context).shielding_settings),
                  ),
                ),
              ),
            );
          }
        }

        if (userStore.errorMessage != null && userStore.user == null) {
          if (userStore.errorMessage!.contains("404")) {
            return Scaffold(
              appBar: AppBar(),
              body: const SafeArea(
                top: false,
                child: AppEmptyState(
                  icon: Icons.person_off_outlined,
                  title: '404 not found',
                ),
              ),
            );
          }
          return Scaffold(
            appBar: AppBar(),
            body: SafeArea(
              top: false,
              child: AppErrorState(
                message: userStore.errorMessage,
                retryLabel: I18n.of(context).refresh,
                onRetry: () {
                  userStore.errorMessage = null;
                  userStore.firstFetch();
                },
              ),
            ),
          );
        }
        final detail = userStore.userDetail;
        if (!_hasAutoPickedWorkType && detail != null) {
          _hasAutoPickedWorkType = true;
          final profile = detail.profile;
          String? picked;
          if (profile.total_illusts == 0 &&
              profile.total_manga == 0 &&
              profile.total_novels > 0) {
            picked = 'novel';
          } else if (profile.total_illusts == 0 && profile.total_manga > 0) {
            picked = 'manga';
          }
          if (picked != null && picked != _userWorkType) {
            _userWorkType = picked;
          }
        }
        return _buildBody(context);
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    final bool isInitialLoading = userStore.user == null;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      child: Scaffold(
        body: NestedScrollView(
          controller: _scrollController,
          body: isInitialLoading
              ? SafeArea(
                  top: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: colorScheme.primary,
                    ),
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    WorksPage(
                      id: widget.id,
                      store: _workStore,
                      novelStore: _novelWorkStore,
                      portal: "Work",
                      workType: _userWorkType,
                      onWorkTypeChange: (String newType) {
                        _hasAutoPickedWorkType = true;
                        setState(() {
                          _userWorkType = newType;
                        });
                      },
                    ),
                    BookMarkNestedPage(
                      id: widget.id,
                      store: _bookmarkStore,
                      novelStore: _novelBookmarkStore,
                      portal: "Book",
                    ),
                    UserDetailPage(
                      key: PageStorageKey('Tab2'),
                      userDetail: userStore.userDetail,
                      isNewNested: true,
                      isNovel: _userWorkType == 'novel',
                    ),
                  ],
                ),
          headerSliverBuilder:
              (BuildContext context, bool? innerBoxIsScrolled) {
                return _HeaderSlivers(innerBoxIsScrolled, context);
              },
        ),
      ),
    );
  }

  ({double bannerHeight, double commentHeight, double expandedHeight})
  _resolveHeaderMetrics(BuildContext context) {
    final MediaQueryData? mq = MediaQuery.maybeOf(context);
    final Size viewportSize = mq?.size ?? const Size(360.0, 800.0);
    final double topPadding = mq?.padding.top ?? 0.0;
    final bool assumeBanner =
        userStore.userDetail == null ||
        userStore.userDetail!.profile.background_image_url != null;
    final bool isShortViewport = viewportSize.height < 540.0;
    final double commentHeight = isShortViewport ? 42.0 : 58.0;
    final double infoSectionHeight = 55.0 + 58.0 + commentHeight + 48.0;
    final double minBannerHeight = topPadding + 88.0;
    final double maxBannerFromViewport = math.max(
      minBannerHeight,
      math.min(220.0, viewportSize.height * 0.65 - infoSectionHeight),
    );
    final double targetBannerHeight = assumeBanner
        ? (viewportSize.width * 0.42).clamp(minBannerHeight, 220.0)
        : (topPadding + 132.0);
    final double bannerHeight = targetBannerHeight.clamp(
      minBannerHeight,
      maxBannerFromViewport,
    );
    final double minExpandedForAvatar =
        kToolbarHeight + 80.0 + 56.0 + commentHeight + 48.0;
    final double expandedHeight = math.max(
      math.max(topPadding + kToolbarHeight, minExpandedForAvatar),
      bannerHeight + infoSectionHeight - topPadding,
    );
    return (
      bannerHeight: bannerHeight,
      commentHeight: commentHeight,
      expandedHeight: expandedHeight,
    );
  }

  Widget _buildTopBarActionBackdrop(
    BuildContext context, {
    required Widget child,
    required bool showBackdrop,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final isEInk = userSetting.isEInkMode;
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showBackdrop)
            IgnorePointer(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.surface.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                  border: isEInk
                      ? Border.all(color: colorScheme.outline, width: 1)
                      : null,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }

  List<Widget> _HeaderSlivers(bool? innerBoxIsScrolled, BuildContext context) {
    final metrics = _resolveHeaderMetrics(context);
    final showTopBarBackdrop = !backToTopVisible;
    return [
      SliverOverlapAbsorber(
        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        sliver: SliverAppBar(
          pinned: true,
          elevation: 0.0,
          forceElevated: innerBoxIsScrolled ?? false,
          expandedHeight: metrics.expandedHeight,
          leading: _buildTopBarActionBackdrop(
            context,
            showBackdrop: showTopBarBackdrop,
            child: CommonBackArea(),
          ),
          actions: <Widget>[
            Builder(
              builder: (context) {
                return _buildTopBarActionBackdrop(
                  context,
                  showBackdrop: showTopBarBackdrop,
                  child: IconButton(
                    icon: Icon(Icons.share),
                    onPressed: () {
                      final box = context.findRenderObject() as RenderBox?;
                      final pos = box != null
                          ? box.localToGlobal(Offset.zero) & box.size
                          : null;
                      final link = "https://www.pixiv.net/users/${widget.id}";
                      SharePlus.instance.share(
                        ShareParams(text: link, sharePositionOrigin: pos),
                      );
                    },
                  ),
                );
              },
            ),
            _buildTopBarActionBackdrop(
              context,
              showBackdrop: showTopBarBackdrop,
              child: _buildPopMenu(context),
            ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.pin,
            background: Container(
              color: Theme.of(context).colorScheme.surface,
              child: Stack(
                children: <Widget>[
                  _buildBackground(context, metrics.bannerHeight),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: const Key('users_top_appbar_scrim'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Theme.of(
                                context,
                              ).colorScheme.surface.withValues(alpha: 0.65),
                              Theme.of(
                                context,
                              ).colorScheme.surface.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                        child: SizedBox(
                          height:
                              MediaQuery.paddingOf(context).top +
                              kToolbarHeight +
                              16,
                        ),
                      ),
                    ),
                  ),
                  _buildFakeBg(context, metrics.commentHeight),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildHeader(context),
                          Container(
                            width: double.infinity,
                            color: Theme.of(context).colorScheme.surface,
                            child: Column(
                              children: <Widget>[
                                _buildNameFollow(context),
                                _buildComment(context, metrics.commentHeight),
                                const Tab(text: " "),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottom: ColoredTabBar(
            Theme.of(context).colorScheme.surface,
            TabBar(
              controller: _tabController,
              dividerColor: Theme.of(context).colorScheme.outlineVariant,
              onTap: (index) {
                HapticUtil.selectionClick();
                if (_tabController.index == index &&
                    _scrollController.hasClients) {
                  final duration = AppMotion.resolve(
                    context,
                    AppMotion.medium2,
                  );
                  if (duration == Duration.zero) {
                    _scrollController.jumpTo(0);
                  } else {
                    _scrollController.animateTo(
                      0,
                      duration: duration,
                      curve: AppMotion.emphasizedDecelerate,
                    );
                  }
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
      ),
      // SliverPersistentHeader(
      //   delegate: StickyTabBarDelegate(
      //       child: TabBar(
      //     controller: _tabController,
      //     indicator: MD2Indicator(
      //         indicatorHeight: 3,
      //         indicatorColor: Theme.of(context).colorScheme.primary,
      //         indicatorSize: MD2IndicatorSize.normal),
      //     onTap: (index) {
      //       setState(() {
      //         _tabIndex = index;
      //       });
      //     },
      //     labelColor: Theme.of(context).textTheme.bodyText1!.color,
      //     indicatorSize: TabBarIndicatorSize.label,
      //     tabs: [
      //       GestureDetector(
      //         onDoubleTap: () {
      //           if (_tabIndex == 0) _scrollController.position.jumpTo(0);
      //         },
      //         child: Tab(
      //           text: I18n.of(context).works,
      //         ),
      //       ),
      //       GestureDetector(
      //         onDoubleTap: () {
      //           if (_tabIndex == 1) _scrollController.position.jumpTo(0);
      //         },
      //         child: Tab(
      //           text: I18n.of(context).bookmark,
      //         ),
      //       ),
      //       GestureDetector(
      //         onDoubleTap: () {
      //           if (_tabIndex == 2) _scrollController.position.jumpTo(0);
      //         },
      //         child: Tab(
      //           text: I18n.of(context).detail,
      //         ),
      //       ),
      //     ],
      //   )),
      //   pinned: true,
      // ),
    ];
  }

  // 防止真机上外部 Column 子元素间出现像素缝隙，使用 surface 底色无缝拼接
  Widget _buildFakeBg(BuildContext context, double commentHeight) {
    final surface = Theme.of(context).colorScheme.surface;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(height: 55, color: surface),
          Container(
            color: surface,
            child: Column(
              children: <Widget>[
                _buildFakeNameFollow(context),
                SizedBox(height: commentHeight),
                const Tab(text: " "),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackground(BuildContext context, double bannerHeight) {
    return SizedBox(
      width: double.infinity,
      height: bannerHeight,
      child: userStore.userDetail != null
          ? userStore.userDetail!.profile.background_image_url != null
                ? InkWell(
                    onLongPress: () {
                      showDialog(
                        context: context,
                        anchorPoint: AppFoldableSpec.of(
                          context,
                        ).dialogAnchorPoint,
                        builder: (context) {
                          return AlertDialog(
                            title: Text(I18n.of(context).save),
                            content: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: userStore
                                    .userDetail!
                                    .profile
                                    .background_image_url!,
                                fit: BoxFit.cover,
                                cacheManager: pixivCacheManager,
                                httpHeaders: Hoster.header(
                                  url: userStore
                                      .userDetail!
                                      .profile
                                      .background_image_url,
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                },
                                child: Text(I18n.of(context).cancel),
                              ),
                              TextButton(
                                onPressed: () async {
                                  Navigator.of(context).pop();
                                  await _saveUserBg(
                                    userStore
                                        .userDetail!
                                        .profile
                                        .background_image_url!,
                                  );
                                },
                                child: Text(I18n.of(context).ok),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    child: CachedNetworkImage(
                      imageUrl:
                          userStore.userDetail!.profile.background_image_url!,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      cacheManager: pixivCacheManager,
                      httpHeaders: Hoster.header(
                        url: userStore.userDetail!.profile.background_image_url,
                      ),
                    ),
                  )
                : Container(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  )
          : Container(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
    );
  }

  PopupMenuButton<int> _buildPopMenu(BuildContext context) {
    return PopupMenuButton<int>(
      onSelected: (index) async {
        switch (index) {
          case 0:
            userStore.follow(needPrivate: true);
            break;
          case 1:
            {
              final result = await showDialog(
                context: context,
                anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
                builder: (context) {
                  return AlertDialog(
                    title: Text('${I18n.of(context).block_user}?'),
                    actions: <Widget>[
                      TextButton(
                        child: Text(I18n.of(context).cancel),
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                      ),
                      FilledButton.tonal(
                        child: Text(I18n.of(context).ok),
                        onPressed: () {
                          Navigator.of(context).pop("OK");
                        },
                      ),
                    ],
                  );
                },
              );
              if (result == "OK") {
                await muteStore.insertBanUserId(
                  widget.id.toString(),
                  userStore.userDetail!.user.name,
                );
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              }
            }
            break;
          case 2:
            {
              Clipboard.setData(
                ClipboardData(
                  text:
                      'painter:${userStore.userDetail?.user.name ?? ''}\npid:${widget.id}',
                ),
              );
              AppFeedback.showMessage(
                I18n.of(context).copied_to_clipboard,
                context: context,
              );
              break;
            }
          case 3:
            {
              Reporter.show(
                context,
                () async => await muteStore.insertBanUserId(
                  widget.id.toString(),
                  userStore.userDetail!.user.name,
                ),
              );
              break;
            }
          case 4:
            _tabController.animateTo(0);
            _hasAutoPickedWorkType = true;
            if (_userWorkType != 'novel') {
              setState(() {
                _userWorkType = 'novel';
              });
            }
            break;
          case 5:
            Leader.push(
              context,
              Scaffold(
                appBar: AppBar(title: Text(I18n.of(context).related_users)),
                body: PainterList(
                  futureGet: () => apiClient.getUserRelated(widget.id),
                ),
              ),
            );
          default:
        }
      },
      itemBuilder: (context) {
        return [
          if (!userStore.isFollow)
            PopupMenuItem<int>(
              value: 0,
              child: Text(I18n.of(context).quietly_follow),
            ),
          PopupMenuItem<int>(
            value: 1,
            child: Text(I18n.of(context).block_user),
          ),
          PopupMenuItem<int>(
            value: 2,
            child: Text(I18n.of(context).copymessage),
          ),
          PopupMenuItem<int>(value: 3, child: Text(I18n.of(context).report)),
          PopupMenuItem<int>(
            value: 4,
            child: Text(I18n.of(context).novel_page),
          ),
          PopupMenuItem<int>(
            value: 5,
            child: Text(I18n.of(context).related_users),
          ),
        ];
      },
    );
  }

  String? _resolveAvatarHeroTag() {
    final raw = widget.heroTag;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('user_avatar_')) return raw;
    final medium = userStore.user?.profileImageUrls.medium;
    if (medium == null) return raw;
    return '$medium$raw';
  }

  String? _resolveNameHeroTag() {
    final raw = widget.heroTag;
    final name = userStore.user?.name;
    if (raw == null ||
        raw.isEmpty ||
        raw.startsWith('user_avatar_') ||
        name == null ||
        name.isEmpty) {
      return null;
    }
    return '$name$raw';
  }

  void _jumpToWorkType(String targetType) {
    HapticUtil.selectionClick();
    _hasAutoPickedWorkType = true;
    if (_tabController.index != 0) {
      _tabController.animateTo(0);
    }
    if (_userWorkType != targetType) {
      setState(() {
        _userWorkType = targetType;
      });
    }
  }

  void _showFullBioSheet(BuildContext context, String rawComment) {
    if (rawComment.trim().isEmpty) return;
    HapticUtil.selectionClick();
    final tokens = AppTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    showAppModalSheet<void>(
      context: context,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spacingLg,
            0,
            tokens.spacingLg,
            tokens.spacingXl,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userStore.user?.name ?? '',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: tokens.spacingMd),
                SelectionArea(child: SelectableHtml(data: rawComment)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatPill(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);
    final isEInk = userSetting.isEInkMode;
    final bg = active
        ? colorScheme.secondaryContainer
        : colorScheme.surfaceContainerLow;
    final fg = active
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurfaceVariant;

    return InkWell(
      borderRadius: BorderRadius.circular(tokens.radiusFull),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(tokens.radiusFull),
          border: isEInk
              ? Border.all(color: colorScheme.outline)
              : (active
                    ? null
                    : Border.all(
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.45,
                        ),
                      )),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFakeNameFollow(BuildContext context) {
    return const SizedBox(width: double.infinity, height: 58.0);
  }

  Widget _buildNameFollow(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);
    final profile = userStore.userDetail?.profile;

    return Container(
      color: colorScheme.surface,
      width: double.infinity,
      height: 58.0,
      child: AppReadableContainer(
        maxWidth: 720,
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: [
                Flexible(
                  child: NullHero(
                    tag: _resolveNameHeroTag(),
                    child: Text(
                      userStore.user?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: tokens.spacingSm),
                InkWell(
                  borderRadius: BorderRadius.circular(tokens.radiusFull),
                  onTap: () {
                    HapticUtil.light();
                    Clipboard.setData(ClipboardData(text: '${widget.id}'));
                    AppFeedback.showMessage(
                      l10n.copied_to_clipboard,
                      context: context,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(tokens.radiusFull),
                    ),
                    child: Text(
                      'ID ${widget.id}',
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            if (profile != null)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildStatPill(
                      context,
                      icon: Icons.people_outline,
                      label: '${profile.total_follow_users} ${l10n.follow}',
                      onTap: () {
                        HapticUtil.selectionClick();
                        Leader.push(
                          context,
                          Scaffold(
                            appBar: AppBar(title: Text(l10n.followed)),
                            body: FollowList(
                              id: widget.id,
                              isNovel: _userWorkType == 'novel',
                            ),
                          ),
                        );
                      },
                    ),
                    if (profile.total_illusts > 0) ...[
                      const SizedBox(width: 6),
                      _buildStatPill(
                        context,
                        icon: Icons.image_outlined,
                        label: '${l10n.illust} ${profile.total_illusts}',
                        active:
                            _tabController.index == 0 &&
                            _userWorkType == 'illust',
                        onTap: () => _jumpToWorkType('illust'),
                      ),
                    ],
                    if (profile.total_manga > 0) ...[
                      const SizedBox(width: 6),
                      _buildStatPill(
                        context,
                        icon: Icons.collections_bookmark_outlined,
                        label: '${l10n.manga} ${profile.total_manga}',
                        active:
                            _tabController.index == 0 &&
                            _userWorkType == 'manga',
                        onTap: () => _jumpToWorkType('manga'),
                      ),
                    ],
                    if (profile.total_novels > 0) ...[
                      const SizedBox(width: 6),
                      _buildStatPill(
                        context,
                        icon: Icons.menu_book_outlined,
                        label: '${l10n.novel} ${profile.total_novels}',
                        active:
                            _tabController.index == 0 &&
                            _userWorkType == 'novel',
                        onTap: () => _jumpToWorkType('novel'),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildComment(BuildContext context, double commentHeight) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);
    final rawComment = userStore.userDetail?.user.comment ?? '';
    final hasBio = rawComment.trim().isNotEmpty;
    final isShort = commentHeight < 48.0;

    return Container(
      color: colorScheme.surface,
      width: double.infinity,
      height: commentHeight,
      child: AppReadableContainer(
        maxWidth: 720,
        padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 16.0),
        child: hasBio
            ? Material(
                color: colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(tokens.radiusMd),
                  side: userSetting.isEInkMode
                      ? BorderSide(color: colorScheme.outline)
                      : BorderSide.none,
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _showFullBioSheet(context, rawComment),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                      vertical: 4.0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            rawComment.replaceAll('\n', ' ').trim(),
                            maxLines: isShort ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              height: 1.25,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.unfold_more_rounded,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  (userStore.user?.account ?? '').isNotEmpty
                      ? '@${userStore.user!.account}'
                      : '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    Widget w = _buildAvatarFollow(context);
    return Stack(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.only(top: 25),
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 55.0,
            child: Container(color: Theme.of(context).colorScheme.surface),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: AppReadableContainer(maxWidth: 720, child: w),
        ),
      ],
    );
  }

  Widget _buildAvatarFollow(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Observer(
      builder: (_) {
        final user = userStore.user;
        final Widget avatarContent = DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: colorScheme.surface,
              width: 2.5,
            ),
          ),
          child: user == null
              ? Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colorScheme.surfaceContainerHigh,
                  ),
                )
              : PainterAvatar(
                  url: user.profileImageUrls.medium,
                  size: const Size(80, 80),
                  onTap: () {
                    showDialog(
                      context: context,
                      anchorPoint: AppFoldableSpec.of(
                        context,
                      ).dialogAnchorPoint,
                      builder: (context) {
                        return AlertDialog(
                          title: Text(I18n.of(context).save_painter_avatar),
                          content: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: user.profileImageUrls.medium,
                              fit: BoxFit.cover,
                              cacheManager: pixivCacheManager,
                              httpHeaders: Hoster.header(
                                url: user.profileImageUrls.medium,
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () async {
                                Navigator.of(context).pop();
                              },
                              child: Text(I18n.of(context).cancel),
                            ),
                            TextButton(
                              onPressed: () async {
                                Navigator.of(context).pop();
                                await _saveUserC();
                              },
                              child: Text(I18n.of(context).ok),
                            ),
                          ],
                        );
                      },
                    );
                  },
                  id: user.id,
                ),
        );

        return Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 0.0,
              ),
              child: Md3SharedElement(
                tag: _resolveAvatarHeroTag(),
                closedRadius: 40.0,
                openRadius: 40.0,
                child: avatarContent,
              ),
            ),
            Container(
              child: user == null
                  ? const SizedBox(width: 80, height: 36)
                  : userStore.userDetail == null
                      ? Padding(
                          padding: const EdgeInsets.only(
                            right: 16.0,
                            bottom: 4.0,
                          ),
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: colorScheme.secondary,
                            ),
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(
                            right: 16.0,
                            bottom: 4.0,
                          ),
                          child: UserFollowButton(
                            id: widget.id,
                            followed: userStore.isFollow,
                            onPressed: () async {
                              await userStore.follow(needPrivate: false);
                            },
                            onConfirm: (follow, restrict) {
                              userStore.followWithRestrict(follow, restrict);
                            },
                          ),
                        ),
            ),
          ],
        );
      },
    );
  }

  _saveUserBg(String url) async {
    try {
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      final result = await pixivCacheManager!.downloadFile(
        sourceUrl,
        authHeaders: {'referer': 'https://app-api.pixiv.net/'},
      );
      final bytes = await result.file.readAsBytes();
      await DocumentPlugin.save(bytes, "${widget.id}_bg.jpg");
      AppFeedback.showMessage(
        I18n.ofContext().saved,
        context: mounted ? context : null,
      );
    } catch (e) {
      print(e);
    }
  }

  Future _saveUserC() async {
    var url = userStore.userDetail!.user.profileImageUrls.medium;
    String meme = url.split(".").last;
    if (meme.isEmpty) meme = "jpg";
    var replaceAll = userStore.userDetail!.user.name
        .replaceAll("/", "")
        .replaceAll("\\", "")
        .replaceAll(":", "")
        .replaceAll("*", "")
        .replaceAll("?", "")
        .replaceAll(">", "")
        .replaceAll("|", "")
        .replaceAll("<", "");
    String fileName = "${replaceAll}_${userStore.userDetail!.user.id}.${meme}";
    try {
      String tempFile = (await getTemporaryDirectory()).path + "/$fileName";
      final dio = Dio(BaseOptions(headers: Hoster.header(url: url)));
      if (userSetting.networkMode.usesCompatibleConnection) {
        dio.httpClientAdapter = await ApiClient.createCompatibleClient();
      }
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      await dio.download(sourceUrl, tempFile, deleteOnError: true);
      File file = File(tempFile);
      if (file.existsSync()) {
        await saveStore.saveToGallery(
          file.readAsBytesSync(),
          Illusts(
            user: User(
              id: userStore.userDetail!.user.id,
              name: replaceAll,
              profileImageUrls: userStore.userDetail!.user.profileImageUrls,
              isFollowed: userStore.userDetail!.user.isFollowed,
              account: userStore.userDetail!.user.account,
              comment: userStore.userDetail!.user.comment,
            ),
            metaPages: [],
            type: '',
            width: 0,
            series: null,
            totalComments: 0,
            totalBookmarks: 0,
            visible: false,
            isMuted: false,
            sanityLevel: 0,
            tags: [],
            caption: '',
            pageCount: 0,
            metaSinglePage: MetaSinglePage(originalImageUrl: ''),
            tools: [],
            height: 0,
            restrict: 0,
            createDate: '',
            id: 0,
            xRestrict: 0,
            imageUrls: ImageUrls(squareMedium: '', medium: '', large: ''),
            title: '',
            isBookmarked: false,
            totalView: 0,
            illustAIType: 1,
          ),
          fileName,
        );
        AppFeedback.showMessage(
          I18n.ofContext().complete,
          context: mounted ? context : null,
        );
      } else {
        AppFeedback.showError(
          I18n.ofContext().failed,
          context: mounted ? context : null,
        );
      }
    } catch (e) {
      print(e);
    }
  }
}

class StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar child;

  StickyTabBarDelegate({required this.child});

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: child,
    );
  }

  @override
  double get maxExtent => this.child.preferredSize.height;

  @override
  double get minExtent => this.child.preferredSize.height;

  @override
  bool shouldRebuild(SliverPersistentHeaderDelegate oldDelegate) {
    return false;
  }
}

class ColoredTabBar extends Container implements PreferredSizeWidget {
  ColoredTabBar(this.color, this.tabBar);

  final Color color;
  final TabBar tabBar;

  @override
  Size get preferredSize => tabBar.preferredSize;

  @override
  Widget build(BuildContext context) => Container(color: color, child: tabBar);
}
