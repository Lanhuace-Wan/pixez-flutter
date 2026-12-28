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

import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/er/toaster.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:html/parser.dart' show parse;
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mobx/mobx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/saucenao/photo_picker_preference_dialog.dart';
import 'package:pixez/page/saucenao/sauce_nao_image_compressor.dart';

part 'sauce_store.g.dart';

class SauceStore = SauceStoreBase with _$SauceStore;

abstract class SauceStoreBase with Store {
  static String host = "saucenao.com";
  Dio dio = Dio(BaseOptions(baseUrl: "https://saucenao.com"));
  ObservableList<int> results = ObservableList();
  late StreamController _streamController;
  late ObservableStream observableStream;
  @observable
  bool notStart = true;

  @observable
  Object? error;

  SauceStoreBase({Dio? dio}) {
    if (dio != null) {
      this.dio = dio;
    }
    _streamController = StreamController();
    observableStream =
        ObservableStream(_streamController.stream.asBroadcastStream());
  }

  void dispose() async {
    await _streamController.close();
  }

  @action
  Future findImage(
      {BuildContext? context, String? path, bool retry = false}) async {
    if (context != null) {
      await ensureAndroidPhotoPickerPreference(context);
    }
    notStart = false;
    error = null;
    results.clear();
    final picker = ImagePicker();
    final ImagePickerPlatform imagePickerImplementation =
        ImagePickerPlatform.instance;
    if (imagePickerImplementation is ImagePickerAndroid) {
      imagePickerImplementation.useAndroidPhotoPicker =
          userSetting.imagePickerType == 1;
    }
    XFile? pickedFile;
    if (path == null) {
      pickedFile = await picker.pickImage(source: ImageSource.gallery);
      if (pickedFile == null) return;
    }
    try {
      if (path == null && pickedFile != null) {
        final sourcePath = pickedFile.path;
        final hasReadableFile =
            sourcePath.isNotEmpty && await File(sourcePath).exists();
        final inputBytes = hasReadableFile
            ? null
            : await pickedFile.readAsBytes();
        final outputPath =
            "${(await getTemporaryDirectory()).path}/${DateTime.now().millisecondsSinceEpoch}.jpg";
        final compressed = await compressSauceNaoImageToFile(
          inputPath: hasReadableFile ? sourcePath : null,
          inputBytes: inputBytes,
          outputPath: outputPath,
        );
        LPrinter.d(
            "Uncompressed image size: ${compressed.originalSize}, compressed image size: ${compressed.compressedSize}");
        path = compressed.path;
      }
      var formData = FormData();
      formData.files.addAll([
        MapEntry("file", await MultipartFile.fromFile(path!)),
      ]);
      final uploadingText = context != null && context.mounted
          ? I18n.of(context).uploading
          : I18n.ofContext().uploading;
      Toaster.showText(uploadingText);

      // if (userSetting.networkMode.usesCompatibleConnection) {
      //   final compatibleClient = await RhttpCompatibleClient.create(
      //     settings: ClientSettings(
      //             tlsSettings: TlsSettings(
      //               verifyCertificates: false,
      //               sni: false,
      //             ),
      //             dnsSettings: DnsSettings.dynamic(
      //               resolver: (host) async {
      //                 return ['104.26.14.28'];
      //               },
      //             )),
      //   );
      //   dio.httpClientAdapter = ConversionLayerAdapter(compatibleClient);
      // }
      Response response = await dio.post('/search.php', data: formData);
      final parsingText = context != null && context.mounted
          ? I18n.of(context).parsing
          : I18n.ofContext().parsing;
      Toaster.showText(parsingText);
      var document = parse(response.data);
      document.querySelectorAll('a').forEach((element) {
        var link = element.attributes['href'];
        if (link != null) {
          bool need = link.startsWith('https://www.pixiv.net') &&
              link.contains('illust_id');
          if (need) {
            var result = Uri.parse(link).queryParameters['illust_id'];
            if (result != null) {
              try {
                results.add(int.parse(result));
              } catch (e) {}
            }
          }
        }
      });
      _streamController.add(1);
    } catch (e) {
      error = e;
      final message = context != null && context.mounted
          ? AppErrorFormatter.formatSummary(context, e)
          : I18n.ofContext().state_error_generic_message;
      Toaster.showText(message);
    }
  }
}
