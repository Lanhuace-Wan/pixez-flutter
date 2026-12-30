import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:pixez/er/toaster.dart';

/// Maps a [ToastSeverity] to the corresponding Fluent [InfoBarSeverity].
InfoBarSeverity toastSeverityToInfoBarSeverity(ToastSeverity severity) {
  switch (severity) {
    case ToastSeverity.info:
      return InfoBarSeverity.info;
    case ToastSeverity.success:
      return InfoBarSeverity.success;
    case ToastSeverity.warning:
      return InfoBarSeverity.warning;
    case ToastSeverity.error:
      return InfoBarSeverity.error;
  }
}

/// Announces a Fluent [InfoBar] status or error message to assistive
/// technologies without moving keyboard focus (WCAG 2.2 SC 4.1.3).
///
/// Uses [Assertiveness.assertive] for [InfoBarSeverity.error] (ARIA19) and
/// [Assertiveness.polite] for informational/success/warning updates (ARIA22 /
/// G199).
void announceFluentInfoBar(
  BuildContext context,
  String message, {
  InfoBarSeverity severity = InfoBarSeverity.info,
}) {
  final trimmed = message.trim();
  if (trimmed.isEmpty) return;
  final view = View.maybeOf(context);
  if (view == null) return;
  final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
  final assertiveness = severity == InfoBarSeverity.error
      ? Assertiveness.assertive
      : Assertiveness.polite;
  SemanticsService.sendAnnouncement(
    view,
    trimmed,
    textDirection,
    assertiveness: assertiveness,
  );
}

class _FluentToastEntry {
  final int id;
  final String text;
  final InfoBarSeverity severity;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onTap;

  const _FluentToastEntry({
    required this.id,
    required this.text,
    required this.severity,
    this.actionLabel,
    this.onAction,
    this.onTap,
  });
}

/// Hosts transient Fluent [InfoBar] notifications dispatched via [Toaster]
/// when running in Fluent desktop mode.
///
/// Mounted inside [FluentApp.builder] so every [Toaster.showText],
/// [Toaster.showAction], and [Toaster.downloadOk] call renders an accessible
/// [InfoBar] wrapped in a semantic live region and announced via
/// [SemanticsService.sendAnnouncement] without stealing keyboard focus.
class FluentToastHost extends StatefulWidget {
  final Widget child;

  const FluentToastHost({super.key, required this.child});

  @override
  State<FluentToastHost> createState() => _FluentToastHostState();
}

class _FluentToastHostState extends State<FluentToastHost> {
  _FluentToastEntry? _current;
  Timer? _dismissTimer;
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    Toaster.registerFluentHandler(_handleToast);
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    Toaster.unregisterFluentHandler(_handleToast);
    super.dispose();
  }

  void _handleToast({
    required String text,
    required Duration duration,
    required ToastSeverity severity,
    String? actionLabel,
    VoidCallback? onAction,
    VoidCallback? onTap,
  }) {
    if (!mounted) return;
    _dismissTimer?.cancel();

    final infoBarSeverity = toastSeverityToInfoBarSeverity(severity);
    final entry = _FluentToastEntry(
      id: ++_nextId,
      text: text,
      severity: infoBarSeverity,
      actionLabel: actionLabel,
      onAction: onAction,
      onTap: onTap,
    );

    setState(() {
      _current = entry;
    });

    announceFluentInfoBar(context, text, severity: infoBarSeverity);

    _dismissTimer = Timer(duration, () {
      if (!mounted) return;
      if (_current?.id == entry.id) {
        setState(() {
          _current = null;
        });
      }
    });
  }

  void _dismiss() {
    _dismissTimer?.cancel();
    if (_current != null && mounted) {
      setState(() {
        _current = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = _current;
    return Stack(
      children: [
        widget.child,
        if (entry != null)
          Positioned.fill(
            child: Overlay(
              key: ValueKey('fluent_toast_overlay_${entry.id}'),
              initialEntries: [
                OverlayEntry(
                  builder: (_) => SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: _buildInfoBar(entry),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildInfoBar(_FluentToastEntry entry) {
    final titleWidget = Semantics(
      key: ValueKey('fluent_toast_live_region_${entry.id}'),
      liveRegion: true,
      child: Text(
        entry.text,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
    );

    Widget infoBar = InfoBar(
      key: ValueKey('fluent_toast_infobar_${entry.id}'),
      title: titleWidget,
      severity: entry.severity,
      isLong: entry.text.length > 60,
      onClose: _dismiss,
      action: entry.actionLabel != null && entry.onAction != null
          ? Button(
              onPressed: () {
                final callback = entry.onAction;
                _dismiss();
                callback?.call();
              },
              child: Text(entry.actionLabel!),
            )
          : null,
    );

    if (entry.onTap != null) {
      infoBar = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          final callback = entry.onTap;
          _dismiss();
          callback?.call();
        },
        child: infoBar,
      );
    }

    return infoBar;
  }
}
