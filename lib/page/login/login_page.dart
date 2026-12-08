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

import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/page/about/about_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/login/token_page.dart';
import 'package:pixez/page/webview/webview_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/weiss_plugin.dart';
import 'package:pixez_custom_tab/pixez_custom_tab.dart';
import 'package:url_launcher/url_launcher_string.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: l10n.quality_setting,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const SettingQualityPage(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: l10n.about,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const AboutPage()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(tokens.spacingXl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(tokens.radiusLg),
                      child: Image.asset(
                        'assets/images/icon.png',
                        height: 80,
                        width: 80,
                      ),
                    ),
                  ),
                  SizedBox(height: tokens.spacingLg),
                  Text(
                    l10n.login_message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: tokens.spacingXl),
                  FilledButton(
                    onPressed: () async {
                      try {
                        final String url =
                            await OAuthClient.generateWebviewUrl();
                        await _launch(url);
                      } catch (_) {}
                    },
                    child: Text(l10n.login),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  FilledButton.tonal(
                    onPressed: () async {
                      try {
                        final String url = await OAuthClient.generateWebviewUrl(
                          create: true,
                        );
                        await _launch(url);
                      } catch (_) {}
                    },
                    child: Text(l10n.dont_have_account),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  OutlinedButton(
                    onPressed: () async {
                      await showDialog(
                        context: context,
                        anchorPoint:
                            AppFoldableSpec.of(context).dialogAnchorPoint,
                        builder: (context) => TokenPage(),
                      );
                    },
                    child: const Text('Token'),
                  ),
                  SizedBox(height: tokens.spacingSm),
                  TextButton(
                    onPressed: () async {
                      const url = 'https://www.pixiv.net/terms/?page=term';
                      try {
                        await launchUrlString(url);
                      } catch (_) {}
                    },
                    child: Text(l10n.terms),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _launch(String url) async {
    if (Platform.isIOS) {
      final result = await Leader.push(context, WebViewPage(url: url));
      if (result == 'OK' && mounted) {
        Leader.pushUntilHome(context);
      }
      return;
    }
    if (Platform.isMacOS) {
      try {
        CustomTabPlugin.launch(url);
      } catch (e) {
        AppFeedback.showError(e.toString(), context: mounted ? context : null);
      }
      return;
    }
    if (userSetting.oauthNetworkMode.usesCompatibleConnection) {
      await WeissPlugin.start();
      await WeissPlugin.proxy();
      if (!mounted) return;
      Leader.push(context, WebViewPage(url: url));
    } else {
      try {
        CustomTabPlugin.launch(url);
      } catch (e) {
        AppFeedback.showError(e.toString(), context: mounted ? context : null);
      }
    }
  }
}
