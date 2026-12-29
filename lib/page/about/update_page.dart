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

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_fab.dart';
import 'package:pixez/page/about/last_release.dart';
import 'package:url_launcher/url_launcher_string.dart';

class UpdatePage extends StatefulWidget {
  final Dio? dio;

  const UpdatePage({super.key, this.dio});

  @override
  _UpdatePageState createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  late final Dio _dio;

  @override
  void initState() {
    super.initState();
    _dio = widget.dio ?? Dio();
    initData();
  }

  LastRelease? lastRelease;
  dynamic error;

  initData() async {
    try {
      Response response = await _dio.get(
        'https://api.github.com/repos/Notsfsssf/pixez-flutter/releases/latest',
      );
      final result = LastRelease.fromJson(response.data);
      if (!mounted) return;
      setState(() {
        lastRelease = result;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(I18n.of(context).update)),
      body: lastRelease == null
          ? (error == null
                ? const AppLoadingView()
                : AppErrorView(
                    rawError: error,
                    onRetry: () {
                      setState(() {
                        error = null;
                      });
                      initData();
                    },
                  ))
          : ListView(
              children: <Widget>[
                ListTile(
                  title: Text(I18n.of(context).latest_version),
                  subtitle: Text(lastRelease!.tagName ?? ''),
                ),
                ListTile(
                  title: Text(I18n.of(context).download_address),
                  subtitle: SelectableText(
                    lastRelease!.assets?.first.browserDownloadUrl ?? '',
                  ),
                  onTap: () {
                    try {
                      launchUrlString(
                        lastRelease!.assets?.first.browserDownloadUrl ?? '',
                      );
                    } catch (e) {}
                  },
                ),
                ListTile(
                  title: Text(I18n.of(context).new_version_update_information),
                  subtitle: Text(lastRelease!.body ?? ''),
                ),
              ],
            ),
      floatingActionButton: PixEzFab(
        semanticLabel: I18n.of(context).refresh,
        onPressed: () {
          setState(() {
            error = null;
            lastRelease = null;
          });
          initData();
        },
        child: Icon(Icons.refresh),
      ),
    );
  }
}
