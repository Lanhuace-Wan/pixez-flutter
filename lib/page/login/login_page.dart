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
import 'package:pixez_custom_tab/pixez_custom_tab.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/oauth_client.dart';
import 'package:pixez/page/about/about_page.dart';
import 'package:pixez/page/hello/setting/setting_quality_page.dart';
import 'package:pixez/page/login/token_page.dart';
import 'package:pixez/page/webview/webview_page.dart';
import 'package:pixez/weiss_plugin.dart';
import 'package:url_launcher/url_launcher_string.dart';

enum _LoginLaunchAction { login, createAccount }

class LoginPage extends StatefulWidget {
  @visibleForTesting
  final Future<void> Function(String url)? launchHandler;

  @visibleForTesting
  final Future<String> Function({bool create})? webviewUrlGenerator;

  const LoginPage({
    super.key,
    this.launchHandler,
    this.webviewUrlGenerator,
  });

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  _LoginLaunchAction? _launchingAction;

  bool get _isLaunching => _launchingAction != null;

  Future<void> _startOAuth(_LoginLaunchAction action) async {
    if (_isLaunching) return;
    setState(() {
      _launchingAction = action;
    });
    try {
      final create = action == _LoginLaunchAction.createAccount;
      final url = widget.webviewUrlGenerator != null
          ? await widget.webviewUrlGenerator!(create: create)
          : await OAuthClient.generateWebviewUrl(create: create);
      if (!mounted) return;
      if (widget.launchHandler != null) {
        await widget.launchHandler!(url);
      } else {
        await _launch(url);
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _launchingAction = null;
        });
      }
    }
  }

  Widget _buildButtonLabel(String text, bool isLoading) {
    if (!isLoading) return Text(text);
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            PixEzIconButton(
              icon: const Icon(Icons.settings),
              semanticLabel: I18n.of(context).quality_setting,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => SettingQualityPage()),
                );
              },
            ),
            PixEzIconButton(
              icon: const Icon(Icons.info_outline),
              semanticLabel: I18n.of(context).about,
              onPressed: () {
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (context) => AboutPage()));
              },
            ),
          ],
        ),
      ),
      appBar: AppBar(elevation: 0.0, backgroundColor: Colors.transparent),
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: Builder(
        builder: (context) {
          return _buildBody(context);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + kToolbarHeight,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.zero,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 20),
            Image.asset('assets/images/icon.png', height: 80, width: 80),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: _isLaunching
                              ? null
                              : () => _startOAuth(_LoginLaunchAction.login),
                          child: _buildButtonLabel(
                            I18n.of(context).login,
                            _launchingAction == _LoginLaunchAction.login,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.tonal(
                          onPressed: _isLaunching
                              ? null
                              : () => _startOAuth(
                                    _LoginLaunchAction.createAccount,
                                  ),
                          child: _buildButtonLabel(
                            I18n.of(context).dont_have_account,
                            _launchingAction ==
                                _LoginLaunchAction.createAccount,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _isLaunching
                              ? null
                              : () async {
                                  await showDialog(
                                    context: context,
                                    builder: (context) => TokenPage(),
                                  );
                                },
                          child: Text(I18n.of(context).token),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          child: Text(I18n.of(context).terms),
                          onPressed: () async {
                            final url =
                                'https://www.pixiv.net/terms/?page=term';
                            try {
                              final launched = await launchUrlString(url);
                              if (!launched) {
                                _showError(I18n.of(context).failed);
                              }
                            } catch (e) {
                              _showError(e);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showError(Object error) {
    if (!mounted) return;
    final failedLabel = I18n.of(context).failed;
    final detail = error.toString();
    final message =
        detail.isEmpty || detail == failedLabel
            ? failedLabel
            : '$failedLabel: $detail';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _launch(String url) async {
    if (Platform.isIOS) {
      final result = await Leader.push(context, WebViewPage(url: url));
      if (result == "OK" && mounted) {
        Leader.pushUntilHome(context);
      }
      return;
    }
    if (Platform.isMacOS) {
      try {
        await CustomTabPlugin.launch(url);
      } catch (e) {
        Toaster.showText(e.toString());
      }
      return;
    }
    if (userSetting.oauthNetworkMode.usesCompatibleConnection) {
      await WeissPlugin.start();
      await WeissPlugin.proxy();
      if (!mounted) return;
      await Leader.push(context, WebViewPage(url: url));
    } else {
      try {
        await CustomTabPlugin.launch(url);
      } catch (e) {
        Toaster.showText(e.toString());
      }
    }
  }
}
