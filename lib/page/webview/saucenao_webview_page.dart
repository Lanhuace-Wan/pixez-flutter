import 'dart:io';

import 'package:pixez/er/toaster.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/saucenao/sauce_nao_image_compressor.dart';
import 'package:pixez/utils/webview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez_custom_tab/pixez_custom_tab.dart';
import 'package:pixez/er/leader.dart';

class SauncenaoWebview extends StatefulWidget {
  final String? path;
  const SauncenaoWebview({this.path});

  @override
  State<SauncenaoWebview> createState() => _SauncenaoWebviewState();
}

class _SauncenaoWebviewState extends State<SauncenaoWebview> {
  var _url = "https://saucenao.com/";
  var progressValue = 0.0;
  late final WebViewController _webViewController;
  String? _path;
  String? compressedPath;

  @override
  void initState() {
    _path = widget.path;
    _url = _path == null
        ? "https://saucenao.com/"
        : "https://saucenao.com/search.php";
    super.initState();
    _webViewController = WebViewController();
    initializeWebViewController(
      _webViewController,
      isActive: () => mounted,
      navigationDelegate: NavigationDelegate(
        onProgress: (int progress) {
          if (!mounted) return;
          setState(() {
            progressValue = progress / 100;
          });
        },
        onPageStarted: (String url) {},
        onPageFinished: (String url) {},
        onWebResourceError: (WebResourceError error) {},
        onNavigationRequest: (NavigationRequest request) {
          if (!mounted) return NavigationDecision.prevent;
          var uri = Uri.parse(request.url);
          if (uri.scheme == "pixiv") {
            Leader.pushWithUri(context, uri);
            Navigator.of(context).pop("OK");
            return NavigationDecision.prevent;
          } else if (uri.host.contains("pixiv")) {
            Leader.pushWithUri(context, uri);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ),
      load: _path != null
          ? _loadSearch
          : () => _webViewController.loadRequest(Uri.parse(_url)),
    );
  }

  Future<void> _loadSearch() async {
    try {
      String host = "saucenao.com";
      Dio dio = Dio(
        BaseOptions(
          baseUrl: "https://saucenao.com",
          headers: {HttpHeaders.hostHeader: host},
        ),
      );
      // if (!userSetting.networkMode.usesCompatibleConnection) {
      //   dio.options.baseUrl = "https://$host";
      // } else {
      //   dio.httpClientAdapter = await ApiClient.createCompatibleClient();
      // }
      if (compressedPath == null) {
        final tmpPath =
            "${(await getTemporaryDirectory()).path}/${DateTime.now().millisecondsSinceEpoch}.jpg";
        final compressed = await compressSauceNaoImageToFile(
          inputPath: _path!,
          outputPath: tmpPath,
        );
        if (!mounted) return;
        compressedPath = compressed.path;
      }
      var formData = FormData();
      formData.files.addAll([
        MapEntry("file", await MultipartFile.fromFile(compressedPath!)),
      ]);

      Response response = await dio.post('/search.php', data: formData);
      if (!mounted) return;
      String html = response.data;
      await _webViewController.loadHtmlString(
        html,
        baseUrl: "https://saucenao.com/",
      );
    } catch (e) {
      if (!mounted) return;
      Toaster.showText(e.toString());
      print(e);
    }
  }

  @override
  void dispose() {
    disposeWebViewController(_webViewController);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(""),
        actions: <Widget>[
          PixEzIconButton(
            semanticLabel: I18n.of(context).open_in_browser,
            icon: const Icon(Icons.open_in_browser),
            onPressed: () {
              try {
                CustomTabPlugin.launch(_url);
              } catch (e) {
                Toaster.showText(e.toString());
              }
            },
          ),
          PixEzIconButton(
            semanticLabel: I18n.of(context).refresh,
            icon: const Icon(Icons.refresh),
            onPressed: () => _webViewController.reload(),
          ),
        ],
      ),
      body: Builder(
        builder: (BuildContext context) {
          return Column(
            children: [
              Visibility(
                visible: progressValue < 1.0,
                child: LinearProgressIndicator(value: progressValue),
              ),
              Expanded(child: WebViewWidget(controller: _webViewController)),
            ],
          );
        },
      ),
    );
  }
}
