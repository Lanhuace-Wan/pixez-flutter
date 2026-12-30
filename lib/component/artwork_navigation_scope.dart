import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/viewer_shortcuts.dart';
import 'package:pixez/i18n.dart';

typedef ArtworkNavigationButtonBuilder = Widget Function(
  BuildContext context, {
  required bool isPrevious,
  required bool enabled,
  required String semanticLabel,
  required VoidCallback? onPressed,
});

/// Wraps Material and Fluent `PictureListPage` views to provide single-pointer
/// Previous / Next artwork buttons and Left / Right arrow keyboard navigation
/// without requiring horizontal drag gestures or velocity thresholds.
///
/// Satisfies WCAG 2.2 SC 2.5.7 (Dragging Movements, Technique G219) and
/// SC 2.1.1 (Keyboard, Technique G202).
class ArtworkNavigationScope extends StatelessWidget {
  final Widget child;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ArtworkNavigationButtonBuilder? buttonBuilder;
  final bool autofocus;

  const ArtworkNavigationScope({
    super.key,
    required this.child,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    this.buttonBuilder,
    this.autofocus = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final prevLabel = l10n.pre;
    final nextLabel = l10n.next;

    final prevButton = buttonBuilder != null
        ? buttonBuilder!(
            context,
            isPrevious: true,
            enabled: canGoPrevious,
            semanticLabel: prevLabel,
            onPressed: canGoPrevious ? onPrevious : null,
          )
        : _buildDefaultMaterialButton(
            context,
            isPrevious: true,
            semanticLabel: prevLabel,
            onPressed: canGoPrevious ? onPrevious : null,
          );

    final nextButton = buttonBuilder != null
        ? buttonBuilder!(
            context,
            isPrevious: false,
            enabled: canGoNext,
            semanticLabel: nextLabel,
            onPressed: canGoNext ? onNext : null,
          )
        : _buildDefaultMaterialButton(
            context,
            isPrevious: false,
            semanticLabel: nextLabel,
            onPressed: canGoNext ? onNext : null,
          );

    return Shortcuts(
      shortcuts: buildPagingShortcuts(includePageKeys: false),
      child: Actions(
        actions: <Type, Action<Intent>>{
          ViewerPreviousPageIntent:
              GuardedCallbackAction<ViewerPreviousPageIntent>(
                isEnabledCheck: (_) => canGoPrevious,
                onInvoke: (_) {
                  onPrevious();
                  return null;
                },
              ),
          ViewerNextPageIntent: GuardedCallbackAction<ViewerNextPageIntent>(
            isEnabledCheck: (_) => canGoNext,
            onInvoke: (_) {
              onNext();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: autofocus,
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              Positioned(
                left: 8,
                top: 0,
                bottom: 0,
                child: SafeArea(
                  right: false,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: prevButton,
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 0,
                bottom: 0,
                child: SafeArea(
                  left: false,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: nextButton,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDefaultMaterialButton(
    BuildContext context, {
    required bool isPrevious,
    required String semanticLabel,
    required VoidCallback? onPressed,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    return Material(
      color: colorScheme.surfaceContainerHigh.withValues(
        alpha: enabled ? 0.85 : 0.4,
      ),
      shape: const CircleBorder(),
      elevation: enabled ? 2 : 0,
      child: PixEzIconButton(
        icon: Icon(isPrevious ? Icons.chevron_left : Icons.chevron_right),
        color: colorScheme.onSurface,
        disabledColor: colorScheme.onSurface.withValues(alpha: 0.38),
        semanticLabel: semanticLabel,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onPressed,
      ),
    );
  }
}
