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

import 'dart:io';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/follow/follow_list.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/user/novel_user_bookmark_page.dart';
import 'package:pixez/page/novel/user/novel_user_work_page.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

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

class _NovelUsersPageState extends State<NovelUsersPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  late UserStore userStore;
  late ScrollController _scrollController;
  late NovelLightingStore _bookMarkStore;
  late NovelLightingStore _workStore;

  @override
  void initState() {
    _workStore = NovelLightingStore(
      () => apiClient.getUserNovels(widget.id),
      EasyRefreshController(
        controlFinishLoad: true,
        controlFinishRefresh: true,
      ),
    );
    _bookMarkStore = NovelLightingStore(
      () => apiClient.getUserBookmarkNovel(widget.id, 'public'),
      EasyRefreshController(
        controlFinishLoad: true,
        controlFinishRefresh: true,
      ),
    );
    userStore = widget.userStore ?? UserStore(widget.id, null, null);
    userStore.firstFetch();
    _tabController = TabController(length: 3, vsync: this);
    _scrollController = ScrollController();
    super.initState();
  }

  @override
  void dispose() {
    _workStore.controller.dispose();
    _bookMarkStore.controller.dispose();
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ThemeData? _maybeThemeOf(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppTokens>() != null ? theme : null;
  }

  Color _surfaceColor(BuildContext context) {
    final theme = _maybeThemeOf(context);
    final isDark =
        (theme?.brightness ?? MediaQuery.maybePlatformBrightnessOf(context)) ==
        Brightness.dark;
    return theme?.colorScheme.surface ??
        (isDark ? const Color(0xFF141218) : const Color(0xFFFEF7FF));
  }

  Color _bannerFallbackColor(BuildContext context) {
    final theme = _maybeThemeOf(context);
    final isDark =
        (theme?.brightness ?? MediaQuery.maybePlatformBrightnessOf(context)) ==
        Brightness.dark;
    return theme?.colorScheme.secondaryContainer ??
        (isDark ? const Color(0xFF4A4458) : const Color(0xFFE8DEF8));
  }

  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        if (userStore.errorMessage != null && userStore.user == null) {
          if (userStore.errorMessage!.contains('404')) {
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
        if (userStore.user == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const SafeArea(
              top: false,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        return Scaffold(
          body: NestedScrollView(
            controller: _scrollController,
            headerSliverBuilder:
                (BuildContext context, bool? innerBoxIsScrolled) {
                  return _HeaderSlivers(innerBoxIsScrolled, context);
                },
            body: TabBarView(
              controller: _tabController,
              children: [
                NovelUserWorkPage(id: widget.id, store: _workStore),
                NovelUserBookmarkPage(id: widget.id, store: _bookMarkStore),
                UserDetailPage(
                  key: const PageStorageKey('NovelTab2'),
                  userDetail: userStore.userDetail,
                  isNewNested: true,
                  isNovel: true,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _HeaderSlivers(bool? innerBoxIsScrolled, BuildContext context) {
    final surfaceColor = _surfaceColor(context);
    final topInset = MediaQuery.maybePaddingOf(context)?.top ?? 0.0;
    final viewportSize =
        MediaQuery.maybeSizeOf(context) ?? const Size(360.0, 800.0);
    final isLandscape = viewportSize.width > viewportSize.height;
    final double commentHeight = isLandscape || viewportSize.height < 520.0
        ? 44.0
        : 60.0;
    final double headerContentHeight = 80.0 + 56.0 + commentHeight + 48.0;
    final double minExpandedHeight = math.max(
      topInset + kToolbarHeight + 164.0,
      kToolbarHeight + headerContentHeight,
    );
    final double expandedHeight = math.max(
      minExpandedHeight,
      math.min(280.0, viewportSize.height * 0.48),
    );
    return [
      SliverOverlapAbsorber(
        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
        sliver: SliverAppBar(
          pinned: true,
          elevation: 0.0,
          forceElevated: innerBoxIsScrolled ?? false,
          expandedHeight: expandedHeight,
          actions: <Widget>[
            Builder(
              builder: (context) {
                return IconButton(
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () {
                    final box = context.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    final link = 'https://www.pixiv.net/users/${widget.id}';
                    SharePlus.instance.share(
                      ShareParams(text: link, sharePositionOrigin: pos),
                    );
                  },
                );
              },
            ),
            _buildPopMenu(context),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.pin,
            background: ColoredBox(
              color: surfaceColor,
              child: Stack(
                children: <Widget>[
                  _buildBackground(context, expandedHeight),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: topInset + kToolbarHeight + 16.0,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.42),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  _buildFakeBg(context, commentHeight),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          _buildHeader(context),
                          ColoredBox(
                            color: surfaceColor,
                            child: Column(
                              children: <Widget>[
                                _buildNameFollow(context),
                                _buildComment(context, commentHeight),
                                const Tab(text: ' '),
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
            surfaceColor,
            TabBar(
              controller: _tabController,
              onTap: (index) {
                HapticUtil.selectionClick();
                if (_tabController.index == index &&
                    _scrollController.hasClients) {
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              },
              indicatorSize: TabBarIndicatorSize.label,
              tabs: [
                Tab(text: I18n.of(context).works),
                Tab(text: I18n.of(context).bookmark),
                Tab(text: I18n.of(context).user_page_info_title),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _buildBackground(BuildContext context, double expandedHeight) {
    final bgUrl = userStore.userDetail?.profile.background_image_url;
    final topInset = MediaQuery.maybePaddingOf(context)?.top ?? 0.0;
    final bannerHeight = math.min(
      topInset + 160.0,
      (expandedHeight + topInset) * 0.62,
    );
    return SizedBox(
      width: double.infinity,
      height: bannerHeight,
      child: userStore.userDetail != null
          ? bgUrl != null
                ? InkWell(
                    onLongPress: () {
                      showDialog(
                        context: context,
                        anchorPoint: AppFoldableSpec.of(
                          context,
                        ).dialogAnchorPoint,
                        builder: (dialogContext) {
                          return AlertDialog(
                            title: Text(I18n.of(dialogContext).save),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  Navigator.of(dialogContext).pop();
                                },
                                child: Text(I18n.of(dialogContext).cancel),
                              ),
                              FilledButton.tonal(
                                onPressed: () async {
                                  Navigator.of(dialogContext).pop();
                                  await _saveUserBg(bgUrl);
                                },
                                child: Text(I18n.of(dialogContext).ok),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    child: CachedNetworkImage(
                      imageUrl: bgUrl,
                      fit: BoxFit.cover,
                      cacheManager: pixivCacheManager,
                      httpHeaders: Hoster.header(url: bgUrl),
                    ),
                  )
                : ColoredBox(color: _bannerFallbackColor(context))
          : const SizedBox.shrink(),
    );
  }

  Future<void> _saveUserBg(String url) async {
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
      await DocumentPlugin.save(bytes, '${widget.id}_bg.jpg');
      if (mounted) {
        AppFeedback.showMessage(I18n.of(context).saved, context: context);
      }
    } catch (e) {
      LPrinter.d(e);
    }
  }

  Future<void> _saveUserC() async {
    final url = userStore.userDetail!.user.profileImageUrls.medium;
    String meme = url.split('.').last;
    if (meme.isEmpty) meme = 'jpg';
    final replaceAll = userStore.userDetail!.user.name
        .replaceAll('/', '')
        .replaceAll('\\', '')
        .replaceAll(':', '')
        .replaceAll('*', '')
        .replaceAll('?', '')
        .replaceAll('>', '')
        .replaceAll('|', '')
        .replaceAll('<', '');
    final fileName = '${replaceAll}_${userStore.userDetail!.user.id}.$meme';
    try {
      final tempFile = '${(await getTemporaryDirectory()).path}/$fileName';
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
      final file = File(tempFile);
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
            totalComments: 0,
            series: null,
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
        if (mounted) {
          AppFeedback.showMessage(I18n.of(context).complete, context: context);
        }
      } else if (mounted) {
        AppFeedback.showError(I18n.of(context).failed, context: context);
      }
    } catch (e) {
      LPrinter.d(e);
    }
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
              final result = await showDialog<String>(
                context: context,
                anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
                builder: (dialogContext) {
                  final l10n = I18n.of(dialogContext);
                  return AlertDialog(
                    title: Text('${l10n.block_user}?'),
                    actions: <Widget>[
                      TextButton(
                        child: Text(l10n.cancel),
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                        },
                      ),
                      FilledButton.tonal(
                        child: Text(l10n.ok),
                        onPressed: () {
                          Navigator.of(dialogContext).pop('OK');
                        },
                      ),
                    ],
                  );
                },
              );
              if (result == 'OK' && userStore.userDetail != null) {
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
              await Clipboard.setData(
                ClipboardData(
                  text:
                      'painter:${userStore.userDetail?.user.name ?? ''}\npid:${widget.id}',
                ),
              );
              if (context.mounted) {
                AppFeedback.showMessage(
                  I18n.of(context).copied_to_clipboard,
                  context: context,
                );
              }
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
            Leader.push(
              context,
              UsersPage(id: widget.id),
              icon: const Icon(Icons.person_outline),
              title: Text(userStore.user?.name ?? '${widget.id}'),
            );
            break;
          default:
            break;
        }
      },
      itemBuilder: (context) {
        final l10n = I18n.of(context);
        return [
          PopupMenuItem<int>(value: 1, child: Text(l10n.block_user)),
          PopupMenuItem<int>(value: 2, child: Text(l10n.copymessage)),
          PopupMenuItem<int>(value: 3, child: Text(l10n.report)),
          PopupMenuItem<int>(value: 4, child: Text(l10n.illust_page)),
        ];
      },
    );
  }

  Widget _buildFakeNameFollow(BuildContext context) {
    final textTheme = _maybeThemeOf(context)?.textTheme;
    final tokens = AppTokens.of(context);
    return AppReadableContainer(
      maxWidth: 840,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                userStore.user?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme?.titleLarge,
              ),
              Text(
                userStore.userDetail == null
                    ? ''
                    : '${userStore.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
                style: textTheme?.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNameFollow(BuildContext context) {
    final theme = _maybeThemeOf(context);
    final textTheme = theme?.textTheme;
    final tokens = AppTokens.of(context);

    return ColoredBox(
      color: _surfaceColor(context),
      child: AppReadableContainer(
        maxWidth: 840,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                NullHero(
                  tag: (userStore.user?.name ?? '') + widget.heroTag.toString(),
                  child: SelectionArea(
                    child: Text(
                      userStore.user?.name ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme?.titleLarge,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () {
                    Leader.push(
                      context,
                      Scaffold(
                        appBar: AppBar(title: Text(I18n.of(context).followed)),
                        body: FollowList(id: widget.id, isNovel: true),
                      ),
                      icon: const Icon(Icons.people_outline),
                      title: Text(I18n.of(context).followed),
                    );
                  },
                  child: Text(
                    userStore.userDetail == null
                        ? ''
                        : '${userStore.userDetail!.profile.total_follow_users} ${I18n.of(context).follow}',
                    style: textTheme?.bodySmall?.copyWith(
                      color: theme?.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComment(BuildContext context, double commentHeight) {
    final theme = _maybeThemeOf(context);
    final tokens = AppTokens.of(context);
    return ColoredBox(
      color: _surfaceColor(context),
      child: AppReadableContainer(
        maxWidth: 840,
        child: SizedBox(
          width: double.infinity,
          height: commentHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: tokens.spacingXs,
              horizontal: tokens.spacingLg,
            ),
            child: SelectionContainer.disabled(
              child: SingleChildScrollView(
                child: Text(
                  userStore.userDetail == null
                      ? ''
                      : '${userStore.userDetail!.user.comment}',
                  style: theme?.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Stack(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.only(top: 25),
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: double.infinity,
            height: 55.0,
            child: ColoredBox(color: _surfaceColor(context)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: AppReadableContainer(
            maxWidth: 840,
            child: _buildAvatarFollow(context),
          ),
        ),
      ],
    );
  }

  void _showSaveAvatarDialog() {
    showDialog(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        final l10n = I18n.of(dialogContext);
        return AlertDialog(
          title: Text(l10n.save_painter_avatar),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: Text(l10n.cancel),
            ),
            FilledButton.tonal(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await _saveUserC();
              },
              child: Text(l10n.ok),
            ),
          ],
        );
      },
    );
  }

  void _handleFollowTap() {
    if (accountStore.now != null) {
      if (int.tryParse(accountStore.now!.userId) != widget.id) {
        userStore.follow(needPrivate: false);
      } else {
        AppFeedback.showMessage(
          'Who is the most beautiful person in the world?',
          context: context,
        );
      }
    }
  }

  Widget _buildAvatarFollow(BuildContext context) {
    final tokens = AppTokens.of(context);
    final l10n = I18n.of(context);

    return Observer(
      builder: (_) => Row(
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.spacingLg),
            child: userStore.user != null
                ? NullHero(
                    tag:
                        userStore.user!.profileImageUrls.medium +
                        widget.heroTag.toString(),
                    child: PainterAvatar(
                      url: userStore.user!.profileImageUrls.medium,
                      size: const Size(80, 80),
                      onTap: _showSaveAvatarDialog,
                      id: userStore.user!.id,
                    ),
                  )
                : const SizedBox(width: 80, height: 80),
          ),
          Padding(
            padding: EdgeInsets.only(
              right: tokens.spacingLg,
              bottom: tokens.spacingXs,
            ),
            child: userStore.userDetail == null
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : userStore.isFollow
                ? FilledButton.tonal(
                    onPressed: _handleFollowTap,
                    child: Text(l10n.followed),
                  )
                : FilledButton(
                    onPressed: _handleFollowTap,
                    child: Text(l10n.follow),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFakeBg(BuildContext context, double commentHeight) {
    final surfaceColor = _surfaceColor(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(height: 55, color: surfaceColor),
          ColoredBox(
            color: surfaceColor,
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                children: <Widget>[
                  _buildFakeNameFollow(context),
                  SizedBox(height: commentHeight),
                  const Tab(text: ' '),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
