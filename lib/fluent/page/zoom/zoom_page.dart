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

import 'dart:ui';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/component/accessible_zoom_viewer.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/utils/motion_util.dart';

class ZoomPage extends StatefulWidget {
  final String url;

  const ZoomPage({Key? key, required this.url}) : super(key: key);

  @override
  _ZoomPageState createState() => _ZoomPageState();
}

class _ZoomPageState extends State<ZoomPage> {
  bool fabvisible = true;

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      padding: EdgeInsets.zero,
      content: PinchZoomImage(
        image: PixivImage(widget.url, disableResize: true),
        onZoomStart: () {
          setState(() {
            fabvisible = false;
          });
        },
        onZoomEnd: () {
          setState(() {
            fabvisible = true;
          });
        },
      ),
    );
  }
}

class PinchZoomImage extends StatelessWidget {
  final Widget image;
  final Color zoomedBackgroundColor;
  final VoidCallback? onZoomStart;
  final VoidCallback? onZoomEnd;
  final TransformationController? controller;

  const PinchZoomImage({
    super.key,
    required this.image,
    this.zoomedBackgroundColor = Colors.transparent,
    this.onZoomStart,
    this.onZoomEnd,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: zoomedBackgroundColor,
      child: AccessibleZoomViewer(
        controller: controller,
        onZoomStart: onZoomStart,
        onZoomEnd: onZoomEnd,
        controlsBuilder: _buildFluentControls,
        child: image,
      ),
    );
  }

  Widget _buildFluentControls(
    BuildContext context,
    AccessibleZoomControlsState state,
  ) {
    final theme = FluentTheme.of(context);
    return Acrylic(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: theme.resources.cardStrokeColorDefault),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            PixEzFluentIconButton(
              icon: const Icon(WindowsIcons.zoom_out),
              semanticLabel: 'Zoom out',
              onPressed: state.canZoomOut ? state.onZoomOut : null,
            ),
            Semantics(
              liveRegion: true,
              label: 'Reset zoom, ${state.zoomPercent}%',
              child: Button(
                onPressed: state.canZoomOut ? state.onReset : null,
                child: Text('${state.zoomPercent}%'),
              ),
            ),
            PixEzFluentIconButton(
              icon: const Icon(WindowsIcons.zoom_in),
              semanticLabel: 'Zoom in',
              onPressed: state.canZoomIn ? state.onZoomIn : null,
            ),
            PixEzFluentIconButton(
              icon: const Icon(FluentIcons.chevron_left),
              semanticLabel: 'Pan left',
              onPressed: state.canPan
                  ? () => state.onPan(const Offset(60, 0))
                  : null,
            ),
            PixEzFluentIconButton(
              icon: const Icon(FluentIcons.chevron_up),
              semanticLabel: 'Pan up',
              onPressed: state.canPan
                  ? () => state.onPan(const Offset(0, 60))
                  : null,
            ),
            PixEzFluentIconButton(
              icon: const Icon(FluentIcons.chevron_down),
              semanticLabel: 'Pan down',
              onPressed: state.canPan
                  ? () => state.onPan(const Offset(0, -60))
                  : null,
            ),
            PixEzFluentIconButton(
              icon: const Icon(FluentIcons.chevron_right),
              semanticLabel: 'Pan right',
              onPressed: state.canPan
                  ? () => state.onPan(const Offset(-60, 0))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class PinchZoomOverlayImage extends StatefulWidget {
  final Offset origin;
  final double width;
  final double height;
  final Widget image;

  const PinchZoomOverlayImage({
    super.key,
    required this.origin,
    required this.width,
    required this.height,
    required this.image,
  });

  @override
  PinchZoomOverlayImageState createState() => PinchZoomOverlayImageState();
}

class PinchZoomOverlayImageState extends State<PinchZoomOverlayImage>
    with TickerProviderStateMixin {
  AnimationController? reverseAnimationController;
  Offset? position;
  double scale = 1.0;

  @override
  void initState() {
    super.initState();
    position = widget.origin;
  }

  @override
  void dispose() {
    reverseAnimationController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        LayoutBuilder(
          builder: (context, constraints) => Opacity(
            opacity: ((scale - 1.0) /
                    ((constraints.maxHeight / widget.height) - 1.0))
                .clamp(0.0, 1.0),
            child: Container(
              color: Colors.black,
            ),
          ),
        ),
        Positioned(
          top: position!.dy,
          left: position!.dx,
          width: widget.width,
          height: widget.height,
          child: Transform.scale(
            scale: scale,
            child: widget.image,
          ),
        ),
      ],
    );
  }

  void updatePosition(Offset newPosition) {
    setState(() {
      position = newPosition;
    });
  }

  void updateScale(double newScale) {
    setState(() {
      scale = newScale;
    });
  }

  TickerFuture reverse() {
    final origin = widget.origin;
    final reverseStartPosition = position!;
    final reverseStartScale = scale;
    final duration = MotionUtil.resolveDuration(
      context,
      const Duration(milliseconds: 200),
    );

    reverseAnimationController?.dispose();
    reverseAnimationController = AnimationController(
      vsync: this,
      duration: duration,
    );
    if (duration == Duration.zero) {
      setState(() {
        position = origin;
        scale = 1.0;
      });
      reverseAnimationController!.value = 1.0;
      return TickerFuture.complete();
    }
    reverseAnimationController!.addListener(() {
      setState(() {
        position = Offset.lerp(
          reverseStartPosition,
          origin,
          Curves.easeInOut.transform(reverseAnimationController!.value),
        );

        scale = lerpDouble(
          reverseStartScale,
          1.0,
          Curves.easeInOut.transform(reverseAnimationController!.value),
        )!;
      });
    });

    return reverseAnimationController!.forward(from: 0.0);
  }
}
