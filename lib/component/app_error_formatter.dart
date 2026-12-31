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

import 'package:flutter/widgets.dart';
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
