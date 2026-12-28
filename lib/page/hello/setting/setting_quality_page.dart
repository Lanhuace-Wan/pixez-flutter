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

import 'dart:async';
import 'dart:io';

import 'package:pixez/er/toaster.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez_app_widget/pixez_app_widget.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/about/languages.dart';
import 'package:pixez/page/hello/setting/copy_text_page.dart';
import 'package:pixez/page/hello/setting/setting_cross_adapter_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/platform/platform_page.dart';
import 'package:pixez/store/welcome_page_type.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:url_launcher/url_launcher_string.dart';

class SettingQualityPage extends StatefulWidget {
  @override
  _SettingQualityPageState createState() => _SettingQualityPageState();
}

class _SettingQualityPageState extends State<SettingQualityPage>
    with TickerProviderStateMixin {
  final _typeList = ["recom", "rank", "follow_illust"];
  int _widgetTypeIndex = -1;

  @override
  void initState() {
    _initData();
    super.initState();
  }

  _initData() async {
    final type = await Prefer.getString("widget_illust_type") ?? "recom";
    int index = _typeList.indexOf(type);
    final normalizedType = index == -1 ? "recom" : type;
    if (index != -1) {
      setState(() {
        _widgetTypeIndex = index;
      });
    } else {
      setState(() {
        _widgetTypeIndex = 0;
      });
    }
    await _saveWidgetIllustType(normalizedType);
  }

  Future<void> _saveWidgetIllustType(String type) async {
    await Prefer.setString("widget_illust_type", type);
    try {
      await AppWidgetPlugin.setRecommendType(type);
    } catch (e) {}
  }

  String _welcomePageLabel(BuildContext context, WelcomePageType type) {
    switch (type) {
      case WelcomePageType.home:
        return I18n.of(context).home;
      case WelcomePageType.rank:
        return I18n.of(context).rank;
      case WelcomePageType.quickView:
        return I18n.of(context).quick_view;
      case WelcomePageType.search:
        return I18n.of(context).search;
      case WelcomePageType.setting:
        return I18n.of(context).setting;
      case WelcomePageType.news:
        return I18n.of(context).news;
      case WelcomePageType.bookmark:
        return I18n.of(context).bookmark;
      case WelcomePageType.followed:
        return I18n.of(context).followed;
    }
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(I18n.of(context).quality_setting)),
      body: Observer(
        builder: (context) {
          final portraitIndex = userSetting.crossAdapt
              ? 3
              : (userSetting.crossCount - 2).clamp(0, 2);
          final landscapeIndex = userSetting.hCrossAdapt
              ? 3
              : (userSetting.hCrossCount - 2).clamp(0, 2);
          final maxTaskIndex = (userSetting.maxRunningTask - 1).clamp(0, 9);
          return Container(
            child: ListView(
              children: [
                _buildSectionHeader(context, I18n.of(context).section_general),
                if (Platform.isAndroid)
                  ListTile(
                    leading: const Icon(Icons.android),
                    trailing: const Icon(Icons.arrow_right),
                    title: Text(I18n.of(context).platform_special_setting),
                    subtitle: Text(
                      I18n.of(context).for_android,
                      style: TextStyle(color: colorScheme.primary),
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (context) => PlatformPage()),
                      );
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.network_check),
                  title: Text(I18n.of(context).network),
                  trailing: const Icon(Icons.arrow_right),
                  onTap: () => Leader.push(
                    context,
                    NetworkPage(automaticallyImplyLeading: true),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(I18n.of(context).share_info_format),
                  trailing: const Icon(Icons.arrow_right),
                  onTap: () => Leader.push(context, CopyTextPage()),
                ),
                _buildLanguageSelect(context),
                _buildSectionHeader(
                  context,
                  I18n.of(context).section_display_and_layout,
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.feed),
                  title: Text(I18n.of(context).feed_preview_quality),
                  index: userSetting.feedPreviewQuality,
                  items: [
                    I18n.of(context).medium,
                    I18n.of(context).large,
                    I18n.of(context).source,
                  ],
                  onChange: (index) {
                    userSetting.changeFeedPreviewQuality(index);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.photo),
                  title: Text(
                    I18n.of(context).illustration_detail_page_quality,
                  ),
                  index: userSetting.pictureQuality,
                  items: [
                    I18n.of(context).medium,
                    I18n.of(context).large,
                    I18n.of(context).source,
                  ],
                  onChange: (index) {
                    userSetting.setPictureQuality(index);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.photo_album),
                  title: Text(I18n.of(context).manga_detail_page_quality),
                  index: userSetting.mangaQuality,
                  items: [
                    I18n.of(context).medium,
                    I18n.of(context).large,
                    I18n.of(context).source,
                  ],
                  onChange: (index) {
                    userSetting.setMangaQuality(index);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.zoom_out_map),
                  title: Text(I18n.of(context).large_preview_zoom_quality),
                  index: userSetting.zoomQuality,
                  items: [I18n.of(context).large, I18n.of(context).source],
                  onChange: (index) {
                    userSetting.change(index);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.home),
                  title: Text(I18n.of(context).welcome_page),
                  index: userSetting.materialWelcomePageIndex,
                  items: userSetting.materialWelcomePages
                      .map((type) => _welcomePageLabel(context, type))
                      .toList(),
                  onChange: (index) {
                    userSetting.setMaterialWelcomePageIndex(index);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.layers_outlined),
                  title: Text(I18n.of(context).layout_mode),
                  index: userSetting.padMode,
                  items: [
                    I18n.of(context).layout_mode_auto,
                    I18n.of(context).layout_mode_single_pane,
                    I18n.of(context).layout_mode_split_pane,
                  ],
                  onChange: (index) {
                    userSetting.setPadMode(index);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.stay_primary_portrait),
                  title: Text(I18n.of(context).portrait_crosscount),
                  index: portraitIndex,
                  items: ['2', '3', '4', I18n.of(context).adapt],
                  allowReselect: true,
                  onChange: (index) async {
                    if (index == 3) {
                      if (!userSetting.crossAdapt) {
                        await userSetting.setCrossAdapt(true);
                      }
                      if (!mounted) return;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) =>
                              const SettingCrossAdpaterPage(h: false),
                        ),
                      );
                      return;
                    }
                    final nextCount = index + 2;
                    if (!userSetting.crossAdapt &&
                        userSetting.crossCount == nextCount) {
                      return;
                    }
                    await userSetting.setCrossAdapt(false);
                    await userSetting.setCrossCount(nextCount);
                    if (!mounted) return;
                    Toaster.showText(I18n.of(context).need_to_restart_app);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.stay_primary_landscape),
                  title: Text(I18n.of(context).landscape_crosscount),
                  index: landscapeIndex,
                  items: ['2', '3', '4', I18n.of(context).adapt],
                  allowReselect: true,
                  onChange: (index) async {
                    if (index == 3) {
                      if (!userSetting.hCrossAdapt) {
                        await userSetting.setHCrossAdapt(true);
                      }
                      if (!mounted) return;
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) =>
                              const SettingCrossAdpaterPage(h: true),
                        ),
                      );
                      return;
                    }
                    final nextCount = index + 2;
                    if (!userSetting.hCrossAdapt &&
                        userSetting.hCrossCount == nextCount) {
                      return;
                    }
                    await userSetting.setHCrossAdapt(false);
                    await userSetting.setHCrossCount(nextCount);
                    if (!mounted) return;
                    Toaster.showText(I18n.of(context).need_to_restart_app);
                  },
                ),
                _SettingSelectTile(
                  leading: const Icon(Icons.task),
                  title: Text(I18n.of(context).max_download_task_running_count),
                  index: maxTaskIndex,
                  items: List<String>.generate(10, (i) => "${i + 1}"),
                  onChange: (index) {
                    userSetting.setMaxRunningTask(index + 1);
                  },
                ),
                if (_widgetTypeIndex != -1)
                  _SettingSelectTile(
                    leading: const Icon(Icons.widgets),
                    title: Text(I18n.of(context).appwidget_recommend_type),
                    index: _widgetTypeIndex,
                    items: [
                      I18n.of(context).recommend,
                      I18n.of(context).rank,
                      I18n.of(context).news,
                    ],
                    onChange: (index) async {
                      final type = _typeList[index];
                      setState(() {
                        _widgetTypeIndex = index;
                      });
                      await _saveWidgetIllustType(type);
                    },
                  ),
                _buildSectionHeader(context, I18n.of(context).section_behavior),
                SwitchListTile(
                  value: userSetting.isBangs,
                  title: Text(I18n.of(context).special_shaped_screen),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setIsBangs(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.longPressSaveConfirm,
                  title: Text(I18n.of(context).long_press_save_confirm),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setLongPressSaveConfirm(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.hIsNotAllow,
                  title: Text(I18n.of(context).no_h),
                  onChanged: (value) async {
                    HapticUtil.light();
                    if (!value) {
                      Toaster.showText(I18n.of(context).allow_h_toast);
                    }
                    userSetting.setHIsNotAllow(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.isReturnAgainToExit,
                  title: Text(I18n.of(context).return_again_to_exit),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setIsReturnAgainToExit(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.swipeChangeArtwork,
                  title: Text(I18n.of(context).swipe_to_switch_artworks),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setSwipeChangeArtwork(value);
                  },
                ),
                if (Platform.isAndroid || Platform.isIOS)
                  SwitchListTile(
                    value: userSetting.hapticFeedback,
                    title: Text(I18n.of(context).haptic_feedback),
                    onChanged: (value) async {
                      if (value) HapticUtil.light(force: true);
                      userSetting.setHapticFeedback(value);
                    },
                  ),
                if (Platform.isAndroid || Platform.isIOS)
                  SwitchListTile(
                    value: userSetting.nsfwMask,
                    title: Text(
                      Platform.isIOS
                          ? I18n.of(context).recent_screen_mask
                          : I18n.of(context).secure_window,
                    ),
                    onChanged: (value) async {
                      HapticUtil.light();
                      userSetting.changeNsfwMask(value);
                    },
                  ),
                if (!Platform.isIOS)
                  SwitchListTile(
                    value: userSetting.useSaunceNaoWebview,
                    title: Text(I18n.of(context).open_saucenao_using_webview),
                    onChanged: (value) async {
                      HapticUtil.light();
                      userSetting.setUseSaunceNaoWebview(value);
                    },
                  ),
                SwitchListTile(
                  value: userSetting.illustDetailSaveSkipLongPress,
                  title: Text(I18n.of(context).illust_detail_save_skip_confirm),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setIllustDetailSaveSkipLongPress(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.feedAIBadge,
                  title: Text(I18n.of(context).show_feed_ai_badge),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setFeedAIBadge(value);
                  },
                ),
                if (!Constants.isGooglePlay && !Platform.isIOS)
                  SwitchListTile(
                    value: Updater.result == Result.yes &&
                        Updater.latestVersion != null &&
                        userSetting.ignoreUpdateVersion == Updater.latestVersion,
                    title: Text(I18n.of(context).ignore_current_version_update),
                    onChanged: (value) async {
                      HapticUtil.light();
                      if (value) {
                        if (Updater.latestVersion == null) {
                          await Updater.check();
                        }
                        if (Updater.result == Result.yes &&
                            Updater.latestVersion != null) {
                          await userSetting.setIgnoreUpdateVersion(
                            Updater.latestVersion,
                          );
                        }
                      } else {
                        await userSetting.setIgnoreUpdateVersion(null);
                      }
                    },
                  ),
                _buildSectionHeader(
                  context,
                  I18n.of(context).section_bookmarks_and_downloads,
                ),
                SwitchListTile(
                  value: userSetting.followAfterStar,
                  title: Text(I18n.of(context).follow_after_star),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setFollowAfterStar(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.defaultPrivateLike,
                  title: Text(I18n.of(context).private_like_by_default),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setDefaultPrivateLike(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.saveAfterStar,
                  title: Text(
                    I18n.of(context).automatically_download_when_bookmarking,
                  ),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setSaveAfterStar(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.starAfterSave,
                  title: Text(
                    I18n.of(context).automatically_bookmark_when_downloading,
                  ),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setStarAfterSave(value);
                  },
                ),
                SwitchListTile(
                  value: userSetting.autoTagWhenStar,
                  title: Text(
                    I18n.of(context).automatically_tag_when_bookmarking,
                  ),
                  onChanged: (value) async {
                    HapticUtil.light();
                    userSetting.setAutoTagWhenStar(value);
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildLanguageSelect(BuildContext context) {
    final languageIndex = userSetting.languageNum.clamp(0, Languages.length - 1);
    final langsponsors = Languages[languageIndex].sponsors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SettingSelectTile(
          leading: const Icon(Icons.translate),
          title: Text(I18n.of(context).language),
          index: languageIndex,
          items: Languages.map((e) => e.language).toList(),
          onChange: (index) async {
            await userSetting.setLanguageNum(index);
          },
        ),
        if (langsponsors.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _buildLanguageTranlators(langsponsors),
          ),
      ],
    );
  }

  Widget _buildLanguageTranlators(List<Sponsor> langsponsors) {
    return Wrap(
      spacing: 8.0,
      runSpacing: 4.0,
      children: [
        for (final langsponsor in langsponsors)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              try {
                if (Platform.isAndroid && !Constants.isGooglePlay) {
                  launchUrlString(langsponsor.uri);
                }
              } catch (e) {}
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: CircleAvatar(
                      backgroundImage: NetworkImage(langsponsor.avatar),
                      onBackgroundImageError: (_, __) {},
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text(langsponsor.name),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SettingSelectTile extends StatefulWidget {
  final Widget? leading;
  final Widget title;
  final int index;
  final List<String> items;
  final FutureOr<void> Function(int) onChange;
  final bool allowReselect;

  const _SettingSelectTile({
    this.leading,
    required this.title,
    required this.index,
    required this.items,
    required this.onChange,
    this.allowReselect = false,
  });

  @override
  State<_SettingSelectTile> createState() => _SettingSelectTileState();
}

class _SettingSelectTileState extends State<_SettingSelectTile> {
  final MenuController _menuController = MenuController();

  void _toggleMenu() {
    HapticUtil.selectionClick();
    if (_menuController.isOpen) {
      _menuController.close();
    } else {
      _menuController.open();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: widget.leading,
      title: widget.title,
      onTap: _toggleMenu,
      trailing: SettingSelectMenu(
        controller: _menuController,
        index: widget.index,
        items: widget.items,
        allowReselect: widget.allowReselect,
        onChange: widget.onChange,
      ),
    );
  }
}

class SettingSelectMenu extends StatefulWidget {
  final int index;
  final List<String> items;
  final FutureOr<void> Function(int) onChange;
  final MenuController? controller;
  final bool allowReselect;

  const SettingSelectMenu({
    super.key,
    required this.index,
    required this.items,
    required this.onChange,
    this.controller,
    this.allowReselect = false,
  });

  @override
  State<SettingSelectMenu> createState() => _SettingSelectMenuState();
}

class _SettingSelectMenuState extends State<SettingSelectMenu> {
  int _index = 0;
  late List<String> _items;
  late MenuController _internalController;

  MenuController get _effectiveController =>
      widget.controller ?? _internalController;

  @override
  void initState() {
    super.initState();
    _items = widget.items;
    _index = widget.index;
    _internalController = MenuController();
  }

  @override
  void didUpdateWidget(covariant SettingSelectMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index || oldWidget.items != widget.items) {
      setState(() {
        _index = widget.index;
        _items = widget.items;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final safeIndex = _items.isEmpty ? 0 : _index.clamp(0, _items.length - 1);
    final selectedLabel = _items.isEmpty ? '' : _items[safeIndex];

    return MenuAnchor(
      controller: _effectiveController,
      menuChildren: [
        for (int i = 0; i < _items.length; i++)
          MenuItemButton(
            leadingIcon: i == safeIndex
                ? Icon(Icons.check, color: colorScheme.primary)
                : const SizedBox(width: 24),
            onPressed: () async {
              HapticUtil.selectionClick();
              if (i == safeIndex && !widget.allowReselect) {
                return;
              }
              if (i != safeIndex) {
                setState(() {
                  _index = i;
                });
              }
              await widget.onChange(i);
            },
            child: Text(_items[i]),
          ),
      ],
      builder: (context, controller, child) {
        return Card(
          elevation: 0.0,
          margin: EdgeInsets.zero,
          color: colorScheme.secondaryContainer,
          child: InkWell(
            onTap: () {
              HapticUtil.selectionClick();
              if (controller.isOpen) {
                controller.close();
              } else {
                controller.open();
              }
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 90, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 8.0,
                  horizontal: 12.0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      selectedLabel,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 4.0),
                    Icon(
                      Icons.arrow_drop_down,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
