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

/// Semantic severity for transient feedback banners.
///
/// Maps to WCAG 2.2 SC 4.1.3 announcements (polite status vs assertive alert)
/// and Fluent `InfoBarSeverity` when rendered via the Fluent host.
enum ToastSeverity { info, success, warning, error }

/// Presentation callback registered by the Fluent desktop UI host so [Toaster]
/// can display accessible `InfoBar` banners when [Toaster.messengerKey] is not
/// attached to a [MaterialApp].
typedef FluentToastHandler = void Function({
  required String text,
  required Duration duration,
  required ToastSeverity severity,
  String? actionLabel,
  VoidCallback? onAction,
  VoidCallback? onTap,
});

/// Centralized transient feedback service backed by a root
/// [ScaffoldMessengerState] in Material mode and a registered Fluent
/// `InfoBar` host in Fluent desktop mode.
class Toaster {
  Toaster._();

  /// Shared key attached to [MaterialApp.scaffoldMessengerKey].
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static FluentToastHandler? _fluentHandler;

  /// Registers the active Fluent `InfoBar` presentation handler.
  static void registerFluentHandler(FluentToastHandler handler) {
    _fluentHandler = handler;
  }

  /// Unregisters [handler] if it is currently the active Fluent handler.
  static void unregisterFluentHandler(FluentToastHandler handler) {
    if (identical(_fluentHandler, handler)) {
      _fluentHandler = null;
    }
  }

  /// Whether a Fluent `InfoBar` presentation handler is currently registered.
  static bool get hasFluentHandler => _fluentHandler != null;

  /// Minimum MD3 snackbar / Fluent InfoBar display duration (4 seconds).
  static const Duration minDuration = Duration(seconds: 4);

  /// Maximum MD3 snackbar / Fluent InfoBar display duration (10 seconds).
  static const Duration maxDuration = Duration(seconds: 10);

  /// Default duration for plain informational notices (4 seconds).
  static const Duration defaultDuration = Duration(seconds: 4);

  /// Default duration for actionable notices (6 seconds, within MD3 6-8s).
  static const Duration actionDuration = Duration(seconds: 6);

  /// Clamps [duration] to the Material Design 3 range of 4 to 10 seconds,
  /// or 6 to 10 seconds when [hasAction] is `true`.
  static Duration clampDuration(Duration duration, {bool hasAction = false}) {
    final minAllowed = hasAction ? actionDuration : minDuration;
    if (duration < minAllowed) return minAllowed;
    if (duration > maxDuration) return maxDuration;
    return duration;
  }

  /// Shows a floating Material Design 3 [SnackBar] or, in Fluent desktop mode,
  /// an accessible Fluent `InfoBar` with [text].
  ///
  /// Safely returns `null` when [messengerKey.currentState] is unavailable.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showText(
    String text, {
    Duration duration = defaultDuration,
    SnackBarAction? action,
    Widget? leading,
    VoidCallback? onTap,
    ToastSeverity severity = ToastSeverity.info,
  }) {
    final messenger = messengerKey.currentState;
    if (messenger == null) {
      final fluentHandler = _fluentHandler;
      if (fluentHandler != null) {
        final effectiveDuration = clampDuration(
          duration,
          hasAction: action != null,
        );
        fluentHandler(
          text: text,
          duration: effectiveDuration,
          severity: severity,
          actionLabel: action?.label,
          onAction: action?.onPressed,
          onTap: onTap,
        );
      }
      return null;
    }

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

  /// Shows a floating Material Design 3 [SnackBar] or Fluent `InfoBar` with
  /// an action button.
  ///
  /// Defaults to [actionDuration] (6 seconds) so users have enough time to
  /// read and activate the action button.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showAction(
    String text, {
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = actionDuration,
    Widget? leading,
    VoidCallback? onTap,
    ToastSeverity severity = ToastSeverity.info,
  }) {
    return showText(
      text,
      duration: duration,
      leading: leading,
      onTap: onTap,
      severity: severity,
      action: SnackBarAction(label: actionLabel, onPressed: onAction),
    );
  }

  /// Shows a themed download-completion [SnackBar] or Fluent success `InfoBar`.
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? downloadOk(
    String text, {
    Duration duration = defaultDuration,
  }) {
    final messenger = messengerKey.currentState;
    if (messenger == null) {
      return showText(
        text,
        duration: duration,
        severity: ToastSeverity.success,
      );
    }
    final colorScheme = Theme.of(messenger.context).colorScheme;

    return showText(
      text,
      duration: duration,
      severity: ToastSeverity.success,
      leading: Icon(
        Icons.check_circle,
        color: colorScheme.inversePrimary,
        size: 20,
      ),
    );
  }
}
