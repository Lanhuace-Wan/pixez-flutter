import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/i18n.dart';

/// Announces a form or async server error message to assistive technologies.
void announceAccessibleError(BuildContext context, String message) {
  final trimmed = message.trim();
  if (trimmed.isEmpty) return;
  final view = View.maybeOf(context);
  if (view == null) return;
  SemanticsService.sendAnnouncement(
    view,
    trimmed,
    Directionality.maybeOf(context) ?? TextDirection.ltr,
  );
}

/// Shared Material text input wrapper that enforces a non-empty [labelText],
/// integrates with [Form] validation, binds server [errorText], and exposes
/// optional [autofillHints].
///
/// Set [compact] to `true` for height-constrained surfaces such as app bar
/// search fields where a floating label would overflow vertical bounds; the
/// [labelText] is still exposed programmatically via [Semantics].
class PixezTextFormField extends StatelessWidget {
  final Key? fieldKey;
  final String labelText;
  final bool compact;
  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final TextStyle? style;
  final bool autofocus;
  final bool readOnly;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final int? maxLines;
  final int? minLines;
  final bool expands;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final GestureTapCallback? onTap;
  final VoidCallback? onEditingComplete;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldSetter<String>? onSaved;
  final FormFieldValidator<String>? validator;
  final List<TextInputFormatter>? inputFormatters;
  final bool? enabled;
  final Iterable<String>? autofillHints;
  final AutovalidateMode? autovalidateMode;
  final Color? cursorColor;
  final String? hintText;
  final TextStyle? hintStyle;
  final String? errorText;
  final int? errorMaxLines;
  final String? helperText;
  final Widget? prefixIcon;
  final String? prefixText;
  final Widget? suffixIcon;
  final Widget? icon;
  final InputBorder? border;
  final InputBorder? enabledBorder;
  final InputBorder? focusedBorder;
  final bool? filled;
  final bool? isDense;
  final EdgeInsetsGeometry? contentPadding;
  final FloatingLabelBehavior? floatingLabelBehavior;

  const PixezTextFormField({
    super.key,
    this.fieldKey,
    required this.labelText,
    this.compact = false,
    this.controller,
    this.initialValue,
    this.focusNode,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.style,
    this.autofocus = false,
    this.readOnly = false,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.maxLines = 1,
    this.minLines,
    this.expands = false,
    this.maxLength,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onFieldSubmitted,
    this.onSaved,
    this.validator,
    this.inputFormatters,
    this.enabled,
    this.autofillHints,
    this.autovalidateMode,
    this.cursorColor,
    this.hintText,
    this.hintStyle,
    this.errorText,
    this.errorMaxLines,
    this.helperText,
    this.prefixIcon,
    this.prefixText,
    this.suffixIcon,
    this.icon,
    this.border,
    this.enabledBorder,
    this.focusedBorder,
    this.filled,
    this.isDense,
    this.contentPadding,
    this.floatingLabelBehavior,
  }) : assert(labelText != '', 'labelText must not be empty');

  @override
  Widget build(BuildContext context) {
    assert(labelText.trim().isNotEmpty, 'labelText must not be blank');

    final decoration = InputDecoration(
      labelText: compact ? null : labelText,
      hintText: hintText ?? (compact ? labelText : null),
      hintStyle: hintStyle,
      errorText: errorText,
      errorMaxLines: errorMaxLines ?? 3,
      helperText: helperText,
      prefixIcon: prefixIcon,
      prefixText: prefixText,
      suffixIcon: suffixIcon,
      icon: icon,
      border: border,
      enabledBorder: enabledBorder,
      focusedBorder: focusedBorder,
      filled: filled,
      isDense: isDense,
      contentPadding: contentPadding,
      floatingLabelBehavior: floatingLabelBehavior,
    );

    final field = TextFormField(
      key: fieldKey,
      controller: controller,
      initialValue: initialValue,
      focusNode: focusNode,
      forceErrorText: errorText,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      style: style,
      autofocus: autofocus,
      readOnly: readOnly,
      obscureText: obscureText,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      maxLines: maxLines,
      minLines: minLines,
      expands: expands,
      maxLength: maxLength,
      onChanged: onChanged,
      onTap: onTap,
      onEditingComplete: onEditingComplete,
      onFieldSubmitted: onFieldSubmitted,
      onSaved: onSaved,
      validator: validator,
      inputFormatters: inputFormatters,
      enabled: enabled,
      autofillHints: autofillHints,
      autovalidateMode: autovalidateMode,
      cursorColor: cursorColor,
      decoration: decoration,
    );

    if (compact) {
      return Semantics(
        label: labelText,
        child: field,
      );
    }

    return field;
  }
}

/// Shared Material password input wrapper with a required persistent
/// [labelText], [Form] validation, optional [autofillHints], and a localized
/// visibility toggle button that exposes both tooltip and toggle state
/// semantics.
class PixezPasswordField extends StatefulWidget {
  final Key? fieldKey;
  final String labelText;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool? enabled;
  final String? hintText;
  final String? errorText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final AutovalidateMode? autovalidateMode;
  final bool? obscureText;
  final VoidCallback? onToggleObscure;
  final String? showPasswordLabel;
  final String? hidePasswordLabel;

  const PixezPasswordField({
    super.key,
    this.fieldKey,
    required this.labelText,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.enabled,
    this.hintText,
    this.errorText,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.textInputAction,
    this.autofillHints = const [AutofillHints.password],
    this.autovalidateMode,
    this.obscureText,
    this.onToggleObscure,
    this.showPasswordLabel,
    this.hidePasswordLabel,
  }) : assert(labelText != '', 'labelText must not be empty');

  @override
  State<PixezPasswordField> createState() => _PixezPasswordFieldState();
}

class _PixezPasswordFieldState extends State<PixezPasswordField> {
  bool _internalObscureText = true;

  bool get _isObscured => widget.obscureText ?? _internalObscureText;

  void _handleToggle() {
    if (widget.onToggleObscure != null) {
      widget.onToggleObscure!();
    } else {
      setState(() {
        _internalObscureText = !_internalObscureText;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final isObscured = _isObscured;
    final toggleLabel = isObscured
        ? (widget.showPasswordLabel ?? l10n.show_password)
        : (widget.hidePasswordLabel ?? l10n.hide_password);

    return PixezTextFormField(
      fieldKey: widget.fieldKey,
      labelText: widget.labelText,
      controller: widget.controller,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      obscureText: isObscured,
      autocorrect: false,
      enableSuggestions: false,
      maxLines: 1,
      hintText: widget.hintText ?? widget.labelText,
      errorText: widget.errorText,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onFieldSubmitted,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      autovalidateMode: widget.autovalidateMode,
      suffixIcon: PixEzIconButton(
        semanticLabel: toggleLabel,
        tooltip: toggleLabel,
        toggled: !isObscured,
        icon: Icon(isObscured ? Icons.visibility : Icons.visibility_off),
        onPressed: widget.enabled == false ? null : _handleToggle,
      ),
    );
  }
}
