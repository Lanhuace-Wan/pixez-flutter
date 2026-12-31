import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';

class NetworkSettingPage extends StatefulWidget {
  final bool autoCheck;

  const NetworkSettingPage({super.key, this.autoCheck = true});

  @override
  _NetworkSettingPageState createState() => _NetworkSettingPageState();
}

class _NetworkSettingPageState extends State<NetworkSettingPage> {
  int apiStatus = 0;
  int imgStatus = 0;
  String message = "";
  late String host;
  late TextEditingController editingController;

  @override
  void initState() {
    super.initState();
    host = "210.140.139.137";
    editingController = new TextEditingController();
    editingController.addListener(() {
      host = editingController.text.toString();
    });
    if (widget.autoCheck) {
      initNetCheck();
    }
  }

  @override
  void dispose() {
    editingController.dispose();
    super.dispose();
  }

  initNetCheck() async {
    _apiCheck();
    _imgCheck();
  }

  _apiCheck() async {
    try {
      await apiClient.walkthroughIllusts();
      if (!mounted) return;
      setState(() {
        apiStatus = 1;
      });
    } catch (e) {
      print(e);
      if (!mounted) return;
      setState(() {
        apiStatus = 2;
      });
    }
  }

  _imgCheck() async {
    try {
      String url =
          "https://i.pximg.net/c/360x360_70/img-master/img/2016/04/29/03/33/27/56585648_p0_square1200.jpg";
      var dio = Dio(BaseOptions(headers: Hoster.header(url: url)));
      String trueUrl = PixivImageSource.resolve(
        url,
        networkMode: NetworkMode.compat,
        pictureSource: host,
      );
      dio.httpClientAdapter = await ApiClient.createCompatibleClient();
      await dio.download(
        trueUrl,
        (await getTemporaryDirectory()).path + "/s.png",
        onReceiveProgress: (min, max) {
          throw ok();
        },
        deleteOnError: true,
      );
    } catch (e) {
      if (!mounted) return;
      if (e is ok) {
        setState(() {
          apiStatus = 1;
        });
      } else
        setState(() {
          message = e.toString();
          apiStatus = 2;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        children: [
          ListTile(
            title: Text("app-api.pixiv.net"),
            subtitle: Text("Host:" + ApiClient.BASE_API_URL_HOST),
            trailing: _buildCheckIcon(apiStatus),
          ),
          ListTile(
            title: Text(ImageHost),
            subtitle: Text("Host:" + splashStore.host),
            trailing: _buildCheckIcon(imgStatus),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: PixezTextFormField(
              controller: editingController,
              labelText: I18n.of(context).custom_host,
              hintText: '210.140.139.137',
              autocorrect: false,
              enableSuggestions: false,
            ),
          ),
          TextButton(
            onPressed: () {
              host = editingController.text;
              _imgCheck();
            },
            child: Text("apply"),
          ),
          Text(message),
        ],
      ),
    );
  }

  Widget _buildCheckIcon(int status) {
    if (status == 0) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      );
    } else if (status == 1) {
      return const Icon(Icons.check);
    } else {
      return const Icon(Icons.error);
    }
  }
}

class ok {}
