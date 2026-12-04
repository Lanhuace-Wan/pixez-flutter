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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart' hide Image;
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/ugoira_painter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/utils/haptic_util.dart';

class UgoiraLoader extends StatefulWidget {
  final int id;
  final Illusts illusts;

  const UgoiraLoader({Key? key, required this.id, required this.illusts})
    : super(key: key);

  @override
  _UgoiraLoaderState createState() => _UgoiraLoaderState();
}

class _UgoiraLoaderState extends State<UgoiraLoader> {
  late UgoiraStore _store;

  @override
  void initState() {
    _store = UgoiraStore(widget.id);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        return Observer(
          builder: (_) {
            double height =
                maxWidth *
                (widget.illusts.height.toDouble() /
                    widget.illusts.width.toDouble());
            if (_store.status == UgoiraStatus.play) {
              return InkWell(
                onLongPress: () async {
                  HapticUtil.heavy();
                  final result = await showAppModalSheet<String>(
                    context: context,
                    builder: (sheetContext) {
                      return SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              title: Text(
                                I18n.of(sheetContext).encode_message,
                                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            ListTile(
                              leading: const Icon(Icons.gif_box_outlined),
                              title: Text(I18n.of(sheetContext).encode),
                              onTap: () {
                                Navigator.of(sheetContext).pop('OK');
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.folder_zip_outlined),
                              title: Text(I18n.of(sheetContext).export),
                              onTap: () {
                                Navigator.of(sheetContext).pop('EXPORT');
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.close),
                              title: Text(I18n.of(sheetContext).cancel),
                              onTap: () {
                                Navigator.of(sheetContext).pop('SOURCE');
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
                  if (result == "OK") {
                    await _store.encodeGif(widget.illusts);
                  } else if (result == "EXPORT") {
                    await _store.export(widget.illusts);
                  }
                },
                child: UgoiraWidget(
                  delay: _store
                      .ugoiraMetadataResponse!
                      .ugoiraMetadata
                      .frames
                      .first
                      .delay,
                  ugoiraMetadataResponse: _store.ugoiraMetadataResponse!,
                  size: Size(
                    maxWidth,
                    (widget.illusts.height.toDouble() /
                            widget.illusts.width.toDouble()) *
                        maxWidth,
                  ),
                  drawPools: _store.drawPool,
                ),
              );
            }
            if (_store.status == UgoiraStatus.progress) {
              final colorScheme = Theme.of(context).colorScheme;
              return Column(
                children: <Widget>[
                  PixivImage(
                    widget.illusts.imageUrls.medium,
                    height: height,
                    width: maxWidth,
                    placeWidget: SizedBox(height: height),
                  ),
                  LinearProgressIndicator(
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: colorScheme.primary,
                    value: _store.count / _store.total,
                  ),
                ],
              );
            }
            return SizedBox(
              height: height + 72.0,
              width: maxWidth,
              child: Stack(
                children: <Widget>[
                  PixivImage(
                    widget.illusts.imageUrls.medium,
                    height: height,
                    width: maxWidth,
                    placeWidget: SizedBox(height: height),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          _store.downloadAndUnzip();
                        },
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('GIF'),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
