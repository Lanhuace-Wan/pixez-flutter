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

import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/component/app_error_formatter.dart';
import 'package:pixez/component/semantic_heading.dart';
import 'package:pixez/i18n.dart';

/// Shared Fluent UI error state view with a semantic heading, calm localized
/// summary, retry button, and optional collapsible technical details.
class FluentErrorView extends StatefulWidget {
  final IconData icon;
  final String? title;
  final String? message;
  final Object? rawError;
  final String? technicalDetails;
  final VoidCallback? onRetry;
  final String? retryLabel;
  final EdgeInsetsGeometry? padding;

  const FluentErrorView({
    super.key,
    this.icon = FluentIcons.error_badge,
    this.title,
    this.message,
    this.rawError,
    this.technicalDetails,
    this.onRetry,
    this.retryLabel,
    this.padding,
  });

  @override
  State<FluentErrorView> createState() => _FluentErrorViewState();
}

class _FluentErrorViewState extends State<FluentErrorView> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final theme = FluentTheme.of(context);
    final typography = theme.typography;
    final resources = theme.resources;
    final l10n = I18n.of(context);

    final resolvedTitle = widget.title ?? l10n.state_error_title;
    final resolvedMessage = widget.message ??
        AppErrorFormatter.formatSummary(context, widget.rawError);
    final resolvedDetails = widget.technicalDetails ??
        AppErrorFormatter.formatTechnicalDetails(context, widget.rawError);
    final hasDetails = resolvedDetails != null && resolvedDetails.isNotEmpty;
    final resolvedRetryLabel = widget.retryLabel ?? l10n.retry;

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
              ExcludeSemantics(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: resources.systemFillColorCriticalBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    widget.icon,
                    size: 28,
                    color: resources.systemFillColorCritical,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SemanticHeading(
                resolvedTitle,
                textAlign: TextAlign.center,
                style: typography.subtitle,
              ),
              const SizedBox(height: 8),
              Text(
                resolvedMessage,
                textAlign: TextAlign.center,
                style: typography.body?.copyWith(
                  color: resources.textFillColorSecondary,
                ),
              ),
              if (widget.onRetry != null) ...[
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: widget.onRetry,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ExcludeSemantics(
                        child: Icon(FluentIcons.refresh, size: 14),
                      ),
                      const SizedBox(width: 8),
                      Text(resolvedRetryLabel),
                    ],
                  ),
                ),
              ],
              if (hasDetails) ...[
                const SizedBox(height: 8),
                HyperlinkButton(
                  onPressed: () {
                    setState(() {
                      _showDetails = !_showDetails;
                    });
                  },
                  child: Text(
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
                      color: resources.cardBackgroundFillColorDefault,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: resources.cardStrokeColorDefault,
                      ),
                    ),
                    child: SelectableText(
                      resolvedDetails,
                      style: typography.caption?.copyWith(
                        color: resources.textFillColorSecondary,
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
