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
 */

import 'package:bot_toast/bot_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/theme/app_tokens.dart';

/// Root messenger key attached to the Material [MaterialApp] in `lib/main.dart`.
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Unified MD3 Baseline feedback layer (floating [SnackBar] & loading overlay)
/// with clean fallbacks for `FluentApp` and unmounted contexts.
class AppFeedback {
  AppFeedback._();

  static ScaffoldMessengerState? _resolveMessenger(BuildContext? context) {
    final fromContext = (context != null && context.mounted)
        ? ScaffoldMessenger.maybeOf(context)
        : null;
    if (fromContext != null && fromContext.mounted) {
      return fromContext;
    }
    final fromRoot = rootScaffoldMessengerKey.currentState;
    if (fromRoot != null && fromRoot.mounted) {
      return fromRoot;
    }
    return null;
  }

  static ThemeData? _maybeThemeOf(BuildContext context) {
    if (!context.mounted) return null;
    return context.findAncestorWidgetOfExactType<Theme>() != null
        ? Theme.of(context)
        : null;
  }

  static ColorScheme? _resolveColorScheme(BuildContext? context) {
    if (context != null && context.mounted) {
      final fromContext = _maybeThemeOf(context)?.colorScheme;
      if (fromContext != null) return fromContext;
    }
    final rootContext = rootScaffoldMessengerKey.currentContext;
    if (rootContext != null && rootContext.mounted) {
      return _maybeThemeOf(rootContext)?.colorScheme;
    }
    return null;
  }

  /// Displays a calm MD3 floating [SnackBar] message, clearing any queued
  /// snackbars to avoid stacking.
  ///
  /// Falls back cleanly to `BotToast.showText` when running inside `FluentApp`
  /// (where no [ScaffoldMessenger] is mounted) or when called outside a mounted
  /// Material tree.
  static void showMessage(
    String text, {
    BuildContext? context,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 3),
  }) {
    final messenger = _resolveMessenger(context);
    if (messenger == null) {
      _showToastFallback(text, duration: duration, context: context);
      return;
    }

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: duration,
        behavior: SnackBarBehavior.floating,
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(label: actionLabel, onPressed: onAction)
            : null,
      ),
    );
  }

  /// Displays an error floating [SnackBar] styled with `errorContainer` and
  /// `onErrorContainer`, falling back cleanly when no [ScaffoldMessenger] is
  /// mounted.
  static void showError(
    String text, {
    BuildContext? context,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    final messenger = _resolveMessenger(context);
    if (messenger == null) {
      _showToastFallback(
        text,
        duration: duration,
        context: context,
        isError: true,
      );
      return;
    }

    final colorScheme = _resolveColorScheme(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: colorScheme != null
              ? TextStyle(color: colorScheme.onErrorContainer)
              : null,
        ),
        backgroundColor: colorScheme?.errorContainer,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        action: (actionLabel != null && onAction != null)
            ? SnackBarAction(
                label: actionLabel,
                textColor: colorScheme?.onErrorContainer,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }

  /// Displays a modal MD3 loading card and returns a handle that dismisses it.
  static VoidCallback showLoading({String? message}) {
    final hasMaterialRoot = rootScaffoldMessengerKey.currentContext != null;
    if (Constants.isFluent && !hasMaterialRoot) {
      final cancel = BotToast.showLoading();
      return () => cancel();
    }

    final cancel = BotToast.showCustomLoading(
      toastBuilder: (_) => _Md3LoadingCard(message: message),
    );
    return () => cancel();
  }

  static bool _hasMountedBotToast(BuildContext context) {
    var found = false;
    context.visitAncestorElements((element) {
      if (element.widget.runtimeType.toString() == 'BotToastManager') {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  static void _showToastFallback(
    String text, {
    required Duration duration,
    BuildContext? context,
    bool isError = false,
  }) {
    if (context != null && context.mounted && !_hasMountedBotToast(context)) {
      // Avoid calling BotToast when BotToastInit is not mounted in the tree
      // (BotToast schedules an internal Timer before checking botToastManager).
      return;
    }
    final colorScheme = _resolveColorScheme(context);
    try {
      BotToast.showText(
        text: text,
        duration: duration,
        contentColor: isError
            ? (colorScheme?.errorContainer ?? const Color(0xFFB3261E))
            : (colorScheme?.inverseSurface ?? const Color(0xFF313033)),
        textStyle: TextStyle(
          fontSize: 14,
          color: isError
              ? (colorScheme?.onErrorContainer ?? Colors.white)
              : (colorScheme?.onInverseSurface ?? Colors.white),
        ),
        borderRadius: const BorderRadius.all(Radius.circular(8)),
      );
    } catch (_) {
      // BotToastInit may not be mounted in isolated tests or early startup.
    }
  }
}

class _Md3LoadingCard extends StatelessWidget {
  const _Md3LoadingCard({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = AppFeedback._maybeThemeOf(context);
    final tokens = AppTokens.of(context);
    final surfaceColor =
        theme?.colorScheme.surfaceContainerHigh ?? const Color(0xFF2B2930);
    final onSurfaceColor = theme?.colorScheme.onSurface ?? Colors.white;

    return Material(
      color: surfaceColor,
      elevation: 3,
      borderRadius: BorderRadius.circular(tokens.radiusLg),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spacingXl,
          vertical: tokens.spacingLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            if (message != null && message!.isNotEmpty) ...[
              SizedBox(height: tokens.spacingMd),
              Text(
                message!,
                style: (theme?.textTheme.bodyMedium ?? const TextStyle())
                    .copyWith(color: onSurfaceColor),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
