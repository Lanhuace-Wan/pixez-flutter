import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/viewer_shortcuts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/utils/motion_util.dart';

/// Shared controller holding persistent [PageController] and per-page
/// [PhotoViewController] instances plus zoom and page-stepping logic for both
/// Material and Fluent `PhotoZoomPage` views.
class PhotoZoomPageController extends ChangeNotifier {
  PhotoZoomPageController({
    required int initialPage,
    required this.pageCount,
    this.minScale = 0.5,
    this.maxScale = 5.0,
    this.zoomStep = 1.25,
  }) : _currentPage = initialPage.clamp(0, pageCount > 0 ? pageCount - 1 : 0),
       pageController = PageController(
         initialPage: initialPage.clamp(0, pageCount > 0 ? pageCount - 1 : 0),
       );

  final int pageCount;
  final double minScale;
  final double maxScale;
  final double zoomStep;
  final PageController pageController;

  final Map<int, PhotoViewController> _photoControllers =
      <int, PhotoViewController>{};
  final Map<int, double> _fallbackScales = <int, double>{};
  int _currentPage;
  bool _disposed = false;

  int get currentPage => _currentPage;
  bool get isMultiPage => pageCount > 1;
  bool get canGoPrevious => _currentPage > 0;
  bool get canGoNext => _currentPage + 1 < pageCount;

  PhotoViewController controllerForPage(int index) {
    return _photoControllers.putIfAbsent(index, () {
      final ctrl = PhotoViewController();
      return ctrl;
    });
  }

  PhotoViewController get activePhotoController =>
      controllerForPage(_currentPage);

  double get currentScale {
    final ctrl = activePhotoController;
    return ctrl.scale ?? _fallbackScales[_currentPage] ?? 1.0;
  }

  int get scalePercent => (currentScale * 100).round();

  void syncPage(int page) {
    final clamped = page.clamp(0, pageCount > 0 ? pageCount - 1 : 0);
    if (_currentPage != clamped) {
      _currentPage = clamped;
      notifyListeners();
    }
  }

  void zoomIn() {
    final ctrl = activePhotoController;
    final next = (currentScale * zoomStep).clamp(minScale, maxScale).toDouble();
    _fallbackScales[_currentPage] = next;
    ctrl.scale = next;
    notifyListeners();
  }

  void zoomOut() {
    final ctrl = activePhotoController;
    final next = (currentScale / zoomStep).clamp(minScale, maxScale).toDouble();
    _fallbackScales[_currentPage] = next;
    ctrl.scale = next;
    notifyListeners();
  }

  void resetZoom() {
    final ctrl = activePhotoController;
    _fallbackScales[_currentPage] = 1.0;
    ctrl.reset();
    notifyListeners();
  }

  void applyScrollZoom(double scrollDeltaDy) {
    final ctrl = activePhotoController;
    final next = (currentScale - scrollDeltaDy / 1000)
        .clamp(minScale, maxScale)
        .toDouble();
    _fallbackScales[_currentPage] = next;
    ctrl.scale = next;
    notifyListeners();
  }

  Future<void> goToPage(BuildContext context, int targetPage) async {
    if (!isMultiPage) return;
    final clamped = targetPage.clamp(0, pageCount - 1);
    if (clamped == _currentPage) return;
    if (!pageController.hasClients) {
      syncPage(clamped);
      return;
    }
    final duration = MotionUtil.resolveDuration(
      context,
      const Duration(milliseconds: 200),
    );
    if (duration == Duration.zero) {
      pageController.jumpToPage(clamped);
    } else {
      await pageController.animateToPage(
        clamped,
        duration: duration,
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> previousPage(BuildContext context) async {
    if (!canGoPrevious) return;
    await goToPage(context, _currentPage - 1);
  }

  Future<void> nextPage(BuildContext context) async {
    if (!canGoNext) return;
    await goToPage(context, _currentPage + 1);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    pageController.dispose();
    for (final ctrl in _photoControllers.values) {
      ctrl.dispose();
    }
    _photoControllers.clear();
    super.dispose();
  }
}

/// Shared keyboard shortcut scope for Material and Fluent `PhotoZoomPage`.
///
/// Binds `+`, `=`, Numpad `+`, `-`, Numpad `-`, `0`, Numpad `0`, `ArrowLeft`,
/// `ArrowRight`, `PageUp`, and `PageDown`, while ignoring events whenever an
/// [EditableText] has primary focus.
class ViewerKeyboardScope extends StatelessWidget {
  final PhotoZoomPageController controller;
  final Widget child;
  final bool autofocus;

  const ViewerKeyboardScope({
    super.key,
    required this.controller,
    required this.child,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context) {
    final shortcuts = <ShortcutActivator, Intent>{
      ...buildZoomShortcuts(),
      ...buildPagingShortcuts(includePageKeys: true),
    };
    return Shortcuts(
      shortcuts: shortcuts,
      child: Actions(
        actions: <Type, Action<Intent>>{
          ViewerZoomInIntent: GuardedCallbackAction<ViewerZoomInIntent>(
            onInvoke: (_) {
              controller.zoomIn();
              return null;
            },
          ),
          ViewerZoomOutIntent: GuardedCallbackAction<ViewerZoomOutIntent>(
            onInvoke: (_) {
              controller.zoomOut();
              return null;
            },
          ),
          ViewerZoomResetIntent: GuardedCallbackAction<ViewerZoomResetIntent>(
            onInvoke: (_) {
              controller.resetZoom();
              return null;
            },
          ),
          ViewerPreviousPageIntent:
              GuardedCallbackAction<ViewerPreviousPageIntent>(
                isEnabledCheck: (_) => controller.canGoPrevious,
                onInvoke: (_) {
                  controller.previousPage(context);
                  return null;
                },
              ),
          ViewerNextPageIntent: GuardedCallbackAction<ViewerNextPageIntent>(
            isEnabledCheck: (_) => controller.canGoNext,
            onInvoke: (_) {
              controller.nextPage(context);
              return null;
            },
          ),
        },
        child: Focus(autofocus: autofocus, child: child),
      ),
    );
  }
}

/// Compact Material single-pointer zoom and page-navigation control bar for
/// `PhotoZoomPage`.
class ViewerControlBar extends StatelessWidget {
  final PhotoZoomPageController controller;
  final Color? foregroundColor;

  const ViewerControlBar({
    super.key,
    required this.controller,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final fg = foregroundColor ?? colorScheme.onInverseSurface;
    final disabledFg = fg.withValues(alpha: 0.38);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.isMultiPage)
              PixEzIconButton(
                icon: const Icon(Icons.chevron_left),
                color: fg,
                disabledColor: disabledFg,
                semanticLabel: l10n.pre,
                onPressed: controller.canGoPrevious
                    ? () => controller.previousPage(context)
                    : null,
              ),
            PixEzIconButton(
              icon: const Icon(Icons.zoom_out),
              color: fg,
              disabledColor: disabledFg,
              semanticLabel: 'Zoom out',
              onPressed: controller.zoomOut,
            ),
            PixEzIconButton(
              icon: const Icon(Icons.restart_alt),
              color: fg,
              disabledColor: disabledFg,
              semanticLabel: 'Reset zoom',
              onPressed: controller.resetZoom,
            ),
            PixEzIconButton(
              icon: const Icon(Icons.zoom_in),
              color: fg,
              disabledColor: disabledFg,
              semanticLabel: 'Zoom in',
              onPressed: controller.zoomIn,
            ),
            if (controller.isMultiPage)
              PixEzIconButton(
                icon: const Icon(Icons.chevron_right),
                color: fg,
                disabledColor: disabledFg,
                semanticLabel: l10n.next,
                onPressed: controller.canGoNext
                    ? () => controller.nextPage(context)
                    : null,
              ),
          ],
        );
      },
    );
  }
}
