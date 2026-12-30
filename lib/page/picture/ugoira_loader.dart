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

import 'package:material_ui/material_ui.dart' hide Image;
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/accessible_action_trigger.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/ugoira_painter.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/ugoira_store.dart';
import 'package:pixez/utils/haptic_util.dart';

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

  Future<void> _showExportOptions(BuildContext context) async {
    HapticUtil.heavy();
    final result = await showModalBottomSheet(
      context: context,
      useSafeArea: true,
      builder: (context) {
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(I18n.of(context).encode_message),
              ),
              ListTile(
                title: Text(I18n.of(context).encode),
                onTap: () {
                  Navigator.of(context).pop('OK');
                },
              ),
              ListTile(
                title: Text(I18n.of(context).export),
                onTap: () {
                  Navigator.of(context).pop('EXPORT');
                },
              ),
              ListTile(
                title: Text(I18n.of(context).cancel),
                onTap: () {
                  Navigator.of(context).pop('SOURCE');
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
            if (_store.status == UgoiraStatus.play ||
                _store.status == UgoiraStatus.paused) {
              final isPaused = _store.status == UgoiraStatus.paused;
              final playPauseLabel = isPaused
                  ? I18n.of(context).play
                  : I18n.of(context).pause;
              final stopLabel = I18n.of(context).stop;
              final exportLabel = I18n.of(context).export;
              return Stack(
                children: [
                  AccessibleActionTrigger(
                    actionLabel: exportLabel,
                    onTrigger: () => _showExportOptions(context),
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
                      paused: isPaused,
                      resetToken: _store.resetToken,
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Material(
                      color: Theme.of(context)
                          .colorScheme
                          .inverseSurface
                          .withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(24),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          MergeSemantics(
                            child: PixEzIconButton(
                              semanticLabel: playPauseLabel,
                              toggled: isPaused,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onInverseSurface,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              style: IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.padded,
                                minimumSize: const Size(48, 48),
                              ),
                              icon: Icon(
                                isPaused ? Icons.play_arrow : Icons.pause,
                              ),
                              onPressed: _store.togglePause,
                            ),
                          ),
                          PixEzIconButton(
                            semanticLabel: stopLabel,
                            color: Theme.of(context)
                                .colorScheme
                                .onInverseSurface,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.padded,
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.stop),
                            onPressed: _store.stop,
                          ),
                          PixEzIconButton(
                            semanticLabel: exportLabel,
                            color: Theme.of(context)
                                .colorScheme
                                .onInverseSurface,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.padded,
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.more_vert),
                            onPressed: () => _showExportOptions(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }
            if (_store.status == UgoiraStatus.progress)
              return Column(
                children: <Widget>[
                  PixivImage(
                    widget.illusts.imageUrls.medium,
                    height: height,
                    width: maxWidth,
                    placeWidget: Container(height: height),
                  ),
                  LinearProgressIndicator(
                    backgroundColor:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation(
                      Theme.of(context).colorScheme.secondary,
                    ),
                    value: _store.count / _store.total,
                  ),
                ],
              );
            return Container(
              height: height + 72.0,
              width: maxWidth,
              child: Stack(
                children: <Widget>[
                  PixivImage(
                    widget.illusts.imageUrls.medium,
                    height: height,
                    width: maxWidth,
                    placeWidget: Container(height: height),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      height: 72.0,
                      width: 72.0,
                      child: Center(
                        child: PixEzIconButton(
                          semanticLabel: I18n.of(context).play,
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.padded,
                            minimumSize: const Size(48, 48),
                          ),
                          icon: const Icon(Icons.play_arrow),
                          onPressed: _store.downloadAndUnzip,
                        ),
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
