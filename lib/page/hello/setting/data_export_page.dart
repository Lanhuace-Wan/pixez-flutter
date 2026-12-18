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

class DataExportPage extends HookConsumerWidget {
  const DataExportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = I18n.of(context);
    final errorColor = Theme.of(context).colorScheme.error;
    final tokens = AppTokens.of(context);
    final mediaPadding = MediaQuery.paddingOf(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.app_data)),
      body: AppReadableContainer(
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
                leading: Icon(
                  Icons.cleaning_services_outlined,
                  color: errorColor,
                ),
                title: Text(
                  l10n.clear_all_cache,
                  style: TextStyle(color: errorColor),
                ),
                onTap: () async {
                  try {
                    await _showClearCacheDialog(context);
                  } catch (_) {}
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumn(BuildContext context, WidgetRef ref) {
    final l10n = I18n.of(context);
    final divider = Divider(
      height: 1,
      color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.5),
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
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      leading: Icon(icon),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: onImport,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Text(l10n.import_title),
          ),
          TextButton(
            onPressed: onExport,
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
