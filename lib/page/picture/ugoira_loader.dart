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

import 'dart:math' as math;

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
        final double maxWidth =
            constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth
                : 0.0;
        final double aspectRatio =
            (widget.illusts.width > 0 && widget.illusts.height > 0)
                ? widget.illusts.height.toDouble() /
                    widget.illusts.width.toDouble()
                : 1.0;

        Size resolveDisplaySize(double controlBarReserve) {
          double displayWidth = maxWidth;
          double displayHeight = displayWidth * aspectRatio;
          if (constraints.maxHeight.isFinite) {
            final double maxImageHeight = math.max(
              0.0,
              constraints.maxHeight - controlBarReserve,
            );
            if (displayHeight > maxImageHeight) {
              displayHeight = maxImageHeight;
              displayWidth = aspectRatio > 0
                  ? math.min(maxWidth, displayHeight / aspectRatio)
                  : maxWidth;
            }
          }
          return Size(displayWidth, displayHeight);
        }

        return Observer(
          builder: (_) {
            if (_store.status == UgoiraStatus.play) {
              final Size displaySize = resolveDisplaySize(0.0);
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
                  size: displaySize,
                  drawPools: _store.drawPool,
                ),
              );
            }
            if (_store.status == UgoiraStatus.progress) {
              const double progressBarReserve = 8.0;
              final Size displaySize = resolveDisplaySize(progressBarReserve);
              final colorScheme = Theme.of(context).colorScheme;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  PixivImage(
                    widget.illusts.imageUrls.medium,
                    height: displaySize.height,
                    width: displaySize.width,
                    fit: BoxFit.contain,
                    placeWidget: SizedBox(
                      width: displaySize.width,
                      height: displaySize.height,
                    ),
                  ),
                  SizedBox(
                    width: displaySize.width,
                    child: LinearProgressIndicator(
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      color: colorScheme.primary,
                      value: _store.total > 0
                          ? _store.count / _store.total
                          : null,
                    ),
                  ),
                ],
              );
            }
            const double idleControlBarReserve = 72.0;
            final double effectiveReserve = constraints.maxHeight.isFinite
                ? math.min(idleControlBarReserve, constraints.maxHeight)
                : idleControlBarReserve;
            final Size displaySize = resolveDisplaySize(effectiveReserve);
            return SizedBox(
              height: displaySize.height + effectiveReserve,
              width: maxWidth,
              child: Stack(
                alignment: Alignment.topCenter,
                children: <Widget>[
                  PixivImage(
                    widget.illusts.imageUrls.medium,
                    height: displaySize.height,
                    width: displaySize.width,
                    fit: BoxFit.contain,
                    placeWidget: SizedBox(
                      width: displaySize.width,
                      height: displaySize.height,
                    ),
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
