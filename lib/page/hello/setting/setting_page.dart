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

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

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
        padding: EdgeInsets.fromLTRB(
          tokens.spacingXs,
          tokens.spacingLg,
          tokens.spacingXs,
          tokens.spacingSm,
        ),
      ),
      _buildSectionCard(
        context,
        children: [
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(l10n.history_record),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (BuildContext context) => HistoryPage(
                    initialTabIndex: Constants.type == 1 ? 1 : 0,
                  ),
                ),
              );
            },
          ),
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: Text(l10n.bookmark),
            trailing: const Icon(Icons.chevron_right),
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
          ListTile(
            leading: const Icon(Icons.bookmark_border),
            title: Text(l10n.novel_markers),
            trailing: const Icon(Icons.chevron_right),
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
          ListTile(
            leading: const Icon(Icons.label_outline),
            title: Text(l10n.favorited_tag),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Leader.push(context, BookTagPage()),
          ),
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text(l10n.task_progress),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Leader.push(context, JobPage()),
          ),
        ],
      ),
    ];

    final List<Widget> secondarySections = <Widget>[
      // 3. App Settings
      AppSectionHeader(
        title: l10n.setting,
        padding: EdgeInsets.fromLTRB(
          tokens.spacingXs,
          tokens.spacingLg,
          tokens.spacingXs,
          tokens.spacingSm,
        ),
      ),
      _buildSectionCard(
        context,
        children: [
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(l10n.theme),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => ThemePage()),
              );
            },
          ),
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: Text(l10n.quality_setting),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (BuildContext context) => SettingQualityPage(),
                ),
              );
            },
          ),
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.network_check_outlined),
            title: Text(l10n.network),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Leader.push(
              context,
              const NetworkPage(automaticallyImplyLeading: true),
            ),
          ),
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.block_outlined),
            title: Text(l10n.shielding_settings),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Leader.push(context, ShieldPage()),
          ),
        ],
      ),

      // 4. Data & About
      AppSectionHeader(
        title: l10n.more,
        padding: EdgeInsets.fromLTRB(
          tokens.spacingXs,
          tokens.spacingLg,
          tokens.spacingXs,
          tokens.spacingSm,
        ),
      ),
      _buildSectionCard(
        context,
        children: [
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: Text(l10n.app_data),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Leader.push(context, const DataExportPage()),
          ),
          if (_needBoardSection) ...[
            _buildDivider(colorScheme),
            ListTile(
              leading: const Icon(Icons.campaign_outlined),
              title: Text(l10n.bulletin_board),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Leader.push(
                context,
                BoardPage(boardList: _boardList),
              ),
            ),
          ],
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.about),
            trailing: Observer(
              builder: (context) {
                if (_effectiveHasNewVersion) {
                  return NewVersionChip();
                }
                return const Icon(Icons.chevron_right);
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
                  ListTile(
                    leading: Icon(Icons.logout, color: colorScheme.error),
                    title: Text(
                      l10n.logout,
                      style: TextStyle(color: colorScheme.error),
                    ),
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
        title: Text(l10n.my),
      ),
      body: LayoutBuilder(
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
                        PainterAvatar(
                          url: account.userImage,
                          id: userId,
                          size: const Size(52, 52),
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
                              ],
                            ],
                          ),
                        ),
                        SizedBox(width: tokens.spacingSm),
                        Icon(
                          Icons.switch_account_outlined,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (account.mailAddress.isNotEmpty)
                Padding(
                  padding: EdgeInsetsDirectional.only(end: tokens.spacingXs),
                  child: IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    tooltip: _hideEmail ? l10n.reveal : l10n.hide,
                    onPressed: () {
                      setState(() {
                        _hideEmail = !_hideEmail;
                      });
                    },
                    icon: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _hideEmail
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 64),
                          child: Text(
                            _hideEmail ? l10n.reveal : l10n.hide,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          _buildDivider(colorScheme),
          ListTile(
            leading: const Icon(Icons.manage_accounts_outlined),
            title: Text(l10n.account_message),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (BuildContext context) => AccountEditPage(),
                ),
              );
            },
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
              onPressed: () => Leader.push(context, LoginPage()),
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
      indent: 56,
      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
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
