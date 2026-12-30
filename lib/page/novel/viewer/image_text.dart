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

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/viewer/novel_spans_parser.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:url_launcher/url_launcher_string.dart';

export 'package:pixez/page/novel/viewer/novel_spans_parser.dart';

//这一堆都是专门给小说特殊约定写的
//🎵 EGOIST - Lovely Icecream Princess Sweetie
//[uploadedimage:123456]
class UploadedImageSpan extends WidgetSpan {
  final String imageUrl;

  UploadedImageSpan(this.imageUrl)
    : super(
        child: Builder(
          builder: (context) {
            return GestureDetector(
              onLongPress: () async {
                final action = await showDialog<String>(
                  context: context,
                  builder: (dialogContext) {
                    return AlertDialog(
                      title: Text(I18n.of(dialogContext).save_image),
                      actions: <Widget>[
                        TextButton(
                          onPressed: () {
                            Navigator.of(dialogContext).pop();
                          },
                          child: Text(I18n.of(dialogContext).cancel),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.of(dialogContext).pop('save');
                          },
                          child: Text(I18n.of(dialogContext).save),
                        ),
                      ],
                    );
                  },
                );
                if (action == 'save' && context.mounted) {
                  await _saveUploadedImage(context, imageUrl);
                }
              },
              child: Container(child: PixivImage(imageUrl)),
            );
          },
        ),
      );

  static Future<void> _saveUploadedImage(
    BuildContext context,
    String url,
  ) async {
    try {
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      final fileInfo = await pixivCacheManager?.getFileFromCache(sourceUrl);
      final bytes = await fileInfo?.file.readAsBytes();
      final Uint8List data;
      if (bytes != null) {
        data = bytes;
      } else {
        final dio = Dio();
        final response = await dio.get<List<int>>(
          sourceUrl,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {...Hoster.header(url: url)},
          ),
        );
        final list = response.data;
        if (list == null || list.isEmpty) {
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(I18n.of(context).failed)));
          }
          return;
        }
        data = Uint8List.fromList(list);
      }

      final uri = Uri.tryParse(url);
      String fileName = (uri != null && uri.pathSegments.isNotEmpty)
          ? uri.pathSegments.last
          : '';
      if (fileName.isEmpty) {
        fileName = 'uploaded_${DateTime.now().millisecondsSinceEpoch}.jpg';
      } else if (!fileName.contains('.')) {
        fileName = '$fileName.jpg';
      }

      await saveStore.saveToGalleryWithUser(data, 'novel', 0, 0, fileName);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(I18n.of(context).saved)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(I18n.of(context).failed)));
      }
    }
  }
}

//[pixivimage:12551-1]
class PixivImageSpan extends WidgetSpan {
  final int id;
  final int targetIndex;
  final String actualText;
  final NovelIllusts? illusts;

  static Future<Illusts?> _getData(int id) async {
    try {
      Response response = await apiClient.getIllustDetail(id);
      final result = Illusts.fromJson(response.data['illust']);
      return result;
    } catch (e) {
      print(e);
    }
    return null;
  }

  PixivImageSpan(this.id, this.targetIndex, this.actualText, this.illusts)
    : super(
        child: Builder(
          builder: (context) {
            return Container(
              child: (illusts != null)
                  ? Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: PixivImage(
                        illusts.illust.images.medium ??
                            illusts.illust.images.original ??
                            illusts.illust.images.small!,
                      ),
                    )
                  : FutureBuilder(
                      future: _getData(id),
                      builder:
                          (
                            BuildContext context,
                            AsyncSnapshot<Illusts?> snapshot,
                          ) {
                            if (snapshot.connectionState ==
                                    ConnectionState.done &&
                                snapshot.data != null)
                              return Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: targetIndex != 0
                                    ? PixivImage(
                                        snapshot
                                            .data!
                                            .metaPages[targetIndex]
                                            .imageUrls!
                                            .medium,
                                      )
                                    : PixivImage(
                                        snapshot.data!.imageUrls.medium,
                                      ),
                              );

                            return Container();
                          },
                    ),
            );
          },
        ),
      );
}

class NovelSpansGenerator extends NovelSpansParser {
  InlineSpan novelSpansDatatoInlineSpan(
    BuildContext context,
    NovelSpansData data,
  ) {
    if (data.type == NovelSpansType.newPage) {
      return WidgetSpan(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: Divider(
            height: 1,
            thickness: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      );
    } else if (data.type == NovelSpansType.chapter) {
      final theme = Theme.of(context);
      return WidgetSpan(
        child: Padding(
          padding: const EdgeInsets.only(top: 24.0, bottom: 12.0),
          child: Text(
            data.text,
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    } else if (data.type == NovelSpansType.jumpUri) {
      return TextSpan(
        text: data.text,
        style: TextStyle(color: Theme.of(context).colorScheme.primary),
        recognizer: TapGestureRecognizer()
          ..onTap = () async {
            final open = await showDialog<String>(
              context: context,
              builder: (dialogContext) {
                return AlertDialog(
                  title: Text(I18n.of(dialogContext).external_link),
                  content: SelectionArea(child: Text(data.text)),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                      },
                      child: Text(I18n.of(dialogContext).cancel),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(dialogContext).pop("open");
                      },
                      child: Text(I18n.of(dialogContext).open),
                    ),
                  ],
                );
              },
            );
            if (open == "open") {
              launchUrlString(data.text);
            }
          },
      );
    } else if (data is PixivImageSpanData) {
      final trueId = data.illustId;
      final targetIndex = data.targetIndex;
      final illust = data.illust;
      final key = data.text;

      return TextSpan(
        children: [PixivImageSpan(trueId, targetIndex, key, illust)],
        recognizer: TapGestureRecognizer()
          ..onTap = () {
            Leader.push(context, IllustLightingPage(id: trueId));
          },
      );
    } else if (data.type == NovelSpansType.uploadedImage) {
      return UploadedImageSpan(data.text);
    }
    return TextSpan(text: data.text);
  }
}
