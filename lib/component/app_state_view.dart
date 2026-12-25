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

import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/i18n.dart';

/// Formats raw errors into calm localized user summaries and preserves
/// actionable diagnostics for collapsible technical details.
class AppErrorFormatter {
  const AppErrorFormatter._();

  static String formatSummary(BuildContext context, Object? error) {
    final l10n = I18n.of(context);
    final raw = error?.toString().toLowerCase() ?? '';
    if (raw.contains('400') || raw.contains('invalid_grant')) {
      return l10n.state_error_400_message;
    }
    if (raw.contains('404') || raw.contains('not found')) {
      return l10n.state_error_404_message;
    }
    if (raw.contains('socketexception') ||
        raw.contains('timeout') ||
        raw.contains('connection') ||
        raw.contains('network') ||
        raw.contains('handshake') ||
        raw.contains('failed host lookup') ||
        raw.contains('errno')) {
      return l10n.state_error_network_message;
    }
    return l10n.state_error_generic_message;
  }

  static String? formatTechnicalDetails(
    BuildContext context,
    Object? error, {
    bool includeAppTag = true,
  }) {
    if (error == null) return null;
    final raw = error.toString().trim();
    if (raw.isEmpty) return null;
    final message = raw.contains('400')
        ? '${I18n.of(context).error_400_hint}\n$raw'
        : raw;
    return includeAppTag ? '(${Constants.tagName}) $message' : message;
  }
}

/// Shared Material Design 3 empty state view with semantic icon, localized
/// copy, and an optional primary or tonal recovery button.
class AppEmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final bool useTonalAction;
  final EdgeInsetsGeometry padding;

  const AppEmptyView({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.message,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.useTonalAction = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
  });

  Widget _buildActionButton() {
    final label = Text(actionLabel!);
    if (useTonalAction) {
      if (actionIcon != null) {
        return FilledButton.tonalIcon(
          onPressed: onAction,
          icon: Icon(actionIcon),
          label: label,
        );
      }
      return FilledButton.tonal(
        onPressed: onAction,
        child: label,
      );
    }
    if (actionIcon != null) {
      return FilledButton.icon(
        onPressed: onAction,
        icon: Icon(actionIcon),
        label: label,
      );
    }
    return FilledButton(
      onPressed: onAction,
      child: label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: padding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  icon,
                  size: 32,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
              if (message != null && message!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 20),
                _buildActionButton(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared Material Design 3 error state view with a calm localized message,
/// high-emphasis retry button, and optional collapsible technical details.
class AppErrorView extends StatefulWidget {
  final IconData icon;
  final String? title;
  final String? message;
  final Object? rawError;
  final String? technicalDetails;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final bool compact;
  final EdgeInsetsGeometry? padding;

  const AppErrorView({
    super.key,
    this.icon = Icons.error_outline_rounded,
    this.title,
    this.message,
    this.rawError,
    this.technicalDetails,
    this.onRetry,
    this.retryLabel,
    this.compact = false,
    this.padding,
  });

  @override
  State<AppErrorView> createState() => _AppErrorViewState();
}

class _AppErrorViewState extends State<AppErrorView> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final l10n = I18n.of(context);

    final resolvedTitle = widget.title ?? l10n.state_error_title;
    final resolvedMessage =
        widget.message ?? AppErrorFormatter.formatSummary(context, widget.rawError);
    final resolvedDetails = widget.technicalDetails ??
        AppErrorFormatter.formatTechnicalDetails(context, widget.rawError);
    final hasDetails = resolvedDetails != null && resolvedDetails.isNotEmpty;
    final resolvedRetryLabel = widget.retryLabel ?? l10n.retry;

    if (widget.compact) {
      return Padding(
        padding: widget.padding ??
            const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
        child: Container(
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    widget.icon,
                    size: 20,
                    color: colorScheme.error,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      resolvedMessage,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (widget.onRetry != null) ...[
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: widget.onRetry,
                      child: Text(resolvedRetryLabel),
                    ),
                  ],
                ],
              ),
              if (hasDetails) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _showDetails = !_showDetails;
                    });
                  },
                  icon: Icon(
                    _showDetails
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _showDetails
                        ? l10n.state_hide_details
                        : l10n.state_show_details,
                  ),
                ),
                if (_showDetails)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: SelectableText(
                      resolvedDetails,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: widget.padding ??
              const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  widget.icon,
                  size: 32,
                  color: colorScheme.onErrorContainer,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                resolvedTitle,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                resolvedMessage,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(resolvedRetryLabel),
                ),
              ],
              if (hasDetails) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _showDetails = !_showDetails;
                    });
                  },
                  icon: Icon(
                    _showDetails
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                  label: Text(
                    _showDetails
                        ? l10n.state_hide_details
                        : l10n.state_show_details,
                  ),
                ),
                if (_showDetails)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8.0),
                    padding: const EdgeInsets.all(12.0),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colorScheme.outlineVariant),
                    ),
                    child: SelectableText(
                      resolvedDetails,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared Material Design 3 loading indicator using the default primary color.
class AppLoadingView extends StatelessWidget {
  final String? message;
  final double? indicatorSize;
  final double strokeWidth;
  final EdgeInsetsGeometry padding;

  const AppLoadingView({
    super.key,
    this.message,
    this.indicatorSize,
    this.strokeWidth = 4.0,
    this.padding = const EdgeInsets.all(24.0),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final indicator = CircularProgressIndicator(strokeWidth: strokeWidth);

    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (indicatorSize != null)
              SizedBox(
                width: indicatorSize,
                height: indicatorSize,
                child: indicator,
              )
            else
              indicator,
            if (message != null && message!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
