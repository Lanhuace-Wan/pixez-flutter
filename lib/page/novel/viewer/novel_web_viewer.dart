import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/utils/webview.dart';
import 'package:pixez/network/api_client.dart';

class NovelWebViewer extends StatefulWidget {
  final int novelId;
  const NovelWebViewer({super.key, required this.novelId});

  @override
  State<NovelWebViewer> createState() => _NovelWebViewerState();
}

class _NovelWebViewerState extends State<NovelWebViewer> {
  String? initNovelHtml;
  WebViewController? _controller;
  Object? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    if (mounted && (!_isLoading || _error != null)) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      Response response = await apiClient.webviewNovel(widget.novelId);
      if (mounted) {
        final previousController = _controller;
        final controller = WebViewController();
        setState(() {
          initNovelHtml = response.data;
          _controller = controller;
          _isLoading = false;
          _error = null;
        });
        disposeWebViewController(previousController);
        initializeWebViewController(
          controller,
          isActive: () => mounted,
          load: () => controller.loadHtmlString(initNovelHtml ?? ""),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    disposeWebViewController(_controller);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_error != null) {
      body = SafeArea(
        child: AppErrorView(
          rawError: _error,
          onRetry: _fetchData,
        ),
      );
    } else if (!_isLoading && initNovelHtml != null && _controller != null) {
      body = WebViewWidget(controller: _controller!);
    } else {
      body = const AppLoadingView();
    }
    return Scaffold(
      appBar: AppBar(),
      body: body,
    );
  }
}
