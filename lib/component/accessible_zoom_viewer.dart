import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/viewer_shortcuts.dart';

/// State and callbacks exposed to custom control bars for [AccessibleZoomViewer].
class AccessibleZoomControlsState {
  final double scale;
  final double minScale;
  final double maxScale;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;
  final ValueChanged<Offset> onPan;

  const AccessibleZoomControlsState({
    required this.scale,
    required this.minScale,
    required this.maxScale,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
    required this.onPan,
  });

  bool get canZoomIn => scale < maxScale - 0.001;
  bool get canZoomOut => scale > minScale + 0.001;
  bool get canPan => scale > minScale + 0.001;
  int get zoomPercent => (scale * 100).round();
}

typedef AccessibleZoomControlsBuilder = Widget Function(
  BuildContext context,
  AccessibleZoomControlsState state,
);

/// Shared single-pointer and keyboard accessible image zoom/pan viewer backed
/// by [InteractiveViewer] and [TransformationController].
///
/// Satisfies WCAG 2.2 SC 2.5.1 (Pointer Gestures, Technique G215) and SC 2.1.1
/// (Keyboard, Techniques G202 & G90) while keeping pinch and drag gestures
/// active for touch and trackpad users.
class AccessibleZoomViewer extends StatefulWidget {
  final Widget child;
  final double minScale;
  final double maxScale;
  final double zoomStep;
  final double panStep;
  final VoidCallback? onZoomStart;
  final VoidCallback? onZoomEnd;
  final TransformationController? controller;
  final AccessibleZoomControlsBuilder? controlsBuilder;
  final bool autofocus;

  const AccessibleZoomViewer({
    super.key,
    required this.child,
    this.minScale = 1.0,
    this.maxScale = 5.0,
    this.zoomStep = 1.25,
    this.panStep = 60.0,
    this.onZoomStart,
    this.onZoomEnd,
    this.controller,
    this.controlsBuilder,
    this.autofocus = true,
  });

  @override
  State<AccessibleZoomViewer> createState() => AccessibleZoomViewerState();
}

class AccessibleZoomViewerState extends State<AccessibleZoomViewer> {
  late TransformationController _controller;
  late bool _ownsController;
  double _currentScale = 1.0;
  bool _wasZoomed = false;

  TransformationController get controller => _controller;
  double get currentScale => _currentScale;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TransformationController();
    _currentScale = _controller.value.getMaxScaleOnAxis().clamp(
      widget.minScale,
      widget.maxScale,
    );
    _controller.addListener(_onTransformChanged);
  }

  @override
  void didUpdateWidget(covariant AccessibleZoomViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_onTransformChanged);
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? TransformationController();
      _controller.addListener(_onTransformChanged);
      _onTransformChanged();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTransformChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _onTransformChanged() {
    final nextScale = _controller.value.getMaxScaleOnAxis().clamp(
      widget.minScale,
      widget.maxScale,
    );
    final isZoomed = nextScale > widget.minScale + 0.001;
    if (isZoomed && !_wasZoomed) {
      _wasZoomed = true;
      widget.onZoomStart?.call();
    } else if (!isZoomed && _wasZoomed) {
      _wasZoomed = false;
      widget.onZoomEnd?.call();
    }
    if ((nextScale - _currentScale).abs() > 0.001 && mounted) {
      setState(() {
        _currentScale = nextScale;
      });
    }
  }

  void zoomIn() {
    _setScale((_currentScale * widget.zoomStep).clamp(
      widget.minScale,
      widget.maxScale,
    ));
  }

  void zoomOut() {
    _setScale((_currentScale / widget.zoomStep).clamp(
      widget.minScale,
      widget.maxScale,
    ));
  }

  void resetZoom() {
    _controller.value = Matrix4.identity();
    if (mounted) {
      setState(() {
        _currentScale = widget.minScale;
      });
    }
  }

  void panBy(Offset delta) {
    if (_currentScale <= widget.minScale + 0.001) return;
    final next = _controller.value.clone()
      ..translateByDouble(delta.dx, delta.dy, 0.0, 1.0);
    _controller.value = next;
  }

  void _setScale(double targetScale) {
    if ((targetScale - widget.minScale).abs() < 0.001) {
      resetZoom();
      return;
    }
    final current = _controller.value.clone();
    final currentScale = current.getMaxScaleOnAxis();
    if (currentScale <= 0) {
      _controller.value = Matrix4.diagonal3Values(
        targetScale,
        targetScale,
        1.0,
      );
      return;
    }
    final factor = targetScale / currentScale;
    final size = context.size;
    if (size != null && !size.isEmpty) {
      final focal = Offset(size.width / 2, size.height / 2);
      final scaleMatrix = Matrix4.identity()
        ..translateByDouble(focal.dx, focal.dy, 0.0, 1.0)
        ..scaleByDouble(factor, factor, 1.0, 1.0)
        ..translateByDouble(-focal.dx, -focal.dy, 0.0, 1.0);
      _controller.value = scaleMatrix.multiplied(current);
    } else {
      current.scaleByDouble(factor, factor, 1.0, 1.0);
      _controller.value = current;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controlsState = AccessibleZoomControlsState(
      scale: _currentScale,
      minScale: widget.minScale,
      maxScale: widget.maxScale,
      onZoomIn: zoomIn,
      onZoomOut: zoomOut,
      onReset: resetZoom,
      onPan: panBy,
    );

    final shortcuts = <ShortcutActivator, Intent>{
      ...buildZoomShortcuts(),
      ...buildPanShortcuts(step: widget.panStep),
    };

    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          ViewerZoomInIntent: GuardedCallbackAction<ViewerZoomInIntent>(
            onInvoke: (_) {
              zoomIn();
              return null;
            },
          ),
          ViewerZoomOutIntent: GuardedCallbackAction<ViewerZoomOutIntent>(
            onInvoke: (_) {
              zoomOut();
              return null;
            },
          ),
          ViewerZoomResetIntent: GuardedCallbackAction<ViewerZoomResetIntent>(
            onInvoke: (_) {
              resetZoom();
              return null;
            },
          ),
          ViewerPanIntent: GuardedCallbackAction<ViewerPanIntent>(
            onInvoke: (intent) {
              panBy(intent.delta);
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: widget.autofocus,
          child: Stack(
            fit: StackFit.expand,
            children: [
              InteractiveViewer(
                transformationController: _controller,
                minScale: widget.minScale,
                maxScale: widget.maxScale,
                panEnabled: true,
                scaleEnabled: true,
                boundaryMargin: const EdgeInsets.all(double.infinity),
                onInteractionStart: (_) => widget.onZoomStart?.call(),
                onInteractionEnd: (_) {
                  if (_controller.value.getMaxScaleOnAxis() <=
                      widget.minScale + 0.001) {
                    widget.onZoomEnd?.call();
                  }
                },
                child: Center(child: widget.child),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: widget.controlsBuilder != null
                        ? widget.controlsBuilder!(context, controlsState)
                        : _buildDefaultMaterialControls(context, controlsState),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultMaterialControls(
    BuildContext context,
    AccessibleZoomControlsState state,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final foreground = colorScheme.onInverseSurface;
    return Material(
      color: colorScheme.inverseSurface.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          children: [
            PixEzIconButton(
              icon: const Icon(Icons.zoom_out),
              color: foreground,
              semanticLabel: 'Zoom out',
              onPressed: state.canZoomOut ? state.onZoomOut : null,
            ),
            Semantics(
              liveRegion: true,
              label: 'Reset zoom, ${state.zoomPercent}%',
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: foreground,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: state.canZoomOut ? state.onReset : null,
                child: Text('${state.zoomPercent}%'),
              ),
            ),
            PixEzIconButton(
              icon: const Icon(Icons.zoom_in),
              color: foreground,
              semanticLabel: 'Zoom in',
              onPressed: state.canZoomIn ? state.onZoomIn : null,
            ),
            PixEzIconButton(
              icon: const Icon(Icons.arrow_back),
              color: foreground,
              semanticLabel: 'Pan left',
              onPressed: state.canPan
                  ? () => state.onPan(Offset(widget.panStep, 0))
                  : null,
            ),
            PixEzIconButton(
              icon: const Icon(Icons.arrow_upward),
              color: foreground,
              semanticLabel: 'Pan up',
              onPressed: state.canPan
                  ? () => state.onPan(Offset(0, widget.panStep))
                  : null,
            ),
            PixEzIconButton(
              icon: const Icon(Icons.arrow_downward),
              color: foreground,
              semanticLabel: 'Pan down',
              onPressed: state.canPan
                  ? () => state.onPan(Offset(0, -widget.panStep))
                  : null,
            ),
            PixEzIconButton(
              icon: const Icon(Icons.arrow_forward),
              color: foreground,
              semanticLabel: 'Pan right',
              onPressed: state.canPan
                  ? () => state.onPan(Offset(-widget.panStep, 0))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
