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

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/user_profile_header_sliver.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/user/novel_users_page.dart';
import 'package:pixez/page/painter/painter_list.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/page/user/bookmark/bookmark_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/works/works_page.dart';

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

  const UsersPage({Key? key, required this.id, this.userStore, this.heroTag})
    : super(key: key);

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

  String _userWorkType = 'illust';

  String restrict = 'public';

  @override
  void initState() {
    _workStore = LightingStore(
      ApiForceSource(
        futureGet: (bool e) =>
            apiClient.getUserIllusts(widget.id, _userWorkType),
      ),
    );
    _bookmarkStore = LightingStore(
      ApiForceSource(
        futureGet: (e) =>
            apiClient.getBookmarksIllust(widget.id, restrict, null),
      ),
    );
    userStore = widget.userStore ?? UserStore(widget.id, null, null);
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
    muteStore.fetchBanUserIds();
  }

  @override
  void dispose() {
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
              .map((element) => int.parse(element.userId!))
              .contains(widget.id)) {
            return Scaffold(
              appBar: AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0.0,
              ),
              extendBodyBehindAppBar: true,
              extendBody: true,
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text('X_X'),
                    Text('${widget.id}'),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            Theme.of(context).colorScheme.secondary,
                        foregroundColor:
                            Theme.of(context).colorScheme.onSecondary,
                      ),
                      child: Text(I18n.of(context).shielding_settings),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (BuildContext context) => ShieldPage(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          }
        }

        if (userStore.errorMessage != null && userStore.user == null) {
          if (userStore.errorMessage!.contains("404"))
            return Scaffold(
              appBar: AppBar(),
              body: Container(child: Center(child: Text('404 not found'))),
            );
          return Scaffold(
            appBar: AppBar(),
            body: Container(
              child: Center(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.max,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Text(
                        'Http error\n${userStore.errorMessage}',
                        maxLines: 5,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: MaterialButton(
                        color: Theme.of(context).colorScheme.primary,
                        onPressed: () {
                          userStore.errorMessage = null;
                          userStore.firstFetch();
                        },
                        child: Text(I18n.of(context).refresh),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (userStore.user == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Container(
              child: Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          );
        }
        return _buildBody(context);
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    return Container(
      child: Scaffold(
        body: NestedScrollView(
          controller: _scrollController,
          body: TabBarView(
            controller: _tabController,
            children: [
              WorksPage(
                id: widget.id,
                store: _workStore,
                portal: "Work",
                workType: _userWorkType,
                onWorkTypeChange: (String newType) {
                  setState(() {
                    _userWorkType = newType;
                  });
                },
              ),
              BookMarkNestedPage(
                id: widget.id,
                store: _bookmarkStore,
                portal: "Book",
              ),
              UserDetailPage(
                key: PageStorageKey('Tab2'),
                userDetail: userStore.userDetail,
                isNewNested: true,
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

  List<Widget> _HeaderSlivers(bool? innerBoxIsScrolled, BuildContext context) {
    return [
      UserProfileHeaderSliver(
        userId: widget.id,
        userStore: userStore,
        tabController: _tabController,
        scrollController: _scrollController,
        innerBoxIsScrolled: innerBoxIsScrolled ?? false,
        heroTag: widget.heroTag,
        popupMenu: _buildPopMenu(context),
        onSaveBackground: _saveUserBg,
        onSaveAvatar: _saveUserC,
        onFollowPressed: () async {
          await userStore.follow(needPrivate: false);
        },
        onFollowConfirm: (follow, restrict) {
          userStore.followWithRestrict(follow, restrict);
        },
      ),
    ];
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
              final confirmed = await showBlockUserConfirmDialog(context);
              if (confirmed) {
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
              BotToast.showText(text: I18n.of(context).copied_to_clipboard);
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
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (BuildContext context) {
                  return NovelUsersPage(id: widget.id);
                },
              ),
            );
          case 5:
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (BuildContext context) {
                  return Scaffold(
                    appBar: AppBar(
                      title: Text(I18n.of(context).related_users),
                    ),
                    body: PainterList(
                      futureGet: () => apiClient.getUserRelated(widget.id),
                    ),
                  );
                },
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
      await DocumentPlugin.save(bytes, "${widget.id}_bg.jpg");
      BotToast.showText(text: I18n.of(context).saved);
    } catch (e) {
      print(e);
    }
  }

  Future<void> _saveUserC() async {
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
        BotToast.showText(text: I18n.of(context).complete);
      } else
        BotToast.showText(text: I18n.of(context).failed);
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
      child: this.child,
      color: Theme.of(context).colorScheme.surface,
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
