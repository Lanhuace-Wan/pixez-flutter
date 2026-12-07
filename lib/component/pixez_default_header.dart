import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_tokens.dart';

class PixezDefault {
  static bool _isDarkWithoutMaterialTheme(BuildContext context) {
    final iconColor = IconTheme.of(context).color;
    if (iconColor != null) {
      return iconColor.computeLuminance() > 0.5;
    }
    final brightness =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    return brightness == Brightness.dark;
  }

  static Header header(
    BuildContext context, {
    IndicatorPosition position = IndicatorPosition.above,
    bool safeArea = true,
  }) {
    final rawTheme = Theme.of(context);
    final theme = rawTheme.extension<AppTokens>() != null ? rawTheme : null;
    final Color indicatorColor;
    final Color surfaceColor;

    if (theme != null) {
      indicatorColor = theme.colorScheme.primary;
      surfaceColor = theme.colorScheme.surfaceContainerHigh;
    } else {
      // Fluent-safe fallback when invoked from lib/fluent/ under FluentApp.
      final isDark = _isDarkWithoutMaterialTheme(context);
      indicatorColor = isDark
          ? const Color(0xFF90CAF9)
          : const Color(0xFF1976D2);
      surfaceColor = isDark ? const Color(0xFF2B2930) : const Color(0xFFECE6F0);
    }

    return MaterialHeader(
      position: position,
      safeArea: safeArea,
      color: indicatorColor,
      backgroundColor: surfaceColor,
    );
  }

  static Footer footer(
    BuildContext context, {
    IndicatorPosition position = IndicatorPosition.above,
  }) {
    final l10n = AppLocalizations.of(context);
    return ClassicFooter(
      position: position,
      processingText: l10n?.footer_loading ?? 'Loading...',
      failedText: l10n?.failed ?? 'Failed',
      noMoreText: l10n?.no_more ?? 'No more',
      showMessage: false,
      processedText: l10n?.successed ?? 'Succeeded',
    );
  }
}
