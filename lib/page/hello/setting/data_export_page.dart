import 'dart:io';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/glance_illust_persist.dart';
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';

class DataExportPage extends HookConsumerWidget {
  const DataExportPage({super.key});

  ThemeData _buildGroupedCardTheme(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final ColorScheme colorScheme = baseTheme.colorScheme;
    final AppTokens tokens = AppTokens.of(context);
    final BorderSide existingSide =
        baseTheme.cardTheme.shape is RoundedRectangleBorder
        ? (baseTheme.cardTheme.shape! as RoundedRectangleBorder).side
        : BorderSide.none;
    return baseTheme.copyWith(
      cardTheme: baseTheme.cardTheme.copyWith(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          side: existingSide,
        ),
      ),
    );
  }

  Widget _buildLeadingBadge(
    BuildContext context,
    IconData icon, {
    Color? containerColor,
    Color? iconColor,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final bool isEInk = userSetting.isEInkMode;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isEInk
            ? Colors.transparent
            : (containerColor ??
                  colorScheme.primaryContainer.withValues(alpha: 0.72)),
        borderRadius: BorderRadius.circular(10),
        border: isEInk
            ? Border.all(color: colorScheme.outlineVariant, width: 1)
            : null,
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 20,
        color: isEInk
            ? colorScheme.onSurface
            : (iconColor ?? colorScheme.onPrimaryContainer),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final errorColor = colorScheme.error;
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.app_data)),
      body: Theme(
        data: _buildGroupedCardTheme(context),
        child: AppReadableContainer(
          maxWidth: 720.0,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              tokens.spacingLg + mediaPadding.left,
              tokens.spacingLg,
              tokens.spacingLg + mediaPadding.right,
              tokens.spacingLg + mediaPadding.bottom,
            ),
            children: [
              Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: _buildColumn(context, ref),
              ),
              SizedBox(height: tokens.spacingLg),
              Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  minVerticalPadding: 10,
                  leading: _buildLeadingBadge(
                    context,
                    Icons.cleaning_services_outlined,
                    containerColor: colorScheme.errorContainer.withValues(
                      alpha: 0.75,
                    ),
                    iconColor: colorScheme.onErrorContainer,
                  ),
                  title: Text(
                    l10n.clear_all_cache,
                    style: TextStyle(
                      color: errorColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () async {
                    HapticUtil.selectionClick();
                    try {
                      await _showClearCacheDialog(context);
                    } catch (_) {}
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColumn(BuildContext context, WidgetRef ref) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      indent: 68,
      endIndent: 16,
      color: userSetting.isEInkMode
          ? colorScheme.outlineVariant
          : colorScheme.outlineVariant.withValues(alpha: 0.45),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildAppDataListTile(
          context,
          l10n.search_history,
          Icons.search,
          () async {
            try {
              await tagHistoryStore.exportData(context);
            } catch (e) {
              debugPrint('$e');
            }
          },
          () async {
            try {
              await tagHistoryStore.importData();
            } catch (e) {
              debugPrint('$e');
              AppFeedback.showError(e.toString());
            }
          },
        ),
        divider,
        _buildAppDataListTile(
          context,
          l10n.bookmark_tag,
          Icons.star_outline,
          () async {
            try {
              await bookTagStore.exportData(context);
            } catch (e) {
              debugPrint('$e');
            }
          },
          () async {
            try {
              await bookTagStore.importData();
            } catch (e) {
              debugPrint('$e');
              AppFeedback.showError(e.toString());
            }
          },
        ),
        divider,
        _buildAppDataListTile(
          context,
          l10n.illust_history,
          Icons.photo_library_outlined,
          () async {
            try {
              await ref.read(historyProvider.notifier).fetch();
              if (!context.mounted) return;
              await ref.read(historyProvider.notifier).exportData(context);
            } catch (e) {
              debugPrint('$e');
            }
          },
          () async {
            try {
              await ref.read(historyProvider.notifier).fetch();
              await ref.read(historyProvider.notifier).importData();
            } catch (e) {
              debugPrint('$e');
              AppFeedback.showError(e.toString());
            }
          },
        ),
        divider,
        _buildAppDataListTile(
          context,
          l10n.novel_history,
          Icons.menu_book_outlined,
          () async {
            try {
              await novelHistoryStore.fetch();
              if (!context.mounted) return;
              await novelHistoryStore.exportData(context);
            } catch (e) {
              debugPrint('$e');
            }
          },
          () async {
            try {
              await novelHistoryStore.fetch();
              await novelHistoryStore.importData();
            } catch (e) {
              debugPrint('$e');
              AppFeedback.showError(e.toString());
            }
          },
        ),
        divider,
        _buildAppDataListTile(
          context,
          l10n.mute_data,
          Icons.block,
          () async {
            try {
              await muteStore.export(context);
            } catch (e) {
              debugPrint('$e');
            }
          },
          () async {
            try {
              await muteStore.importFile();
            } catch (e) {
              debugPrint('$e');
              AppFeedback.showError(e.toString());
            }
          },
        ),
      ],
    );
  }

  Future<void> _showClearCacheDialog(BuildContext context) async {
    final l10n = I18n.of(context);
    final result = await showDialog<bool>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.clear_all_cache),
          actions: <Widget>[
            TextButton(
              child: Text(l10n.cancel),
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
            ),
            FilledButton(
              child: Text(l10n.ok),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
            ),
          ],
        );
      },
    );
    if (result == true) {
      try {
        final Directory tempDir = await getTemporaryDirectory();
        tempDir.deleteSync(recursive: true);
        cleanGlanceData();
      } catch (_) {}
    }
  }

  void cleanGlanceData() async {
    final glanceIllustPersistProvider = GlanceIllustPersistProvider();
    await glanceIllustPersistProvider.open();
    await glanceIllustPersistProvider.deleteAll();
    await glanceIllustPersistProvider.close();
  }

  Widget _buildAppDataListTile(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onExport,
    VoidCallback onImport,
  ) {
    final l10n = I18n.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      minVerticalPadding: 10,
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      leading: _buildLeadingBadge(context, icon),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () {
              HapticUtil.selectionClick();
              onImport();
            },
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Text(l10n.import_title),
          ),
          TextButton(
            onPressed: () {
              HapticUtil.selectionClick();
              onExport();
            },
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Text(l10n.export),
          ),
        ],
      ),
    );
  }
}
