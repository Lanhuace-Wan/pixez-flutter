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

import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

ThemeData? _maybeMaterialTheme(BuildContext context) {
  return context.findAncestorWidgetOfExactType<Theme>() != null
      ? Theme.of(context)
      : null;
}

/// Calm MD3 Baseline section heading for settings and grouped lists.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding,
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = _maybeMaterialTheme(context);
    final tokens = AppTokens.of(context);
    final titleStyle =
        (theme?.textTheme.titleSmall ?? const TextStyle(fontSize: 14)).copyWith(
          color: theme?.colorScheme.primary,
          fontWeight: FontWeight.w600,
        );

    return Padding(
      padding:
          padding ??
          EdgeInsets.fromLTRB(
            tokens.spacingLg,
            tokens.spacingLg,
            tokens.spacingLg,
            tokens.spacingSm,
          ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: titleStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (trailing != null) ...[
            SizedBox(width: tokens.spacingSm),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Canonical MD3 Baseline empty state view with tonal icon badge and optional action.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.action,
    this.padding,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? action;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = _maybeMaterialTheme(context);
    final colorScheme = theme?.colorScheme;
    final textTheme = theme?.textTheme;
    final tokens = AppTokens.of(context);

    final badgeColor =
        colorScheme?.surfaceContainerHigh ?? const Color(0xFFECE6F0);
    final iconColor = colorScheme?.onSurfaceVariant ?? const Color(0xFF49454F);
    final titleColor = colorScheme?.onSurface;
    final subtitleColor = colorScheme?.onSurfaceVariant;

    return Center(
      child: Padding(
        padding: padding ?? EdgeInsets.all(tokens.spacingXl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 28, color: iconColor),
              ),
              SizedBox(height: tokens.spacingLg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: (textTheme?.titleMedium ?? const TextStyle(fontSize: 16))
                    .copyWith(color: titleColor),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                SizedBox(height: tokens.spacingSm),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style:
                      (textTheme?.bodyMedium ?? const TextStyle(fontSize: 14))
                          .copyWith(color: subtitleColor),
                ),
              ],
              if (action != null) ...[
                SizedBox(height: tokens.spacingLg),
                action!,
              ] else if (actionLabel != null && onAction != null) ...[
                SizedBox(height: tokens.spacingLg),
                FilledButton.tonal(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Canonical MD3 Baseline error state view with tonal retry button.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    this.icon = Icons.error_outline,
    this.title,
    this.message,
    this.retryLabel,
    this.onRetry,
    this.padding,
  });

  final IconData icon;
  final String? title;
  final String? message;
  final String? retryLabel;
  final VoidCallback? onRetry;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = _maybeMaterialTheme(context);
    final colorScheme = theme?.colorScheme;
    final textTheme = theme?.textTheme;
    final tokens = AppTokens.of(context);
    final l10n = AppLocalizations.of(context);

    final badgeColor = colorScheme?.errorContainer ?? const Color(0xFFF9DEDC);
    final iconColor = colorScheme?.onErrorContainer ?? const Color(0xFF410E0B);
    final resolvedTitle =
        title ?? l10n?.loading_failed_retry_message ?? 'Something went wrong';
    final resolvedRetryLabel = retryLabel ?? l10n?.retry ?? 'Retry';

    return Center(
      child: Padding(
        padding: padding ?? EdgeInsets.all(tokens.spacingXl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 28, color: iconColor),
              ),
              SizedBox(height: tokens.spacingLg),
              Text(
                resolvedTitle,
                textAlign: TextAlign.center,
                style: (textTheme?.titleMedium ?? const TextStyle(fontSize: 16))
                    .copyWith(color: colorScheme?.onSurface),
              ),
              if (message != null && message!.isNotEmpty) ...[
                SizedBox(height: tokens.spacingSm),
                _ErrorMessageBlock(
                  message: message!,
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                  tokens: tokens,
                ),
              ],
              if (onRetry != null) ...[
                SizedBox(height: tokens.spacingLg),
                FilledButton.tonalIcon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(resolvedRetryLabel),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorMessageBlock extends StatefulWidget {
  const _ErrorMessageBlock({
    required this.message,
    required this.colorScheme,
    required this.textTheme,
    required this.tokens,
  });

  final String message;
  final ColorScheme? colorScheme;
  final TextTheme? textTheme;
  final AppTokens tokens;

  @override
  State<_ErrorMessageBlock> createState() => _ErrorMessageBlockState();
}

class _ErrorMessageBlockState extends State<_ErrorMessageBlock> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final isVerbose = widget.message.length > 96 || widget.message.contains('\n');
    if (!isVerbose) {
      return Text(
        widget.message,
        textAlign: TextAlign.center,
        style: (widget.textTheme?.bodyMedium ?? const TextStyle(fontSize: 14))
            .copyWith(color: widget.colorScheme?.onSurfaceVariant),
      );
    }

    final surface =
        widget.colorScheme?.surfaceContainerLow ?? const Color(0xFFF5F3F7);
    final outline =
        widget.colorScheme?.outlineVariant ?? const Color(0xFFCAC4D0);
    final fg = widget.colorScheme?.onSurfaceVariant ?? const Color(0xFF49454F);

    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.tokens.radiusMd),
        side: BorderSide(color: outline.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          setState(() {
            _expanded = !_expanded;
          });
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: widget.tokens.spacingMd,
            vertical: widget.tokens.spacingSm,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  widget.message,
                  maxLines: _expanded ? null : 3,
                  overflow: _expanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style:
                      (widget.textTheme?.bodySmall ??
                              const TextStyle(fontSize: 12))
                          .copyWith(color: fg, height: 1.4),
                ),
              ),
              SizedBox(width: widget.tokens.spacingXs),
              Icon(
                _expanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: fg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Option descriptor for [showAppChoiceDialog].
@immutable
class AppChoiceOption<T> {
  const AppChoiceOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
    this.isDestructive = false,
  });

  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool isDestructive;
}

/// Shows a canonical MD3 Baseline modal bottom sheet (`surfaceContainerLow`,
/// 28dp top corners, drag handle, safe area, hinge-safe anchor & constraints).
Future<T?> showAppModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
  bool showDragHandle = true,
  bool isDismissible = true,
  bool enableDrag = true,
  BoxConstraints? constraints,
  Color? backgroundColor,
  Offset? anchorPoint,
  AnimationStyle? sheetAnimationStyle,
  double defaultMaxWidth = 640.0,
}) {
  final tokens = AppTokens.of(context);
  final colorScheme = _maybeMaterialTheme(context)?.colorScheme;
  final foldableSpec = AppFoldableSpec.of(context);

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    showDragHandle: showDragHandle,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    clipBehavior: Clip.antiAlias,
    backgroundColor: backgroundColor ?? colorScheme?.surfaceContainerLow,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(tokens.radiusXl)),
      side: userSetting.isEInkMode
          ? BorderSide(
              color: colorScheme?.outline ?? const Color(0xFF222222),
              width: 1,
            )
          : BorderSide.none,
    ),
    constraints:
        constraints ??
        foldableSpec.modalSheetConstraints(maxWidth: defaultMaxWidth),
    anchorPoint: anchorPoint ?? foldableSpec.dialogAnchorPoint,
    sheetAnimationStyle:
        sheetAnimationStyle ?? AppMotion.sheetAnimationStyle(context),
    builder: builder,
  );
}

/// Shows an MD3 Baseline choice dialog replacing legacy `SimpleDialog` usages,
/// anchored away from foldable hinges when present.
Future<T?> showAppChoiceDialog<T>({
  required BuildContext context,
  String? title,
  required List<AppChoiceOption<T>> options,
  T? selectedValue,
  String? cancelLabel,
  Offset? anchorPoint,
}) {
  final foldableSpec = AppFoldableSpec.of(context);
  return showDialog<T>(
    context: context,
    anchorPoint: anchorPoint ?? foldableSpec.dialogAnchorPoint,
    builder: (dialogContext) {
      final theme = _maybeMaterialTheme(dialogContext);
      final colorScheme = theme?.colorScheme;
      final tokens = AppTokens.of(dialogContext);
      final maxDialogWidth = foldableSpec
          .modalSheetConstraints(maxWidth: 360.0)
          .maxWidth;

      return AlertDialog(
        title: title != null ? Text(title) : null,
        contentPadding: EdgeInsets.symmetric(
          horizontal: tokens.spacingSm,
          vertical: tokens.spacingMd,
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxDialogWidth),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final option in options)
                  _buildChoiceTile<T>(
                    dialogContext: dialogContext,
                    option: option,
                    isSelected:
                        selectedValue != null && option.value == selectedValue,
                    colorScheme: colorScheme,
                  ),
              ],
            ),
          ),
        ),
        actions: cancelLabel != null
            ? <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(cancelLabel),
                ),
              ]
            : null,
      );
    },
  );
}

Widget _buildChoiceTile<T>({
  required BuildContext dialogContext,
  required AppChoiceOption<T> option,
  required bool isSelected,
  required ColorScheme? colorScheme,
}) {
  final Color? fgColor = option.isDestructive
      ? colorScheme?.error
      : isSelected
      ? colorScheme?.onSecondaryContainer
      : colorScheme?.onSurface;

  final Color? iconColor = option.isDestructive
      ? colorScheme?.error
      : isSelected
      ? colorScheme?.onSecondaryContainer
      : colorScheme?.onSurfaceVariant;

  return ListTile(
    selected: isSelected,
    selectedTileColor: colorScheme?.secondaryContainer,
    leading: option.icon != null ? Icon(option.icon, color: iconColor) : null,
    title: Text(
      option.label,
      style: TextStyle(
        color: fgColor,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
      ),
    ),
    subtitle: option.subtitle != null
        ? Text(
            option.subtitle!,
            style: TextStyle(color: colorScheme?.onSurfaceVariant),
          )
        : null,
    trailing: isSelected
        ? Icon(Icons.check, color: colorScheme?.onSecondaryContainer, size: 20)
        : null,
    onTap: () => Navigator.of(dialogContext).pop(option.value),
  );
}
