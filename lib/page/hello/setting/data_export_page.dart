import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/glance_illust_persist.dart';
import 'package:pixez/page/history/history_store.dart';

class DataExportPage extends HookConsumerWidget {
  const DataExportPage({super.key});

  void _showFeedback(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    if (!context.mounted) return;
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: isError ? TextStyle(color: colorScheme.onError) : null,
        ),
        backgroundColor: isError ? colorScheme.error : null,
      ),
    );
  }

  Future<void> _runExport(
    BuildContext context,
    Future<dynamic> Function() action,
  ) async {
    try {
      await action();
      if (!context.mounted) return;
      _showFeedback(context, I18n.of(context).data_export_complete);
    } catch (_) {
      if (!context.mounted) return;
      _showFeedback(
        context,
        I18n.of(context).data_export_failed,
        isError: true,
      );
    }
  }

  Future<void> _runImport(
    BuildContext context,
    Future<dynamic> Function() action,
  ) async {
    try {
      await action();
      if (!context.mounted) return;
      _showFeedback(context, I18n.of(context).data_import_complete);
    } catch (_) {
      if (!context.mounted) return;
      _showFeedback(
        context,
        I18n.of(context).data_import_failed,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final errorColor = Theme.of(context).colorScheme.error;
    return Scaffold(
      appBar: AppBar(title: Text(I18n.of(context).app_data)),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Card(
              margin: const EdgeInsets.all(8.0),
              child: _buildColumn(context, ref),
            ),
            const SizedBox(height: 24),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 8.0),
              child: ListTile(
                leading: Icon(
                  Icons.cleaning_services_outlined,
                  color: errorColor,
                ),
                title: Text(
                  I18n.of(context).clear_all_cache,
                  style: TextStyle(color: errorColor),
                ),
                onTap: () async {
                  try {
                    await _showClearCacheDialog(context);
                  } catch (_) {
                    if (!context.mounted) return;
                    _showFeedback(
                      context,
                      I18n.of(context).cache_clear_failed,
                      isError: true,
                    );
                  }
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildColumn(BuildContext context, WidgetRef ref) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildAppDataListTile(
          context,
          I18n.of(context).search_history,
          Icons.search,
          () => _runExport(context, () => tagHistoryStore.exportData(context)),
          () => _runImport(context, () => tagHistoryStore.importData()),
        ),
        const Divider(height: 1),
        _buildAppDataListTile(
          context,
          I18n.of(context).bookmark_tag,
          Icons.star_outline,
          () => _runExport(context, () => bookTagStore.exportData(context)),
          () => _runImport(context, () => bookTagStore.importData()),
        ),
        const Divider(height: 1),
        _buildAppDataListTile(
          context,
          I18n.of(context).illust_history,
          Icons.photo_library_outlined,
          () => _runExport(
            context,
            () => ref.read(historyProvider.notifier).exportData(context),
          ),
          () => _runImport(
            context,
            () => ref.read(historyProvider.notifier).importData(),
          ),
        ),
        const Divider(height: 1),
        _buildAppDataListTile(
          context,
          I18n.of(context).novel_history,
          Icons.menu_book_outlined,
          () => _runExport(
            context,
            () => novelHistoryStore.exportData(context),
          ),
          () => _runImport(context, () => novelHistoryStore.importData()),
        ),
        const Divider(height: 1),
        _buildAppDataListTile(
          context,
          I18n.of(context).mute_data,
          Icons.block,
          () => _runExport(context, () => muteStore.export(context)),
          () => _runImport(context, () => muteStore.importFile()),
        ),
      ],
    );
  }

  Future<void> _showClearCacheDialog(BuildContext context) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: I18n.of(context).clear_all_cache,
      confirmLabel: I18n.of(context).clear,
    );
    if (confirmed) {
      try {
        Directory tempDir = await getTemporaryDirectory();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
        await cleanGlanceData();
        if (!context.mounted) return;
        _showFeedback(context, I18n.of(context).cache_cleared);
      } catch (_) {
        if (!context.mounted) return;
        _showFeedback(
          context,
          I18n.of(context).cache_clear_failed,
          isError: true,
        );
      }
    }
  }

  Future<void> cleanGlanceData() async {
    GlanceIllustPersistProvider glanceIllustPersistProvider =
        GlanceIllustPersistProvider();
    await glanceIllustPersistProvider.open();
    await glanceIllustPersistProvider.deleteAll();
    await glanceIllustPersistProvider.close();
  }

  Widget _buildAppDataListTile(
    BuildContext context,
    String title,
    IconData icon,
    Future<void> Function() onExport,
    Future<void> Function() onImport,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(icon),
          title: Text(title),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 8.0),
          child: OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8.0,
            children: [
              TextButton(
                onPressed: onImport,
                child: Text(I18n.of(context).import_title),
              ),
              TextButton(
                onPressed: onExport,
                child: Text(I18n.of(context).export),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
