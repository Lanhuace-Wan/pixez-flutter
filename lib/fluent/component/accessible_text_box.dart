import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/i18n.dart';

/// Announces a form or async server error message to assistive technologies.
void announceFluentAccessibleError(BuildContext context, String message) {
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

/// Shared Fluent text input wrapper that wraps [InfoLabel] around
/// [TextFormBox], enforces a non-empty [label], renders field-bound client
/// validation and server [errorText], and exposes optional [autofillHints].
///
/// Set [showVisualLabel] to `false` only on height-constrained surfaces such as
/// a `PageHeader.commandBar` or a `ListTile` whose `leading` widget already
/// renders the visible label; [label] is still exposed programmatically via
/// [Semantics].
class PixezFluentTextFormBox extends StatelessWidget {
  final Key? fieldKey;
  final String label;
  final bool showVisualLabel;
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
  final bool enabled;
  final Iterable<String>? autofillHints;
  final AutovalidateMode autovalidateMode;
  final Color? cursorColor;
  final String? placeholder;
  final TextStyle? placeholderStyle;
  final Widget? prefix;
  final Widget? suffix;
  final Color? highlightColor;
  final Color? errorHighlightColor;
  final Color? unfocusedColor;
  final String? errorText;

  const PixezFluentTextFormBox({
    super.key,
    this.fieldKey,
    required this.label,
    this.showVisualLabel = true,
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
    this.enabled = true,
    this.autofillHints,
    this.autovalidateMode = AutovalidateMode.disabled,
    this.cursorColor,
    this.placeholder,
    this.placeholderStyle,
    this.prefix,
    this.suffix,
    this.highlightColor,
    this.errorHighlightColor,
    this.unfocusedColor,
    this.errorText,
  }) : assert(label != '', 'label must not be empty');

  @override
  Widget build(BuildContext context) {
    assert(label.trim().isNotEmpty, 'label must not be blank');
    final theme = FluentTheme.of(context);
    final hasExternalError = errorText != null && errorText!.trim().isNotEmpty;
    final effectiveErrorColor =
        errorHighlightColor ?? Colors.red.defaultBrushFor(theme.brightness);

    Widget formBox = Semantics(
      label: label,
      child: TextFormBox(
        key: fieldKey,
        controller: controller,
        initialValue: initialValue,
        focusNode: focusNode,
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
        placeholder: placeholder,
        placeholderStyle: placeholderStyle,
        prefix: prefix,
        suffix: suffix,
        highlightColor:
            hasExternalError ? effectiveErrorColor : highlightColor,
        errorHighlightColor: effectiveErrorColor,
        unfocusedColor:
            hasExternalError ? effectiveErrorColor : unfocusedColor,
      ),
    );

    if (hasExternalError) {
      formBox = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          formBox,
          Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: Semantics(
              liveRegion: true,
              child: Text(
                errorText!,
                style: TextStyle(
                  color: effectiveErrorColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (showVisualLabel) {
      return InfoLabel(
        label: label,
        child: formBox,
      );
    }

    return formBox;
  }
}

/// Shared Fluent password input wrapper with a required persistent [label],
/// [Form] validation, server [errorText], accurate [autofillHints], and a
/// keyboard-focusable visibility toggle button with localized semantics.
class PixezFluentPasswordBox extends StatefulWidget {
  final Key? fieldKey;
  final String label;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final String? placeholder;
  final String? errorText;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onEditingComplete;
  final ValueChanged<String>? onFieldSubmitted;
  final Iterable<String>? autofillHints;
  final AutovalidateMode autovalidateMode;
  final Widget? prefix;
  final bool? obscureText;
  final VoidCallback? onToggleObscure;
  final String? showPasswordLabel;
  final String? hidePasswordLabel;

  const PixezFluentPasswordBox({
    super.key,
    this.fieldKey,
    required this.label,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.placeholder,
    this.errorText,
    this.validator,
    this.onChanged,
    this.onEditingComplete,
    this.onFieldSubmitted,
    this.autofillHints = const [AutofillHints.password],
    this.autovalidateMode = AutovalidateMode.disabled,
    this.prefix,
    this.obscureText,
    this.onToggleObscure,
    this.showPasswordLabel,
    this.hidePasswordLabel,
  }) : assert(label != '', 'label must not be empty');

  @override
  State<PixezFluentPasswordBox> createState() => _PixezFluentPasswordBoxState();
}

class _PixezFluentPasswordBoxState extends State<PixezFluentPasswordBox> {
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

    return PixezFluentTextFormBox(
      fieldKey: widget.fieldKey,
      label: widget.label,
      controller: widget.controller,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      obscureText: isObscured,
      autocorrect: false,
      enableSuggestions: false,
      maxLines: 1,
      placeholder: widget.placeholder ?? widget.label,
      errorText: widget.errorText,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onEditingComplete: widget.onEditingComplete,
      onFieldSubmitted: widget.onFieldSubmitted,
      autofillHints: widget.autofillHints,
      autovalidateMode: widget.autovalidateMode,
      prefix: widget.prefix,
      suffix: PixEzFluentIconButton(
        semanticLabel: toggleLabel,
        tooltip: toggleLabel,
        toggled: !isObscured,
        icon: Icon(isObscured ? FluentIcons.red_eye : FluentIcons.hide),
        onPressed: widget.enabled ? _handleToggle : null,
      ),
    );
  }
}
