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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/new_version_chip.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/updater.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/account.dart';
import 'package:pixez/models/board_info.dart';
import 'package:pixez/models/glance_illust_persist.dart';
import 'package:pixez/page/about/about_page.dart';
import 'package:pixez/page/account/edit/account_edit_page.dart';
import 'package:pixez/page/account/select/account_select_page.dart';
import 'package:pixez/page/board/board_page.dart';
import 'package:pixez/page/book/tag/book_tag_page.dart';
import 'package:pixez/page/hello/main_shell.dart' show MainShellScope;
import 'package:pixez/page/hello/setting/data_export_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/history/history_page.dart';
import 'package:pixez/page/login/login_page.dart';
import 'package:pixez/page/network/network_page.dart';
import 'package:pixez/page/novel/marker/novel_markers_page.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/page/task/job_page.dart';
import 'package:pixez/page/theme/theme_page.dart';
import 'package:pixez/page/user/bookmark/personal_favorites_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  bool _hideEmail = true;
  bool _needBoardSection = false;
  List<BoardInfo> _boardList = [];

  bool get _effectiveHasNewVersion {
    // Always read the MobX observable before short-circuiting so the Observer
    // widget tracks userSetting.ignoreUpdateVersion cleanly.
    final String? ignoredVersion = userSetting.ignoreUpdateVersion;
    return Updater.result == Result.yes &&
        Updater.latestVersion != ignoredVersion;
  }

  @override
  void initState() {
    super.initState();
    _initMethod();
    _fetchBoard();
  }

  Future<void> _initMethod() async {
    if (Constants.isGooglePlay || Platform.isIOS) return;
    if (Updater.result != Result.timeout) return;
    try {
      await Updater.check();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  ThemeData _buildSettingsCardTheme(BuildContext context) {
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

  Widget _buildLeadingIconBadge(
    BuildContext context, {
    required IconData icon,
    Color? containerColor,
    Color? iconColor,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final bool isEInk = userSetting.isEInkMode;
    final Color resolvedBg = isEInk
        ? Colors.transparent
        : (containerColor ??
              colorScheme.primaryContainer.withValues(alpha: 0.72));
    final Color resolvedFg = isEInk
        ? colorScheme.onSurface
        : (iconColor ?? colorScheme.onPrimaryContainer);

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: resolvedBg,
        borderRadius: BorderRadius.circular(10),
        border: isEInk
            ? Border.all(color: colorScheme.outlineVariant, width: 1)
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 20, color: resolvedFg),
    );
  }

  Widget _buildSettingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    Color? badgeColor,
    Color? iconColor,
    Color? titleColor,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      minVerticalPadding: 10,
      leading: _buildLeadingIconBadge(
        context,
        icon: icon,
        containerColor: badgeColor,
        iconColor: iconColor,
      ),
      title: Text(
        title,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: titleColor ?? colorScheme.onSurface,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing:
          trailing ??
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
      onTap: () {
        HapticUtil.selectionClick();
        onTap();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final settingsTheme = _buildSettingsCardTheme(context);

    final EdgeInsets sectionHeaderPadding = EdgeInsets.fromLTRB(
      tokens.spacingXs,
      tokens.spacingLg,
      tokens.spacingXs,
      tokens.spacingSm,
    );

    final List<Widget> primarySections = <Widget>[
      // 1. Account Card
      Observer(
        builder: (context) {
          final account = accountStore.now;
          if (account != null) {
            return _buildAccountCard(context, account);
          }
          return _buildGuestAccountCard(context);
        },
      ),

      // 2. My Content
      AppSectionHeader(
        title: l10n.personal,
        padding: sectionHeaderPadding,
      ),
      _buildSectionCard(
        context,
        children: [
          _buildSettingsTile(
            context,
            icon: Icons.history,
            title: l10n.history_record,
            onTap: () => Leader.push(
              context,
              HistoryPage(
                initialTabIndex: Constants.type == 1 ? 1 : 0,
              ),
            ),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.favorite_border,
            title: l10n.bookmark,
            onTap: () => Leader.push(
              context,
              PersonalFavoritesPage(
                initialTabIndex: Constants.type == 1 ? 1 : 0,
              ),
              icon: const Icon(Icons.favorite_border),
              title: Text(l10n.bookmark),
            ),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.bookmark_border,
            title: l10n.novel_markers,
            onTap: () => Leader.push(
              context,
              Scaffold(
                appBar: AppBar(title: Text(l10n.novel_markers)),
                body: const NovelMarkersPage(),
              ),
              icon: const Icon(Icons.bookmark_border),
              title: Text(l10n.novel_markers),
            ),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.label_outline,
            title: l10n.favorited_tag,
            onTap: () => Leader.push(context, BookTagPage()),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.download_outlined,
            title: l10n.task_progress,
            onTap: () => Leader.push(context, JobPage()),
          ),
        ],
      ),
    ];

    final List<Widget> secondarySections = <Widget>[
      // 3. App Settings
      AppSectionHeader(
        title: l10n.setting,
        padding: sectionHeaderPadding,
      ),
      _buildSectionCard(
        context,
        children: [
          _buildSettingsTile(
            context,
            icon: Icons.palette_outlined,
            title: l10n.theme,
            onTap: () => Leader.push(context, ThemePage()),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.tune_outlined,
            title: l10n.quality_setting,
            onTap: () => Leader.push(context, const SettingQualityPage()),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.network_check_outlined,
            title: l10n.network,
            onTap: () => Leader.push(
              context,
              const NetworkPage(automaticallyImplyLeading: true),
            ),
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.block_outlined,
            title: l10n.shielding_settings,
            onTap: () => Leader.push(context, ShieldPage()),
          ),
        ],
      ),

      // 4. Data & About
      AppSectionHeader(
        title: l10n.more,
        padding: sectionHeaderPadding,
      ),
      _buildSectionCard(
        context,
        children: [
          _buildSettingsTile(
            context,
            icon: Icons.folder_open_outlined,
            title: l10n.app_data,
            onTap: () => Leader.push(context, const DataExportPage()),
          ),
          if (_needBoardSection) ...[
            _buildDivider(colorScheme),
            _buildSettingsTile(
              context,
              icon: Icons.campaign_outlined,
              title: l10n.bulletin_board,
              badgeColor: colorScheme.tertiaryContainer.withValues(alpha: 0.75),
              iconColor: colorScheme.onTertiaryContainer,
              onTap: () => Leader.push(
                context,
                BoardPage(boardList: _boardList),
              ),
            ),
          ],
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.info_outline,
            title: l10n.about,
            trailing: Observer(
              builder: (context) {
                if (_effectiveHasNewVersion) {
                  return NewVersionChip();
                }
                return Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                );
              },
            ),
            onTap: () => Leader.push(
              context,
              AboutPage(newVersion: _effectiveHasNewVersion),
            ),
          ),
          Observer(
            builder: (context) {
              if (accountStore.now == null) {
                return const SizedBox.shrink();
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDivider(colorScheme),
                  _buildSettingsTile(
                    context,
                    icon: Icons.logout,
                    title: l10n.logout,
                    badgeColor: colorScheme.errorContainer.withValues(
                      alpha: 0.75,
                    ),
                    iconColor: colorScheme.onErrorContainer,
                    titleColor: colorScheme.error,
                    trailing: const SizedBox.shrink(),
                    onTap: () => _showLogoutDialog(context),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          l10n.my,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Theme(
        data: settingsTheme,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final MediaQueryData? mq = MediaQuery.maybeOf(context);
            final EdgeInsets mediaPadding = mq?.padding ?? EdgeInsets.zero;
            final TextDirection textDirection =
                Directionality.maybeOf(context) ?? TextDirection.ltr;
            final bool isRtl = textDirection == TextDirection.rtl;
            final double scopeStartOffset =
                MainShellScope.maybeOf(context)?.contentStartOffset ?? 0.0;
            // Use the exact measured rail width (`mq.size.width - constraints.maxWidth`)
            // whenever the leading rail is visible in LTR, so long localized labels or
            // large font scales never drift the hinge divider off the physical crease.
            final double contentStartOffset =
                (!isRtl &&
                    scopeStartOffset > 0.0 &&
                    mq != null &&
                    constraints.maxWidth.isFinite &&
                    constraints.maxWidth < mq.size.width)
                ? (mq.size.width - constraints.maxWidth)
                : scopeStartOffset;
            final AppFoldableSpec spec = AppFoldableSpec.resolve(
              Size(
                constraints.maxWidth,
                constraints.maxHeight.isFinite
                    ? constraints.maxHeight
                    : (mq?.size.height ??
                          AppFoldableSpec.fallback.viewportSize.height),
              ),
              mq?.displayFeatures ?? const [],
              mediaPadding,
              textDirection,
              contentStartOffset,
            );
            final double effectiveWindowWidth =
                mq?.size.width ?? constraints.maxWidth;
            final bool useTwoPane =
                (spec.preferTwoPane && constraints.maxWidth >= 660.0) ||
                (!spec.isTabletop &&
                    effectiveWindowWidth >= 760.0 &&
                    constraints.maxWidth >= 660.0);

            if (!useTwoPane) {
              final EdgeInsets listPadding = EdgeInsets.fromLTRB(
                tokens.spacingLg + mediaPadding.left,
                tokens.spacingSm,
                tokens.spacingLg + mediaPadding.right,
                tokens.spacingXl + mediaPadding.bottom,
              );
              return AppReadableContainer(
                maxWidth: 720.0,
                child: ListView(
                  padding: listPadding,
                  children: <Widget>[
                    ...primarySections,
                    ...secondarySections,
                  ],
                ),
              );
            }

            final EdgeInsets primaryListPadding = EdgeInsets.fromLTRB(
              tokens.spacingLg + (isRtl ? 0.0 : mediaPadding.left),
              tokens.spacingSm,
              tokens.spacingLg + (isRtl ? mediaPadding.right : 0.0),
              tokens.spacingXl + mediaPadding.bottom,
            );
            final EdgeInsets secondaryListPadding = EdgeInsets.fromLTRB(
              tokens.spacingLg + (isRtl ? mediaPadding.left : 0.0),
              tokens.spacingSm,
              tokens.spacingLg + (isRtl ? 0.0 : mediaPadding.right),
              tokens.spacingXl + mediaPadding.bottom,
            );

            return AppAdaptiveTwoPane(
              spec: spec,
              primaryRatio: 0.48,
              allowTabletop: false,
              forceTwoPane: true,
              primary: ListView(
                padding: primaryListPadding,
                children: primarySections,
              ),
              secondary: ListView(
                padding: secondaryListPadding,
                children: secondarySections,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAccountCard(BuildContext context, AccountPersist account) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final userId = int.tryParse(account.userId) ?? 0;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: InkWell(
                  onTap: () {
                    HapticUtil.selectionClick();
                    Leader.push(
                      context,
                      AccountSelectPage(),
                      rootNavigator: true,
                    );
                  },
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spacingLg,
                      tokens.spacingLg,
                      account.mailAddress.isNotEmpty
                          ? tokens.spacingXs
                          : tokens.spacingLg,
                      tokens.spacingLg,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorScheme.primary.withValues(
                                alpha: userSetting.isEInkMode ? 1.0 : 0.45,
                              ),
                              width: 1.5,
                            ),
                          ),
                          child: PainterAvatar(
                            url: account.userImage,
                            id: userId,
                            size: const Size(52, 52),
                          ),
                        ),
                        SizedBox(width: tokens.spacingMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                account.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (account.mailAddress.isNotEmpty) ...[
                                SizedBox(height: tokens.spacingXs),
                                Text(
                                  _hideEmail
                                      ? account.hiddenEmail()
                                      : account.mailAddress,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ] else if (account.account.isNotEmpty) ...[
                                SizedBox(height: tokens.spacingXs),
                                Text(
                                  '@${account.account}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (account.mailAddress.isEmpty) ...[
                          SizedBox(width: tokens.spacingSm),
                          Icon(
                            Icons.switch_account_outlined,
                            size: 20,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (account.mailAddress.isNotEmpty)
                Padding(
                  padding: EdgeInsetsDirectional.only(end: tokens.spacingSm),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.primary,
                      backgroundColor: userSetting.isEInkMode
                          ? Colors.transparent
                          : colorScheme.primaryContainer.withValues(
                              alpha: 0.45,
                            ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(48, 36),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      shape: StadiumBorder(
                        side: userSetting.isEInkMode
                            ? BorderSide(color: colorScheme.outlineVariant)
                            : BorderSide.none,
                      ),
                    ),
                    onPressed: () {
                      HapticUtil.selectionClick();
                      setState(() {
                        _hideEmail = !_hideEmail;
                      });
                    },
                    icon: Icon(
                      _hideEmail
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 16,
                    ),
                    label: Text(
                      _hideEmail ? l10n.reveal : l10n.hide,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          _buildDivider(colorScheme),
          _buildSettingsTile(
            context,
            icon: Icons.manage_accounts_outlined,
            title: l10n.account_message,
            onTap: () => Leader.push(context, AccountEditPage()),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestAccountCard(BuildContext context) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(tokens.spacingLg),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.person_outline,
                color: colorScheme.onSecondaryContainer,
              ),
            ),
            SizedBox(width: tokens.spacingMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.login,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: tokens.spacingXs),
                  Text(
                    l10n.login_message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: tokens.spacingSm),
            FilledButton(
              onPressed: () {
                HapticUtil.selectionClick();
                Leader.push(context, LoginPage());
              },
              child: Text(l10n.login),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard(
    BuildContext context, {
    required List<Widget> children,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  Widget _buildDivider(ColorScheme colorScheme) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 68,
      endIndent: 16,
      color: userSetting.isEInkMode
          ? colorScheme.outlineVariant
          : colorScheme.outlineVariant.withValues(alpha: 0.45),
    );
  }

  Future<void> _showLogoutDialog(BuildContext context) async {
    final l10n = I18n.of(context);
    final result = await showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.logout),
          content: Text(l10n.logout_message),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.cancel),
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
            ),
            FilledButton(
              child: Text(l10n.ok),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
            ),
          ],
        );
      },
    );
    if (result == true) {
      accountStore.deleteAll();
    }
  }

  void cleanGlanceData() async {
    GlanceIllustPersistProvider glanceIllustPersistProvider =
        GlanceIllustPersistProvider();
    await glanceIllustPersistProvider.open();
    await glanceIllustPersistProvider.deleteAll();
    await glanceIllustPersistProvider.close();
  }

  Future<void> _fetchBoard() async {
    try {
      if (BoardInfo.boardDataLoaded) {
        if (mounted) {
          setState(() {
            _boardList = BoardInfo.boardList;
            _needBoardSection = _boardList.isNotEmpty;
          });
        }
        return;
      }
      final list = await BoardInfo.load();
      if (!mounted) return;
      setState(() {
        BoardInfo.boardDataLoaded = true;
        _boardList = list;
        _needBoardSection = _boardList.isNotEmpty;
      });
    } catch (_) {}
  }
}
