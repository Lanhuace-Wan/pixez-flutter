import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class PixezDefault {
  static Header header(
    BuildContext context, {
    IndicatorPosition position = IndicatorPosition.above,
    bool safeArea = true,
  }) {
    return MaterialHeader(
      position: position,
      safeArea: safeArea,
      color: Theme.of(context).colorScheme.primary,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
    );
  }

  static Footer footer(
    BuildContext context, {
    IndicatorPosition position = IndicatorPosition.above,
  }) {
    return ClassicFooter(
      position: position,
      processingText: I18n.of(context).footer_loading,
      failedText: I18n.of(context).failed,
      noMoreText: I18n.of(context).no_more,
      showMessage: false,
      processedText: I18n.of(context).successed,
    );
  }

  /// Dynamic default header for [EasyRefresh.defaultHeaderBuilder] that
  /// resolves [Theme.of] at build time so theme and AMOLED updates apply
  /// immediately.
  static Header defaultHeader({
    IndicatorPosition position = IndicatorPosition.above,
    bool safeArea = true,
  }) {
    return _PixezDefaultHeader(position: position, safeArea: safeArea);
  }

  /// Dynamic default footer for [EasyRefresh.defaultFooterBuilder] that
  /// resolves [I18n.of] at build time so locale updates apply immediately.
  static Footer defaultFooter({
    IndicatorPosition position = IndicatorPosition.above,
  }) {
    return _PixezDefaultFooter(position: position);
  }
}

class _PixezDefaultHeader extends MaterialHeader {
  const _PixezDefaultHeader({
    super.position = IndicatorPosition.above,
    super.safeArea = true,
  });

  @override
  Widget build(BuildContext context, IndicatorState state) {
    return PixezDefault.header(
      context,
      position: position,
      safeArea: safeArea,
    ).build(context, state);
  }
}

class _PixezDefaultFooter extends ClassicFooter {
  const _PixezDefaultFooter({
    super.position = IndicatorPosition.above,
  }) : super(showMessage: false);

  @override
  Widget build(BuildContext context, IndicatorState state) {
    if (AppLocalizations.of(context) == null) {
      return super.build(context, state);
    }
    return PixezDefault.footer(
      context,
      position: position,
    ).build(context, state);
  }
}
