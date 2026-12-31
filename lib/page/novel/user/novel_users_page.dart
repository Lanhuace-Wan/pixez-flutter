import 'dart:io';

import 'package:pixez/er/toaster.dart';
import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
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
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_store.dart';
import 'package:pixez/page/novel/user/novel_user_bookmark_page.dart';
import 'package:pixez/page/novel/user/novel_user_work_page.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/user/detail/user_detail.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';

class NovelUsersPage extends StatefulWidget {
  final int id;
  final UserStore? userStore;
  final String? heroTag;

  const NovelUsersPage({
    Key? key,
    required this.id,
    this.userStore,
    this.heroTag,
  }) : super(key: key);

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
      () => apiClient.getUserBookmarkNovel(widget.id, "public"),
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
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Observer(
        builder: (_) {
          return NestedScrollView(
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
                  key: PageStorageKey('NovelTab2'),
                  userDetail: userStore.userDetail,
                  isNewNested: true,
                  isNovel: true,
                ),
              ],
            ),
          );
        },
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
        isNovel: true,
        popupMenu: _buildPopMenu(context),
        onSaveBackground: _saveUserBg,
        onSaveAvatar: _saveUserC,
        onFollowPressed: () async {
          if (accountStore.now != null) {
            if (int.parse(accountStore.now!.userId) != widget.id) {
              await userStore.follow(needPrivate: false);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Who is the most beautiful person in the world?',
                  ),
                ),
              );
            }
          }
        },
        onFollowConfirm: (follow, restrict) {
          if (accountStore.now != null) {
            if (int.parse(accountStore.now!.userId) != widget.id) {
              userStore.followWithRestrict(follow, restrict);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Who is the most beautiful person in the world?',
                  ),
                ),
              );
            }
          }
        },
      ),
    ];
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
      Toaster.showText(I18n.of(context).saved);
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
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        await saveStore.saveToGallery(
          bytes,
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
          Toaster.showText(I18n.of(context).complete);
        }
      } else if (mounted) {
        Toaster.showText(I18n.of(context).failed);
      }
    } catch (e) {
      print(e);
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
              Toaster.showText(I18n.of(context).copied_to_clipboard);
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
                  return UsersPage(id: widget.id);
                },
              ),
            );
          default:
        }
      },
      itemBuilder: (context) {
        return [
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
            child: Text(I18n.of(context).illust_page),
          ),
        ];
      },
    );
  }
}
