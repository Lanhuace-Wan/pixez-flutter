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
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/ban_page.dart';
import 'package:pixez/component/common_back_area.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_about_store.dart';
import 'package:pixez/page/picture/illust_detail_content.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/ugoira_loader.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/page/zoom/photo_zoom_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class IllustRowPage extends StatefulWidget {
  final int id;
  final String? heroString;
  final IllustStore? store;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustRowPage({
    Key? key,
    required this.id,
    this.heroString,
    this.store,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  _IllustRowPageState createState() => _IllustRowPageState();
}

class _IllustRowPageState extends State<IllustRowPage>
    with AutomaticKeepAliveClientMixin {
  UserStore? userStore;
  late IllustStore _illustStore;
  late IllustAboutStore _aboutStore;
  late ScrollController _scrollController;
  late EasyRefreshController _refreshController;
  bool tempView = false;
  @override
  void initState() {
    _refreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _scrollController = ScrollController();
    _illustStore = widget.store ?? IllustStore(widget.id, null);
    _illustStore.fetch();
    _aboutStore = IllustAboutStore(widget.id, _refreshController);
    super.initState();
  }

  @override
  void didUpdateWidget(covariant IllustRowPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      _illustStore = widget.store ?? IllustStore(widget.id, null);
      _illustStore.fetch();
      _aboutStore = IllustAboutStore(widget.id, _refreshController);
      LPrinter.d("state change");
    }
  }

  void _loadAbout() {
    if (mounted &&
        _scrollController.hasClients &&
        _aboutStore.illusts.isEmpty &&
        !_aboutStore.fetching)
      _aboutStore.next();
  }

  Future<void> _autoBookmarkAfterSave(Illusts illust) async {
    if (!userSetting.starAfterSave) {
      return;
    }
    final targetStore = illust.id == _illustStore.id
        ? _illustStore
        : IllustStore(illust.id, illust);
    if (targetStore.state == 0) {
      await targetStore.star(
        restrict: userSetting.defaultPrivateLike ? "private" : "public",
      );
      try {
        final targetIllust = _aboutStore.illusts.firstWhere(
          (e) => e.id == illust.id,
        );
        targetIllust.isBookmarked = true;
        if (mounted) {
          setState(() {});
        }
      } catch (e) {}
    }
  }

  @override
  void dispose() {
    _illustStore.dispose();
    _scrollController.dispose();
    _refreshController.dispose();
    super.dispose();
  }

  Widget _buildAppbar() {
    return Column(
      children: [
        Container(height: MediaQuery.of(context).padding.top),
        Container(
          child: Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CommonBackArea(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Builder(
                    builder: (buttonContext) {
                      return IconButton(
                        icon: Icon(Icons.more_vert),
                        onPressed: () {
                          HapticUtil.selectionClick();
                          buildShowModalBottomSheet(
                            buttonContext,
                            _illustStore.illusts!,
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      extendBody: true,
      // appBar: AppBar(
      //   elevation: 0.0,
      //   // iconTheme: IconTheme.of(context).copyWith(color: Theme.of(context).textTheme!.bodyText1!.color),
      //   backgroundColor: Colors.transparent,
      //   actions: [
      //     IconButton(
      //         icon: Icon(Icons.more_vert),
      //         onPressed: () {
      //           buildShowModalBottomSheet(context, _illustStore.illusts!);
      //         })
      //   ],
      // ),
      extendBodyBehindAppBar: true,
      floatingActionButton: GestureDetector(
        onLongPress: () {
          _showBookMarkTag();
        },
        onHorizontalDragEnd: (details) {
          if (widget.onHorizontalDragEnd != null) {
            widget.onHorizontalDragEnd!(details);
          }
        },
        child: Observer(
          builder: (context) {
            return Visibility(
              visible: _illustStore.errorMessage == null,
              child: FloatingActionButton(
                heroTag: widget.id,
                onPressed: () async {
                  if (userSetting.saveAfterStar && (_illustStore.state == 0)) {
                    saveStore.saveImage(_illustStore.illusts!);
                  }
                  final List<String>? tags;
                  if (userSetting.autoTagWhenStar) {
                    final filters = [RegExp(r"\d+users入り")];
                    tags = _illustStore.illusts!.tags
                        .map((tag) => tag.name)
                        .where(
                          (tag) => !filters.any((regex) => regex.hasMatch(tag)),
                        )
                        .toList();
                  } else {
                    tags = null;
                  }
                  bool success = await _illustStore.star(
                    restrict:
                        userSetting.defaultPrivateLike ? "private" : "public",
                    tags: tags,
                  );
                  if (success && userSetting.followAfterStar) {
                    bool followSuccess = await _illustStore.followAfterStar();
                    if (followSuccess) {
                      userStore?.isFollow = true;
                      AppFeedback.showMessage(
                        "${_illustStore.illusts!.user.name} ${I18n.ofContext().followed}",
                        context: mounted ? context : null,
                      );
                    }
                  }
                },
                child: Observer(
                  builder: (_) {
                    return StarIcon(state: _illustStore.state);
                  },
                ),
              ),
            );
          },
        ),
      ),
      body: Observer(
        builder: (_) {
          if (!tempView)
            for (var i in muteStore.banillusts) {
              if (i.illustId == widget.id.toString()) {
                return BanPage(
                  name: "${I18n.of(context).illust}\n${i.name}\n",
                  onPressed: () {
                    setState(() {
                      tempView = true;
                    });
                  },
                );
              }
            }
          if (!tempView && _illustStore.illusts != null) {
            for (var j in muteStore.banUserIds) {
              if (j.userId == _illustStore.illusts!.user.id.toString()) {
                return BanPage(
                  name: "${I18n.of(context).painter}\n${j.name}\n",
                  onPressed: () {
                    setState(() {
                      tempView = true;
                    });
                  },
                );
              }
            }
            for (var t in muteStore.banTags) {
              for (var t1 in _illustStore.illusts!.tags) {
                if (t.name == t1.name)
                  return BanPage(
                    name: "${I18n.of(context).tag}\n${t.name}\n",
                    onPressed: () {
                      setState(() {
                        tempView = true;
                      });
                    },
                  );
              }
            }
          }
          return Container(
            child: Stack(
              children: [
                _buildContent(context, _illustStore.illusts),
                _buildAppbar(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget colorText(String text, BuildContext context) => SelectionArea(
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.primary),
    ),
  );

  Widget _buildContent(BuildContext context, Illusts? data) {
    if (_illustStore.errorMessage != null) return _buildErrorContent(context);
    if (data == null)
      return Container(
        child: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.secondary,
          ),
        ),
      );
    var expectWidth =
        MediaQuery.of(context).size.width * 0.7 + userSetting.dragStartX;
    var leftWidth = MediaQuery.of(context).size.width - expectWidth;
    final atLeastWidth = 320.0;
    if (leftWidth < atLeastWidth) {
      leftWidth = atLeastWidth;
      expectWidth = MediaQuery.of(context).size.width - leftWidth;
    }
    final radio = (data.height.toDouble() / data.width);
    final screenHeight = MediaQuery.of(context).size.height;
    final height = (radio * expectWidth);
    final centerType = height <= screenHeight;
    if (userStore == null) userStore = UserStore(data.user.id, null, data.user);
    final dividerWidth = 28.0;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Observer(
        builder: (context) {
          return Container(
            child: Stack(
              children: [
                Row(
                  children: [
                    Container(
                      width: expectWidth,
                      child: CustomScrollView(
                        slivers: [
                          ..._buildPhotoList(data, centerType, height),
                          SliverToBoxAdapter(
                            child: Container(
                              height: MediaQuery.of(context).padding.bottom,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Container(
                        color: Theme.of(context).colorScheme.surfaceContainerLow,
                        child: EasyRefresh(
                          controller: _refreshController,
                          onLoad: () {
                            _aboutStore.next();
                          },
                          child: CustomScrollView(
                            controller: _scrollController,
                            slivers: [
                              SliverToBoxAdapter(
                                child: Container(
                                  height: MediaQuery.of(context).padding.top,
                                ),
                              ),
                              SliverToBoxAdapter(
                                child: IllustDetailContent(
                                  illusts: data,
                                  userStore: userStore,
                                  illustStore: _illustStore,
                                  loadAbout: () {
                                    _loadAbout();
                                  },
                                ),
                              ),
                              _buildRecom(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Container(width: expectWidth - (dividerWidth * 0.5)),
                    GestureDetector(
                      onTap: () {},
                      onHorizontalDragUpdate: (details) {
                        userSetting.setDragStartX(details.localPosition.dx);
                      },
                      behavior: HitTestBehavior.translucent,
                      child: Container(width: dividerWidth),
                    ),
                    Spacer(),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  SliverGrid _buildRecom() {
    return SliverGrid(
      delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
        var list = _aboutStore.illusts
            .map((element) => IllustStore(element.id, element))
            .toList();
        return InkWell(
          onTap: () {
            HapticUtil.selectionClick();
            Leader.push(
              context,
              PictureListPage(
                iStores: list,
                lightingStore: null,
                store: list[index],
              ),
            );
          },
          onLongPress: () async {
            HapticUtil.heavy();
            final illust = _aboutStore.illusts[index];
            saveStore.saveImage(illust);
            await _autoBookmarkAfterSave(illust);
          },
          child: PixivImage(
            _aboutStore.illusts[index].imageUrls.squareMedium,
            enableMemoryCache: false,
          ),
        );
      }, childCount: _aboutStore.illusts.length),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
      ),
    );
  }

  List<Widget> _buildPhotoList(Illusts data, bool centerType, double height) {
    return [
      if (data.type == "ugoira")
        SliverToBoxAdapter(
          child: NullHero(
            tag: widget.heroString,
            child: UgoiraLoader(id: widget.id, illusts: data),
          ),
        ),
      if (data.type != "ugoira")
        data.pageCount == 1
            ? (centerType
                  ? SliverFillRemaining(child: _buildPicture(data, height))
                  : SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        return _buildPicture(data, height);
                      }, childCount: 1),
                    ))
            : SliverList(
                delegate: SliverChildBuilderDelegate((
                  BuildContext context,
                  int index,
                ) {
                  return InkWell(
                    onLongPress: () {
                      _pressSave(data, index);
                    },
                    onTap: () {
                      Leader.push(
                        context,
                        PhotoZoomPage(
                          index: index,
                          illusts: data,
                          illustStore: _illustStore,
                        ),
                      );
                    },
                    child: _buildIllustsItem(index, data, height),
                  );
                }, childCount: data.metaPages.length),
              ),
    ];
  }

  Widget _buildPicture(Illusts data, double height) {
    return Center(
      child: Builder(
        builder: (BuildContext context) {
          String url = data.illustDetailUrl;
          if (data.type == "manga") {
            url = data.managaDetailUrl;
          }
          Widget placeWidget = Container(height: height);
          return InkWell(
            onLongPress: () {
              _pressSave(data, 0);
            },
            onTap: () {
              Leader.push(
                context,
                PhotoZoomPage(
                  index: 0,
                  illusts: data,
                  illustStore: _illustStore,
                ),
              );
            },
            child: NullHero(
              tag: widget.heroString,
              child: PixivImage(
                url,
                fade: false,
                width: MediaQuery.of(context).size.width,
                placeWidget: (url != data.imageUrls.medium)
                    ? PixivImage(
                        data.imageUrls.medium,
                        width: MediaQuery.of(context).size.width,
                        placeWidget: placeWidget,
                        fade: false,
                      )
                    : placeWidget,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildErrorContent(BuildContext context) {
    return AppErrorState(
      message: '${_illustStore.errorMessage}',
      retryLabel: I18n.of(context).refresh,
      onRetry: () {
        _illustStore.fetch();
      },
    );
  }

  Widget _buildIllustsItem(int index, Illusts illust, double height) {
    if (illust.type == "manga") {
      String url = illust.managaDetailImageUrl(index);
      if (index == 0)
        return NullHero(
          child: PixivImage(
            url,
            placeWidget: PixivImage(
              illust.metaPages[index].imageUrls!.medium,
              width: MediaQuery.of(context).size.width,
              fade: false,
            ),
            width: MediaQuery.of(context).size.width,
            fade: false,
          ),
          tag: widget.heroString,
        );
      return PixivImage(
        url,
        fade: false,
        width: MediaQuery.of(context).size.width,
        placeWidget: Container(
          height: height,
          child: Center(
            child: Text(
              '$index',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
      );
    }
    return index == 0
        ? (userSetting.pictureQuality >= 1
              ? NullHero(
                  child: PixivImage(
                    illust.illustDetailImageUrl(index),
                    placeWidget: PixivImage(
                      illust.metaPages[index].imageUrls!.medium,
                      fade: false,
                    ),
                    fade: false,
                  ),
                  tag: widget.heroString,
                )
              : NullHero(
                  child: PixivImage(
                    illust.metaPages[index].imageUrls!.medium,
                    fade: false,
                  ),
                  tag: widget.heroString,
                ))
        : PixivImage(
            illust.illustDetailImageUrl(index),
            fade: false,
            placeWidget: Container(
              height: 150,
              child: Center(
                child: Text(
                  '$index',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            ),
          );
  }

  Future _longPressTag(BuildContext context, Tags f) async {
    final choice = await showAppChoiceDialog<int>(
      context: context,
      title: f.name,
      options: [
        AppChoiceOption<int>(
          value: 0,
          label: I18n.of(context).ban,
          icon: Icons.block_outlined,
          isDestructive: true,
        ),
        AppChoiceOption<int>(
          value: 1,
          label: I18n.of(context).bookmark,
          icon: Icons.bookmark_add_outlined,
        ),
        AppChoiceOption<int>(
          value: 2,
          label: I18n.of(context).copy,
          icon: Icons.copy_outlined,
        ),
      ],
      cancelLabel: I18n.of(context).cancel,
    );
    switch (choice) {
      case 0:
        muteStore.insertBanTag(
          BanTagPersist(name: f.name, translateName: f.translatedName ?? ""),
        );
        break;
      case 1:
        bookTagStore.bookTag(f.name);
        break;
      case 2:
        HapticUtil.light();
        await Clipboard.setData(ClipboardData(text: f.name));
        if (context.mounted) {
          AppFeedback.showMessage(
            I18n.of(context).copied_to_clipboard,
            context: context,
          );
        }
        break;
    }
  }

  Widget buildRow(BuildContext context, Tags f) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasTranslation =
        f.translatedName != null && f.translatedName!.isNotEmpty;
    return GestureDetector(
      onLongPress: () async {
        HapticUtil.heavy();
        await _longPressTag(context, f);
      },
      child: ActionChip(
        visualDensity: VisualDensity.compact,
        backgroundColor: hasTranslation
            ? colorScheme.secondaryContainer
            : colorScheme.surfaceContainerHigh,
        side: BorderSide.none,
        label: Text(
          hasTranslation ? '#${f.name} ${f.translatedName}' : '#${f.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: hasTranslation
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurface,
          ),
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) {
                return ResultPage(
                  word: f.name,
                  translatedName: f.translatedName ?? "",
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildNameAvatar(BuildContext context, Illusts illust) {
    if (userStore == null)
      userStore = UserStore(illust.user.id, null, illust.user);
    return Observer(
      builder: (_) {
        Future.delayed(Duration(seconds: 2), () {
          _loadAbout();
        });
        return Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Padding(
              child: GestureDetector(
                onLongPress: () {
                  userStore!.follow();
                },
                child: Container(
                  height: 70,
                  width: 70,
                  child: Stack(
                    children: <Widget>[
                      Center(
                        child: SizedBox(
                          height: 70,
                          width: 70,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: userStore!.isFollow
                                  ? Colors.yellow
                                  : Theme.of(context).colorScheme.secondary,
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: Hero(
                          tag:
                              illust.user.profileImageUrls.medium +
                              this.hashCode.toString(),
                          child: PainterAvatar(
                            url: illust.user.profileImageUrls.medium,
                            id: illust.user.id,
                            onTap: () async {
                              await Leader.push(
                                context,
                                UsersPage(
                                  id: illust.user.id,
                                  userStore: userStore,
                                  heroTag: this.hashCode.toString(),
                                ),
                              );
                              _illustStore.illusts!.user.isFollowed =
                                  userStore!.isFollow;
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              padding: EdgeInsets.all(8.0),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    SelectionArea(
                      child: Text(
                        illust.title,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                    ),
                    Container(height: 4.0),
                    Hero(
                      tag: illust.user.name + this.hashCode.toString(),
                      child: SelectionArea(
                        child: Text(
                          illust.user.name,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ),
                    Text(
                      illust.createDate.toShortTime(),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pressSave(Illusts illust, int index) async {
    HapticUtil.heavy();
    if (userSetting.illustDetailSaveSkipLongPress) {
      saveStore.saveImage(illust, index: index);
      await _autoBookmarkAfterSave(illust);
      return;
    }
    showAppModalSheet<void>(
      context: context,
      builder: (c1) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (illust.metaPages.isNotEmpty)
                ListTile(
                  title: Text(I18n.of(c1).muti_choice_save),
                  leading: const Icon(Icons.collections_outlined),
                  onTap: () async {
                    Navigator.of(c1).pop();
                    _showMutiChoiceDialog(illust, context);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.save_alt),
                onTap: () async {
                  Navigator.of(c1).pop();
                  saveStore.saveImage(illust, index: index);
                  await _autoBookmarkAfterSave(illust);
                },
                onLongPress: () async {
                  Navigator.of(c1).pop();
                  saveStore.saveImage(illust, index: index);
                  await _autoBookmarkAfterSave(illust);
                },
                title: Text(I18n.of(c1).save),
              ),
              ListTile(
                leading: const Icon(Icons.close),
                onTap: () => Navigator.of(c1).pop(),
                title: Text(I18n.of(c1).cancel),
              ),
            ],
          ),
        );
      },
    );
  }

  Future _showMutiChoiceDialog(Illusts illust, BuildContext context) async {
    List<bool> indexs = [];
    bool allOn = false;
    for (int i = 0; i < illust.metaPages.length; i++) {
      indexs.add(false);
    }
    final result = await showAppModalSheet<String>(
      context: context,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setDialogState) {
            final tokens = AppTokens.of(sheetContext);
            final colorScheme = Theme.of(sheetContext).colorScheme;
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(sheetContext).size.height * 0.78,
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: tokens.spacingLg,
                        vertical: tokens.spacingSm,
                      ),
                      child: Text(
                        illust.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                    ),
                    Divider(height: 1, color: colorScheme.outlineVariant),
                    Expanded(
                      child: GridView.builder(
                        padding: EdgeInsets.all(tokens.spacingSm),
                        itemBuilder: (context, index) {
                          final data = illust.metaPages[index];
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(tokens.radiusSm),
                            child: InkWell(
                              onTap: () {
                                setDialogState(() {
                                  indexs[index] = !indexs[index];
                                });
                              },
                              onLongPress: () {
                                Leader.push(
                                  context,
                                  PhotoZoomPage(
                                    index: index,
                                    illusts: illust,
                                    illustStore: _illustStore,
                                  ),
                                );
                              },
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  PixivImage(
                                    data.imageUrls!.squareMedium,
                                    fit: BoxFit.cover,
                                    placeWidget: Center(
                                      child: Text(index.toString()),
                                    ),
                                  ),
                                  if (indexs[index])
                                    Align(
                                      alignment: Alignment.bottomRight,
                                      child: Padding(
                                        padding: const EdgeInsets.all(6.0),
                                        child: Icon(
                                          Icons.check_circle,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                        itemCount: illust.metaPages.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: tokens.spacingSm,
                          crossAxisSpacing: tokens.spacingSm,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: colorScheme.outlineVariant),
                    ListTile(
                      leading: Icon(
                        !allOn
                            ? Icons.check_circle_outline
                            : Icons.check_circle,
                      ),
                      title: Text(I18n.of(sheetContext).all),
                      onTap: () {
                        allOn = !allOn;
                        for (var i = 0; i < indexs.length; i++) {
                          indexs[i] = allOn;
                        }
                        setDialogState(() {});
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.save_outlined),
                      title: Text(I18n.of(sheetContext).save),
                      onTap: () {
                        Navigator.of(sheetContext).pop("OK");
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    switch (result) {
      case "OK":
        saveStore.saveChoiceImage(illust, indexs);
        break;
    }
  }

  Future buildShowModalBottomSheet(BuildContext context, Illusts illusts) {
    final buttonBox = context.findRenderObject() as RenderBox?;
    final shareOrigin = buttonBox != null
        ? buttonBox.localToGlobal(Offset.zero) & buttonBox.size
        : null;
    return showAppModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _buildNameAvatar(sheetContext, illusts),
                Divider(height: 1, color: colorScheme.outlineVariant),
                if (illusts.metaPages.isNotEmpty)
                  ListTile(
                    title: Text(I18n.of(sheetContext).muti_choice_save),
                    leading: const Icon(Icons.collections_outlined),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      _showMutiChoiceDialog(illusts, context);
                    },
                  ),
                ListTile(
                  title: Text(I18n.of(sheetContext).copymessage),
                  leading: const Icon(Icons.copy_outlined),
                  onTap: () async {
                    final str = userSetting.illustToShareInfoText(illusts);
                    final msg = I18n.of(sheetContext).copied_to_clipboard;
                    await Clipboard.setData(ClipboardData(text: str));
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    AppFeedback.showMessage(msg);
                  },
                ),
                ListTile(
                  title: Text(I18n.of(sheetContext).share),
                  leading: const Icon(Icons.share_outlined),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    final link = "https://www.pixiv.net/artworks/${widget.id}";
                    SharePlus.instance.share(
                      ShareParams(
                        text: link,
                        sharePositionOrigin: shareOrigin,
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: Text(I18n.of(sheetContext).link),
                  onTap: () async {
                    final msg = I18n.of(sheetContext).copied_to_clipboard;
                    await Clipboard.setData(
                      ClipboardData(
                        text: "https://www.pixiv.net/artworks/${widget.id}",
                      ),
                    );
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    AppFeedback.showMessage(msg);
                  },
                ),
                Divider(height: 1, color: colorScheme.outlineVariant),
                ListTile(
                  title: Text(I18n.of(sheetContext).ban),
                  leading: Icon(Icons.block_outlined, color: colorScheme.error),
                  onTap: () {
                    muteStore.insertBanIllusts(
                      BanIllustIdPersist(
                        illustId: widget.id.toString(),
                        name: illusts.title,
                      ),
                    );
                    Navigator.of(sheetContext).pop();
                  },
                ),
                ListTile(
                  title: Text(I18n.of(sheetContext).report),
                  leading: Icon(Icons.flag_outlined, color: colorScheme.error),
                  onTap: () async {
                    await showDialog<String>(
                      context: sheetContext,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: Text(I18n.of(dialogContext).report),
                          content: Text(I18n.of(dialogContext).report_message),
                          actions: <Widget>[
                            TextButton(
                              child: Text(I18n.of(dialogContext).cancel),
                              onPressed: () {
                                Navigator.of(dialogContext).pop("CANCEL");
                              },
                            ),
                            TextButton(
                              child: Text(I18n.of(dialogContext).ok),
                              onPressed: () {
                                Navigator.of(dialogContext).pop("OK");
                              },
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showBookMarkTag() async {
    HapticUtil.heavy();
    final result = await Leader.pushWithScaffold(
      context,
      TagForIllustPage(id: widget.id),
    );
    if (result is Map) {
      LPrinter.d(result);
      String restrict = result['restrict'];
      List<String>? tags = result['tags'];
      _illustStore.star(restrict: restrict, tags: tags, force: true);
    }
  }

  @override
  bool get wantKeepAlive => false;
}
