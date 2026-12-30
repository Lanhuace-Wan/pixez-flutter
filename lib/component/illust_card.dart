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
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/accessible_action_trigger.dart';
import 'package:pixez/component/media_overlay_badge.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/padded_text_link.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/utils/haptic_util.dart';

class IllustCard extends StatefulWidget {
  final IllustStore store;
  final List<IllustStore>? iStores;
  final bool needToBan;
  final LightingStore lightingStore;

  IllustCard({
    required this.store,
    required this.lightingStore,
    this.iStores,
    this.needToBan = false,
  });

  @override
  _IllustCardState createState() => _IllustCardState();
}

class _IllustCardState extends State<IllustCard> {
  late IllustStore store;
  late List<IllustStore>? iStores;
  late String tag;
  late LightingStore _lightingStore;

  @override
  void initState() {
    store = widget.store;
    iStores = widget.iStores;
    _lightingStore = widget.lightingStore;
    tag = this.hashCode.toString();
    super.initState();
  }

  @override
  void didUpdateWidget(covariant IllustCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    store = widget.store;
    iStores = widget.iStores;
    _lightingStore = widget.lightingStore;
  }

  String _shieldedCardLabel(BuildContext context) {
    final title = store.illusts?.title.trim() ?? '';
    final artist = store.illusts?.user.name.trim() ?? '';
    final parts = <String>[
      I18n.of(context).no_h,
      if (title.isNotEmpty) title,
      if (artist.isNotEmpty) artist,
    ];
    return parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (userSetting.hIsNotAllow)
      for (int i = 0; i < store.illusts!.tags.length; i++) {
        if (store.illusts!.tags[i].name.startsWith('R-18')) {
          final shieldedLabel = _shieldedCardLabel(context);
          return Card(
            margin: const EdgeInsets.all(8.0),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              label: shieldedLabel,
              child: InkWell(
                onTap: () => _buildTap(context),
                onLongPress: () => _onLongPressSave(),
                child: Image.asset(
                  Constants.no_h,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          );
        }
      }
    return _buildInkWell(context);
  }

  _onLongPressSave() async {
    HapticUtil.heavy();
    if (userSetting.longPressSaveConfirm) {
      final result = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: Text(I18n.of(context).save),
            content: Text(store.illusts?.title ?? ""),
            actions: <Widget>[
              TextButton(
                child: Text(I18n.of(context).cancel),
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
              ),
              TextButton(
                child: Text(I18n.of(context).ok),
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
              ),
            ],
          );
        },
      );
      if (result != true) {
        return;
      }
    }
    saveStore.saveImage(store.illusts!);
    if (userSetting.starAfterSave && (store.state == 0)) {
      bool success = await store.star(
        restrict: userSetting.defaultPrivateLike ? "private" : "public",
      );
      if (success && userSetting.followAfterStar) {
        await store.followAfterStar();
      }
    }
  }

  Future _buildTap(BuildContext context) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) {
          return PictureListPage(
            iStores: iStores!,
            store: store,
            lightingStore: _lightingStore,
            heroString: tag,
          );
        },
      ),
    );
  }

  String _cardBadgeLabel() {
    if (store.illusts!.type != "illust") {
      return store.illusts!.type;
    }
    if (store.illusts!.metaPages.isNotEmpty) {
      return store.illusts!.metaPages.length.toString();
    }
    return '';
  }

  Widget _buildPic(String tag, bool tooLong) {
    final url = switch (userSetting.feedPreviewQuality) {
      0 => store.illusts!.imageUrls.medium,
      1 => store.illusts!.imageUrls.large,
      2 =>
        store.illusts!.metaSinglePage?.originalImageUrl ??
            store.illusts!.metaPages[0].imageUrls!.original,
      _ => store.illusts!.imageUrls.medium,
    };
    final quality = IllustQualityExtension.fromValue(
      userSetting.feedPreviewQuality,
    );
    return tooLong
        ? NullHero(
            tag: tag,
            child: PixivImage(
              store.illusts!.imageUrls.squareMedium,
              fit: BoxFit.fitWidth,
              excludeFromSemantics: true,
            ),
          )
        : NullHero(
            tag: tag,
            child: PixivImage(
              url,
              fit: BoxFit.fitWidth,
              cacheHeaderData: PixEzCacheHeaderData(key: tag, quality: quality),
              excludeFromSemantics: true,
            ),
          );
  }

  Widget _buildInkWell(BuildContext context) {
    var tooLong =
        store.illusts!.height.toDouble() / store.illusts!.width.toDouble() > 3;
    var radio = (tooLong)
        ? 1.0
        : store.illusts!.width.toDouble() / store.illusts!.height.toDouble();
    return Card(
      margin: const EdgeInsets.all(8.0),
      clipBehavior: Clip.antiAlias,
      child: _buildAnimationWraper(
        context,
        Column(
          children: <Widget>[
            AspectRatio(
              aspectRatio: radio,
              child: Stack(
                children: [
                  Positioned.fill(child: _buildPic(tag, tooLong)),
                  Positioned(
                    top: 5.0,
                    right: 5.0,
                    child: Row(
                      children: [
                        if (userSetting.feedAIBadge &&
                            store.illusts!.illustAIType == 2)
                          _buildAIBadge(context),
                        _buildVisibility(context),
                      ],
                    ),
                  ),
                  // Positioned(
                  //   top: 0,
                  //   left: 0,
                  //   child: CustomPaint(
                  //     size: Size(36, 36),
                  //     painter: TrianglePainter(),
                  //   ),
                  // ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBottom(context),
                if (store.illusts?.series != null) ...[
                  SizedBox(
                    width: double.infinity,
                    child: PaddedTextLink(
                      text: '${store.illusts?.series?.title ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 4.0,
                      ),
                      visualDensity: VisualDensity.standard,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                IllustSeriesPage(id: store.illusts!.series!.id),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAIBadge(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: MediaOverlayBadge(
        label: "AI",
        padding: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 6.0),
        borderRadius: const BorderRadius.all(Radius.circular(6.0)),
        backgroundColor: colorScheme.inverseSurface,
        foregroundColor: colorScheme.onInverseSurface,
        borderColor: colorScheme.inverseSurface,
      ),
    );
  }

  Widget _buildAnimationWraper(BuildContext context, Widget child) {
    return InkWell(
      onLongPress: () {
        _buildLongPressToSaveHint();
      },
      onTap: () {
        _buildInkTap(context, tag);
      },
      child: child,
    );
  }

  _buildLongPressToSaveHint() async {
    if (Platform.isIOS) {
      final firstLongPress = await Prefer.getBool("first_long_press") ?? true;
      if (firstLongPress) {
        await Prefer.setBool("first_long_press", false);
        await showDialog(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: Text(I18n.of(context).long_press_save_title),
              content: Text(I18n.of(context).long_press_save_hint),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(I18n.of(context).ok),
                ),
              ],
            );
          },
        );
      }
    }
    _onLongPressSave();
  }

  Future<void> _buildInkTap(BuildContext context, String heroTag) async {
    HapticUtil.selectionClick();
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        builder: (_) {
          if (iStores != null) {
            return PictureListPage(
              heroString: heroTag,
              store: store,
              lightingStore: _lightingStore,
              iStores: iStores!,
            );
          }
          return IllustLightingPage(
            id: store.illusts!.id,
            heroString: heroTag,
            store: store,
          );
        },
      ),
    );
  }

  Widget _buildBottom(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(
              left: 8.0,
              top: 4,
              bottom: 4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store.illusts!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                  strutStyle: StrutStyle(forceStrutHeight: true, leading: 0),
                ),
                Text(
                  store.illusts!.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                  strutStyle: StrutStyle(forceStrutHeight: true, leading: 0),
                ),
              ],
            ),
          ),
        ),
        Observer(
          builder: (_) {
            Future<void> openBookmarkTags() async {
              HapticUtil.heavy();
              final result = await showModalBottomSheet(
                context: context,
                useSafeArea: true,
                isScrollControlled: true,
                builder: (_) => TagForIllustPage(id: store.illusts!.id),
              );
              if (result?.isNotEmpty ?? false) {
                LPrinter.d(result);
                String restrict = result['restrict'];
                List<String>? tags = result['tags'];
                store.star(restrict: restrict, tags: tags, force: true);
              }
            }

            return AccessibleActionTrigger(
              actionLabel: I18n.of(context).bookmark_tag,
              enableLongPress: false,
              showActionButton: true,
              actionButtonConstraints: const BoxConstraints(
                minWidth: 36,
                minHeight: 44,
              ),
              actionButtonDensity: VisualDensity.compact,
              actionButtonPadding: EdgeInsets.zero,
              onTrigger: store.state == 1 ? null : openBookmarkTags,
              child: StarIcon(
                state: store.state,
                onTap: () async {
                  if (userSetting.saveAfterStar && (store.state == 0)) {
                    saveStore.saveImage(store.illusts!);
                  }
                  // TODO: 添加配置项 开关和过滤器
                  final List<String>? tags;
                  if (userSetting.autoTagWhenStar) {
                    final filters = [RegExp(r"\d+users入り")];
                    tags = store.illusts?.tags
                        .map((tag) => tag.name)
                        .where(
                          (tag) =>
                              !filters.any((regex) => regex.hasMatch(tag)),
                        )
                        .toList();
                  } else {
                    tags = null;
                  }
                  bool success = await store.star(
                    restrict: userSetting.defaultPrivateLike
                        ? "private"
                        : "public",
                    tags: tags,
                  );
                  if (success && userSetting.followAfterStar) {
                    bool followSuccess = await store.followAfterStar();
                    if (followSuccess) {
                      Toaster.showText(
                        "${store.illusts!.user.name} ${I18n.of(context).followed}",
                      );
                    }
                  }
                },
                onLongPress: openBookmarkTags,
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildVisibility(BuildContext context) {
    final label = _cardBadgeLabel();
    final colorScheme = Theme.of(context).colorScheme;
    return Visibility(
      visible: label.isNotEmpty,
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(2.0),
          child: MediaOverlayBadge(
            label: label,
            padding: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 6.0),
            borderRadius: const BorderRadius.all(Radius.circular(6.0)),
            backgroundColor: colorScheme.inverseSurface,
            foregroundColor: colorScheme.onInverseSurface,
            borderColor: colorScheme.inverseSurface,
          ),
        ),
      ),
    );
  }
}
