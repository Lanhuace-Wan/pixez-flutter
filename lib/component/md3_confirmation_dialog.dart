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
import 'package:pixez/i18n.dart';

/// A Material Design 3 confirmation dialog for destructive actions.
///
/// Places the dismissing Cancel action on the left and the explicit destructive
/// action verb styled with [ColorScheme.error] on the right.
class Md3DestructiveConfirmDialog extends StatelessWidget {
  final String title;
  final String? content;
  final String confirmLabel;
  final String? cancelLabel;

  const Md3DestructiveConfirmDialog({
    super.key,
    required this.title,
    this.content,
    required this.confirmLabel,
    this.cancelLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final effectiveCancelLabel = cancelLabel ?? I18n.of(context).cancel;

    return AlertDialog(
      title: Text(title),
      content: content != null ? Text(content!) : null,
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(effectiveCancelLabel),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: colorScheme.error,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    );
  }
}

/// Shows an MD3 destructive confirmation dialog and returns `true` only when
/// the user explicitly confirms the destructive action.
Future<bool> showMd3DestructiveConfirmDialog({
  required BuildContext context,
  required String title,
  String? content,
  required String confirmLabel,
  String? cancelLabel,
  bool barrierDismissible = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (dialogContext) => Md3DestructiveConfirmDialog(
      title: title,
      content: content,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
    ),
  );
  return result ?? false;
}
