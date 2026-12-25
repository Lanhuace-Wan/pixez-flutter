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

import 'package:fluent_ui/fluent_ui.dart' hide Image;
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/fluent/component/context_menu.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/component/ugoira_painter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/ugoira_store.dart';

class UgoiraLoader extends StatefulWidget {
  final int id;
  final Illusts illusts;
  final UgoiraStore? store;

  const UgoiraLoader({
    Key? key,
    required this.id,
    required this.illusts,
    this.store,
  }) : super(key: key);

  @override
  _UgoiraLoaderState createState() => _UgoiraLoaderState();
}

class _UgoiraLoaderState extends State<UgoiraLoader> {
  late UgoiraStore _store;

  @override
  void initState() {
    _store = widget.store ?? UgoiraStore(widget.id);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return Observer(builder: (_) {
        final illWidth = widget.illusts.width.toDouble();
        final illHeight = widget.illusts.height.toDouble();
        // 计算高度
        var width = constraints.maxWidth;
        var height = illHeight / illWidth * width;
        if (height > constraints.maxHeight) {
          // 高度超过限制 应改为计算宽度
          height = constraints.maxHeight;
          width = illWidth / illHeight * height;
        }

        if (_store.status == UgoiraStatus.play ||
            _store.status == UgoiraStatus.paused) {
          final isPaused = _store.status == UgoiraStatus.paused;
          final playPauseLabel =
              isPaused ? I18n.of(context).play : I18n.of(context).pause;
          final stopLabel = I18n.of(context).stop;
          return ContextMenu(
            child: Stack(
              children: [
                UgoiraWidget(
                  delay: _store
                      .ugoiraMetadataResponse!.ugoiraMetadata.frames.first.delay,
                  ugoiraMetadataResponse: _store.ugoiraMetadataResponse!,
                  size: Size(width, height),
                  drawPools: _store.drawPool,
                  paused: isPaused,
                  resetToken: _store.resetToken,
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          button: true,
                          toggled: isPaused,
                          label: playPauseLabel,
                          child: Tooltip(
                            message: playPauseLabel,
                            child: IconButton(
                              icon: Icon(
                                isPaused
                                    ? FluentIcons.play
                                    : FluentIcons.pause,
                                color: Colors.white,
                              ),
                              onPressed: _store.togglePause,
                            ),
                          ),
                        ),
                        Semantics(
                          button: true,
                          label: stopLabel,
                          child: Tooltip(
                            message: stopLabel,
                            child: IconButton(
                              icon: const Icon(
                                FluentIcons.stop,
                                color: Colors.white,
                              ),
                              onPressed: _store.stop,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            items: [
              MenuFlyoutItem(
                leading: Icon(isPaused ? FluentIcons.play : FluentIcons.pause),
                text: Text(playPauseLabel),
                onPressed: _store.togglePause,
              ),
              MenuFlyoutItem(
                leading: const Icon(FluentIcons.stop),
                text: Text(stopLabel),
                onPressed: _store.stop,
              ),
              const MenuFlyoutSeparator(),
              MenuFlyoutItem(
                text: Text(I18n.of(context).encode_message),
                onPressed: null,
              ),
              const MenuFlyoutSeparator(),
              MenuFlyoutItem(
                text: Text(I18n.of(context).encode),
                onPressed: () async {
                  await _store.encodeGif(widget.illusts);
                },
              ),
              MenuFlyoutItem(
                text: Text(I18n.of(context).export),
                onPressed: () async {
                  await _store.export(widget.illusts);
                },
              ),
            ],
          );
        }
        if (_store.status == UgoiraStatus.progress)
          return Column(
            children: <Widget>[
              PixivImage(widget.illusts.imageUrls.medium),
              ProgressBar(value: _store.count / _store.total)
            ],
          );
        return Container(
          height: height + 72.0,
          child: Stack(
            children: <Widget>[
              PixivImage(
                widget.illusts.imageUrls.medium,
                height: height,
                width: width,
                placeWidget: Container(
                  height: height,
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: 72.0,
                  width: 72.0,
                  child: IconButton(
                      icon: Icon(FluentIcons.play),
                      onPressed: () {
                        _store.downloadAndUnzip();
                      }),
                ),
              )
            ],
          ),
        );
      });
    });
  }
}
