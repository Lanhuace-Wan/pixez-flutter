import 'package:material_ui/material_ui.dart';

/// Builds the Material Design 3 [SnackBarThemeData] for [colorScheme].
///
/// Follows MD3 snackbar specs (`inverseSurface` container, `onInverseSurface`
/// text, `inversePrimary` action label, 4dp corner radius, floating behavior).
SnackBarThemeData buildMd3SnackBarTheme(ColorScheme colorScheme) {
  return SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: colorScheme.inverseSurface,
    contentTextStyle: TextStyle(color: colorScheme.onInverseSurface),
    actionTextColor: colorScheme.inversePrimary,
    closeIconColor: colorScheme.onInverseSurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
  );
}

/// Centralized Material Design 3 transient feedback service backed by a root
/// [ScaffoldMessengerState].
class Toaster {
  Toaster._();

  /// Shared key attached to [MaterialApp.scaffoldMessengerKey].
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  /// Minimum MD3 snackbar display duration (4 seconds).
  static const Duration minDuration = Duration(seconds: 4);

  /// Maximum MD3 snackbar display duration (10 seconds).
  static const Duration maxDuration = Duration(seconds: 10);

  /// Default duration for plain informational snackbars (4 seconds).
  static const Duration defaultDuration = Duration(seconds: 4);

  /// Default duration for actionable snackbars (6 seconds, within MD3 6-8s).
  static const Duration actionDuration = Duration(seconds: 6);

  /// Clamps [duration] to the Material Design 3 range of 4 to 10 seconds.
  static Duration clampDuration(Duration duration) {
    if (duration < minDuration) return minDuration;
    if (duration > maxDuration) return maxDuration;
    return duration;
  }

  /// Shows a floating Material Design 3 [SnackBar] with [text].
  ///
  /// Safely returns `null` when [messengerKey.currentState] is unavailable
  /// (e.g. during app startup, shutdown, or Fluent UI desktop mode).
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showText(
    String text, {
    Duration duration = defaultDuration,
    SnackBarAction? action,
    Widget? leading,
    VoidCallback? onTap,
  }) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return null;

    final colorScheme = Theme.of(messenger.context).colorScheme;
    final effectiveDuration = clampDuration(duration);

    Widget content = Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );

    if (leading != null) {
      content = Row(
        children: [
          IconTheme(
            data: IconThemeData(
              color: colorScheme.onInverseSurface,
              size: 20,
            ),
            child: leading,
          ),
          const SizedBox(width: 12),
          Expanded(child: content),
        ],
      );
    }

    if (onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          messenger.hideCurrentSnackBar();
          onTap();
        },
        child: content,
      );
    }

    messenger.hideCurrentSnackBar();
    return messenger.showSnackBar(
      SnackBar(
        content: content,
        duration: effectiveDuration,
        action: action,
        dismissDirection: DismissDirection.horizontal,
      ),
    );
  }

  /// Shows a floating Material Design 3 [SnackBar] with a [SnackBarAction].
  ///
  /// Defaults to [actionDuration] (6 seconds) so users have enough time to
  /// read and tap the action button.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showAction(
    String text, {
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = actionDuration,
    Widget? leading,
    VoidCallback? onTap,
  }) {
    return showText(
      text,
      duration: duration,
      leading: leading,
      onTap: onTap,
      action: SnackBarAction(label: actionLabel, onPressed: onAction),
    );
  }

  /// Shows a themed download-completion [SnackBar] using [ColorScheme] roles.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? downloadOk(
    String text, {
    Duration duration = defaultDuration,
  }) {
    final messenger = messengerKey.currentState;
    if (messenger == null) return null;
    final colorScheme = Theme.of(messenger.context).colorScheme;

    return showText(
      text,
      duration: duration,
      leading: Icon(
        Icons.check_circle,
        color: colorScheme.inversePrimary,
        size: 20,
      ),
    );
  }
}
