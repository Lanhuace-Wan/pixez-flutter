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
 */

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/utils/webview.dart';

class NovelWebViewer extends StatefulWidget {
  final int novelId;

  const NovelWebViewer({super.key, required this.novelId});

  @override
  State<NovelWebViewer> createState() => _NovelWebViewerState();
}

class _NovelWebViewerState extends State<NovelWebViewer> {
  String? initNovelHtml;
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    try {
      Response response = await apiClient.webviewNovel(widget.novelId);
      if (mounted) {
        setState(() {
          initNovelHtml = response.data;
          final controller = WebViewController();
          _controller = controller;
          initializeWebViewController(
            controller,
            isActive: () => mounted,
            load: () => controller.loadHtmlString(initNovelHtml ?? ''),
          );
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    disposeWebViewController(_controller);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: initNovelHtml != null && _controller != null
          ? WebViewWidget(controller: _controller!)
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
