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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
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
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/eink_epd_service.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez_app_widget/pixez_app_widget.dart';
import 'package:url_launcher/url_launcher_string.dart';

class SettingQualityPage extends StatefulWidget {
  const SettingQualityPage({super.key});

  @override
  State<SettingQualityPage> createState() => _SettingQualityPageState();
}

class _SettingQualityPageState extends State<SettingQualityPage> {
  final _typeList = ['recom', 'rank', 'follow_illust'];
  int _widgetTypeIndex = -1;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final type = await Prefer.getString('widget_illust_type') ?? 'recom';
    final int index = _typeList.indexOf(type);
    final normalizedType = index == -1 ? 'recom' : type;
    if (mounted) {
      setState(() {
        _widgetTypeIndex = index != -1 ? index : 0;
      });
    }
    await _saveWidgetIllustType(normalizedType);
  }

  Future<void> _saveWidgetIllustType(String type) async {
    await Prefer.setString('widget_illust_type', type);
    try {
      await AppWidgetPlugin.setRecommendType(type);
    } catch (_) {}
  }

  String _welcomePageLabel(BuildContext context, WelcomePageType type) {
    final l10n = I18n.of(context);
    switch (type) {
      case WelcomePageType.home:
        return l10n.home;
      case WelcomePageType.rank:
        return l10n.rank;
      case WelcomePageType.quickView:
        return l10n.quick_view;
      case WelcomePageType.search:
        return l10n.search;
      case WelcomePageType.setting:
        return l10n.setting;
      case WelcomePageType.news:
        return l10n.news;
      case WelcomePageType.bookmark:
        return l10n.bookmark;
      case WelcomePageType.followed:
        return l10n.followed;
    }
  }

  String _eInkRefreshCadenceLabel(BuildContext context, int cadence) {
    final l10n = I18n.of(context);
    return switch (cadence) {
      1 => l10n.eink_full_refresh_every_page,
      0 => l10n.eink_full_refresh_manual_only,
      _ => '$cadence',
    };
  }

  ThemeData _buildGroupedCardTheme(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final ColorScheme colorScheme = baseTheme.colorScheme;
    final AppTokens tokens = AppTokens.of(context);
    final BorderSide existingSide =
        baseTheme.cardTheme.shape is RoundedRectangleBorder
        ? (baseTheme.cardTheme.shape! as RoundedRectangleBorder).side
        : BorderSide.none;
    return baseTheme.copyWith(
      cardTheme: baseTheme.cardTheme.copyWith(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: existingSide,
        ),
      ),
    );
  }

  Widget _buildLeadingBadge(
    BuildContext context,
    IconData icon, {
    Color? containerColor,
    Color? iconColor,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final bool isEInk = userSetting.isEInkMode;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isEInk
            ? Colors.transparent
            : (containerColor ??
                  colorScheme.primaryContainer.withValues(alpha: 0.72)),
        borderRadius: BorderRadius.circular(10),
        border: isEInk
            ? Border.all(color: colorScheme.outlineVariant, width: 1)
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 20,
        color: isEInk
            ? colorScheme.onSurface
            : (iconColor ?? colorScheme.onPrimaryContainer),
      ),
    );
  }

  Widget _buildCardGroup(List<Widget> children) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _buildGroupDivider(
    ColorScheme colorScheme, {
    double indent = 68,
  }) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      endIndent: 16,
      color: userSetting.isEInkMode
          ? colorScheme.outlineVariant
          : colorScheme.outlineVariant.withValues(alpha: 0.45),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);
    final EdgeInsets headerPadding = EdgeInsets.fromLTRB(
      tokens.spacingXs,
      tokens.spacingLg,
      tokens.spacingXs,
      tokens.spacingSm,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.quality_setting)),
      body: Observer(
        builder: (context) {
          final groupedTheme = _buildGroupedCardTheme(context);
          final qualityItems = [l10n.medium, l10n.large, l10n.source];
          final zoomQualityItems = [l10n.large, l10n.source];
          final welcomeItems = userSetting.materialWelcomePages
              .map((type) => _welcomePageLabel(context, type))
              .toList();
          final crossCountItems = ['2', '3', '4', 'Adapt'];
          final taskCountItems = List<String>.generate(10, (i) => '${i + 1}');

          return Theme(
            data: groupedTheme,
            child: AppReadableContainer(
              maxWidth: 720.0,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  tokens.spacingLg + mediaPadding.left,
                  tokens.spacingXs,
                  tokens.spacingLg + mediaPadding.right,
                  tokens.spacingXl + mediaPadding.bottom,
                ),
                children: [
                  AppSectionHeader(
                    title: l10n.setting,
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingXs,
                      tokens.spacingSm,
                      tokens.spacingXs,
                      tokens.spacingSm,
                    ),
                  ),
                  _buildCardGroup([
                    if (Platform.isAndroid) ...[
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 2,
                        ),
                        leading: _buildLeadingBadge(
                          context,
                          Icons.android,
                          containerColor: colorScheme.primaryContainer
                              .withValues(alpha: 0.7),
                          iconColor: colorScheme.onPrimaryContainer,
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        title: Text(l10n.platform_special_setting),
                        subtitle: Text(
                          'For Android',
                          style: TextStyle(color: colorScheme.primary),
                        ),
                        onTap: () {
                          HapticUtil.selectionClick();
                          Leader.push(context, PlatformPage());
                        },
                      ),
                      _buildGroupDivider(colorScheme),
                    ],
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      leading: _buildLeadingBadge(
                        context,
                        Icons.network_check_outlined,
                      ),
                      title: Text(l10n.network),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onTap: () {
                        HapticUtil.selectionClick();
                        Leader.push(
                          context,
                          const NetworkPage(automaticallyImplyLeading: true),
                        );
                      },
                    ),
                    _buildGroupDivider(colorScheme),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 2,
                      ),
                      leading: _buildLeadingBadge(
                        context,
                        Icons.info_outline,
                      ),
                      title: Text(l10n.share_info_format),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onTap: () {
                        HapticUtil.selectionClick();
                        Leader.push(context, const CopyTextPage());
                      },
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildLanguageSelect(context),
                  ]),

                  AppSectionHeader(
                    title: l10n.quality_setting,
                    padding: headerPadding,
                  ),
                  _buildCardGroup([
                    _buildChoiceListTile(
                      context,
                      icon: Icons.feed_outlined,
                      title: l10n.feed_preview_quality,
                      index: userSetting.feedPreviewQuality,
                      items: qualityItems,
                      onChange: (index) =>
                          userSetting.changeFeedPreviewQuality(index),
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.photo_outlined,
                      title: l10n.illustration_detail_page_quality,
                      index: userSetting.pictureQuality,
                      items: qualityItems,
                      onChange: (index) => userSetting.setPictureQuality(index),
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.photo_album_outlined,
                      title: l10n.manga_detail_page_quality,
                      index: userSetting.mangaQuality,
                      items: qualityItems,
                      onChange: (index) => userSetting.setMangaQuality(index),
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.zoom_out_map,
                      title: l10n.large_preview_zoom_quality,
                      index: userSetting.zoomQuality,
                      items: zoomQualityItems,
                      onChange: (index) => userSetting.change(index),
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.home_outlined,
                      title: l10n.welcome_page,
                      index: userSetting.materialWelcomePageIndex,
                      items: welcomeItems,
                      onChange: (index) =>
                          userSetting.setMaterialWelcomePageIndex(index),
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.layers_outlined,
                      title: l10n.layout_mode,
                      index: userSetting.padMode,
                      items: const ['V:H', 'V:V', 'H:H'],
                      onChange: (index) => userSetting.setPadMode(index),
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.stay_primary_portrait,
                      title: l10n.crosscount,
                      index: userSetting.crossAdapt
                          ? 3
                          : userSetting.crossCount - 2,
                      items: crossCountItems,
                      onChange: (index) async {
                        if (index == 3) {
                          await userSetting.setCrossAdapt(true);
                          if (!context.mounted) return;
                          Leader.push(
                            context,
                            const SettingCrossAdpaterPage(h: false),
                          );
                          return;
                        }
                        await userSetting.setCrossAdapt(false);
                        await userSetting.setCrossCount(index + 2);
                      },
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.stay_primary_landscape,
                      title: l10n.crosscount,
                      index: userSetting.hCrossAdapt
                          ? 3
                          : userSetting.hCrossCount - 2,
                      items: crossCountItems,
                      onChange: (index) async {
                        if (index == 3) {
                          await userSetting.setHCrossAdapt(true);
                          if (!context.mounted) return;
                          Leader.push(
                            context,
                            const SettingCrossAdpaterPage(h: true),
                          );
                          return;
                        }
                        await userSetting.setHCrossAdapt(false);
                        userSetting.setHCrossCount(index + 2);
                      },
                    ),
                    _buildGroupDivider(colorScheme),
                    _buildChoiceListTile(
                      context,
                      icon: Icons.task_outlined,
                      title: l10n.max_download_task_running_count,
                      index: userSetting.maxRunningTask - 1,
                      items: taskCountItems,
                      onChange: (index) =>
                          userSetting.setMaxRunningTask(index + 1),
                    ),
                    if (_widgetTypeIndex != -1) ...[
                      _buildGroupDivider(colorScheme),
                      _buildChoiceListTile(
                        context,
                        icon: Icons.widgets_outlined,
                        title: l10n.appwidget_recommend_type,
                        index: _widgetTypeIndex,
                        items: [l10n.recommend, l10n.rank, l10n.news],
                        onChange: (index) async {
                          final type = _typeList[index];
                          setState(() {
                            _widgetTypeIndex = index;
                          });
                          await _saveWidgetIllustType(type);
                        },
                      ),
                    ],
                  ]),

                  AppSectionHeader(
                    title: l10n.novel,
                    padding: headerPadding,
                  ),
                  _buildCardGroup([
                    _buildChoiceListTile(
                      context,
                      icon: Icons.menu_book_outlined,
                      title: l10n.novel_default_reading_mode,
                      index: userSetting.novelReadingMode,
                      items: [
                        l10n.novel_reader_mode_scroll,
                        l10n.novel_reader_mode_paged,
                      ],
                      onChange: (index) =>
                          userSetting.setNovelReadingMode(index),
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.isEInkMode,
                      title: Text(l10n.eink_color_mode),
                      subtitle: Text(l10n.eink_color_mode_subtitle),
                      onChanged: (value) async {
                        HapticUtil.light();
                        await userSetting.setIsEInkMode(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.disableAnimations,
                      title: Text(l10n.disable_animations_mode),
                      subtitle: Text(l10n.disable_animations_mode_subtitle),
                      onChanged: (value) async {
                        HapticUtil.light();
                        await userSetting.setDisableAnimations(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.staggeredListEntrance,
                      title: Text(l10n.staggered_list_entrance),
                      subtitle: Text(l10n.staggered_list_entrance_subtitle),
                      onChanged: (value) async {
                        HapticUtil.light();
                        await userSetting.setStaggeredListEntrance(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.eInkPagedBrowsing,
                      title: Text(l10n.eink_paged_browsing),
                      subtitle: Text(l10n.eink_paged_browsing_subtitle),
                      onChanged: (value) async {
                        HapticUtil.light();
                        await userSetting.setEInkPagedBrowsing(value);
                      },
                    ),
                    if (userSetting.isEInkMode) ...[
                      _buildGroupDivider(colorScheme, indent: 16),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 2,
                        ),
                        leading: _buildLeadingBadge(
                          context,
                          Icons.display_settings_outlined,
                        ),
                        title: Text(l10n.eink_full_refresh_interval),
                        subtitle: Text(l10n.eink_full_refresh_interval_summary),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          tokens.spacingLg,
                          0,
                          tokens.spacingLg,
                          tokens.spacingSm,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Wrap(
                            spacing: tokens.spacingSm,
                            runSpacing: tokens.spacingSm,
                            children: [
                              for (final int cadence in const <int>[
                                1,
                                3,
                                5,
                                10,
                                0,
                              ])
                                ChoiceChip(
                                  label: Text(
                                    _eInkRefreshCadenceLabel(context, cadence),
                                  ),
                                  selected:
                                      userSetting.eInkFullRefreshInterval ==
                                      cadence,
                                  onSelected: (bool isSelected) async {
                                    if (!isSelected) return;
                                    HapticUtil.selectionClick();
                                    await userSetting
                                        .setEInkFullRefreshInterval(cadence);
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          tokens.spacingLg,
                          0,
                          tokens.spacingLg,
                          tokens.spacingMd,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(l10n.eink_manual_full_refresh),
                            onPressed: () {
                              HapticUtil.light();
                              unawaited(EinkEpdService.instance.refreshFull());
                            },
                          ),
                        ),
                      ),
                    ],
                  ]),

                  AppSectionHeader(
                    title: l10n.more,
                    padding: headerPadding,
                  ),
                  _buildCardGroup([
                    SwitchListTile(
                      value: userSetting.isBangs,
                      title: Text(l10n.special_shaped_screen),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setIsBangs(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.longPressSaveConfirm,
                      title: Text(l10n.long_press_save_confirm),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setLongPressSaveConfirm(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.hIsNotAllow,
                      title: const Text('H是不行的！'),
                      onChanged: (value) async {
                        HapticUtil.light();
                        if (!value) {
                          AppFeedback.showMessage(
                            'H是可以的！(ˉ﹃ˉ)',
                            context: context,
                          );
                        }
                        userSetting.setHIsNotAllow(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.isReturnAgainToExit,
                      title: Text(l10n.return_again_to_exit),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setIsReturnAgainToExit(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.swipeChangeArtwork,
                      title: Text(l10n.swipe_to_switch_artworks),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setSwipeChangeArtwork(value);
                      },
                    ),
                    if (Platform.isAndroid || Platform.isIOS) ...[
                      _buildGroupDivider(colorScheme, indent: 16),
                      SwitchListTile(
                        value: userSetting.hapticFeedback,
                        title: Text(l10n.haptic_feedback),
                        onChanged: (value) async {
                          if (value) HapticUtil.light(force: true);
                          userSetting.setHapticFeedback(value);
                        },
                      ),
                    ],
                    if (Platform.isAndroid || Platform.isIOS) ...[
                      _buildGroupDivider(colorScheme, indent: 16),
                      SwitchListTile(
                        value: userSetting.nsfwMask,
                        title: Text(
                          Platform.isIOS
                              ? l10n.recent_screen_mask
                              : l10n.secure_window,
                        ),
                        onChanged: (value) async {
                          HapticUtil.light();
                          userSetting.changeNsfwMask(value);
                        },
                      ),
                    ],
                    if (!Platform.isIOS) ...[
                      _buildGroupDivider(colorScheme, indent: 16),
                      SwitchListTile(
                        value: userSetting.useSaunceNaoWebview,
                        title: Text(l10n.open_saucenao_using_webview),
                        onChanged: (value) async {
                          HapticUtil.light();
                          userSetting.setUseSaunceNaoWebview(value);
                        },
                      ),
                    ],
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.illustDetailSaveSkipLongPress,
                      title: Text(l10n.illust_detail_save_skip_confirm),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setIllustDetailSaveSkipLongPress(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.feedAIBadge,
                      title: Text(l10n.show_feed_ai_badge),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setFeedAIBadge(value);
                      },
                    ),
                    if (!Constants.isGooglePlay && !Platform.isIOS) ...[
                      _buildGroupDivider(colorScheme, indent: 16),
                      SwitchListTile(
                        value:
                            Updater.result == Result.yes &&
                            Updater.latestVersion != null &&
                            userSetting.ignoreUpdateVersion ==
                                Updater.latestVersion,
                        title: Text(l10n.ignore_current_version_update),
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
                    ],
                  ]),

                  AppSectionHeader(
                    title: l10n.bookmark,
                    padding: headerPadding,
                  ),
                  _buildCardGroup([
                    SwitchListTile(
                      value: userSetting.followAfterStar,
                      title: Text(l10n.follow_after_star),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setFollowAfterStar(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.defaultPrivateLike,
                      title: Text(l10n.private_like_by_default),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setDefaultPrivateLike(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.saveAfterStar,
                      title: Text(l10n.automatically_download_when_bookmarking),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setSaveAfterStar(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.starAfterSave,
                      title: Text(l10n.automatically_bookmark_when_downloading),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setStarAfterSave(value);
                      },
                    ),
                    _buildGroupDivider(colorScheme, indent: 16),
                    SwitchListTile(
                      value: userSetting.autoTagWhenStar,
                      title: Text(l10n.automatically_tag_when_bookmarking),
                      onChanged: (value) async {
                        HapticUtil.light();
                        userSetting.setAutoTagWhenStar(value);
                      },
                    ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildChoiceListTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int index,
    required List<String> items,
    required FutureOr<void> Function(int) onChange,
  }) {
    final safeIndex = items.isEmpty ? 0 : index.clamp(0, items.length - 1);
    final selectedLabel = items.isEmpty ? '' : items[safeIndex];
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final bool isEInk = userSetting.isEInkMode;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      minVerticalPadding: 10,
      leading: _buildLeadingBadge(context, icon),
      title: Text(title),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 132),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spacingMd,
            vertical: tokens.spacingXs + 2,
          ),
          decoration: BoxDecoration(
            color: isEInk
                ? colorScheme.surface
                : colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(tokens.radiusFull),
            border: isEInk
                ? Border.all(color: colorScheme.outline, width: 1)
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  selectedLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isEInk
                        ? colorScheme.onSurface
                        : colorScheme.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(width: tokens.spacingXs),
              Icon(
                Icons.unfold_more_rounded,
                size: 16,
                color: isEInk
                    ? colorScheme.onSurface
                    : colorScheme.onSecondaryContainer,
              ),
            ],
          ),
        ),
      ),
      onTap: () async {
        HapticUtil.selectionClick();
        final selected = await showAppChoiceDialog<int>(
          context: context,
          title: title,
          selectedValue: safeIndex,
          cancelLabel: I18n.of(context).cancel,
          options: [
            for (int i = 0; i < items.length; i++)
              AppChoiceOption<int>(value: i, label: items[i]),
          ],
        );
        if (selected == null || selected == safeIndex) return;
        await onChange(selected);
      },
    );
  }

  Widget _buildLanguageSelect(BuildContext context) {
    final langItems = Languages.map((e) => e.language).toList();
    final safeIndex = userSetting.languageNum.clamp(0, Languages.length - 1);
    final sponsors = Languages[safeIndex].sponsors;
    final tokens = AppTokens.of(context);
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildChoiceListTile(
          context,
          icon: Icons.translate,
          title: I18n.of(context).select_language,
          index: safeIndex,
          items: langItems,
          onChange: (index) async {
            await userSetting.setLanguageNum(index);
          },
        ),
        if (sponsors.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.spacingLg,
              0,
              tokens.spacingLg,
              tokens.spacingSm,
            ),
            child: Wrap(
              spacing: tokens.spacingSm,
              runSpacing: tokens.spacingXs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final sponsor in sponsors)
                  ActionChip(
                    avatar: CircleAvatar(
                      backgroundImage: NetworkImage(sponsor.avatar),
                    ),
                    label: Text(
                      sponsor.name,
                      style: theme.textTheme.labelMedium,
                    ),
                    onPressed: () {
                      try {
                        if (Platform.isAndroid && !Constants.isGooglePlay) {
                          launchUrlString(sponsor.uri);
                        }
                      } catch (_) {}
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
