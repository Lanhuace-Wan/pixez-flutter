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
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/theme/app_tokens.dart';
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

        Size resolveDisplaySize() {
          double displayWidth = maxWidth;
          double displayHeight = displayWidth * aspectRatio;
          if (constraints.maxHeight.isFinite) {
            final double maxImageHeight = math.max(0.0, constraints.maxHeight);
            if (displayHeight > maxImageHeight) {
              displayHeight = maxImageHeight;
              displayWidth = aspectRatio > 0
                  ? math.min(maxWidth, displayHeight / aspectRatio)
                  : maxWidth;
            }
          }
          return Size(displayWidth, displayHeight);
        }

        final Size displaySize = resolveDisplaySize();
        final tokens = AppTokens.of(context);
        final colorScheme = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        final bool isEInk = userSetting.isEInkMode;

        Widget buildCornerBadge({required Widget child}) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isEInk ? colorScheme.surface : tokens.badgeContainer,
              borderRadius: BorderRadius.circular(tokens.radiusFull),
              border: Border.all(
                color: isEInk
                    ? colorScheme.outline
                    : Colors.white.withValues(alpha: 0.16),
                width: 1,
              ),
            ),
            child: child,
          );
        }

        return SizedBox(
          width: maxWidth,
          height: displaySize.height,
          child: Center(
            child: SizedBox.fromSize(
              size: displaySize,
              child: Observer(
                builder: (_) {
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
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: Theme.of(sheetContext)
                                                .colorScheme
                                                .onSurfaceVariant,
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
                                    leading:
                                        const Icon(Icons.folder_zip_outlined),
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
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          UgoiraWidget(
                            delay: _store
                                .ugoiraMetadataResponse!
                                .ugoiraMetadata
                                .frames
                                .first
                                .delay,
                            ugoiraMetadataResponse:
                                _store.ugoiraMetadataResponse!,
                            size: displaySize,
                            drawPools: _store.drawPool,
                          ),
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: IgnorePointer(
                              child: buildCornerBadge(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_store.isEncoding) ...[
                                      SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.8,
                                          color: isEInk
                                              ? colorScheme.onSurface
                                              : tokens.badgeOnContainer,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ] else ...[
                                      Icon(
                                        Icons.motion_photos_on_rounded,
                                        size: 13,
                                        color: isEInk
                                            ? colorScheme.onSurface
                                            : tokens.badgeOnContainer,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Text(
                                      _store.isEncoding ? 'GIF…' : 'GIF',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: isEInk
                                            ? colorScheme.onSurface
                                            : tokens.badgeOnContainer,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final double? progressValue = _store.total > 0 &&
                          _store.count > 0
                      ? (_store.count / _store.total).clamp(0.0, 1.0)
                      : null;

                  return Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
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
                      if (_store.status == UgoiraStatus.progress) ...[
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isEInk
                                  ? colorScheme.surface
                                  : Colors.black.withValues(alpha: 0.68),
                              borderRadius:
                                  BorderRadius.circular(tokens.radiusFull),
                              border: Border.all(
                                color: isEInk
                                    ? colorScheme.outline
                                    : Colors.white.withValues(alpha: 0.18),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    value: progressValue,
                                    color: isEInk
                                        ? colorScheme.onSurface
                                        : Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  progressValue != null
                                      ? 'GIF ${(progressValue * 100).round()}%'
                                      : 'GIF…',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: isEInk
                                        ? colorScheme.onSurface
                                        : Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            backgroundColor: isEInk
                                ? colorScheme.surfaceContainerHighest
                                : Colors.black.withValues(alpha: 0.30),
                            color: colorScheme.primary,
                            value: progressValue,
                          ),
                        ),
                      ] else ...[
                        Center(
                          child: Material(
                            color: isEInk
                                ? colorScheme.surface
                                : Colors.black.withValues(alpha: 0.64),
                            elevation: isEInk ? 0 : 4,
                            shadowColor: Colors.black54,
                            shape: StadiumBorder(
                              side: BorderSide(
                                color: isEInk
                                    ? colorScheme.outline
                                    : Colors.white.withValues(alpha: 0.22),
                                width: 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticUtil.selectionClick();
                                _store.downloadAndUnzip();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 12,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.play_arrow_rounded,
                                      size: 24,
                                      color: isEInk
                                          ? colorScheme.onSurface
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'GIF',
                                      style: textTheme.labelLarge?.copyWith(
                                        color: isEInk
                                            ? colorScheme.onSurface
                                            : Colors.white,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
